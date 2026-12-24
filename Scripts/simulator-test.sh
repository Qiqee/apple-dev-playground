#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

generate_project
SIM_INFO="$(select_iphone_simulator)"
SIM_NAME="${SIM_INFO%%|*}"
SIM_REST="${SIM_INFO#*|}"
SIM_UDID="${SIM_REST%%|*}"
SIM_OS="${SIM_REST#*|}"
echo "==> 自动选择 iPhone 模拟器: $SIM_NAME ($SIM_UDID, iOS $SIM_OS)"

BUILD_DIR="build/simulator-test"
LOG_DIR="build/logs"
SHOT_DIR="build/screenshots"
mkdir -p "$BUILD_DIR" "$LOG_DIR" "$SHOT_DIR"

echo "==> 启动模拟器（不阻塞等待完整 bootstatus，xcodebuild test 会自动等待就绪）"
xcrun simctl boot "$SIM_UDID" 2>/dev/null || true

echo "==> 编译 iOS 应用与 UI 测试"
xcodebuild \
  -project AppleDevPlayground.xcodeproj \
  -scheme AppleDevPlaygroundiOS \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination "platform=iOS Simulator,id=$SIM_UDID" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  -resultBundlePath "$BUILD_DIR/TestResults.xcresult" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  test 2>&1 | tee "$LOG_DIR/simulator-test.log"

APP_PATH="$BUILD_DIR/DerivedData/Build/Products/Debug-iphonesimulator/Apple Dev Playground.app"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP_PATH/Info.plist")"
echo "==> 安装应用: $BUNDLE_ID"
xcrun simctl install "$SIM_UDID" "$APP_PATH"
xcrun simctl launch "$SIM_UDID" "$BUNDLE_ID"

# 等待界面渲染
sleep 3
xcrun simctl io "$SIM_UDID" screenshot "$SHOT_DIR/01-simctl-initial.png"

echo "==> 浅色模式 UI 截图"
xcrun simctl ui "$SIM_UDID" appearance light
sleep 1
xcrun simctl io "$SIM_UDID" screenshot "$SHOT_DIR/02-light-mode.png"

echo "==> 深色模式 UI 截图"
xcrun simctl ui "$SIM_UDID" appearance dark
sleep 1
xcrun simctl io "$SIM_UDID" screenshot "$SHOT_DIR/03-dark-mode.png"

# XCUITest 附件中的截图导出到 artifacts 目录
if [[ -d "$BUILD_DIR/TestResults.xcresult" ]]; then
  xcrun xcresulttool export attachments \
    --path "$BUILD_DIR/TestResults.xcresult" \
    --output-path "$SHOT_DIR/xcuitest-attachments" 2>/dev/null || true
fi

echo "==> 关闭模拟器"
xcrun simctl terminate "$SIM_UDID" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl shutdown "$SIM_UDID" 2>/dev/null || true

echo "==> 模拟器测试完成"
ls -lh "$SHOT_DIR"/*.png 2>/dev/null || true
