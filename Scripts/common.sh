#!/usr/bin/env bash
# 公共辅助函数：XcodeGen 生成、选择器、构建号
set -euo pipefail

generate_project() {
  echo "==> 使用 XcodeGen 生成 Xcode 工程"
  if ! command -v xcodegen >/dev/null 2>&1; then
    echo "==> 安装 XcodeGen（Homebrew 官方 Formula）"
    brew install xcodegen
  fi
  xcodegen generate --spec project.yml
  echo "==> 工程生成完成: AppleDevPlayground.xcodeproj"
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
    ver = runtime.split("iOS-")[-1]
    for d in devices:
        if d.get("isAvailable") and d.get("name", "").startswith("iPhone "):
            candidates.append((int(re.sub(r"[^0-9]", "", ver) or 0), ver, d["name"], d["udid"]))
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
    ver = runtime.split("watchOS-")[-1]
    for d in devices:
        if d.get("isAvailable") and "Apple Watch" in d.get("name", ""):
            candidates.append((int(re.sub(r"[^0-9]", "", ver) or 0), ver, d["name"], d["udid"]))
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
    ver = runtime.split("iOS-")[-1]
    for d in devices:
        if d.get("isAvailable") and d.get("name", "").startswith("iPad"):
            candidates.append((int(re.sub(r"[^0-9]", "", ver) or 0), ver, d["name"], d["udid"]))
if not candidates:
    sys.exit("未找到可用的 iPad 模拟器")
candidates.sort(key=lambda x: (x[0], x[2]), reverse=True)
print(candidates[0][2] + "|" + candidates[0][3] + "|" + candidates[0][1])
'
}
