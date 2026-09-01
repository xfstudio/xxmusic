#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/dist/macos/笑笑音乐.app"
EXECUTABLE="$APP_DIR/Contents/MacOS/XiaoXiaoMusic"
ICONSET="$ROOT_DIR/dist/macos/XiaoXiaoMusic.iconset"
ICON_SOURCE="$ROOT_DIR/assets/app-icon.png"

rm -rf "$APP_DIR" "$ROOT_DIR/dist/macos/音阅批量助手.app"
rm -f "$ROOT_DIR/dist/macos/音阅批量助手.app.zip"
rm -rf "$ICONSET"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources" "$ICONSET"

if [[ ! -f "$ICON_SOURCE" ]]; then
  echo "App icon source is missing at $ICON_SOURCE" >&2
  exit 2
fi

cp "$ROOT_DIR/macos/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT_DIR/shared/index.html" "$APP_DIR/Contents/Resources/index.html"
while IFS=: read -r name pixels; do
  [[ -z "$name" ]] && continue
  /usr/bin/sips -s format png -z "$pixels" "$pixels" "$ICON_SOURCE" --out "$ICONSET/$name" >/dev/null
done <<'ICONS'
icon_16x16.png:16
icon_16x16@2x.png:32
icon_32x32.png:32
icon_32x32@2x.png:64
icon_128x128.png:128
icon_128x128@2x.png:256
icon_256x256.png:256
icon_256x256@2x.png:512
icon_512x512.png:512
icon_512x512@2x.png:1024
ICONS
/usr/bin/iconutil -c icns "$ICONSET" -o "$APP_DIR/Contents/Resources/AppIcon.icns"

/usr/bin/swiftc \
  "$ROOT_DIR/macos/MusicBatchSearchApp.swift" \
  -framework Cocoa \
  -framework WebKit \
  -o "$EXECUTABLE"

/usr/bin/codesign --force --deep --sign - "$APP_DIR"
echo "$APP_DIR"
