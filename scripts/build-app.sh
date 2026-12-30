#!/usr/bin/env bash
# Builds build/Shuteye.app and build/ShuteyeHelper from the Swift package.
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIGURATION="${CONFIGURATION:-release}"
APP="build/Shuteye.app"

swift build -c "$CONFIGURATION"
BIN_DIR="$(swift build -c "$CONFIGURATION" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Shuteye" "$APP/Contents/MacOS/Shuteye"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
plutil -lint "$APP/Contents/Info.plist" >/dev/null

cp "$BIN_DIR/ShuteyeHelper" build/ShuteyeHelper

# Ad-hoc by default, which is enough: Shuteye needs no permissions that macOS ties to a signature.
codesign --force --options runtime --timestamp=none --sign "${SIGNING_IDENTITY:--}" --identifier app.shuteye.helper build/ShuteyeHelper
codesign --force --options runtime --timestamp=none --sign "${SIGNING_IDENTITY:--}" "$APP"
codesign --verify --strict "$APP"

echo "Built $APP and build/ShuteyeHelper"
