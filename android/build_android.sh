#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ANDROID_DIR="$ROOT_DIR/android"
BUILD_DIR="$ROOT_DIR/dist/android-build"
OUT_DIR="$ROOT_DIR/dist/android"
APP_ID="com.xiaoxiao.music"
KEYSTORE="$ROOT_DIR/dist/yinyue-release.jks"
KEY_ALIAS="yinyue"
STORE_PASS="changeit"

ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/Users/mac/Library/Android/sdk}}"

if [[ ! -d "$ANDROID_HOME/platforms" || ! -d "$ANDROID_HOME/build-tools" ]]; then
  echo "Android SDK not found at $ANDROID_HOME" >&2
  exit 2
fi

ANDROID_PLATFORM="$(find "$ANDROID_HOME/platforms" -mindepth 1 -maxdepth 1 -type d -name 'android-*' | awk -F'android-' '{print $2 "\t" $0}' | sort -n | tail -1 | cut -f2-)"
BUILD_TOOLS="$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | awk -F/ 'NF {print $NF "\t" $0}' | sort | tail -1 | cut -f2-)"

if [[ -z "$ANDROID_PLATFORM" || -z "$BUILD_TOOLS" ]]; then
  echo "Android platform or build-tools are missing" >&2
  exit 2
fi

AAPT2="$BUILD_TOOLS/aapt2"
D8="$BUILD_TOOLS/d8"
ZIPALIGN="$BUILD_TOOLS/zipalign"
APKSIGNER="$BUILD_TOOLS/apksigner"
ANDROID_JAR="$ANDROID_PLATFORM/android.jar"

rm -rf "$BUILD_DIR" "$OUT_DIR"
mkdir -p "$BUILD_DIR/classes" "$BUILD_DIR/dex" "$ANDROID_DIR/assets" "$OUT_DIR" "$ROOT_DIR/dist"

cp "$ROOT_DIR/shared/index.html" "$ANDROID_DIR/assets/index.html"

"$AAPT2" compile \
  --dir "$ANDROID_DIR/res" \
  -o "$BUILD_DIR/compiled.zip"

"$AAPT2" link \
  -o "$BUILD_DIR/base.apk" \
  -I "$ANDROID_JAR" \
  --manifest "$ANDROID_DIR/AndroidManifest.xml" \
  -A "$ANDROID_DIR/assets" \
  --min-sdk-version 23 \
  --target-sdk-version "${ANDROID_PLATFORM##*/android-}" \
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

cp "$BUILD_DIR/base.apk" "$BUILD_DIR/unaligned.apk"
(cd "$BUILD_DIR/dex" && zip -q "$BUILD_DIR/unaligned.apk" classes.dex)

"$ZIPALIGN" -f -p 4 "$BUILD_DIR/unaligned.apk" "$BUILD_DIR/unsigned.apk"

if [[ ! -f "$KEYSTORE" ]]; then
  keytool -genkeypair \
    -keystore "$KEYSTORE" \
    -storepass "$STORE_PASS" \
    -keypass "$STORE_PASS" \
    -alias "$KEY_ALIAS" \
    -keyalg RSA \
    -keysize 2048 \
    -validity 10000 \
    -dname "CN=YinYueBatch,O=Local,C=CN"
fi

"$APKSIGNER" sign \
  --ks "$KEYSTORE" \
  --ks-key-alias "$KEY_ALIAS" \
  --ks-pass "pass:$STORE_PASS" \
  --key-pass "pass:$STORE_PASS" \
  --out "$OUT_DIR/xiaoxiao-music.apk" \
  "$BUILD_DIR/unsigned.apk"

"$APKSIGNER" verify --verbose "$OUT_DIR/xiaoxiao-music.apk"
echo "$OUT_DIR/xiaoxiao-music.apk"
