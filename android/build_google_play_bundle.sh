#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ANDROID_DIR="$ROOT_DIR/android"
BUILD_DIR="$ROOT_DIR/dist/android-bundle-build"
OUT_DIR="$ROOT_DIR/dist/google-play"
ICON_SOURCE="$ROOT_DIR/assets/app-icon.png"
APP_ID="${XXMUSIC_ANDROID_APP_ID:-com.xiaoxiao.music}"
ANDROID_API="${XXMUSIC_ANDROID_API:-36}"

ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/Users/mac/Library/Android/sdk}}"
ANDROID_PLATFORM="${XXMUSIC_ANDROID_PLATFORM:-$ANDROID_HOME/platforms/android-$ANDROID_API}"
BUILD_TOOLS="${XXMUSIC_ANDROID_BUILD_TOOLS:-$ANDROID_HOME/build-tools/36.0.0}"
BUNDLETOOL="${XXMUSIC_BUNDLETOOL_JAR:-$ROOT_DIR/dist/tools/bundletool-all-1.18.3.jar}"

KEYSTORE="${XXMUSIC_ANDROID_KEYSTORE:-$ROOT_DIR/dist/yinyue-release.jks}"
KEY_ALIAS="${XXMUSIC_ANDROID_KEY_ALIAS:-yinyue}"
STORE_PASS="${XXMUSIC_ANDROID_STORE_PASS:-}"
KEY_PASS="${XXMUSIC_ANDROID_KEY_PASS:-$STORE_PASS}"

AAPT2="$BUILD_TOOLS/aapt2"
D8="$BUILD_TOOLS/d8"
ANDROID_JAR="$ANDROID_PLATFORM/android.jar"

if [[ ! -f "$ANDROID_JAR" ]]; then
  echo "Android platform android-$ANDROID_API is missing at $ANDROID_PLATFORM" >&2
  exit 2
fi

if [[ ! -x "$AAPT2" || ! -x "$D8" ]]; then
  echo "Android Build Tools are missing at $BUILD_TOOLS" >&2
  exit 2
fi

if [[ ! -f "$BUNDLETOOL" ]]; then
  echo "bundletool is missing at $BUNDLETOOL" >&2
  echo "Download it from https://github.com/google/bundletool/releases" >&2
  exit 2
fi

if [[ ! -f "$KEYSTORE" ]]; then
  echo "Android upload keystore is missing at $KEYSTORE" >&2
  exit 2
fi

if [[ -z "$STORE_PASS" ]]; then
  echo "Set XXMUSIC_ANDROID_STORE_PASS before building a signed Play bundle." >&2
  exit 2
fi

if [[ ! -f "$ICON_SOURCE" ]]; then
  echo "App icon source is missing at $ICON_SOURCE" >&2
  exit 2
fi

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR/classes" "$BUILD_DIR/dex" "$BUILD_DIR/module/manifest" "$BUILD_DIR/module/dex" "$OUT_DIR/graphics"

/usr/bin/sips -s format png -z 512 512 "$ICON_SOURCE" --out "$OUT_DIR/graphics/icon-512.png" >/dev/null

cp "$ROOT_DIR/shared/index.html" "$ANDROID_DIR/assets/index.html"

"$AAPT2" compile \
  --dir "$ANDROID_DIR/res" \
  -o "$BUILD_DIR/compiled.zip"

"$AAPT2" link \
  --proto-format \
  -o "$BUILD_DIR/base-proto.apk" \
  -I "$ANDROID_JAR" \
  --manifest "$ANDROID_DIR/AndroidManifest.xml" \
  -A "$ANDROID_DIR/assets" \
  --min-sdk-version 23 \
  --target-sdk-version "$ANDROID_API" \
  --rename-manifest-package "$APP_ID" \
  "$BUILD_DIR/compiled.zip"

javac \
  -source 8 \
  -target 8 \
  -bootclasspath "$ANDROID_JAR" \
  -classpath "$ANDROID_JAR" \
  -d "$BUILD_DIR/classes" \
  $(find "$ANDROID_DIR/src" -type f -name '*.java')

(cd "$BUILD_DIR/classes" && jar cf "$BUILD_DIR/classes.jar" .)

"$D8" \
  --min-api 23 \
  --lib "$ANDROID_JAR" \
  --output "$BUILD_DIR/dex" \
  "$BUILD_DIR/classes.jar"

mkdir -p "$BUILD_DIR/unzipped"
unzip -q "$BUILD_DIR/base-proto.apk" -d "$BUILD_DIR/unzipped"

cp "$BUILD_DIR/unzipped/AndroidManifest.xml" "$BUILD_DIR/module/manifest/AndroidManifest.xml"
cp "$BUILD_DIR/dex/classes.dex" "$BUILD_DIR/module/dex/classes.dex"

if [[ -d "$BUILD_DIR/unzipped/res" ]]; then
  cp -R "$BUILD_DIR/unzipped/res" "$BUILD_DIR/module/res"
fi

if [[ -d "$BUILD_DIR/unzipped/assets" ]]; then
  cp -R "$BUILD_DIR/unzipped/assets" "$BUILD_DIR/module/assets"
fi

if [[ -f "$BUILD_DIR/unzipped/resources.pb" ]]; then
  cp "$BUILD_DIR/unzipped/resources.pb" "$BUILD_DIR/module/resources.pb"
fi

(cd "$BUILD_DIR/module" && zip -qr "$BUILD_DIR/base.zip" .)

java -jar "$BUNDLETOOL" build-bundle \
  --modules="$BUILD_DIR/base.zip" \
  --output="$BUILD_DIR/xiaoxiao-music-unsigned.aab" \
  --overwrite

jarsigner \
  -sigalg SHA256withRSA \
  -digestalg SHA-256 \
  -keystore "$KEYSTORE" \
  -storepass "$STORE_PASS" \
  -keypass "$KEY_PASS" \
  -signedjar "$OUT_DIR/xiaoxiao-music.aab" \
  "$BUILD_DIR/xiaoxiao-music-unsigned.aab" \
  "$KEY_ALIAS"

jarsigner -verify -verbose -certs "$OUT_DIR/xiaoxiao-music.aab" >/dev/null

java -jar "$BUNDLETOOL" validate \
  --bundle="$OUT_DIR/xiaoxiao-music.aab"

java -jar "$BUNDLETOOL" build-apks \
  --bundle="$OUT_DIR/xiaoxiao-music.aab" \
  --output="$OUT_DIR/xiaoxiao-music.apks" \
  --mode=universal \
  --overwrite \
  --ks="$KEYSTORE" \
  --ks-key-alias="$KEY_ALIAS" \
  --ks-pass="pass:$STORE_PASS" \
  --key-pass="pass:$KEY_PASS"

echo "$OUT_DIR/xiaoxiao-music.aab"
