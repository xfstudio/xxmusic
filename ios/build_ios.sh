#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
IOS_DIR="$ROOT_DIR/ios"
BUILD_DIR="$ROOT_DIR/dist/ios-build"
OUT_DIR="$ROOT_DIR/dist/ios"
RESOURCE_DIR="$IOS_DIR/Resources"
ICON_DIR="$IOS_DIR/Assets.xcassets/AppIcon.appiconset"
ICON_SOURCE="$ROOT_DIR/assets/app-icon.png"
APP_OUT="$OUT_DIR/笑笑音乐-ios.app"
EXECUTABLE="$APP_OUT/XiaoXiaoMusic"
IPA_OUT="$OUT_DIR/xiaoxiao-music-ios-unsigned.ipa"
ZIP_OUT="$OUT_DIR/笑笑音乐-ios.app.zip"
MIN_IOS_VERSION="15.0"

align_ios_runtime_match() {
  local sdk_version sdk_build sdk_name runtime_build
  sdk_version="$(/usr/bin/xcrun --sdk iphoneos --show-sdk-version 2>/dev/null || true)"
  sdk_build="$(/usr/bin/xcrun --sdk iphoneos --show-sdk-build-version 2>/dev/null || true)"
  [[ -n "$sdk_version" && -n "$sdk_build" ]] || return 0

  sdk_name="iphoneos$sdk_version"
  runtime_build="$(/usr/bin/xcrun simctl runtime list 2>/dev/null \
    | /usr/bin/sed -nE "s/^iOS ${sdk_version//./\\.} \\(([[:alnum:]]+)\\).*\\(Ready\\).*$/\\1/p" \
    | /usr/bin/head -n 1)"
  [[ -n "$runtime_build" && "$runtime_build" != "$sdk_build" ]] || return 0

  /usr/bin/xcrun simctl runtime match set "$sdk_name" "$runtime_build" --sdkBuild "$sdk_build" >/dev/null 2>&1 || true
}

rm -rf "$BUILD_DIR" "$OUT_DIR"
mkdir -p "$BUILD_DIR" "$OUT_DIR" "$RESOURCE_DIR" "$ICON_DIR" "$APP_OUT"

if [[ ! -f "$ICON_SOURCE" ]]; then
  echo "App icon source is missing at $ICON_SOURCE" >&2
  exit 2
fi

cp "$ROOT_DIR/shared/index.html" "$RESOURCE_DIR/index.html"

SOURCE_ICON="$ICON_SOURCE"
ASSET_OUT="$BUILD_DIR/asset-output"
ASSET_INFO="$BUILD_DIR/asset-info.plist"

while IFS=: read -r name pixels; do
  [[ -z "$name" ]] && continue
  /usr/bin/sips -s format png -z "$pixels" "$pixels" "$SOURCE_ICON" --out "$ICON_DIR/$name" >/dev/null
done <<'ICONS'
Icon-App-20x20@1x.png:20
Icon-App-20x20@2x.png:40
Icon-App-20x20@3x.png:60
Icon-App-29x29@1x.png:29
Icon-App-29x29@2x.png:58
Icon-App-29x29@3x.png:87
Icon-App-40x40@1x.png:40
Icon-App-40x40@2x.png:80
Icon-App-40x40@3x.png:120
Icon-App-60x60@2x.png:120
Icon-App-60x60@3x.png:180
Icon-App-76x76@1x.png:76
Icon-App-76x76@2x.png:152
Icon-App-83.5x83.5@2x.png:167
Icon-App-1024x1024@1x.png:1024
ICONS

align_ios_runtime_match
mkdir -p "$ASSET_OUT"
/usr/bin/xcrun actool "$IOS_DIR/Assets.xcassets" \
  --compile "$ASSET_OUT" \
  --platform iphoneos \
  --minimum-deployment-target "$MIN_IOS_VERSION" \
  --target-device iphone \
  --target-device ipad \
  --app-icon AppIcon \
  --include-all-app-icons \
  --standalone-icon-behavior all \
  --compress-pngs \
  --output-partial-info-plist "$ASSET_INFO" >/dev/null

if [[ ! -f "$ASSET_OUT/AppIcon60x60@2x.png" || ! -f "$ASSET_OUT/AppIcon76x76@2x~ipad.png" || ! -f "$ASSET_OUT/Assets.car" ]]; then
  echo "Failed to compile required iOS app icons." >&2
  exit 1
fi

/usr/bin/perl \
  -pe 's/\$\(EXECUTABLE_NAME\)/XiaoXiaoMusic/g; s/\$\(PRODUCT_BUNDLE_IDENTIFIER\)/com.xfstudio.xxmusic/g' \
  "$IOS_DIR/Info.plist" > "$APP_OUT/Info.plist"
cp "$RESOURCE_DIR/index.html" "$APP_OUT/index.html"
cp "$ICON_DIR"/Icon-App-*.png "$APP_OUT/"
cp "$ASSET_OUT"/*.png "$APP_OUT/"
cp "$ASSET_OUT/Assets.car" "$APP_OUT/Assets.car"
cp "$ICON_DIR/Icon-App-1024x1024@1x.png" "$APP_OUT/iTunesArtwork@2x"

/usr/bin/xcrun --sdk iphoneos swiftc \
  -parse-as-library \
  -target "arm64-apple-ios$MIN_IOS_VERSION" \
  "$IOS_DIR/MusicBatchSearchApp.swift" \
  -framework UIKit \
  -framework WebKit \
  -o "$EXECUTABLE"

mkdir -p "$OUT_DIR/Payload"
cp -R "$APP_OUT" "$OUT_DIR/Payload/XiaoXiaoMusic.app"
(cd "$OUT_DIR" && /usr/bin/zip -qry "$IPA_OUT" Payload)
rm -rf "$OUT_DIR/Payload"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$APP_OUT" "$ZIP_OUT"

echo "$IPA_OUT"
