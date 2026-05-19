#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT/macos/MacESP32Console"
RAW_VERSION="${1:-7.0.0-rc2}"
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
if [[ ! -f "$ROOT/docs/V7_0_RC2_PLAN.md" ]]; then
  warn "docs/V7_0_RC2_PLAN.md is missing"
fi
for required_doc in INSTALL.md FIRST_RUN.md DAILY_USE.md TROUBLESHOOTING.md RELEASE_CHECKLIST.md TELEGRAM.md SECURITY_NOTES.md OTA_UPDATE.md SHORTCUTS_INTEGRATION.md; do
  if [[ ! -f "$ROOT/docs/$required_doc" ]]; then
    warn "docs/$required_doc is missing"
  fi
done
if grep -R "package_release.sh 7\\.0\\.0-\\(alpha\\|beta\\|rc1\\)" "$ROOT/README.md" "$ROOT/docs" >/dev/null 2>&1; then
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
  <string>8002</string>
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
[[ "$PLIST_BUILD" == "8002" ]] || { echo "Info.plist build mismatch: $PLIST_BUILD" >&2; exit 2; }
[[ "$PLIST_BUNDLE" == "$BUNDLE_ID" ]] || { echo "Info.plist bundle id mismatch: $PLIST_BUNDLE" >&2; exit 2; }

SHA="$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo unknown)"
DATE="$(date +%Y-%m-%d)"

cat > "$NOTES" <<NOTES
# Mac-ESP32 Console ${VERSION_LABEL}

Date: ${DATE}
Git commit: ${SHA}

## Highlights

- Quiet Logs release candidate polish for daily use.
- Page logs are collapsed by default and show only the latest 10 entries.
- Full app/category logs can be exported with redaction.
- Daily Health Summary shows the last hour of automation, suppression, errors and remote commands.
- Companion stability polish for automatic scenes, Telegram, Shortcuts, OTA and setup AP.
- ESP32 expression preview adds lightweight accessory/motion feedback.
- Release script validates generated App Info.plist, docs and stale release examples.

## Known Limits

- OTA token is simple shared-secret protection for trusted LAN use, not signed firmware.
- Calendar access depends on macOS EventKit permission.
- Now Playing is best effort through AppleScript.
- Setup AP timeout depends on the ESP32 main loop staying healthy.

## OTA Notes

Read \`docs/OTA_UPDATE.md\` and \`docs/SECURITY_NOTES.md\` before uploading firmware.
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
cp "$ROOT/docs/OTA_UPDATE.md" "$ROOT/docs/SECURITY_NOTES.md" "$ROOT/docs/SHORTCUTS_INTEGRATION.md" "$PACKAGE/docs/"

rm -f "$ZIP"
(cd "$BUILD_ROOT" && ditto -c -k --sequesterRsrc --keepParent "$(basename "$PACKAGE")" "$ZIP")

echo "$ZIP"
echo "$NOTES"
