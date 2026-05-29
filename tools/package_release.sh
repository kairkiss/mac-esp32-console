#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT/macos/MacESP32Console"
RAW_VERSION="${1:-7.1.0-rc1}"
VERSION="${RAW_VERSION#v}"
VERSION_LABEL="v${VERSION}"
shift || true

FORCE=false
DRY_RUN=false
STRICT=false
for arg in "$@"; do
  case "$arg" in
    --force) FORCE=true ;;
    --dry-run) DRY_RUN=true ;;
    --strict) STRICT=true ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

APP_NAME="Mac-esp32控制台"
PRODUCT_NAME="MacESP32Console"
BUNDLE_ID="com.biankai.macesp32console"
SCRATCH="${TMPDIR:-/tmp}/MacESP32Console.release.${VERSION}"
BUILD_ROOT="${TMPDIR:-/tmp}/mac-esp32-console-${VERSION}"
APP="$BUILD_ROOT/$APP_NAME.app"
DIST="$ROOT/dist"
ZIP="$DIST/Mac-esp32-console-v${VERSION}-macOS.zip"
NOTES="$DIST/RELEASE_NOTES_v${VERSION}.md"

warn() {
  echo "warning: $*" >&2
  if $STRICT; then exit 2; fi
}

require_contains() {
  local file="$1"
  local pattern="$2"
  local label="$3"
  if ! grep -Fq "$pattern" "$file"; then
    warn "$label does not match $VERSION in $file"
  fi
}

require_contains "$ROOT/README.md" 'Current version: `'"$VERSION_LABEL"'`' "README Current version"
require_contains "$ROOT/esp32/bkb_desk_pet_v6_lite/bkb_desk_pet_v6_lite.ino" 'FW_VERSION = "'"$VERSION_LABEL"'"' "ESP32 FW_VERSION"
require_contains "$PROJECT/script/build_and_run.sh" 'APP_VERSION="${APP_VERSION:-'"$VERSION_LABEL"'}"' "build_and_run Info.plist version source"
if [[ ! -f "$ROOT/docs/KNOWN_LIMITS.md" ]]; then
  warn "docs/KNOWN_LIMITS.md is missing"
fi
if [[ "$VERSION_LABEL" == "v7.1.0-rc1" && ! -f "$ROOT/docs/V7_1_RC1_PLAN.md" ]]; then
  warn "docs/V7_1_RC1_PLAN.md is missing"
fi
if [[ "$VERSION_LABEL" == "v7.1.0-rc1" && ! -f "$ROOT/docs/EXPRESSION_ENGINE_V7_1.md" ]]; then
  warn "docs/EXPRESSION_ENGINE_V7_1.md is missing"
fi
for required_doc in INSTALL.md FIRST_RUN.md DAILY_USE.md TROUBLESHOOTING.md RELEASE_CHECKLIST.md TELEGRAM.md SECURITY_NOTES.md OTA_UPDATE.md SHORTCUTS_INTEGRATION.md KNOWN_LIMITS.md; do
  if [[ ! -f "$ROOT/docs/$required_doc" ]]; then
    warn "docs/$required_doc is missing"
  fi
done
if grep -R "Current version: .*v7\\.0\\.0-rc2\\|package_release.sh 7\\.0\\.0-\\(alpha\\|beta\\|rc\\)" "$ROOT/README.md" "$ROOT/docs/INSTALL.md" "$ROOT/docs/FIRST_RUN.md" "$ROOT/docs/DAILY_USE.md" "$ROOT/docs/TROUBLESHOOTING.md" "$ROOT/docs/RELEASE_CHECKLIST.md" "$ROOT/docs/SECURITY_NOTES.md" "$ROOT/docs/OTA_UPDATE.md" "$ROOT/docs/SHORTCUTS_INTEGRATION.md" "$ROOT/docs/TELEGRAM.md" "$ROOT/docs/PRODUCT_BEHAVIOR.md" "$ROOT/docs/HUMANIZED_COMPANION.md" "$ROOT/docs/MAC_ECOSYSTEM_DISPLAY.md" >/dev/null 2>&1; then
  echo "stale package_release example found in README/docs" >&2
  exit 2
fi
if [[ -n "$(git -C "$ROOT" status --porcelain)" ]]; then
  warn "git working tree is not clean"
fi

if [[ -e "$ZIP" || -e "$NOTES" ]]; then
  if ! $FORCE && ! $DRY_RUN; then
    echo "release artifacts already exist. Re-run with --force to overwrite:" >&2
    echo "  $ZIP" >&2
    echo "  $NOTES" >&2
    exit 2
  fi
fi

if $DRY_RUN; then
  echo "dry-run ok"
  echo "version=$VERSION_LABEL"
  echo "zip=$ZIP"
  echo "notes=$NOTES"
  exit 0
fi

rm -rf "$SCRATCH" "$BUILD_ROOT"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$DIST"

swift build --package-path "$PROJECT" --configuration release --scratch-path "$SCRATCH"
BIN_PATH="$(swift build --package-path "$PROJECT" --configuration release --scratch-path "$SCRATCH" --show-bin-path)"

cp "$BIN_PATH/$PRODUCT_NAME" "$APP/Contents/MacOS/$PRODUCT_NAME"
if [[ -f "$PROJECT/Resources/MacESP32Console.icns" ]]; then
  cp "$PROJECT/Resources/MacESP32Console.icns" "$APP/Contents/Resources/MacESP32Console.icns"
fi
chmod +x "$APP/Contents/MacOS/$PRODUCT_NAME"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleExecutable</key>
  <string>$PRODUCT_NAME</string>
  <key>CFBundleIconFile</key>
  <string>MacESP32Console</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>$VERSION_LABEL</string>
  <key>CFBundleVersion</key>
  <string>9301</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSCalendarsUsageDescription</key>
  <string>用于在 OLED 上显示未来日程提醒。</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
PLIST

PLIST="$APP/Contents/Info.plist"
PLIST_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
PLIST_BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST")"
PLIST_BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST")"
[[ "$PLIST_VERSION" == "$VERSION_LABEL" ]] || { echo "Info.plist version mismatch: $PLIST_VERSION" >&2; exit 2; }
[[ "$PLIST_BUILD" == "9301" ]] || { echo "Info.plist build mismatch: $PLIST_BUILD" >&2; exit 2; }
[[ "$PLIST_BUNDLE" == "$BUNDLE_ID" ]] || { echo "Info.plist bundle id mismatch: $PLIST_BUNDLE" >&2; exit 2; }

SHA="$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo unknown)"
DATE="$(date +%Y-%m-%d)"

cat > "$NOTES" <<NOTES
# Mac-ESP32 Console ${VERSION_LABEL}

Date: ${DATE}
Git commit: ${SHA}

## Highlights

- v7.1 Native Expression Engine release candidate on top of v7.0.0 stable.
- ESP32-native expression hints with mood, accessory, motion, TTL and source.
- Expression rendering isolation so native eyes/mouth no longer overlap the legacy FaceEngine layer.
- Clear Apple Music / Spotify behavior: active playback triggers music expression; paused/open-only states are explained instead of treated as errors.
- Conservative daily behavior validation for coding, music, night, network, thermal, OTA, calendar and idle-calm expression behavior.
- Device and Automation pages show expression personality, readable summary and TTL remaining.
- Expression Daily Health now uses structured expression events instead of relying only on Timeline text matching.
- Diagnostic exports include expression_daily_health.json and structured expression_events.json.
- Reconnect cleanup for stale expression residue after Wi-Fi/MQTT reconnect.
- Duplicate expression hint suppression within a short 2-second window.
- Expression behavior is now connected to Smart Orchestrator and Mac ecosystem context.
- Timeline explains applied, skipped and suppressed expression decisions.
- App-side Expression Engine test controls.
- Existing bitmap Chinese display, OTA, Telegram, Shortcuts and Node-RED compatibility retained.

## What is included

- SwiftUI macOS console app.
- ESP32 Arduino firmware for SSD1309 128x64 OLED.
- Node-RED flow generator and HTTP/MQTT bridge.
- Hammerspoon bridge and Mac status script.
- Local-first display scenes, bitmap text, diagnostics and native expression preview.
- Release packaging and daily-use documentation.

## Known limits

See \`docs/KNOWN_LIMITS.md\`.

## Upgrade from v7.1.0-beta2

v7.1.0-rc1 is the release candidate after the beta2 daily behavior tuning build. Reinstall the app and update ESP32 firmware through USB or OTA if you want the RC documentation, diagnostics and version alignment. Use v7.0.0 if you need the current stable daily build.

## Verification

\`\`\`sh
cd macos/MacESP32Console
swift build
cd ../..
./macos/MacESP32Console/script/build_and_run.sh --verify
python3 nodered/make_flow_v6_lite.py
~/bin/arduino-cli compile --fqbn esp32:esp32:esp32 esp32/bkb_desk_pet_v6_lite
./tools/package_release.sh ${VERSION_LABEL#v} --dry-run
\`\`\`
NOTES

PACKAGE="$BUILD_ROOT/Mac-ESP32-Console-${VERSION_LABEL}"
mkdir -p "$PACKAGE/docs"
cp -R "$APP" "$PACKAGE/"
cp "$NOTES" "$PACKAGE/RELEASE_NOTES_${VERSION_LABEL}.md"
cp "$ROOT/README.md" "$PACKAGE/README.md"
cp "$ROOT/docs/INSTALL.md" "$PACKAGE/INSTALL.md"
cp "$ROOT/docs/FIRST_RUN.md" "$PACKAGE/FIRST_RUN.md"
cp "$ROOT/docs/DAILY_USE.md" "$PACKAGE/DAILY_USE.md"
cp "$ROOT/docs/TROUBLESHOOTING.md" "$PACKAGE/TROUBLESHOOTING.md"
cp "$ROOT/docs/RELEASE_CHECKLIST.md" "$PACKAGE/RELEASE_CHECKLIST.md"
cp "$ROOT/docs/TELEGRAM.md" "$PACKAGE/TELEGRAM.md"
cp "$ROOT/docs/KNOWN_LIMITS.md" "$PACKAGE/KNOWN_LIMITS.md"
cp "$ROOT/docs/OTA_UPDATE.md" "$ROOT/docs/SECURITY_NOTES.md" "$ROOT/docs/SHORTCUTS_INTEGRATION.md" "$ROOT/docs/KNOWN_LIMITS.md" "$PACKAGE/docs/"
if [[ -f "$ROOT/docs/EXPRESSION_ENGINE_V7_1.md" ]]; then
  cp "$ROOT/docs/EXPRESSION_ENGINE_V7_1.md" "$PACKAGE/docs/"
fi
if [[ -f "$ROOT/docs/V7_1_ALPHA2_FIXES.md" ]]; then
  cp "$ROOT/docs/V7_1_ALPHA2_FIXES.md" "$PACKAGE/docs/"
fi
if [[ -f "$ROOT/docs/V7_1_ALPHA3_PLAN.md" ]]; then
  cp "$ROOT/docs/V7_1_ALPHA3_PLAN.md" "$PACKAGE/docs/"
fi
if [[ -f "$ROOT/docs/V7_1_ALPHA4_FIXES.md" ]]; then
  cp "$ROOT/docs/V7_1_ALPHA4_FIXES.md" "$PACKAGE/docs/"
fi
if [[ -f "$ROOT/docs/V7_1_ALPHA5_PLAN.md" ]]; then
  cp "$ROOT/docs/V7_1_ALPHA5_PLAN.md" "$PACKAGE/docs/"
fi
if [[ -f "$ROOT/docs/V7_1_BETA1_PLAN.md" ]]; then
  cp "$ROOT/docs/V7_1_BETA1_PLAN.md" "$PACKAGE/docs/"
fi
if [[ -f "$ROOT/docs/V7_1_BETA2_PLAN.md" ]]; then
  cp "$ROOT/docs/V7_1_BETA2_PLAN.md" "$PACKAGE/docs/"
fi
if [[ -f "$ROOT/docs/V7_1_RC1_PLAN.md" ]]; then
  cp "$ROOT/docs/V7_1_RC1_PLAN.md" "$PACKAGE/docs/"
fi

rm -f "$ZIP"
(cd "$BUILD_ROOT" && ditto -c -k --sequesterRsrc --keepParent "$(basename "$PACKAGE")" "$ZIP")

echo "$ZIP"
echo "$NOTES"
