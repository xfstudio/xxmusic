#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/dist/macos/笑笑音乐.app"
EXECUTABLE="$APP_DIR/Contents/MacOS/XiaoXiaoMusic"
ICONSET="$ROOT_DIR/dist/macos/XiaoXiaoMusic.iconset"

rm -rf "$APP_DIR" "$ROOT_DIR/dist/macos/音阅批量助手.app"
rm -f "$ROOT_DIR/dist/macos/音阅批量助手.app.zip"
rm -rf "$ICONSET"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$ROOT_DIR/macos/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT_DIR/shared/index.html" "$APP_DIR/Contents/Resources/index.html"
/usr/bin/swift "$ROOT_DIR/macos/IconGenerator.swift" "$ICONSET"
/usr/bin/iconutil -c icns "$ICONSET" -o "$APP_DIR/Contents/Resources/AppIcon.icns"

/usr/bin/swiftc \
  "$ROOT_DIR/macos/MusicBatchSearchApp.swift" \
  -framework Cocoa \
  -framework WebKit \
  -o "$EXECUTABLE"

/usr/bin/codesign --force --deep --sign - "$APP_DIR"
echo "$APP_DIR"
