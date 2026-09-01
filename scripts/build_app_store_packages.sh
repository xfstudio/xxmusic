#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ICON_SOURCE="$ROOT_DIR/assets/app-icon.png"
SIGNING_DIR="${XXMUSIC_SIGNING_DIR:-$HOME/.local/share/xiaoxiao-music/signing}"
OUT_DIR="$ROOT_DIR/dist/app-store"
MAC_APP="$ROOT_DIR/dist/macos/笑笑音乐.app"
MAC_PKG="$OUT_DIR/xiaoxiao-music-macos-app-store.pkg"
IOS_ARCHIVE="$OUT_DIR/XiaoXiaoMusic-iOS.xcarchive"
IOS_EXPORT_DIR="$OUT_DIR/ios-export"
IOS_EXPORT_OPTIONS="$SIGNING_DIR/ExportOptions.plist"
IOS_PROFILE_PATH="${XXMUSIC_IOS_PROFILE_PATH:-$SIGNING_DIR/xiaoxiao-ios-app-store.mobileprovision}"
IOS_MANUAL_WORK="$OUT_DIR/ios-manual"
IOS_MANUAL_IPA="$OUT_DIR/xiaoxiao-music-ios-app-store.ipa"

IOS_TEAM_ID="${XXMUSIC_IOS_TEAM_ID:-}"
IOS_PROFILE="${XXMUSIC_IOS_PROFILE:-}"
IOS_SIGN_IDENTITY="${XXMUSIC_IOS_SIGN_IDENTITY:-Apple Distribution}"
MAC_PROFILE_PATH="${XXMUSIC_MAC_PROFILE_PATH:-}"
MAC_APP_IDENTITY="${XXMUSIC_MAC_APP_IDENTITY:-Apple Distribution}"
MAC_INSTALLER_IDENTITY="${XXMUSIC_MAC_INSTALLER_IDENTITY:-3rd Party Mac Developer Installer}"
KEYCHAIN_PATH="${XXMUSIC_KEYCHAIN_PATH:-}"

CODESIGN_KEYCHAIN_ARGS=()
PRODUCTBUILD_KEYCHAIN_ARGS=()
XCODEBUILD_CODE_SIGN_FLAGS=()
if [[ -n "$KEYCHAIN_PATH" ]]; then
  CODESIGN_KEYCHAIN_ARGS=(--keychain "$KEYCHAIN_PATH")
  PRODUCTBUILD_KEYCHAIN_ARGS=(--keychain "$KEYCHAIN_PATH")
  XCODEBUILD_CODE_SIGN_FLAGS=(OTHER_CODE_SIGN_FLAGS="--keychain $KEYCHAIN_PATH")
fi

need_env() {
  local value="$1"
  local name="$2"
  if [[ -z "$value" ]]; then
    echo "Missing required environment variable: $name" >&2
    exit 2
  fi
}

need_env "$IOS_TEAM_ID" XXMUSIC_IOS_TEAM_ID
need_env "$IOS_PROFILE" XXMUSIC_IOS_PROFILE
need_env "$MAC_PROFILE_PATH" XXMUSIC_MAC_PROFILE_PATH

if [[ ! -f "$ICON_SOURCE" ]]; then
  echo "App icon source is missing at $ICON_SOURCE" >&2
  exit 2
fi

mkdir -p "$OUT_DIR" "$SIGNING_DIR"

set_plist_string() {
  local plist="$1"
  local key="$2"
  local value="$3"
  /usr/libexec/PlistBuddy -c "Set :$key $value" "$plist" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Add :$key string $value" "$plist"
}

stamp_manual_ios_info_plist() {
  local plist="$1"
  local xcode_version xcode_build dtxcode ios_sdk_version ios_sdk_build os_build
  xcode_version="$(/usr/bin/xcodebuild -version | awk '/^Xcode /{print $2}')"
  xcode_build="$(/usr/bin/xcodebuild -version | awk '/^Build version/{print $3}')"
  ios_sdk_version="$(/usr/bin/xcrun --sdk iphoneos --show-sdk-version)"
  ios_sdk_build="$(/usr/bin/xcrun --sdk iphoneos --show-sdk-build-version)"
  os_build="$(/usr/bin/sw_vers -buildVersion)"

  IFS=. read -r xcode_major xcode_minor xcode_patch <<< "$xcode_version"
  dtxcode="${xcode_major:-0}${xcode_minor:-0}${xcode_patch:-0}"

  set_plist_string "$plist" BuildMachineOSBuild "$os_build"
  set_plist_string "$plist" DTCompiler com.apple.compilers.llvm.clang.1_0
  set_plist_string "$plist" DTPlatformBuild "$ios_sdk_build"
  set_plist_string "$plist" DTPlatformName iphoneos
  set_plist_string "$plist" DTPlatformVersion "$ios_sdk_version"
  set_plist_string "$plist" DTSDKBuild "$ios_sdk_build"
  set_plist_string "$plist" DTSDKName "iphoneos$ios_sdk_version"
  set_plist_string "$plist" DTXcode "$dtxcode"
  set_plist_string "$plist" DTXcodeBuild "$xcode_build"
}

resolve_ios_profile_path() {
  if [[ -f "$IOS_PROFILE_PATH" ]]; then
    return
  fi

  local profile_dir="$HOME/Library/MobileDevice/Provisioning Profiles"
  local candidate tmp name
  tmp="$(mktemp)"
  for candidate in "$profile_dir"/*.mobileprovision; do
    [[ -f "$candidate" ]] || continue
    if /usr/bin/security cms -D -i "$candidate" > "$tmp" 2>/dev/null; then
      name="$(/usr/libexec/PlistBuddy -c "Print :Name" "$tmp" 2>/dev/null || true)"
      if [[ "$name" == "$IOS_PROFILE" ]]; then
        IOS_PROFILE_PATH="$candidate"
        rm -f "$tmp"
        return
      fi
    fi
  done
  rm -f "$tmp"

  echo "Missing iOS provisioning profile file. Set XXMUSIC_IOS_PROFILE_PATH or install profile named: $IOS_PROFILE" >&2
  exit 2
}

can_archive_ios_with_xcode() {
  local destinations
  destinations="$(/usr/bin/xcodebuild \
    -project "$ROOT_DIR/ios/XiaoXiaoMusic.xcodeproj" \
    -scheme XiaoXiaoMusic \
    -configuration Release \
    -showdestinations 2>&1 || true)"
  [[ "$destinations" == *"generic/platform:iOS"* ]] \
    && [[ "$destinations" != *"iOS "*"is not installed"* ]]
}

build_ios_with_xcode() {
cp "$ROOT_DIR/shared/index.html" "$ROOT_DIR/ios/Resources/index.html"
  /usr/bin/xcodebuild archive \
    -project "$ROOT_DIR/ios/XiaoXiaoMusic.xcodeproj" \
    -scheme XiaoXiaoMusic \
    -configuration Release \
    -destination "generic/platform=iOS" \
    -archivePath "$IOS_ARCHIVE" \
    CODE_SIGN_STYLE=Manual \
    DEVELOPMENT_TEAM="$IOS_TEAM_ID" \
    CODE_SIGN_IDENTITY="$IOS_SIGN_IDENTITY" \
    PROVISIONING_PROFILE_SPECIFIER="$IOS_PROFILE" \
    "${XCODEBUILD_CODE_SIGN_FLAGS[@]}"

  if [[ ! -f "$IOS_EXPORT_OPTIONS" ]]; then
    cat > "$IOS_EXPORT_OPTIONS" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>app-store-connect</string>
  <key>teamID</key>
  <string>$IOS_TEAM_ID</string>
  <key>provisioningProfiles</key>
  <dict>
    <key>com.xfstudio.xxmusic</key>
    <string>$IOS_PROFILE</string>
  </dict>
</dict>
</plist>
EOF
    chmod 600 "$IOS_EXPORT_OPTIONS"
  fi

  rm -rf "$IOS_EXPORT_DIR"
  /usr/bin/xcodebuild -exportArchive \
    -archivePath "$IOS_ARCHIVE" \
    -exportPath "$IOS_EXPORT_DIR" \
    -exportOptionsPlist "$IOS_EXPORT_OPTIONS"

  find "$IOS_EXPORT_DIR" -maxdepth 1 -type f -name '*.ipa' -print
}

build_ios_manually() {
  resolve_ios_profile_path

  "$ROOT_DIR/ios/build_ios.sh" >/dev/null

  local app="$IOS_MANUAL_WORK/Payload/XiaoXiaoMusic.app"
  local profile_plist="$SIGNING_DIR/xiaoxiao-ios-profile.plist"
  local entitlements="$SIGNING_DIR/xiaoxiao-ios-app-store.entitlements"

  rm -rf "$IOS_MANUAL_WORK" "$IOS_MANUAL_IPA"
  mkdir -p "$IOS_MANUAL_WORK/Payload"
  cp -R "$ROOT_DIR/dist/ios/笑笑音乐-ios.app" "$app"
  cp "$IOS_PROFILE_PATH" "$app/embedded.mobileprovision"
  stamp_manual_ios_info_plist "$app/Info.plist"
  /usr/bin/xattr -cr "$app"
  /usr/bin/security cms -D -i "$IOS_PROFILE_PATH" > "$profile_plist"
  /usr/libexec/PlistBuddy -x -c "Print :Entitlements" "$profile_plist" > "$entitlements"
  chmod 600 "$profile_plist" "$entitlements"
  /usr/bin/codesign --force \
    "${CODESIGN_KEYCHAIN_ARGS[@]}" \
    --sign "$IOS_SIGN_IDENTITY" \
    --entitlements "$entitlements" \
    "$app"
  /usr/bin/codesign --verify --verbose=4 "$app"
  (cd "$IOS_MANUAL_WORK" && /usr/bin/zip -qry "$IOS_MANUAL_IPA" Payload)
  echo "$IOS_MANUAL_IPA"
}

"$ROOT_DIR/macos/build_macos.sh"
cp "$MAC_PROFILE_PATH" "$MAC_APP/Contents/embedded.provisionprofile"
/usr/bin/xattr -cr "$MAC_APP"
/usr/bin/codesign --force --deep \
  "${CODESIGN_KEYCHAIN_ARGS[@]}" \
  --sign "$MAC_APP_IDENTITY" \
  --entitlements "$ROOT_DIR/macos/AppStore.entitlements" \
  --options runtime \
  "$MAC_APP"
/usr/bin/productbuild \
  --component "$MAC_APP" /Applications \
  "${PRODUCTBUILD_KEYCHAIN_ARGS[@]}" \
  --sign "$MAC_INSTALLER_IDENTITY" \
  "$MAC_PKG"

echo "$MAC_PKG"
if can_archive_ios_with_xcode; then
  build_ios_with_xcode
else
  echo "Xcode iOS archive destination unavailable; signing direct iOS build instead." >&2
  build_ios_manually
fi
