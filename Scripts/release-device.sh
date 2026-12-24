#!/usr/bin/env bash
# 真机 Release 构建 / 签名 / TestFlight 上传 / Ad Hoc 导出
# 所有敏感材料仅从环境变量（GitHub Secrets）读取，绝不写入仓库或日志。
set -euo pipefail
source "$(dirname "$0")/common.sh"

PLATFORM="${1:?用法: release-device.sh <ios|watchos> <app-store|ad-hoc>}"
DISTRIBUTION="${2:?用法: release-device.sh <ios|watchos> <app-store|ad-hoc>}"

# altool --type 仅支持 macos/ios/appletvos/visionos，没有 watchOS；独立 watchOS IPA 也无法用 xcodebuild 导出 App Store 包。
if [[ "$PLATFORM" == "watchos" && "$DISTRIBUTION" == "app-store" ]]; then
  echo "ERROR: Apple 命令行工具不支持单独上传独立 watchOS IPA 到 TestFlight（altool 无 watchOS 平台类型）。"
  echo "       无 Mac 安装到 Apple Watch 的两种现实路径："
  echo "       1) 选择 distribution=ad-hoc，并在 WATCHOS_PROFILE_BASE64 使用包含已登记 Watch UDID 的 Ad Hoc Profile；"
  echo "       2) 将 Watch Target 嵌入 iOS App（Payload/*.app/Watch/）后随 iOS IPA 一起上传 TestFlight，在 iPhone 的 Watch App 中安装。"
  exit 1
fi

: "${APPLE_TEAM_ID:?缺少 APPLE_TEAM_ID}"
: "${IOS_DISTRIBUTION_CERT_P12_BASE64:?缺少 IOS_DISTRIBUTION_CERT_P12_BASE64}"
: "${IOS_DISTRIBUTION_CERT_PASSWORD:?缺少 IOS_DISTRIBUTION_CERT_PASSWORD}"

TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/ADP-Release.XXXXXX")"
KEYCHAIN_PATH="$TEMP_DIR/signing.keychain-db"
KEYCHAIN_PASSWORD="$(openssl rand -hex 24)"
API_KEY_FILE=""
CLEANUP_DONE=0

cleanup() {
  if [[ "$CLEANUP_DONE" -eq 0 ]]; then
    if [[ -n "$API_KEY_FILE" ]]; then
      rm -f "$API_KEY_FILE"
    fi
    security delete-keychain "$KEYCHAIN_PATH" >/dev/null 2>&1 || true
    rm -rf "$TEMP_DIR"
    CLEANUP_DONE=1
  fi
}
trap cleanup EXIT INT TERM

echo "==> 创建临时签名钥匙串（任务结束后自动销毁）"
security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
security set-keychain-settings -lut 900 "$KEYCHAIN_PATH"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
security list-keychains -d user -s "$KEYCHAIN_PATH" $(security list-keychains -d user | sed 's/^[[:space:]]*//' | tr '\n' ' ')

echo "==> 导入 Distribution 证书"
echo "$IOS_DISTRIBUTION_CERT_P12_BASE64" | base64 --decode > "$TEMP_DIR/cert.p12"
security import "$TEMP_DIR/cert.p12" \
  -k "$KEYCHAIN_PATH" \
  -P "$IOS_DISTRIBUTION_CERT_PASSWORD" \
  -T /usr/bin/codesign \
  -T /usr/bin/security \
  -T /usr/bin/xcodebuild \
  2>/dev/null
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH" >/dev/null

# 根据平台与分发方式选择对应 Provisioning Profile
if [[ "$PLATFORM" == "watchos" ]]; then
  : "${WATCHOS_PROFILE_BASE64:?缺少 WATCHOS_PROFILE_BASE64}"
  PROFILE_B64="$WATCHOS_PROFILE_BASE64"
  PROFILE_NAME="${WATCHOS_PROFILE_NAME:?缺少 WATCHOS_PROFILE_NAME}"
  BUNDLE_ID="com.qiqee.apple-dev-playground.ios.watchkitapp"
  SCHEME="AppleDevPlaygroundWatch"
  DESTINATION="generic/platform=watchOS"
  SDK="watchos"
else
  if [[ "$DISTRIBUTION" == "ad-hoc" ]]; then
    : "${IOS_ADHOC_PROFILE_BASE64:?缺少 IOS_ADHOC_PROFILE_BASE64}"
    PROFILE_B64="$IOS_ADHOC_PROFILE_BASE64"
    PROFILE_NAME="${IOS_ADHOC_PROFILE_NAME:?缺少 IOS_ADHOC_PROFILE_NAME}"
  else
    : "${IOS_APPSTORE_PROFILE_BASE64:?缺少 IOS_APPSTORE_PROFILE_BASE64}"
    PROFILE_B64="$IOS_APPSTORE_PROFILE_BASE64"
    PROFILE_NAME="${IOS_APPSTORE_PROFILE_NAME:?缺少 IOS_APPSTORE_PROFILE_NAME}"
  fi
  BUNDLE_ID="com.qiqee.apple-dev-playground.ios"
  SCHEME="AppleDevPlaygroundiOS"
  DESTINATION="generic/platform=iOS"
  SDK="iphoneos"
fi

# Xcode 15.3+ 推荐的分发方式名称（旧的 app-store / ad-hoc 仅为兼容别名）
if [[ "$DISTRIBUTION" == "app-store" ]]; then
  EXPORT_METHOD="app-store-connect"
else
  EXPORT_METHOD="release-testing"
fi

echo "==> 安装 Provisioning Profile: $PROFILE_NAME"
PROFILE_DIR="$HOME/Library/MobileDevice/Provisioning Profiles"
mkdir -p "$PROFILE_DIR"
echo "$PROFILE_B64" | base64 --decode > "$TEMP_DIR/profile.mobileprovision"
UUID="$(/usr/bin/security cms -D -i "$TEMP_DIR/profile.mobileprovision" 2>/dev/null | plutil -extract UUID raw -o - - 2>/dev/null || true)"
if [[ -z "$UUID" ]]; then
  echo "ERROR: 无法解析 Provisioning Profile UUID，请检查 Base64 内容是否为有效 .mobileprovision"
  exit 1
fi
cp "$TEMP_DIR/profile.mobileprovision" "$PROFILE_DIR/$UUID.mobileprovision"

generate_project
BUILD_NUMBER="${BUILD_NUMBER:?缺少 BUILD_NUMBER}"
BUILD_DIR="build/release/$PLATFORM-$DISTRIBUTION"
LOG_DIR="build/logs"
mkdir -p "$BUILD_DIR" "$LOG_DIR"

echo "==> Archive ($SCHEME / $SDK / build $BUILD_NUMBER)"
xcodebuild \
  -project AppleDevPlayground.xcodeproj \
  -scheme "$SCHEME" \
  -configuration Release \
  -sdk "$SDK" \
  -destination "$DESTINATION" \
  -archivePath "$BUILD_DIR/AppleDevPlayground.xcarchive" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  MARKETING_VERSION=1.0.0 \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  DEVELOPMENT_TEAM="$APPLE_TEAM_ID" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="Apple Distribution" \
  PROVISIONING_PROFILE_SPECIFIER="$PROFILE_NAME" \
  clean archive 2>&1 | tee "$LOG_DIR/archive-$PLATFORM-$DISTRIBUTION.log"

cat > "$TEMP_DIR/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>$EXPORT_METHOD</string>
  <key>teamID</key><string>$APPLE_TEAM_ID</string>
  <key>signingStyle</key><string>manual</string>
  <key>stripSwiftSymbols</key><true/>
  <key>uploadBitcode</key><false/>
  <key>uploadSymbols</key><true/>
  <key>compileBitcode</key><false/>
  <key>provisioningProfiles</key>
  <dict>
    <key>$BUNDLE_ID</key><string>$PROFILE_NAME</string>
  </dict>
</dict>
</plist>
EOF

echo "==> Export IPA ($EXPORT_METHOD)"
xcodebuild -exportArchive \
  -archivePath "$BUILD_DIR/AppleDevPlayground.xcarchive" \
  -exportOptionsPlist "$TEMP_DIR/ExportOptions.plist" \
  -exportPath "$BUILD_DIR/export" 2>&1 | tee "$LOG_DIR/export-$PLATFORM-$DISTRIBUTION.log"

IPA="$(find "$BUILD_DIR/export" -maxdepth 1 -name '*.ipa' | head -n 1)"
test -f "$IPA" || { echo "ERROR: 未生成 IPA"; exit 1; }
echo "IPA_PATH=$IPA" >> "$GITHUB_OUTPUT"
echo "BUILD_NUMBER=$BUILD_NUMBER" >> "$GITHUB_OUTPUT"
echo "==> 已生成签名 IPA: $(basename "$IPA")"

if [[ "$DISTRIBUTION" == "app-store" && -n "${APPLE_API_KEY_ID:-}" && -n "${APPLE_API_ISSUER_ID:-}" && -n "${APPLE_API_KEY_P8_BASE64:-}" ]]; then
  echo "==> 写入临时 App Store Connect API Key (.p8)"
  API_KEY_DIR="$HOME/.appstoreconnect/private_keys"
  mkdir -p "$API_KEY_DIR"
  API_KEY_FILE="$API_KEY_DIR/AuthKey_${APPLE_API_KEY_ID}.p8"
  echo "$APPLE_API_KEY_P8_BASE64" | base64 --decode > "$API_KEY_FILE"
  chmod 600 "$API_KEY_FILE"

  echo "==> 上传至 App Store Connect / TestFlight (ios)"
  if ! xcrun altool --upload-package "$IPA" \
      --type ios \
      --apiKey "$APPLE_API_KEY_ID" \
      --apiIssuer "$APPLE_API_ISSUER_ID" 2>&1 | tee "$LOG_DIR/upload-$PLATFORM.log"; then
    echo "==> 回退到 --upload-app 模式"
    xcrun altool --upload-app -f "$IPA" \
      -t ios \
      --apiKey "$APPLE_API_KEY_ID" \
      --apiIssuer "$APPLE_API_ISSUER_ID" 2>&1 | tee -a "$LOG_DIR/upload-$PLATFORM.log"
  fi
  rm -f "$API_KEY_FILE"
  echo "UPLOAD_STATUS=submitted" >> "$GITHUB_OUTPUT"
else
  echo "==> 未配置 App Store Connect API Key 或选择了 Ad Hoc，跳过上传。"
  echo "UPLOAD_STATUS=skipped" >> "$GITHUB_OUTPUT"
fi
