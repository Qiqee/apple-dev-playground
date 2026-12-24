#!/usr/bin/env bash
# 模拟器自动化测试（XCTest 单元测试 + XCUITest 交互与截图附件）
# 用法：bash Scripts/simulator-test.sh [core|appearance]
#   core       （默认）：运行 3 个 iOS 单元测试 + 2 个交互/导航 XCUITest（跳过深浅色专项方法）。
#   appearance ：只运行深浅色专项 XCUITest（testLightAndDarkAppearanceScreenshots）。
# 说明：两种模式全部由 XCUITest 采集截图（带平均亮度断言），不再依赖独立 simctl install 截图 Job。
#       拆成两个并行 Job 是为了让每个 Job 在 15 分钟上限内留出充足时间完成 xcodebuild 收尾、
#       附件导出与产物上传；两种模式合起来仍覆盖全部 3 个单元测试与全部 3 个 XCUITest 方法，覆盖率不减。
#       旧的 Scripts/simulator-screenshots.sh 保留在仓库中备查，但不作为必需验收项。
set -euo pipefail
source "$(dirname "$0")/common.sh"

MODE="${1:-core}"
case "$MODE" in
  core)
    BUILD_DIR="build/simulator-test"
    LOG_DIR="build/logs"
    SHOT_DIR="build/screenshots"
    TIMEOUT_SEC=750
    TEST_FILTER_ARGS=(-skip-testing:AppleDevPlaygroundiOSUITests/PlaygroundUITests/testLightAndDarkAppearanceScreenshots)
    ;;
  appearance)
    BUILD_DIR="build/simulator-appearance"
    LOG_DIR="build/logs-appearance"
    SHOT_DIR="build/screenshots-appearance"
    TIMEOUT_SEC=735
    TEST_FILTER_ARGS=(-only-testing:AppleDevPlaygroundiOSUITests/PlaygroundUITests/testLightAndDarkAppearanceScreenshots)
    ;;
  *)
    echo "ERROR: 未知模式 '$MODE'，仅支持 core 或 appearance" >&2
    exit 2
    ;;
esac

generate_project
SIM_INFO="$(select_iphone_simulator)"
SIM_NAME="${SIM_INFO%%|*}"
SIM_REST="${SIM_INFO#*|}"
SIM_UDID="${SIM_REST%%|*}"
SIM_OS="${SIM_REST#*|}"
echo "==> 模式 $MODE：自动选择 iPhone 模拟器: $SIM_NAME ($SIM_UDID, iOS $SIM_OS)"

cleanup() {
  # xcodebuild test 结束后模拟器通常已被它自己关闭；这里只做有硬超时的兜底关机，绝不卡死收尾
  run_with_timeout 15 xcrun simctl shutdown "$SIM_UDID" >/dev/null 2>&1 || true
}
trap cleanup EXIT

RESULT_BUNDLE="$BUILD_DIR/TestResults.xcresult"
ATTACH_DIR="$SHOT_DIR/xcuitest-attachments"
TEST_LOG="$LOG_DIR/simulator-test.log"
mkdir -p "$BUILD_DIR" "$LOG_DIR" "$SHOT_DIR"

# 不提前手动 simctl boot：避免冷启动与编译争抢 CPU/IO。交给 xcodebuild test 串行管理模拟器。
# 日志直接写入文件而不是管道 tee：避免超时强杀 xcodebuild 后子进程仍持有管道写端导致 tee 悬挂、
# 并在 set -euo pipefail 下提前中止脚本、跳过附件导出。无论测试成败都先尝试导出已生成的截图，最后如实返回退出码。
T_START="$(date +%s)"
echo "==> 编译并运行模拟器测试（模式 $MODE，xcodebuild 硬超时 ${TIMEOUT_SEC} 秒）"
export NSUnbufferedIO=YES
RC=0
run_with_timeout "$TIMEOUT_SEC" xcodebuild \
  -project AppleDevPlayground.xcodeproj \
  -scheme AppleDevPlaygroundiOS \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination "platform=iOS Simulator,id=$SIM_UDID" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  -resultBundlePath "$RESULT_BUNDLE" \
  -parallel-testing-enabled NO \
  "${TEST_FILTER_ARGS[@]}" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  test > "$TEST_LOG" 2>&1 || RC=$?
cat "$TEST_LOG"
echo "==> xcodebuild test 结束（模式 $MODE，阶段耗时 $(($(date +%s) - T_START)) 秒，退出码 $RC）"

# 无论测试通过、失败还是超时，只要结果包存在就导出已产生的 XCUITest 附件（40 秒硬超时保护）
if [[ -d "$RESULT_BUNDLE" ]]; then
  echo "==> 导出 XCUITest 截图附件（含已执行测试的现场截图）"
  run_with_timeout 40 xcrun xcresulttool export attachments \
    --path "$RESULT_BUNDLE" \
    --output-path "$ATTACH_DIR" || echo "警告: 导出 XCUITest 附件超时或失败（完整 .xcresult 仍会上传）"
fi

# 防「0 测试假绿」校验：核对预期测试用例确实运行并通过（-only-testing 拼错时 Xcode 会静默跑 0 个测试并返回 0）
VERIFY_RC=0
python3 - "$MODE" "$TEST_LOG" <<'PY' || VERIFY_RC=$?
import sys

mode, log_path = sys.argv[1], sys.argv[2]
with open(log_path, encoding="utf-8", errors="replace") as f:
    text = f.read()

if mode == "core":
    required = [
        "Test Case '-[AppleDevPlaygroundiOSTests.CounterStoreiOSTests testAppInfoProvidesRuntimeDetails]' passed",
        "Test Case '-[AppleDevPlaygroundiOSTests.CounterStoreiOSTests testIncrementAndReset]' passed",
        "Test Case '-[AppleDevPlaygroundiOSTests.CounterStoreiOSTests testInitialValueIsZero]' passed",
        "Test Case '-[AppleDevPlaygroundiOSUITests.PlaygroundUITests testCounterFlowWithScreenshots]' passed",
        "Test Case '-[AppleDevPlaygroundiOSUITests.PlaygroundUITests testNavigationToAbout]' passed",
    ]
    forbidden = [
        "Test Case '-[AppleDevPlaygroundiOSUITests.PlaygroundUITests testLightAndDarkAppearanceScreenshots]' started",
    ]
else:
    required = [
        "Test Case '-[AppleDevPlaygroundiOSUITests.PlaygroundUITests testLightAndDarkAppearanceScreenshots]' passed",
    ]
    forbidden = []

ok = True
for item in required:
    if item not in text:
        print("ERROR: 未在日志中找到预期通过的测试: " + item)
        ok = False
for item in forbidden:
    if item in text:
        print("ERROR: 当前模式不应运行该测试但它已启动: " + item)
        ok = False

if ok:
    print("==> 已核实本模式所有预期测试用例均真实执行并通过（模式 %s）" % mode)
else:
    sys.exit(1)
PY

echo "==> 模拟器测试脚本结束（总耗时 $(($(date +%s) - T_START)) 秒，xcodebuild 退出码 $RC，测试集校验退出码 $VERIFY_RC）"
if [[ "$RC" -ne 0 ]]; then
  exit "$RC"
fi
exit "$VERIFY_RC"
