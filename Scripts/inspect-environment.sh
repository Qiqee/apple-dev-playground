#!/usr/bin/env bash
# 采集云端 Mac 非敏感环境信息；任何单项探测失败都不应中断报告生成。
set -uo pipefail

OUT="${1:-environment-report.md}"

append() { printf '%s\n' "$1" >> "$OUT"; }
section() { append ""; append "## $1"; append ""; }
kv() { append "- **$1**: $2"; }
safe() { local v="${1:-}"; if [[ -z "$v" ]]; then echo "(未获取到)"; else echo "$v"; fi; }
run() { "$@" 2>/dev/null || true; }

{
  append "# GitHub Actions 云端 Mac 环境报告"
  append ""
  append "> 由 \`Scripts/inspect-environment.sh\` 自动采集，仅包含非敏感硬件与工具链信息。"
  append ""
  kv "采集时间 (UTC)" "$(date -u '+%Y-%m-%d %H:%M:%S UTC')"
  kv "Runner 名称" "$(safe "${GITHUB_RUNNER_NAME:-}")"
  kv "Runner 架构" "$(run uname -m)"
  kv "GitHub Actions 标签" "$(safe "${RUNNER_LABELS:-}")"
} > "$OUT"

section "macOS 系统"
kv "系统版本" "$(run sw_vers -productVersion)"
kv "构建版本" "$(run sw_vers -buildVersion)"
kv "产品名称" "$(run sw_vers -productName)"
kv "内核信息" "$(run uname -srm)"

section "CPU 与内存"
kv "CPU 型号" "$(run sysctl -n machdep.cpu.brand_string)"
kv "CPU 架构" "$(run uname -m)"
kv "物理核心数" "$(run sysctl -n hw.physicalcpu)"
kv "逻辑核心数" "$(run sysctl -n hw.ncpu)"
MEM_BYTES="$(run sysctl -n hw.memsize || true)"
if [[ "$MEM_BYTES" =~ ^[0-9]+$ ]]; then
  kv "内存容量" "$(( MEM_BYTES / 1024 / 1024 / 1024 )) GB"
else
  kv "内存容量" "(未获取到)"
fi

section "磁盘"
kv "总容量" "$(run df -h / | run awk 'NR==2 {print $2}')"
kv "已用" "$(run df -h / | run awk 'NR==2 {print $3}')"
kv "可用" "$(run df -h / | run awk 'NR==2 {print $4}')"
kv "使用率" "$(run df -h / | run awk 'NR==2 {print $5}')"

section "Xcode / Swift / 工具链"
kv "Xcode 版本" "$(safe "$(run xcodebuild -version | tr '\n' ' ' | sed 's/ *$//')")"
kv "Swift 版本" "$(safe "$(swift --version 2>&1 | head -n 1 || true)")"
kv "默认 SDK (macOS)" "$(safe "$(run xcrun --show-sdk-path --sdk macosx)")"
kv "默认 SDK (iOS Simulator)" "$(safe "$(run xcrun --show-sdk-path --sdk iphonesimulator)")"
kv "默认 SDK (watchOS Simulator)" "$(safe "$(run xcrun --show-sdk-path --sdk watchsimulator)")"
kv "Homebrew 版本" "$(safe "$(brew --version 2>/dev/null | head -n 1 || true)")"
kv "Git 版本" "$(safe "$(run git --version)")"
kv "XcodeGen 版本" "$(if command -v xcodegen >/dev/null 2>&1; then run xcodegen --version; else echo '未安装（构建时自动安装）'; fi)"

section "已安装 SDK"
append '| SDK 名称 | 路径 |'
append '| --- | --- |'
SDK_LIST="$(run xcodebuild -showsdks | run grep -E '^\s+-sdk ' | run awk '{print $2}' || true)"
if [[ -n "$SDK_LIST" ]]; then
  while IFS= read -r sdk; do
    [[ -z "$sdk" ]] && continue
    append "| \`$sdk\` | $(safe "$(run xcrun --show-sdk-path --sdk "$sdk")") |"
  done <<< "$SDK_LIST"
else
  append "| (未获取到) | (未获取到) |"
fi

section "已安装 Simulator Runtime"
append '| 平台 | 版本 | 状态 |'
append '| --- | --- | --- |'
RUNTIME_LIST="$(run xcrun simctl list runtimes | run grep -E '^com\.apple\.CoreSimulator\.SimRuntime' || true)"
if [[ -n "$RUNTIME_LIST" ]]; then
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    platform="$(printf '%s' "$line" | sed -E 's/.*SimRuntime\.([^-]+)-.*/\1/')"
    version="$(printf '%s' "$line" | sed -E 's/.*\(([0-9.]+)\).*/\1/')"
    status="$(printf '%s' "$line" | sed -E 's/.*\) - (.*)$/\1/')"
    append "| $platform | $version | $status |"
  done <<< "$RUNTIME_LIST"
else
  append "| (未获取到) | (未获取到) | (未获取到) |"
fi

section "可用 iPhone / iPad / Apple Watch 模拟器"
append '| 设备名称 | 系统版本 | 状态 |'
append '| --- | --- | --- |'
DEVICE_LIST="$(run xcrun simctl list devices available | run grep -E 'iPhone|iPad|Apple Watch' | sed -E 's/^    //' || true)"
if [[ -n "$DEVICE_LIST" ]]; then
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    name="$(printf '%s' "$line" | sed -E 's/ \([A-F0-9-]+\).*//')"
    os="$(printf '%s' "$line" | sed -E 's/.*\(([0-9.]+)\).*/\1/')"
    append "| $name | $os | available |"
  done <<< "$DEVICE_LIST"
else
  append "| (未获取到) | (未获取到) | (未获取到) |"
fi

append ""
append "---"
append "本环境变量未输出任何 Secret、Token 或完整系统配置，符合公开仓库安全要求。"

echo "已生成 $OUT"
