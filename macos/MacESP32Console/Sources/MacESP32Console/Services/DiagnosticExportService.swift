import AppKit
import Darwin
import Foundation

struct DiagnosticExportService {
    func export(
        deviceStatus: DeviceStatusSnapshot,
        diagnosticReport: DiagnosticReport,
        appLogs: [AppLogEntry],
        telegramLogs: [TelegramLogEntry],
        performance: MacPerformanceSnapshot,
        macContext: MacContextSnapshot,
        companionState: CompanionState,
        companionTimeline: [CompanionTimelineEvent],
        displayEvents: [DisplayEventTimelineEntry],
        otaStatus: OTAStatusSnapshot,
        automationRules: [[String: Any]],
        currentMacIPHint: String,
        autoSceneEnabled: Bool,
        quietUntil: Date?,
        ecosystemHealth: MacEcosystemHealth,
        companionPolicy: [String: Any],
        suppressionSummary: [String: Any],
        lastManualActionAt: Date?,
        latestSuppressionReason: String,
        appVersion: String,
        dailyHealthSummary: [String: Any],
        expressionDailyHealthSummary: [String: Any],
        expressionHealthEvents: [ExpressionHealthEvent],
        onboardingPhase: NetworkOnboardingPhase,
        onboardingMessage: String,
        portalStatus: SetupPortalStatus?,
        networkTransitionEvents: [NetworkTransitionEvent],
        bleStatus: BLEProvisioningStatus?,
        wifiProfiles: [BLEWiFiProfile],
        nearbyNetworks: [NearbyWiFiNetwork]
    ) throws -> URL {
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let folder = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop")
            .appendingPathComponent("MacESP32-Diagnostics-\(stamp)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        try writeJSON(deviceStatus.dictionary, to: folder.appendingPathComponent("device_status.json"))
        try writeJSON(diagnosticReport.dictionary, to: folder.appendingPathComponent("diagnostic_report.json"))
        try writeJSON(performance.dictionary, to: folder.appendingPathComponent("mac_performance.json"))
        try writeJSON(macContext.dictionary, to: folder.appendingPathComponent("mac_context.json"))
        try writeJSON(companionState.dictionary, to: folder.appendingPathComponent("companion_state.json"))
        try writeJSON(expressionStateDictionary(companionState: companionState, deviceStatus: deviceStatus), to: folder.appendingPathComponent("expression_state.json"))
        try writeJSON(["events": companionTimeline.map(\.dictionary)], to: folder.appendingPathComponent("timeline.json"))
        try writeJSON(["events": displayEvents.map(\.dictionary)], to: folder.appendingPathComponent("display_timeline.json"))
        try writeJSON(otaStatus.dictionary, to: folder.appendingPathComponent("ota_status.json"))
        try writeJSON(["rules": automationRules], to: folder.appendingPathComponent("automation_rules.json"))
        try writeJSON(ecosystemHealth.dictionary, to: folder.appendingPathComponent("permission_health.json"))
        try writeJSON(ecosystemHealth.dictionary, to: folder.appendingPathComponent("mac_ecosystem_health.json"))
        try writeJSON(companionPolicy, to: folder.appendingPathComponent("companion_policy.json"))
        try writeJSON(suppressionSummary, to: folder.appendingPathComponent("suppression_summary.json"))
        try writeJSON(dailyHealthSummary, to: folder.appendingPathComponent("daily_health_summary.json"))
        try writeJSON(expressionDailyHealthSummary, to: folder.appendingPathComponent("expression_daily_health.json"))
        try writeJSON(["events": expressionHealthEvents.map(\.dictionary)], to: folder.appendingPathComponent("expression_events.json"))
        try writeJSON([
            "phase": onboardingPhase.rawValue,
            "message": AppLogEntry.redact(onboardingMessage),
            "portal": portalStatus?.dictionary ?? [:],
            "device": [
                "online": deviceStatus.online,
                "wifi_ssid": deviceStatus.wifiSSID,
                "wifi_connect_state": deviceStatus.wifiConnectState,
                "network_reason": deviceStatus.networkReason,
                "mqtt_host": deviceStatus.mqttHost,
                "mqtt_verification_state": deviceStatus.mqttVerificationState,
                "candidate_ssid": deviceStatus.candidateSSID,
                "candidate_pending": deviceStatus.candidatePending,
                "config_apply_result": deviceStatus.configApplyResult,
                "fallback_reason": deviceStatus.fallbackReason,
                "last_wifi_error": deviceStatus.lastWiFiError,
                "last_successful_network_transition": deviceStatus.lastSuccessfulNetworkTransition
            ]
        ], to: folder.appendingPathComponent("network_onboarding.json"))
        try writeJSON(["events": networkTransitionEvents.map(\.dictionary)], to: folder.appendingPathComponent("network_transition_events.json"))
        try writeJSON([
            "profile_count": wifiProfiles.count,
            "profiles": wifiProfiles.map { profile in
                [
                    "profile_id": profile.id,
                    "ssid": profile.ssid,
                    "open": profile.open,
                    "enabled": profile.enabled,
                    "priority": profile.priority,
                    "active": profile.active
                ] as [String: Any]
            },
            "redacted": true
        ], to: folder.appendingPathComponent("network_profiles.json"))
        try writeJSON(networkState(deviceStatus, bleStatus), to: folder.appendingPathComponent("network_state.json"))
        try writeJSON(provisioningSession(bleStatus), to: folder.appendingPathComponent("provisioning_session.json"))
        try writeJSON(brokerDiscovery(deviceStatus, bleStatus), to: folder.appendingPathComponent("broker_discovery.json"))
        try writeJSON([
            "state": bleStatus?.phase ?? "not_connected",
            "transport": bleStatus?.transport ?? "ble",
            "authenticated": bleStatus?.bleAuthenticated ?? false,
            "profile_count": wifiProfiles.count,
            "visible_network_count": nearbyNetworks.count,
            "contains_passwords": false
        ], to: folder.appendingPathComponent("ble_provisioning.json"))
        try writeJSON(portalStatus?.dictionary ?? ["available": false], to: folder.appendingPathComponent("setup_ap_status.json"))
        try writeJSON(["running": processSucceeds("/usr/bin/pgrep", ["-x", "mosquitto"]), "port": 1883], to: folder.appendingPathComponent("mosquitto_listener_status.json"))
        try writeJSON([
            "running": processSucceeds("/bin/launchctl", ["print", "gui/\(getuid())/com.biankai.mac-esp32-broker"]),
            "service_type": "_mac-esp32-mqtt._tcp",
            "protocol": 2
        ], to: folder.appendingPathComponent("bonjour_service_status.json"))
        try writeLogFiles(appLogs, to: folder)
        try telegramLogs
            .map { AppLogEntry.redact("[\($0.date)] \($0.text)") }
            .joined(separator: "\n")
            .write(to: folder.appendingPathComponent("telegram_logs.txt"), atomically: true, encoding: .utf8)
        try """
        Mac-ESP32 Console diagnostics export

        Generated: \(Date())
        Git SHA: \(gitSHA())
        App version: \(appVersion)
        Firmware: \(deviceStatus.firmware)
        Device IP: \(deviceStatus.ip)
        Network reason: \(deviceStatus.networkReason)
        Current mode: \(companionState.mode.title)
        Current scene: \(deviceStatus.scene)
        Expression: \(companionState.expression.mood) / energy \(companionState.expression.energy) / attention \(companionState.expression.attention) / stress \(companionState.expression.stress)
        Expression personality: \(deviceStatus.expressionPersonality)
        Current Mac IP hint: \(currentMacIPHint.isEmpty ? "unknown" : currentMacIPHint)
        Auto scene enabled: \(autoSceneEnabled)
        Quiet until: \(quietUntil?.description ?? "none")
        Last manual action age: \(lastManualActionAt.map { "\(Int(Date().timeIntervalSince($0)))s" } ?? "none")
        Latest suppression reason: \(latestSuppressionReason.isEmpty ? "none" : latestSuppressionReason)
        Expression health: \(expressionDailyHealthSummary)
        Latest expression applied: \(expressionDailyHealthSummary["last_expression_applied"] ?? "none")
        Latest expression skipped: \(expressionDailyHealthSummary["last_skipped_reason"] ?? "none")
        Latest expression suppressed: \(expressionDailyHealthSummary["last_suppressed_reason"] ?? "none")
        Latest expression cleared: \(expressionDailyHealthSummary["last_clear_reason"] ?? "none")
        Music behavior: \(musicBehaviorExplanation(macContext: macContext))
        Reconnect cleanup count: \(expressionDailyHealthSummary["reconnect_cleanup_count"] ?? 0)
        Network onboarding: \(onboardingPhase.title) - \(AppLogEntry.redact(onboardingMessage))
        Network transport: \(bleStatus?.transport ?? "not connected")
        Wi-Fi profile count: \(wifiProfiles.count)
        Active Wi-Fi profile: \(wifiProfiles.first(where: \.active)?.ssid ?? "unknown")
        Broker discovery: \(bleStatus?.brokerMethod ?? deviceStatus.brokerDiscoveryMethod)
        Broker instance: \(bleStatus?.brokerInstance ?? deviceStatus.brokerInstance)
        Portal reachable: \(portalStatus?.setupAPHTTPReachable == true)
        Candidate SSID: \(deviceStatus.candidateSSID)
        Wi-Fi verification: \(deviceStatus.wifiConnectState)
        MQTT verification: \(deviceStatus.mqttVerificationState)
        Network apply result: \(deviceStatus.configApplyResult)
        Network fallback reason: \(deviceStatus.fallbackReason)
        Last Wi-Fi error: \(deviceStatus.lastWiFiError)
        Last successful network transition: \(deviceStatus.lastSuccessfulNetworkTransition)
        Latest permission warning: \(ecosystemHealth.latestWarning.isEmpty ? "none" : ecosystemHealth.latestWarning)
        Recent error: \(companionState.lastError.isEmpty ? "none" : companionState.lastError)
        Latest timeline error: \(companionTimeline.first(where: { $0.severity == .error })?.detail ?? "none")
        Past hour: \(dailyHealthSummary)
        Logs redacted: true

        This package contains local status snapshots only. Logs are redacted; secrets are not exported.
        """.write(to: folder.appendingPathComponent("README.txt"), atomically: true, encoding: .utf8)

        NSWorkspace.shared.activateFileViewerSelecting([folder])
        return folder
    }

    private func writeJSON(_ value: [String: Any], to url: URL) throws {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url)
    }

    private func networkState(_ device: DeviceStatusSnapshot, _ ble: BLEProvisioningStatus?) -> [String: Any] {
        [
            "phase": ble?.phase ?? device.networkV2Phase,
            "current_ssid": ble?.currentSSID ?? device.wifiSSID,
            "esp32_ip": ble?.wifiIP ?? device.ip,
            "wifi_connected": ble?.wifiConnected ?? device.online,
            "mqtt_connected": ble?.mqttConnected ?? (device.mqttConnected == "true"),
            "maclink_state": ble?.macLink ?? device.macLink,
            "candidate_pending": ble?.candidatePending ?? (device.candidatePending == "true"),
            "candidate_result": ble?.candidateResult ?? device.candidateResult,
            "error": ble?.error ?? device.candidateError
        ]
    }

    private func provisioningSession(_ status: BLEProvisioningStatus?) -> [String: Any] {
        [
            "transport": status?.transport ?? "ble",
            "session_id": status?.sessionID ?? "none",
            "device_id": status?.id ?? "desk1",
            "phase": status?.phase ?? "not_connected",
            "target_ssid": status?.candidateSSID ?? "",
            "result": status?.candidateResult ?? "none",
            "error_code": status?.error ?? "",
            "authenticated": status?.bleAuthenticated ?? false,
            "strictly_complete": status?.isStrictlyComplete ?? false,
            "redacted": true
        ]
    }

    private func brokerDiscovery(_ device: DeviceStatusSnapshot, _ status: BLEProvisioningStatus?) -> [String: Any] {
        [
            "method": status?.brokerMethod ?? device.brokerDiscoveryMethod,
            "instance": status?.brokerInstance ?? device.brokerInstance,
            "address": status?.brokerAddress ?? device.brokerAddress,
            "port": status?.brokerPort ?? 1883,
            "mqtt_connected": status?.mqttConnected ?? (device.mqttConnected == "true")
        ]
    }

    private func processSucceeds(_ executable: String, _ arguments: [String]) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }

    private func writeLogFiles(_ logs: [AppLogEntry], to folder: URL) throws {
        let all = logs.map(\.dictionary)
        try writeJSON(["logs": all], to: folder.appendingPathComponent("app_logs.json"))
        try logs.map { $0.line }.joined(separator: "\n").write(to: folder.appendingPathComponent("app_logs.txt"), atomically: true, encoding: .utf8)
        for category in AppLogCategory.allCases {
            let selected = logs.filter { $0.category == category }
            let filename = "\(category.rawValue)_logs.json"
            try writeJSON(["logs": selected.map(\.dictionary)], to: folder.appendingPathComponent(filename))
        }
    }

    private func gitSHA() -> String {
        let environmentRoot = ProcessInfo.processInfo.environment["MAC_ESP32_REPO_ROOT"]
        let candidates = [
            environmentRoot,
            FileManager.default.currentDirectoryPath,
            Bundle.main.bundleURL.deletingLastPathComponent().path,
            FileManager.default.homeDirectoryForCurrentUser.path
        ].compactMap { $0 }.filter { !$0.isEmpty }
        var seen = Set<String>()
        for path in candidates where seen.insert(path).inserted {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
            process.arguments = ["rev-parse", "--short", "HEAD"]
            process.currentDirectoryURL = URL(fileURLWithPath: path)
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            do {
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus == 0 {
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    let value = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if !value.isEmpty { return value }
                }
            } catch {
                continue
            }
        }
        return "unknown"
    }

    private func musicBehaviorExplanation(macContext: MacContextSnapshot) -> String {
        if let playing = macContext.nowPlaying, playing.isPlaying {
            return "\(playing.sourceApp) playing \(playing.title)"
        }
        if macContext.app.lowercased().contains("music") {
            return "Apple Music is open but no active playback was detected."
        }
        if macContext.app.lowercased().contains("spotify") {
            return "Spotify is open but no active playback was detected."
        }
        return "No active playback detected."
    }
}

private extension CompanionTimelineEvent {
    var dictionary: [String: Any] {
        [
            "id": id.uuidString,
            "date": date.description,
            "source": source.rawValue,
            "kind": kind.rawValue,
            "mode": mode?.rawValue ?? NSNull(),
            "title": title,
            "detail": detail,
            "severity": severity.rawValue
        ]
    }
}

private extension DisplayEventTimelineEntry {
    var dictionary: [String: Any] {
        [
            "id": id.uuidString,
            "date": date.description,
            "rule": rule,
            "scene": scene.rawValue,
            "reason": reason
        ]
    }
}

private extension ExpressionHealthEvent {
    var dictionary: [String: Any] {
        [
            "id": id.uuidString,
            "timestamp": timestamp.description,
            "event_type": eventType.rawValue,
            "mode": mode,
            "mood": mood,
            "accessory": accessory,
            "motion": motion,
            "personality": personality,
            "priority": priority,
            "source": source,
            "reason": reason,
            "ttl_ms": ttlMs,
            "suppressed_by": suppressedBy,
            "skipped_reason": skippedReason,
            "clear_reason": clearReason
        ]
    }
}

private extension CompanionState {
    var dictionary: [String: Any] {
        [
            "mode": mode.rawValue,
            "mode_title": mode.title,
            "last_decision_title": lastDecisionTitle,
            "last_decision_reason": lastDecisionReason,
            "last_error": lastError,
            "last_expression_applied": lastExpressionApplied,
            "last_expression_suppressed": lastExpressionSuppressed,
            "last_expression_transition": lastExpressionTransition,
            "last_expression_priority": lastExpressionPriority,
            "expression": expression.dictionary
        ]
    }
}

private extension ExpressionState {
    var dictionary: [String: Any] {
        [
            "mood": mood,
            "energy": energy,
            "attention": attention,
            "stress": stress,
            "social": social,
            "accessory": accessory,
            "motion": motion,
            "reason": reason,
            "ttl_ms": ttlMs,
            "source": source,
            "priority": priority
        ]
    }
}

private func expressionStateDictionary(companionState: CompanionState, deviceStatus: DeviceStatusSnapshot) -> [String: Any] {
    [
        "app_expression": companionState.expression.dictionary,
        "esp32_expression": [
            "mood": deviceStatus.expressionMood,
            "energy": deviceStatus.expressionEnergy,
            "attention": deviceStatus.expressionAttention,
            "stress": deviceStatus.expressionStress,
            "accessory": deviceStatus.expressionAccessory,
            "motion": deviceStatus.expressionMotion,
            "reason": deviceStatus.expressionReason,
            "age_ms": deviceStatus.expressionAgeMs,
            "ttl_ms": deviceStatus.expressionTtlMs,
            "ttl_remaining_ms": deviceStatus.expressionTtlRemainingMs,
            "source": deviceStatus.expressionSource,
            "expired": deviceStatus.expressionExpired,
            "priority": deviceStatus.expressionPriority,
            "transition": deviceStatus.expressionTransition,
            "last_clear_reason": deviceStatus.expressionLastClearReason
        ],
        "last_display_source": deviceStatus.lastDisplaySource,
        "last_command_source": deviceStatus.lastCommandSource
    ]
}

private extension MacContextSnapshot {
    var dictionary: [String: Any] {
        [
            "app": app,
            "window_title": windowTitle,
            "permission_warning": permissionWarning ?? NSNull(),
            "source": source,
            "now_playing": nowPlaying?.dictionary ?? NSNull(),
            "next_event": nextEvent?.dictionary ?? NSNull(),
            "ecosystem_health": ecosystemHealth.dictionary
        ]
    }
}

private extension NowPlayingSnapshot {
    var dictionary: [String: Any] {
        [
            "title": title,
            "artist": artist,
            "album": album ?? NSNull(),
            "is_playing": isPlaying,
            "source_app": sourceApp,
            "duration": duration ?? NSNull(),
            "position": position ?? NSNull(),
            "progress": progress ?? NSNull()
        ]
    }
}

private extension CalendarEventSnapshot {
    var dictionary: [String: Any] {
        [
            "title": title,
            "time": time,
            "minutes_left": minutesLeft ?? NSNull(),
            "calendar_name": calendarName ?? NSNull(),
            "permission_warning": permissionWarning ?? NSNull()
        ]
    }
}

private extension OTAStatusSnapshot {
    var dictionary: [String: Any] {
        [
            "ok": ok,
            "fw": fw,
            "fw_version": fwVersion,
            "free_heap": freeHeap,
            "sketch_size": sketchSize,
            "free_sketch_space": freeSketchSpace,
            "ota_supported": otaSupported,
            "token_required": tokenRequired,
            "security_level": securityLevel,
            "last_ota_result": lastOTAResult,
            "last_ota_error": lastOTAError,
            "reason": reason
        ]
    }
}

private extension DeviceStatusSnapshot {
    var dictionary: [String: Any] {
        [
            "online": online,
            "updated_at": updatedAt.description,
            "pet_state": petState,
            "mac_state": macState
        ]
    }
}

private extension DiagnosticReport {
    var dictionary: [String: Any] {
        [
            "summary": summary,
            "updated_at": updatedAt.description,
            "mac_ips": macIPs,
            "items": items.map {
                [
                    "title": $0.title,
                    "status": $0.status.rawValue,
                    "detail": $0.detail,
                    "fix": $0.fix
                ]
            }
        ]
    }
}

private extension MacPerformanceSnapshot {
    var dictionary: [String: Any] {
        [
            "cpu_pct": cpuPct,
            "mem_pct": memPct,
            "memory_used_gb": memoryUsedGB,
            "memory_total_gb": memoryTotalGB,
            "temp_c": tempC.map { $0 as Any } ?? NSNull(),
            "thermal_source": thermalSource,
            "storage_used_gb": storageUsedGB,
            "storage_total_gb": storageTotalGB,
            "app": app,
            "idle_s": idleS,
            "time": time,
            "updated_at": updatedAt.description
        ]
    }
}
