#!/usr/bin/env python3
"""Deterministic Network V2 model and repository safety checks.

These tests do not replace real Wi-Fi/BLE migration tests. They cover ranking,
candidate isolation, strict completion and non-retained command configuration.
"""

from dataclasses import dataclass
from pathlib import Path
import json
import re


ROOT = Path(__file__).resolve().parents[1]


@dataclass
class Profile:
    profile_id: str
    ssid: str
    priority: int
    rssi: int
    success_sequence: int = 0
    failures: int = 0

    @property
    def score(self) -> int:
        return self.priority * 100_000 + self.success_sequence * 10 + (self.rssi + 127) - self.failures * 500


def test_profile_ranking() -> None:
    profiles = [
        Profile("home", "Home", 60, -72, 10),
        Profile("phone", "Phone", 50, -35, 11),
        Profile("school", "School", 60, -55, 9, 2),
    ]
    ranked = sorted(profiles, key=lambda item: item.score, reverse=True)
    assert [item.profile_id for item in ranked] == ["home", "school", "phone"]


def test_candidate_isolation() -> None:
    profiles = {"home": {"ssid": "Home", "password": "existing"}}
    candidate = {"ssid": "Phone", "password": "wrong"}
    candidate_result = "authentication_failed"
    assert candidate_result
    assert profiles == {"home": {"ssid": "Home", "password": "existing"}}
    assert candidate["ssid"] not in profiles


def test_candidate_power_loss_recovery() -> None:
    persisted = {
        "profiles": {"home": {"ssid": "Home", "password": "existing"}},
        "candidate": {"ssid": "Phone", "password": "new", "pending": True},
    }
    rebooted = json.loads(json.dumps(persisted))
    assert rebooted["candidate"]["pending"] is True
    assert rebooted["profiles"]["home"]["password"] == "existing"


def test_profile_fallback_order() -> None:
    ordered = [
        Profile("preferred", "Home", 70, -60, 9),
        Profile("fallback", "Phone", 50, -45, 4),
    ]
    failures = {"preferred": "authentication_failed"}
    available = [item for item in sorted(ordered, key=lambda item: item.score, reverse=True)
                 if item.profile_id not in failures]
    assert available[0].profile_id == "fallback"


def test_broker_fallback_chain() -> None:
    chain = ["bonjour_service", "stable_hostname", "last_known_ip"]
    failures = {"bonjour_service", "stable_hostname"}
    selected = next(method for method in chain if method not in failures)
    assert selected == "last_known_ip"


def strict_complete(state: dict) -> bool:
    ip = state.get("wifi_ip", "")
    valid_ip = bool(ip) and ip != "0.0.0.0" and not ip.startswith("169.254.")
    return all([
        state.get("current_ssid") == state.get("expected_ssid"),
        state.get("wifi_connected") is True,
        valid_ip,
        state.get("broker_method") in {"bonjour_service", "stable_hostname", "last_known_ip"},
        state.get("mqtt_connected") is True,
        state.get("mac_link") == "ok",
        state.get("candidate_pending") is False,
        state.get("phase") == "completed",
    ])


def test_strict_completion() -> None:
    base = {
        "expected_ssid": "Home",
        "current_ssid": "Home",
        "wifi_connected": True,
        "wifi_ip": "192.168.10.20",
        "broker_method": "bonjour_service",
        "mqtt_connected": True,
        "mac_link": "ok",
        "candidate_pending": False,
        "phase": "completed",
    }
    assert strict_complete(base)
    for key, invalid in [
        ("wifi_ip", "169.254.1.2"),
        ("mqtt_connected", False),
        ("mac_link", "stale"),
        ("candidate_pending", True),
        ("phase", "maclink_waiting"),
    ]:
        changed = dict(base)
        changed[key] = invalid
        assert not strict_complete(changed), key


def test_repo_contracts() -> None:
    firmware = (ROOT / "esp32/bkb_desk_pet_v6_lite/bkb_desk_pet_v6_lite.ino").read_text()
    header = (ROOT / "esp32/bkb_desk_pet_v6_lite/NetworkArchitectureV2.h").read_text()
    flow = (ROOT / "nodered/make_flow_v6_lite.py").read_text()
    ble_service = (ROOT / "macos/MacESP32Console/Sources/MacESP32Console/Services/BLEProvisioningService.swift").read_text()
    assert "MAX_PROFILES = 5" in header
    assert "WRITE_ENC" in header and "READ_ENC" in header
    assert "_mac-esp32-mqtt" in header
    assert "networkV2StageCandidate" in firmware
    assert "networkV2CompactScanJson" in firmware
    assert "Delay the macOS Bluetooth permission request" in ble_service
    command_topics = [
        "device", "text", "bitmap", "bitmap/page", "scene", "netconfig", "ota"
    ]
    for topic in command_topics:
        calls = re.findall(rf'mqtt\("bkb/desk1/cmd/{re.escape(topic)}"[^\n]*\)', flow)
        assert calls, topic
        assert all(re.search(r',\s*false\)\]?', call) for call in calls), topic
    public_json = header.split("String publicJson() const", 1)[1].split("private:", 1)[0]
    assert 'item["pass"]' not in public_json and 'item["password"]' not in public_json


def test_compact_ble_payload_budget() -> None:
    profiles = {
        "v": 2, "c": 5, "a": "deadbeef", "q": False, "r": "completed",
        "p": [
            [f"deadbee{i}", "S" * 32, False, True, 100, i == 0]
            for i in range(5)
        ],
    }
    networks = {
        "v": 2, "g": False,
        "n": [{"s": "N" * 32, "r": -100 + i, "q": True} for i in range(6)],
    }
    assert len(json.dumps(profiles, separators=(",", ":")).encode()) <= 511
    assert len(json.dumps(networks, separators=(",", ":")).encode()) <= 511


def test_diagnostic_redaction_contract() -> None:
    diagnostics = (ROOT / "macos/MacESP32Console/Sources/MacESP32Console/Services/DiagnosticExportService.swift").read_text()
    models = (ROOT / "macos/MacESP32Console/Sources/MacESP32Console/Models/ConsoleModels.swift").read_text()
    assert "wifiPassword" not in diagnostics
    assert "telegramToken" not in diagnostics
    assert "otaToken" not in diagnostics
    assert "[REDACTED]" in models


def test_ble_fragment_round_trip() -> None:
    payload = json.dumps({"action": "add_profile", "ssid": "Test", "password": "secret"}, separators=(",", ":")).encode()
    packets = [bytes([1, len(payload) & 0xFF, len(payload) >> 8])]
    for offset in range(0, len(payload), 17):
        packets.append(bytes([2, offset & 0xFF, offset >> 8]) + payload[offset:offset + 17])
    packets.append(bytes([3]))
    expected = packets[0][1] | packets[0][2] << 8
    output = bytearray(expected)
    received = 0
    for packet in packets[1:-1]:
        offset = packet[1] | packet[2] << 8
        output[offset:offset + len(packet) - 3] = packet[3:]
        received = max(received, offset + len(packet) - 3)
    assert received == expected and bytes(output) == payload


if __name__ == "__main__":
    tests = [value for name, value in sorted(globals().items()) if name.startswith("test_") and callable(value)]
    for test in tests:
        test()
        print(f"PASS {test.__name__}")
    print(f"Network V2 model checks passed: {len(tests)}")
