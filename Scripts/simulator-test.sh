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

BUNDLE_ID=""
cleanup() {
  # 无论成功或失败都关闭模拟器，避免遗留 DTServiceHub 等孤儿进程拖慢 Job 收尾
  if [[ -n "$BUNDLE_ID" ]]; then
    xcrun simctl terminate "$SIM_UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
  fi
  xcrun simctl shutdown "$SIM_UDID" >/dev/null 2>&1 || true
}
trap cleanup EXIT

BUILD_DIR="build/simulator-test"
LOG_DIR="build/logs"
SHOT_DIR="build/screenshots"
mkdir -p "$BUILD_DIR" "$LOG_DIR" "$SHOT_DIR"

# 不提前手动 simctl boot：实测在 4 核 Intel 免费 Runner 上提前开机与编译并发争抢 CPU/IO，
# 会把编译从约 75 秒拉长到 8~10 分钟。交给 xcodebuild test 先编译、再自行管理模拟器。
T_START="$(date +%s)"
echo "==> 编译并运行测试（模拟器生命周期由 xcodebuild 管理）"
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

echo "==> xcodebuild test 通过，累计耗时 $(($(date +%s) - T_START)) 秒"

APP_PATH="$BUILD_DIR/DerivedData/Build/Products/Debug-iphonesimulator/Apple Dev Playground.app"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP_PATH/Info.plist")"

# 实测 xcodebuild test 结束后会把它自己启动的模拟器关闭（simctl 报 code=405 state: Shutdown），
# 因此这里重新开机（此时编译已完成，不会争用资源），并用有上限的轮询确认进入 Booted。
echo "==> 重新启动模拟器以采集独立运行截图"
BOOT_WAIT=0
while true; do
  # 若 xcodebuild 触发的异步关机仍处于 Shutting Down，单次 boot 会被拒绝；每轮重试 boot 直到状态机接受
  xcrun simctl boot "$SIM_UDID" >/dev/null 2>&1 || true
  SIM_STATE="$(xcrun simctl list devices -j | python3 -c "
import json, sys
d = json.load(sys.stdin)
for devs in d.get('devices', {}).values():
    for dev in devs:
        if dev.get('udid') == '$SIM_UDID':
            print(dev.get('state', 'Unknown'))
            sys.exit(0)
print('Unknown')
" 2>/dev/null || echo Unknown)"
  if [[ "$SIM_STATE" == "Booted" ]]; then
    break
  fi
  sleep 3
  BOOT_WAIT=$((BOOT_WAIT + 3))
  if [[ "$BOOT_WAIT" -ge 150 ]]; then
    echo "ERROR: 模拟器在 150 秒内未进入 Booted（当前状态: $SIM_STATE）" >&2
    exit 1
  fi
done
echo "==> 模拟器已进入 Booted（额外等待 ${BOOT_WAIT} 秒）"

echo "==> 安装应用并启动: $BUNDLE_ID"
xcrun simctl ui "$SIM_UDID" appearance light
xcrun simctl install "$SIM_UDID" "$APP_PATH"
xcrun simctl launch "$SIM_UDID" "$BUNDLE_ID"

sleep 3
xcrun simctl io "$SIM_UDID" screenshot "$SHOT_DIR/01-simctl-initial.png"

echo "==> 浅色模式 UI 截图"
xcrun simctl ui "$SIM_UDID" appearance light
sleep 2
xcrun simctl io "$SIM_UDID" screenshot "$SHOT_DIR/02-light-mode.png"

echo "==> 深色模式 UI 截图"
xcrun simctl ui "$SIM_UDID" appearance dark
sleep 2
xcrun simctl io "$SIM_UDID" screenshot "$SHOT_DIR/03-dark-mode.png"

if [[ -d "$BUILD_DIR/TestResults.xcresult" ]]; then
  xcrun xcresulttool export attachments \
    --path "$BUILD_DIR/TestResults.xcresult" \
    --output-path "$SHOT_DIR/xcuitest-attachments" || echo "警告: 导出 XCUITest 附件失败（不影响上方 simctl 截图）"
fi

echo "==> 模拟器测试与截图全部完成"
ls -lh "$SHOT_DIR"/*.png 2>/dev/null || true
