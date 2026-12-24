# 故障排查

## 1. 模拟器启动超时

默认使用标准免费 `macos-26-intel` Runner（4 核 / 14 GB 内存），首次启动模拟器可能较慢。脚本动态选择可用 iPhone 模拟器 UDID 并调用 `simctl boot`，再由 `xcodebuild test` 等待就绪。若仍超时，可重跑 `simulator-test.yml`，或通过仓库变量 `ADP_MACOS_RUNNER` 切换为 `macos-26`（arm64，3 核 / 7 GB，同样是标准免费 Runner）。

## 2. 模拟器启动超时（bootstatus 阻塞）

`xcrun simctl bootstatus -b` 在免费 Intel Runner 上可能等待超过 6 分钟，导致 15 分钟 Job 超时。现已改为 `xcrun simctl boot` + `xcodebuild test` 自动等待设备就绪，避免阻塞。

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
