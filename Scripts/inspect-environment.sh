#!/usr/bin/env bash
# 采集云端 Mac 非敏感环境信息；任何单项探测失败或超时都不应中断或无限阻塞报告生成。
# 注意：不 source common.sh（避免其 set -e 让单项探测失败中止整份报告）。
set -uo pipefail

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ENV_HINTS=1

START_TS="$(date +%s)"
# 全局探测时间预算 210 秒：一旦超过预算立即停止发起新的外部探测，直接写出已收集到的部分报告。
GLOBAL_DEADLINE=$(( START_TS + 210 ))

OUT="${1:-environment-report.md}"

append() { printf '%s\n' "$1" >> "$OUT"; }
section() { append ""; append "## $1"; append ""; }
kv() { append "- **$1**: $2"; }
safe() { local v="${1:-}"; if [[ -z "$v" ]]; then echo "(未获取到)"; else echo "$v"; fi; }

# 带单命令超时与全局预算的外部命令执行器（使用独立进程组，超时整组 SIGKILL）
run_to() {
  local limit="$1"
  shift
  local now remaining
  now="$(date +%s)"
  remaining=$(( GLOBAL_DEADLINE - now ))
  if [[ "$remaining" -le 2 ]]; then
    return 0
  fi
  if [[ "$limit" -gt "$remaining" ]]; then
    limit="$remaining"
  fi
  python3 - "$limit" "$@" <<'PY' 2>/dev/null || true
import os, signal, subprocess, sys

limit = float(sys.argv[1])
cmd = sys.argv[2:]
proc = None
try:
    proc = subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    out, _ = proc.communicate(timeout=limit)
    sys.stdout.buffer.write(out)
except subprocess.TimeoutExpired:
    if proc is not None:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except Exception:
            pass
        try:
            proc.kill()
        except Exception:
            pass
except Exception:
    pass
PY
}

run() { run_to 20 "$@"; }

{
  append "# GitHub Actions 云端 Mac 环境报告"
  append ""
  append "> 由 \`Scripts/inspect-environment.sh\` 自动采集，仅包含非敏感硬件与工具链信息（每条探测均带超时保护）。"
  append ""
  kv "采集时间 (UTC)" "$(run_to 5 date -u '+%Y-%m-%d %H:%M:%S UTC')"
  kv "Runner 名称" "$(safe "${RUNNER_NAME:-}")"
  kv "Runner 架构" "$(run_to 5 uname -m)"
  kv "Runner 环境" "$(safe "${RUNNER_ENVIRONMENT:-}")"
} > "$OUT"

section "macOS 系统"
kv "系统版本" "$(run_to 5 sw_vers -productVersion)"
kv "构建版本" "$(run_to 5 sw_vers -buildVersion)"
kv "产品名称" "$(run_to 5 sw_vers -productName)"
kv "内核信息" "$(run_to 5 uname -srm)"

section "CPU 与内存"
kv "CPU 型号" "$(run_to 5 sysctl -n machdep.cpu.brand_string)"
kv "CPU 架构" "$(run_to 5 uname -m)"
kv "物理核心数" "$(run_to 5 sysctl -n hw.physicalcpu)"
kv "逻辑核心数" "$(run_to 5 sysctl -n hw.ncpu)"
MEM_BYTES="$(run_to 5 sysctl -n hw.memsize)"
if [[ "$MEM_BYTES" =~ ^[0-9]+$ ]]; then
  kv "内存容量" "$(( MEM_BYTES / 1024 / 1024 / 1024 )) GB"
else
  kv "内存容量" "(未获取到)"
fi

section "磁盘"
DF_OUT="$(run_to 5 df -h /)"
IFS='|' read -r DF_SIZE DF_USED DF_AVAIL DF_CAP <<< "$(printf '%s\n' "$DF_OUT" | awk 'NR==2 {printf "%s|%s|%s|%s", $2, $3, $4, $5}')"
kv "总容量" "$(safe "${DF_SIZE:-}")"
kv "已用" "$(safe "${DF_USED:-}")"
kv "可用" "$(safe "${DF_AVAIL:-}")"
kv "使用率" "$(safe "${DF_CAP:-}")"

section "Xcode / Swift / 工具链"
kv "Xcode 版本" "$(safe "$(run_to 15 xcodebuild -version | tr '\n' ' ' | sed 's/ *$//')")"
kv "Swift 版本" "$(safe "$(run_to 20 swift --version | head -n 1)")"
kv "默认 SDK (macOS)" "$(safe "$(run_to 15 xcrun --show-sdk-path --sdk macosx)")"
kv "默认 SDK (iOS Simulator)" "$(safe "$(run_to 15 xcrun --show-sdk-path --sdk iphonesimulator)")"
kv "默认 SDK (watchOS Simulator)" "$(safe "$(run_to 15 xcrun --show-sdk-path --sdk watchsimulator)")"
kv "Homebrew 版本" "$(safe "$(run_to 15 brew --version | head -n 1)")"
kv "Git 版本" "$(safe "$(run_to 5 git --version)")"
kv "XcodeGen 版本" "$(if command -v xcodegen >/dev/null 2>&1; then safe "$(run_to 10 xcodegen --version)"; else echo '未安装（构建时自动安装）'; fi)"

section "已安装 SDK"
append '| SDK 名称 | 路径 |'
append '| --- | --- |'
SDKS_RAW="$(run_to 30 xcodebuild -showsdks)"
SDK_LIST="$(printf '%s\n' "$SDKS_RAW" | python3 -c '
import re, sys
text = sys.stdin.read()
found = sorted(set(re.findall(r"(?:macosx|iphoneos|iphonesimulator|watchos|watchsimulator|xros|xrsimulator|driverkit)\d+\.\d+", text)))
print("\n".join(found))
' 2>/dev/null || true)"
if [[ -n "$SDK_LIST" ]]; then
  while IFS= read -r sdk; do
    [[ -z "$sdk" ]] && continue
    append "| \`$sdk\` | $(safe "$(run_to 10 xcrun --show-sdk-path --sdk "$sdk")") |"
  done <<< "$SDK_LIST"
else
  append "| (未获取到) | (未获取到) |"
fi

section "已安装 Simulator Runtime"
append '| 平台 | 版本 | 状态 |'
append '| --- | --- | --- |'
RUNTIMES_JSON="$(run_to 30 xcrun simctl list runtimes -j)"
if [[ -n "$RUNTIMES_JSON" ]] && command -v python3 >/dev/null 2>&1; then
  RUNTIME_ROWS="$(printf '%s' "$RUNTIMES_JSON" | python3 -c '
import json,sys
try:
    d=json.load(sys.stdin)
    for r in d.get("runtimes",[]):
        ident=r.get("identifier","")
        plat=ident.split("SimRuntime.")[-1]
        name=plat.split("-")[0]
        ver=r.get("version","")
        st="available" if r.get("isAvailable") else "unavailable"
        print(f"| {name} | {ver} | {st} |")
except Exception:
    pass
' 2>/dev/null || true)"
  if [[ -n "$RUNTIME_ROWS" ]]; then append "$RUNTIME_ROWS"; else append "| (未获取到) | (未获取到) | (未获取到) |"; fi
else
  append "| (未获取到) | (未获取到) | (未获取到) |"
fi

section "可用 iPhone / iPad / Apple Watch 模拟器"
append '| 设备名称 | 系统版本 | 状态 |'
append '| --- | --- | --- |'
DEVICES_JSON="$(run_to 40 xcrun simctl list devices available -j)"
if [[ -n "$DEVICES_JSON" ]] && command -v python3 >/dev/null 2>&1; then
  DEVICE_ROWS="$(printf '%s' "$DEVICES_JSON" | python3 -c '
import json,sys
try:
    d=json.load(sys.stdin)
    seen=set()
    for rt, devs in d.get("devices",{}).items():
        if "SimRuntime.iOS-" not in rt and "SimRuntime.watchOS-" not in rt:
            continue
        parts=rt.split("SimRuntime.")[-1].split("-")
        plat=parts[0]
        ver=".".join(parts[1:])
        label=f"{plat} {ver}"
        for dev in devs:
            if not dev.get("isAvailable"): continue
            name=dev.get("name","")
            if not any(k in name for k in ("iPhone ","iPad","Apple Watch")): continue
            key=(name,label)
            if key in seen: continue
            seen.add(key)
            print(f"| {name} | {label} | available |")
except Exception:
    pass
' 2>/dev/null || true)"
  if [[ -n "$DEVICE_ROWS" ]]; then append "$DEVICE_ROWS"; else append "| (未获取到) | (未获取到) | (未获取到) |"; fi
else
  append "| (未获取到) | (未获取到) | (未获取到) |"
fi

append ""
append "---"
append "本报告未输出任何 Secret、Token 或完整系统配置，符合公开仓库安全要求。"

echo "已生成 $OUT（总耗时 $(($(date +%s) - START_TS)) 秒）"
