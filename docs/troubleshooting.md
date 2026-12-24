# 故障排查

## 1. 模拟器测试在 15 分钟上限处超时

默认使用标准免费 `macos-26-intel` Runner（4 核 / 14 GB 内存）。实测对比（均以 `xcodebuild` stderr 墙钟时间戳为准）：

- **提前手动 `simctl boot`**：模拟器冷启动与 `xcodebuild` 编译并发争抢 CPU/IO，`xcodebuild test` 光编译阶段就耗时 **8~10.5 分钟**，总脚本耗时 12.5 分钟以上，在 `full-test.yml` 中触发 15 分钟超时（Run `51551212479`，`cancelled`）。
- **不提前手动 `simctl boot`**：由 `xcodebuild test` 先全力编译（约 30 秒）再串行启动模拟器并安装测试，整个 `test` 实测约 **7 分 38 秒**（`build-ios.yml` Run `51547539041`）。

因此 `Scripts/simulator-test.sh` 不在测试前手动 `boot`，并加上 `-parallel-testing-enabled NO` 避免克隆模拟器、`NSUnbufferedIO=YES` 保证日志实时输出。若仍偶发超时，可重跑 `simulator-test.yml`，或通过仓库变量 `ADP_MACOS_RUNNER` 切换为 `macos-26`（arm64，3 核 / 7 GB，同样是标准免费 Runner）。

**注意：测试结束后模拟器会被关闭。** 实测（Run `51562249872` / `51562258071`，提交 `cdff8de`）确认 `xcodebuild test` 通过后会把**它自己启动的**模拟器自动关机；如果脚本随后直接执行 `simctl ui` / `simctl install`，会报 `SimError code=405: Unable to lookup in current state: Shutdown`（退出码 149）。因此脚本在测试通过后先重新 `simctl boot`，并用有上限（150 秒）的状态轮询确认进入 `Booted` 再截图。

## 2. `simctl bootstatus -b` 与管道缓冲陷阱

- `xcrun simctl bootstatus -b` 在免费 Intel Runner 上可能阻塞超过 6 分钟，禁止使用。
- `xcodebuild ... | tee log` 必须配合 `set -o pipefail`（否则 `xcodebuild` 失败会被 `tee` 的退出码 0 掩盖），并建议设置 `NSUnbufferedIO=YES`，否则 stdout 被块缓冲，GitHub 日志会出现数分钟“无输出”的假象。分析真实耗时应优先看 stderr（如 `appintentsmetadataprocessor`、`xcodebuild[...]`）的时间戳。

## 3. XcodeGen 安装失败

脚本优先下载 XcodeGen 2.49.1 官方预编译 `xcodegen.artifactbundle.zip` 到 `${RUNNER_TEMP}/adp-tools`，无需 Homebrew 源码编译（10+ 分钟）。若网络临时异常，可重跑工作流。

## 4. macOS 未公证应用被 Gatekeeper 拦截

这是预期行为。不要使用 `spctl --master-disable` 等关闭安全机制的做法。本地开发可通过「系统设置 → 隐私与安全性 → 仍要打开」手动放行；正式分发需要加入 Apple Developer Program 并使用 Developer ID 公证。

## 5. iOS 模拟器 .app 无法安装到 iPhone

模拟器产物是 x86_64/arm64 模拟器架构且未签名，不能安装到实体 iPhone。请使用 `release-ios-testflight.yml` 构建签名 IPA。

## 6. WatchConnectivity 在模拟器上不生效

Apple 官方文档声明 Simulator 不支持 `transferUserInfo`。同步功能需在配对的真机 iPhone + Apple Watch 上验证。

## 7. 签名命令报 `No signing certificate found`

说明 Secrets 未配置或证书/Profile 与 `APPLE_TEAM_ID` 不匹配。请按 `docs/device-distribution-guide.md` 逐项核对。
