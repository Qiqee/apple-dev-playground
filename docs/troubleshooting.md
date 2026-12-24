# 故障排查

## 1. 模拟器测试在 15 分钟上限处超时

默认使用标准免费 `macos-26-intel` Runner（4 核 / 14 GB 内存）。实测对比（均以 `xcodebuild` stderr 墙钟时间戳为准）：

- **提前手动 `simctl boot`**：模拟器冷启动与 `xcodebuild` 编译并发争抢 CPU/IO，`xcodebuild test` 光编译阶段就耗时 **8~10.5 分钟**，总脚本耗时 12.5 分钟以上，在 `full-test.yml` 中触发 15 分钟超时（Run `51551212479`，`cancelled`）。
- **不提前手动 `simctl boot`**：由 `xcodebuild test` 先全力编译（约 30 秒）再串行启动模拟器并安装测试，整个 `test` 实测约 **7 分 38 秒**（`build-ios.yml` Run `51547539041`）。

因此 `Scripts/simulator-test.sh` 不在测试前手动 `boot`，并加上 `-parallel-testing-enabled NO` 避免克隆模拟器、`NSUnbufferedIO=YES` 保证日志实时输出。若仍偶发超时，可重跑 `simulator-test.yml`，或通过仓库变量 `ADP_MACOS_RUNNER` 切换为 `macos-26`（arm64，3 核 / 7 GB，同样是标准免费 Runner）。

**注意：测试结束后模拟器会被关闭，且同一 Job 内「测试 + 重开机截图」极易超过 15 分钟。**

- 实测（Run `51562249872` / `51562258071`，提交 `cdff8de`）确认 `xcodebuild test` 通过后会把**它自己启动的**模拟器自动关机；直接执行 `simctl ui` / `simctl install` 会报 `SimError code=405: Unable to lookup in current state: Shutdown`（退出码 149）。
- 补上「测试后重新 `boot`」后（提交 `e8c43ef`），Run `51566887904`（`simulator-test.yml`）与 `51566895885`（`full-test.yml`）里 `xcodebuild test` 均在 646–766 秒全绿、重开机约 20 秒进入 `Booted`，但 `Booted` 只代表内核启动完成，SpringBoard / installd 尚未就绪，随后的 `install`/`launch` 又阻塞 176–196 秒，叠加后仍撞上 15 分钟 Job 上限被取消。
- 当时的第 3 次修复方案（提交 `62180dd`，现已成为历史方案）：把 `simulator-test.yml` 与 `full-test.yml` 的模拟器环节拆成两个**并行独立 Job**（各自在独立的云端 Mac VM 上运行、各自拥有独立的 15 分钟超时预算，互不抢占 CPU）：
  - `simulator-uitest`（`Scripts/simulator-test.sh`）：只跑 `xcodebuild test`（780 秒硬超时保护）并导出 XCUITest 附件（30 秒硬超时），产物为 `uitest-screenshots` 和 `simulator-test-results`。
  - `simulator-screenshots`（`Scripts/simulator-screenshots.sh`）：只做 `xcodebuild build`（约 1~2 分钟）再启动模拟器，先用带超时的 `simctl ui` 探测确认 SpringBoard 真正可响应，再 `install` / `launch` / 深浅色截图；每条 `simctl` 命令都经过 `Scripts/common.sh` 的 `run_with_timeout` 强制超时与有界重试，产物为 `simulator-screenshots`。
- **第 3 次修复实测结果（提交 `62180dd`，已用满 3 次重试上限并停止重跑）**：
  - ✅ 测试 Job（`simulator-uitest`）在两个 Run 中均 `success`：Run `51574017039` Job 752 秒（test 694 秒）、Run `51574025596` Job 731 秒（test 647 秒），3/3 单测 + 2/2 XCUITest 全过，`uitest-screenshots` 4 张附件导出完整。
  - ❌ 独立截图 Job（`simulator-screenshots`）在两个 Run 中均 `failure`（Job 496s / 508s）：`build` 仅 45~69 秒、内核进入 `Booted` 后界面探测也在 111~130 秒通过，但随后的 `simctl install` 连续 3 次超过 60 秒未返回。原因分析：`run_with_timeout` 在 60 秒时 SIGKILL 的是客户端 `simctl` 进程，模拟器内部的 `installd` / `MobileInstallation` 事务并不会因此回滚，仍在后台占用安装锁，导致第 2、3 次重试继续排队卡死（注：installd 事务锁残留属基于现象的原因推断，未单独做对照实验复证）。脚本最终按预期主动以退出码 1 收尾（未触发 15 分钟强杀 `cancelled`）。因已达当时最大重试 3 次纪律，保留现状如实汇报；历史已通过截图见 Run `51551191033`（✅）与 Run `51566895885`（⚠️ 被取消前已上传截图）。

### 方向 A 修复（用户新一轮授权：最多 2 轮 CI 验证，不依赖独立 `simctl install`）

用户在阅读最终报告后明确授权开启新一轮截图修复（上限 2 轮 CI 验证），优先方向 A：使用已稳定验证通过的 XCUITest 完成全部截图，不再依赖不稳定的独立 `simctl install` 截图 Job 作为必需验收项。

- **工作流调整**：`simulator-test.yml` 移除 `simulator-screenshots` Job，只保留 1 个 `simulator-uitest` Job；`full-test.yml` 移除 `simulator-screenshots` Job，变为 `environment` + 4 个并行 Job（`macos`、`ios`、`simulator-uitest`、`watchos`）。**未删除** `Scripts/simulator-screenshots.sh` 文件本身（遵守「删除已有文件需先征得同意」约束），仅不再被工作流调用。
- **深浅色切换 API 核查结论**：
  - `XCUIDevice.shared.appearance` 虽然是官方 API（WWDC25 Session 344 亦演示 `XCUIDevice.shared.appearance = .light`），但 Apple Developer Forums（Simulator / XCTest 标签）有开发者反馈：在部分新版 iOS 模拟器上通过命令行 `xcodebuild test` 执行时，`XCUIDevice.shared.appearance = .dark` 会被**静默忽略**（Xcode GUI Product > Test 有效，命令行下 App 仍是浅色，不报错也不警告）。且它修改的是整台模拟器全局状态。
  - 因此方向 A 采用 SwiftUI 官方 **`preferredColorScheme(_:)`**（iOS 13+）：仅当启动参数显式包含 `-ui-testing-color-scheme light|dark` 时才设置非 nil 值，正式运行恒为 `nil`（跟随系统）。`ContentView` 的 `.sheet` 内 `AboutView` 同步 `.preferredColorScheme(colorScheme)`，避免弹窗不继承窗口外观覆盖。
  - **防伪造硬断言**：XCUITest 每张截图在 `CGContext` RGBA8 位图中每 16 像素采样一次计算 0~1 平均亮度：浅色必须 `> 0.6`、深色必须 `< 0.35`，否则直接 `XCTAssert` 失败（失败前已挂载截图附件供下载核对）；同时输出 `SCREENSHOT_LUMINANCE <name> = <value>` 日志和 `<name>-luminance` 文本附件。测试参数中原来误写的 `"- ui-testing"`（带空格）已修正为 `"-ui-testing"`，`settings.exists` 由可跳过的 `if` 收紧为 `XCTAssertTrue` 并断言「应用信息」文本出现。
- **本轮 CI 实测结果**：待 CI 运行完成后如实填写（未出结果前不预填成功）。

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
