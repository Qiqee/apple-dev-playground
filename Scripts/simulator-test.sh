#!/usr/bin/env bash
# 模拟器自动化测试（XCTest 单元测试 + XCUITest 交互与截图附件）
# 说明：本脚本运行 xcodebuild test 并导出 XCUITest 附件；交互点击截图与浅色/深色截图全部由
#       XCUITest 采集（带平均亮度断言），不再依赖独立 simctl install 截图 Job。
#       旧的 Scripts/simulator-screenshots.sh 保留在仓库中备查，但不作为必需验收项。
set -euo pipefail
source "$(dirname "$0")/common.sh"

generate_project
SIM_INFO="$(select_iphone_simulator)"
SIM_NAME="${SIM_INFO%%|*}"
SIM_REST="${SIM_INFO#*|}"
SIM_UDID="${SIM_REST%%|*}"
SIM_OS="${SIM_REST#*|}"
echo "==> 自动选择 iPhone 模拟器: $SIM_NAME ($SIM_UDID, iOS $SIM_OS)"

cleanup() {
  # xcodebuild test 结束后模拟器通常已被它自己关闭；这里只做有硬超时的兜底关机，绝不卡死收尾
  run_with_timeout 15 xcrun simctl shutdown "$SIM_UDID" >/dev/null 2>&1 || true
}
trap cleanup EXIT

BUILD_DIR="build/simulator-test"
LOG_DIR="build/logs"
SHOT_DIR="build/screenshots"
mkdir -p "$BUILD_DIR" "$LOG_DIR" "$SHOT_DIR"

# 不提前手动 simctl boot：避免冷启动与编译争抢 CPU/IO。交给 xcodebuild test 串行管理模拟器。
# 780 秒（13 分钟）硬超时：覆盖实测 553~766 秒的 test 区间，同时为导出与上传 .xcresult 预留约 100 秒，
# 保证极端慢速时以 failure 正常收尾上传日志，而不是被 15 分钟 Job 上限强杀为 cancelled。
T_START="$(date +%s)"
echo "==> 编译并运行单元测试与 XCUITest（模拟器生命周期由 xcodebuild 管理）"
export NSUnbufferedIO=YES
run_with_timeout 780 xcodebuild \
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

echo "==> xcodebuild test 全部通过，累计耗时 $(($(date +%s) - T_START)) 秒"

# 导出 XCUITest 交互截图附件（30 秒硬超时保护；即使导出异常也保留已上传的 .xcresult）
if [[ -d "$BUILD_DIR/TestResults.xcresult" ]]; then
  echo "==> 导出 XCUITest 截图附件"
  run_with_timeout 30 xcrun xcresulttool export attachments \
    --path "$BUILD_DIR/TestResults.xcresult" \
    --output-path "$SHOT_DIR/xcuitest-attachments" || echo "警告: 导出 XCUITest 附件超时或失败（完整 .xcresult 仍会上传到 simulator-test-results）"
fi

echo "==> 模拟器测试脚本完成（总耗时 $(($(date +%s) - T_START)) 秒）"
