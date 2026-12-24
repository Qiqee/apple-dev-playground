#!/usr/bin/env bash
# 公共辅助函数：XcodeGen 生成、选择器、构建号
set -euo pipefail

XCODEGEN_VERSION="2.49.1"

install_xcodegen() {
  # 优先使用官方 GitHub Release 预编译二进制（秒级完成），避免 Homebrew 从源码编译耗时 10+ 分钟
  local bin_dir="${RUNNER_TEMP:-/tmp}/adp-tools"
  mkdir -p "$bin_dir"
  local url="https://github.com/yonaskolb/XcodeGen/releases/download/${XCODEGEN_VERSION}/xcodegen.artifactbundle.zip"
  local archive="$bin_dir/xcodegen.artifactbundle.zip"
  echo "==> 下载 XcodeGen ${XCODEGEN_VERSION} 官方预编译包"
  curl -fsSL "$url" -o "$archive"
  unzip -qo "$archive" -d "$bin_dir"
  local extracted="$bin_dir/xcodegen.artifactbundle/xcodegen-${XCODEGEN_VERSION}-macosx/bin/xcodegen"
  test -f "$extracted" || { echo "ERROR: XcodeGen 二进制解压失败" >&2; return 1; }
  chmod +x "$extracted"
  XCODEGEN_BIN="$extracted"
}

generate_project() {
  echo "==> 使用 XcodeGen 生成 Xcode 工程"
  if command -v xcodegen >/dev/null 2>&1; then
    XCODEGEN_BIN="$(command -v xcodegen)"
  else
    install_xcodegen
  fi
  echo "==> XcodeGen 路径: $XCODEGEN_BIN"
  "$XCODEGEN_BIN" generate --spec project.yml
  echo "==> 工程生成完成: AppleDevPlayground.xcodeproj ($("$XCODEGEN_BIN" --version))"
}

# 带硬超时的命令执行器（macOS 默认无 GNU timeout，用 Python 实现；超时杀掉整个进程组避免残留 simctl）
run_with_timeout() {
  local limit="$1"
  shift
  python3 -c '
import os, signal, subprocess, sys
limit = float(sys.argv[1])
cmd = sys.argv[2:]
proc = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, start_new_session=True)
def kill_group(*_args):
    try:
        os.killpg(proc.pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
signal.signal(signal.SIGTERM, kill_group)
signal.signal(signal.SIGINT, kill_group)
try:
    sys.exit(proc.wait(timeout=limit))
except subprocess.TimeoutExpired:
    print("ERROR: 命令超过 %.0f 秒未完成，已强制终止: %s ..." % (limit, " ".join(cmd[:4])), file=sys.stderr, flush=True)
    kill_group()
    try:
        proc.wait(timeout=5)
    except Exception:
        pass
    sys.exit(124)
' "$limit" "$@"
}

# 自动递增 Build Number（基于 GitHub Actions 运行序号 + 可选偏移）
resolve_build_number() {
  local base="${BUILD_NUMBER_BASE:-1}"
  local run="${GITHUB_RUN_NUMBER:-1}"
  echo $(( base + run ))
}

# 根据运行时选择可用的 iPhone 模拟器（不硬编码机型）
select_iphone_simulator() {
  xcrun simctl list devices available -j | python3 -c '
import json, sys, re
data = json.load(sys.stdin)
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "com.apple.CoreSimulator.SimRuntime.iOS-" not in runtime:
        continue
    ver = runtime.split("iOS-")[-1].replace("-", ".")
    for d in devices:
        if d.get("isAvailable") and d.get("name", "").startswith("iPhone "):
            candidates.append((tuple(int(x) for x in ver.split(".")), ver, d["name"], d["udid"]))
if not candidates:
    sys.exit("未找到可用的 iPhone 模拟器")
candidates.sort(key=lambda x: (x[0], x[2]), reverse=True)
print(candidates[0][2] + "|" + candidates[0][3] + "|" + candidates[0][1])
'
}

# 选择可用的 Apple Watch 模拟器（返回 名称|UDID|系统版本；用 UDID 避免同名多版本歧义）
select_watch_simulator() {
  xcrun simctl list devices available -j | python3 -c '
import json, sys, re
data = json.load(sys.stdin)
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "com.apple.CoreSimulator.SimRuntime.watchOS-" not in runtime:
        continue
    ver = runtime.split("watchOS-")[-1].replace("-", ".")
    for d in devices:
        if d.get("isAvailable") and "Apple Watch" in d.get("name", ""):
            candidates.append((tuple(int(x) for x in ver.split(".")), ver, d["name"], d["udid"]))
if not candidates:
    sys.exit("未找到可用的 Apple Watch 模拟器")
candidates.sort(key=lambda x: (x[0], x[2]), reverse=True)
print(candidates[0][2] + "|" + candidates[0][3] + "|" + candidates[0][1])
'
}

# 选择可用的 iPad 模拟器（返回 名称|UDID|系统版本）
select_ipad_simulator() {
  xcrun simctl list devices available -j | python3 -c '
import json, sys, re
data = json.load(sys.stdin)
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "com.apple.CoreSimulator.SimRuntime.iOS-" not in runtime:
        continue
    ver = runtime.split("iOS-")[-1].replace("-", ".")
    for d in devices:
        if d.get("isAvailable") and d.get("name", "").startswith("iPad"):
            candidates.append((tuple(int(x) for x in ver.split(".")), ver, d["name"], d["udid"]))
if not candidates:
    sys.exit("未找到可用的 iPad 模拟器")
candidates.sort(key=lambda x: (x[0], x[2]), reverse=True)
print(candidates[0][2] + "|" + candidates[0][3] + "|" + candidates[0][1])
'
}
