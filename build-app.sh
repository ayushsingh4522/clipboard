#!/bin/bash
# Builds build/Clipboard.app from the Swift package.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP=build/Clipboard.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Clipboard "$APP/Contents/MacOS/Clipboard"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"

echo "Built $APP"
