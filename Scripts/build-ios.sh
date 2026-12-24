#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

generate_project
BUILD_NUMBER="$(resolve_build_number)"
SIM_INFO="$(select_iphone_simulator)"
SIM_NAME="${SIM_INFO%%|*}"
SIM_REST="${SIM_INFO#*|}"
SIM_UDID="${SIM_REST%%|*}"
SIM_OS="${SIM_REST#*|}"
echo "==> 自动选择 iPhone 模拟器: $SIM_NAME ($SIM_UDID, iOS $SIM_OS)"
echo "==> MARKETING_VERSION=1.0.0 CURRENT_PROJECT_VERSION=$BUILD_NUMBER"

BUILD_DIR="build/ios"
LOG_DIR="build/logs"
mkdir -p "$BUILD_DIR" "$LOG_DIR"

# 仅模拟器构建，CODE_SIGNING_ALLOWED=NO，不依赖正式签名证书
xcodebuild \
  -project AppleDevPlayground.xcodeproj \
  -scheme AppleDevPlaygroundiOS \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination "platform=iOS Simulator,id=$SIM_UDID" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  MARKETING_VERSION=1.0.0 \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  clean build 2>&1 | tee "$LOG_DIR/build-ios.log"

APP_PATH="$BUILD_DIR/DerivedData/Build/Products/Debug-iphonesimulator/Apple Dev Playground.app"
test -d "$APP_PATH" || { echo "ERROR: 未找到 iOS 模拟器 .app 产物"; exit 1; }

mkdir -p "$BUILD_DIR/artifacts"
cp -R "$APP_PATH" "$BUILD_DIR/artifacts/"
(cd "$BUILD_DIR/artifacts" && zip -qry "../AppleDevPlayground-iOS-Simulator.zip" "Apple Dev Playground.app")

echo "==> iOS 模拟器构建完成"
ls -lh "$BUILD_DIR"/*.zip
