#!/usr/bin/env bash
# 模拟器独立运行截图：编译 .app -> 启动模拟器 -> 等待 SpringBoard 就绪 -> 安装 -> 启动 -> 浅色/深色截图
# 在独立的并行 Job 中运行于全新云端 Mac VM，与 XCUITest 互不抢占同一台机器资源，也不共享 15 分钟预算。
set -euo pipefail
source "$(dirname "$0")/common.sh"

generate_project
SIM_INFO="$(select_iphone_simulator)"
SIM_NAME="${SIM_INFO%%|*}"
SIM_REST="${SIM_INFO#*|}"
SIM_UDID="${SIM_REST%%|*}"
SIM_OS="${SIM_REST#*|}"
echo "==> 自动选择 iPhone 模拟器: $SIM_NAME ($SIM_UDID, iOS $SIM_OS)"

T_START="$(date +%s)"
SCRIPT_BUDGET=700

BUNDLE_ID=""
cleanup() {
  if [[ -n "$BUNDLE_ID" ]]; then
    run_with_timeout 15 xcrun simctl terminate "$SIM_UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
  fi
  run_with_timeout 20 xcrun simctl shutdown "$SIM_UDID" >/dev/null 2>&1 || true
}
trap cleanup EXIT

check_budget() {
  local elapsed=$(( $(date +%s) - T_START ))
  if [[ "$elapsed" -ge "$SCRIPT_BUDGET" ]]; then
    echo "ERROR: 脚本耗时已达 ${elapsed} 秒预算上限，主动停止以保证日志与已有截图上传" >&2
    exit 1
  fi
}

BUILD_DIR="build/simulator-screenshots"
LOG_DIR="build/logs"
SHOT_DIR="build/screenshots"
mkdir -p "$BUILD_DIR" "$LOG_DIR" "$SHOT_DIR"

echo "==> 编译 iOS 模拟器 .app（仅 build，不跑测试）"
export NSUnbufferedIO=YES
run_with_timeout 240 xcodebuild \
  -project AppleDevPlayground.xcodeproj \
  -scheme AppleDevPlaygroundiOS \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination "platform=iOS Simulator,id=$SIM_UDID" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build 2>&1 | tee "$LOG_DIR/simulator-screenshots-build.log"

APP_PATH="$BUILD_DIR/DerivedData/Build/Products/Debug-iphonesimulator/Apple Dev Playground.app"
test -d "$APP_PATH" || { echo "ERROR: 未找到编译产物 .app" >&2; exit 1; }
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP_PATH/Info.plist")"
echo "==> 编译完成（耗时 $(($(date +%s) - T_START)) 秒），开始启动模拟器"

# 阶段 1：按真实墙钟有界等待 Booted（每轮重试 boot，兼容异步状态切换）
BOOT_DEADLINE=$(( $(date +%s) + 120 ))
while true; do
  check_budget
  run_with_timeout 15 xcrun simctl boot "$SIM_UDID" >/dev/null 2>&1 || true
  SIM_STATE="$(run_with_timeout 15 xcrun simctl list devices -j 2>/dev/null | python3 -c "
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for devs in d.get('devices', {}).values():
    for dev in devs:
        if dev.get('udid') == '$SIM_UDID':
            print(dev.get('state', 'Unknown'))
            break
" 2>/dev/null || true)"
  SIM_STATE="${SIM_STATE:-Unknown}"
  if [[ "$SIM_STATE" == "Booted" ]]; then
    break
  fi
  if [[ "$(date +%s)" -ge "$BOOT_DEADLINE" ]]; then
    echo "ERROR: 模拟器在 120 秒内未进入 Booted（当前状态: $SIM_STATE）" >&2
    exit 1
  fi
  sleep 3
done
echo "==> 模拟器内核已进入 Booted（累计 $(($(date +%s) - T_START)) 秒），继续探测 SpringBoard 界面服务"

# 阶段 2：Booted 只代表内核启动；用带 15 秒超时的 simctl ui 按墙钟探测 SpringBoard 真实可用性（上限 150 秒）
UI_DEADLINE=$(( $(date +%s) + 150 ))
UI_READY=0
while true; do
  check_budget
  if run_with_timeout 15 xcrun simctl ui "$SIM_UDID" appearance light >/dev/null 2>&1; then
    UI_READY=1
    break
  fi
  if [[ "$(date +%s)" -ge "$UI_DEADLINE" ]]; then
    break
  fi
  echo "==> 界面服务尚未就绪，5 秒后重试"
  sleep 5
done
if [[ "$UI_READY" -ne 1 ]]; then
  echo "ERROR: 模拟器界面服务在限定时间内未就绪" >&2
  exit 1
fi
echo "==> 界面服务已就绪（累计 $(($(date +%s) - T_START)) 秒），开始安装应用: $BUNDLE_ID"

# 阶段 3：安装与启动（每条命令独立硬超时 + 有界重试，配合全局预算检查）
INSTALL_OK=0
for attempt in 1 2 3; do
  check_budget
  if run_with_timeout 60 xcrun simctl install "$SIM_UDID" "$APP_PATH"; then
    INSTALL_OK=1
    break
  fi
  echo "==> install 超时或失败，8 秒后重试（第 $attempt 次）"
  sleep 8
done
[[ "$INSTALL_OK" -eq 1 ]] || { echo "ERROR: 模拟器安装应用失败" >&2; exit 1; }

LAUNCH_OK=0
for attempt in 1 2 3; do
  check_budget
  if run_with_timeout 45 xcrun simctl launch "$SIM_UDID" "$BUNDLE_ID"; then
    LAUNCH_OK=1
    break
  fi
  echo "==> launch 超时或失败，8 秒后重试（第 $attempt 次）"
  sleep 8
done
[[ "$LAUNCH_OK" -eq 1 ]] || { echo "ERROR: 模拟器启动应用失败" >&2; exit 1; }

echo "==> 应用已启动，等待界面渲染并截图"
sleep 4
check_budget
run_with_timeout 45 xcrun simctl io "$SIM_UDID" screenshot "$SHOT_DIR/01-simctl-initial.png"

echo "==> 浅色模式 UI 截图"
check_budget
run_with_timeout 20 xcrun simctl ui "$SIM_UDID" appearance light
sleep 2
run_with_timeout 45 xcrun simctl io "$SIM_UDID" screenshot "$SHOT_DIR/02-light-mode.png"

echo "==> 深色模式 UI 截图"
check_budget
run_with_timeout 20 xcrun simctl ui "$SIM_UDID" appearance dark
sleep 2
run_with_timeout 45 xcrun simctl io "$SIM_UDID" screenshot "$SHOT_DIR/03-dark-mode.png"

echo "==> 深浅色截图全部完成（脚本总耗时 $(($(date +%s) - T_START)) 秒）"
ls -lh "$SHOT_DIR"/*.png
