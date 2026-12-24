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

# 不提前手动 simctl boot：实测在 4 核 Intel 免费 Runner 上提前开机与编译并发争抢 CPU/IO，
# 会把编译从约 30 秒拉长到 8~10 分钟。交给 xcodebuild test 先编译、再串行启动模拟器最快最稳。
T_START="$(date +%s)"
echo "==> 编译并运行测试（模拟器生命周期由 xcodebuild 串行管理）"
NSUnbufferedIO=YES xcodebuild \
  -project AppleDevPlayground.xcodeproj \
  -scheme AppleDevPlaygroundiOS \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination "platform=iOS Simulator,id=$SIM_UDID" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  -resultBundlePath "$BUILD_DIR/TestResults.xcresult" \
  -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  test 2>&1 | tee "$LOG_DIR/simulator-test.log"

echo "==> xcodebuild test 完成，累计耗时 $(($(date +%s) - T_START)) 秒"

APP_PATH="$BUILD_DIR/DerivedData/Build/Products/Debug-iphonesimulator/Apple Dev Playground.app"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP_PATH/Info.plist")"
echo "==> 安装应用并采集界面截图（模拟器在测试后保持开机）: $BUNDLE_ID"
xcrun simctl ui "$SIM_UDID" appearance light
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
