#!/usr/bin/env bash
set -euo pipefail

OUT="${1:-environment-report.md}"

append() { printf '%s\n' "$1" >> "$OUT"; }
section() { append ""; append "## $1"; append ""; }
kv() { append "- **$1**: $2"; }

safe() {
  local val="${1:-}"
  if [[ -z "$val" ]]; then echo "(未获取到)"; else echo "$val"; fi
}

{
  append "# GitHub Actions 云端 Mac 环境报告"
  append ""
  append "> 由 \`Scripts/inspect-environment.sh\` 自动采集，仅包含非敏感硬件与工具链信息。"
  append ""
  kv "采集时间 (UTC)" "$(date -u '+%Y-%m-%d %H:%M:%S UTC')"
  kv "Runner 名称" "$(safe "${GITHUB_RUNNER_NAME:-}")"
  kv "Runner 架构" "$(uname -m)"
  kv "GitHub Actions 标签" "$(safe "${RUNNER_LABELS:-}")"
} > "$OUT"

section "macOS 系统"
kv "系统版本" "$(sw_vers -productVersion)"
kv "构建版本" "$(sw_vers -buildVersion)"
kv "产品名称" "$(sw_vers -productName)"
kv "内核信息" "$(uname -srm)"

section "CPU 与内存"
kv "CPU 型号" "$(sysctl -n machdep.cpu.brand_string)"
kv "CPU 架构" "$(uname -m)"
kv "物理核心数" "$(sysctl -n hw.physicalcpu)"
kv "逻辑核心数" "$(sysctl -n hw.ncpu)"
kv "内存容量" "$(( $(sysctl -n hw.memsize) / 1024 / 1024 / 1024 )) GB"

section "磁盘"
kv "总容量" "$(df -h / | awk 'NR==2 {print $2}')"
kv "已用" "$(df -h / | awk 'NR==2 {print $3}')"
kv "可用" "$(df -h / | awk 'NR==2 {print $4}')"
kv "使用率" "$(df -h / | awk 'NR==2 {print $5}')"

section "Xcode / Swift / 工具链"
kv "Xcode 版本" "$(safe "$(xcodebuild -version 2>/dev/null | tr '\n' ' ' | sed 's/ *$//' || true)")"
kv "Swift 版本" "$(safe "$(swift --version 2>&1 | head -n 1 || true)")"
kv "默认 SDK (macOS)" "$(safe "$(xcrun --show-sdk-path --sdk macosx 2>/dev/null || true)")"
kv "默认 SDK (iOS)" "$(safe "$(xcrun --show-sdk-path --sdk iphonesimulator 2>/dev/null || true)")"
kv "默认 SDK (watchOS)" "$(safe "$(xcrun --show-sdk-path --sdk watchsimulator 2>/dev/null || true)")"
kv "Homebrew 版本" "$(safe "$(brew --version 2>/dev/null | head -n 1 || true)")"
kv "Git 版本" "$(git --version)"
kv "XcodeGen 版本" "$(safe "$(command -v xcodegen >/dev/null && xcodegen --version || echo '未安装')")"

section "已安装 SDK"
append '| SDK 名称 | 路径 |'
append '| --- | --- |'
for sdk in $(xcodebuild -showsdks 2>/dev/null | grep -E '^\s+-sdk ' | awk '{print $2}'); do
  append "| \`$sdk\` | $(safe "$(xcrun --show-sdk-path --sdk "$sdk" 2>/dev/null)") |"
done

section "已安装 Simulator Runtime"
append '| 平台 | 版本 | 状态 |'
append '| --- | --- | --- |'
xcrun simctl list runtimes 2>/dev/null | grep -E '^com\.apple\.CoreSimulator\.SimRuntime' | while IFS= read -r line; do
  platform="$(echo "$line" | sed -E 's/.*SimRuntime\.([^-]+)-.*/\1/')"
  version="$(echo "$line" | sed -E 's/.*\(([0-9.]+)\).*/\1/')"
  status="$(echo "$line" | sed -E 's/.*\) - (.*)$/\1/')"
  append "| $platform | $version | $status |"
done

section "可用 iPhone 模拟器"
append '| 设备名称 | 系统版本 | 状态 |'
append '| --- | --- | --- |'
xcrun simctl list devices available 2>/dev/null | grep -E 'iPhone|iPad|Apple Watch' | sed -E 's/^    //' | while IFS= read -r line; do
  name="$(echo "$line" | sed -E 's/ \([A-F0-9-]+\).*//')"
  os="$(echo "$line" | sed -E 's/.*\(([0-9.]+)\).*/\1/')"
  append "| $name | $os | available |"
done

append ""
append "---"
append "本环境变量未输出任何 Secret、Token 或完整系统配置，符合公开仓库安全要求。"

echo "已生成 $OUT"
