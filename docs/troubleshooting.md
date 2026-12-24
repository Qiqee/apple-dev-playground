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

- **第 1 轮工作流调整**：`simulator-test.yml` 移除 `simulator-screenshots` Job，只保留 1 个 `simulator-uitest` Job；`full-test.yml` 移除 `simulator-screenshots` Job，变为 `environment` + 4 个并行 Job（`macos`、`ios`、`simulator-uitest`、`watchos`）。**未删除** `Scripts/simulator-screenshots.sh` 文件本身（遵守「删除已有文件需先征得同意」约束），仅不再被工作流调用。（第 2 轮进一步把 XCUITest 拆为 `core` 与 `appearance` 两个并行 Job，见下文。）
- **深浅色切换 API 核查结论**：
  - `XCUIDevice.shared.appearance` 虽然是官方 API（WWDC25 Session 344 亦演示 `XCUIDevice.shared.appearance = .light`），但 Apple Developer Forums（Simulator / XCTest 标签）有开发者反馈：在部分新版 iOS 模拟器上通过命令行 `xcodebuild test` 执行时，`XCUIDevice.shared.appearance = .dark` 会被**静默忽略**（Xcode GUI Product > Test 有效，命令行下 App 仍是浅色，不报错也不警告）。且它修改的是整台模拟器全局状态。
  - 因此方向 A 采用 SwiftUI 官方 **`preferredColorScheme(_:)`**（iOS 13+）：仅当启动参数显式包含 `-ui-testing-color-scheme light|dark` 时才设置非 nil 值，正式运行恒为 `nil`（跟随系统）。`ContentView` 的 `.sheet` 内 `AboutView` 同步 `.preferredColorScheme(colorScheme)`，避免弹窗不继承窗口外观覆盖。
  - **防伪造硬断言**：XCUITest 每张截图在 `CGContext` RGBA8 位图中每 16 像素采样一次计算 0~1 平均亮度：浅色必须 `> 0.6`、深色必须 `< 0.35`，否则直接 `XCTAssert` 失败（失败前已挂载截图附件供下载核对）；同时输出 `SCREENSHOT_LUMINANCE <name> = <value>` 日志和 `<name>-luminance` 文本附件。测试参数中原来误写的 `"- ui-testing"`（带空格）已修正为 `"-ui-testing"`，`settings.exists` 由可跳过的 `if` 收紧为 `XCTAssertTrue` 并断言「应用信息」文本出现。
- **第 1 轮 CI 实测结果（提交 `ed299c4`，已用 1/2 轮额度）**：
  - **`simulator-test.yml` → [Run 51582717386](https://github.com/Qiqee/apple-dev-playground/actions/runs/51582717386)，结论 `failure`**（墙钟 `12:14:04Z`–`12:28:28Z` 共 14 分 24 秒；Job `159428506928` 耗时 839 秒；测试步骤 `12:14:37Z`–`12:28:09Z` 共 812 秒，退出码 `124`）。
    - **测试与深浅色方案本身全部实测通过**：日志核实 `CounterStoreiOSTests` 3/3 passed（0.009s），`testCounterFlowWithScreenshots` passed（42.227s）、`testLightAndDarkAppearanceScreenshots` passed（104.377s）、`testNavigationToAbout` passed（69.095s），合计 3/3 单测 + 3/3 XCUITest 0 failures。6 个 `SCREENSHOT_LUMINANCE` 实测值为：`01-initial-light = 0.9487`、`02-after-increment = 0.9491`、`03-after-reset = 0.9487`、`04-settings-sheet = 0.9419`、`05-light-mode-xcuitest = 0.9487`、`06-dark-mode-xcuitest = 0.0840`。深色 `0.0840` 远低于 `< 0.35` 阈值，证明 SwiftUI `preferredColorScheme` + 测试启动参数方案在命令行 `xcodebuild test` 下确实切出了深色外观（像素断言与后来人工目验抢救出的深色 PNG 一致）。
    - **超时的精确时间线**：`xcodebuild` 约于 `12:14:46.55`（脚本内 `T_START` 后约 9 秒）启动；首个单测 `12:22:58` 开始，即**编译 + 模拟器冷启动 + 安装 + 前置准备约 491.5 秒**；单测与 UI 测试间调度间隔约 50 秒；UI 测试 `12:23:48.256`–`12:27:23.963` 共 215.7 秒；测试观察器 `IDETestOperationsObserverDebug` 在 `12:27:25.547` 报告 `673.841 elapsed -- Testing started completed.`（距脚本 `T_START` 约 759 秒）。对照历史 `62180dd`（Job `159399436463`）日志，观察器报完成到 `xcodebuild` 打印 `** TEST SUCCEEDED **` 还需要约 **20.3 秒**（当时 `11:31:05.25` → `11:31:25.57`），之后再花约 12 秒收尾导出结果包。因此本轮 `xcodebuild` 预计约在 `12:27:45`–`12:27:46` 打印成功标志，而脚本内 `run_with_timeout 780` 恰在约 `12:27:47` 触发超时 SIGKILL 杀掉整个进程组——**差约 1~2 秒就能看到 `** TEST SUCCEEDED **`**，结果包未来得及完整收尾。
    - **为什么附件完全没导出（`tee` 管道悬挂 + `pipefail`）**：原命令为 `run_with_timeout 780 xcodebuild ... 2>&1 | tee "$LOG_DIR/simulator-test.log"`。`run_with_timeout` 超时只杀 `xcodebuild` 所在进程组，但 `tee` 等待的是管道 EOF；残留持有管道写端的子进程未立即退出，导致 `tee` 一直挂到 `12:28:09`（又拖了约 22 秒）才随步骤结束报错。由于 `set -euo pipefail` 下管道整体返回非零 `124`，脚本**立即中止**，后面的 `xcresulttool export attachments` 代码块根本没运行。最终 `uitest-screenshots` 上传步骤因 `if-no-files-found: warn` 只打出 `No files were found` 警告、未上传文件；`simulator-test-results` 上传了 45 个文件（zip 951746 字节，Artifact ID `17767398846`），内含 `.xcresult`。
    - **从 `.xcresult` 抢救截图**：在本地下载 `simulator-test-results` 后从结果包 `Data` 二进制块中按 PNG 签名提取出 **5 张完整 1260×2736 PNG**（4 张浅色 + 1 张深色，均已用 Read 工具肉眼核对内容正确，其中 `04-settings-sheet` 确为「应用信息」弹窗、深色图确为深色背景深色控件；另 1 张浅色图因强杀未写入数据块而缺失）。再次强调：**画面正确 ≠ 工作流绿勾**，第 1 轮工作流结论仍是 `failure`。
  - **`full-test.yml` → [Run 51582726699](https://github.com/Qiqee/apple-dev-playground/actions/runs/51582726699)，结论 `cancelled`**（墙钟 `12:14:07Z`–`12:34:14Z` 共 20 分 07 秒）。
    - `环境检测` Job `159428535367`（Runner `GitHub Actions 1000000067`，标签 `macos-26-intel`）：Step 1 `Set up job` 与 Step 2 `actions/checkout@v4` 均标记 `success`（`12:14:15Z`–`12:14:20Z`），Step 3 `Run bash Scripts/inspect-environment.sh environment-report.md` 自 `12:14:20Z` 起一直处于 `in_progress`。Job 注解原文为 `The job has exceeded the maximum execution time of 15m0s`，Runner 于 `12:34:13Z` 结束（Job 记录耗时正好 20m00s，说明超 15 分钟后 GitHub 后端调度回收也有额外延迟）。
    - 该 Job 的日志接口返回 HTTP 404 `BlobNotFound`（`gh run view --log` 也报 `log not found`），即没有步骤内实时日志落盘。因此严谨结论是：**卡在 `inspect-environment.sh` 内某条无超时保护的探测命令（如 `brew --version`、`xcodebuild -showsdks`、`xcrun simctl list ...`）或 Runner 系统调用阻塞上，因日志缺失无法精确定位到具体某一行**。
    - 下游 `watchos`（`159439431097`）、`simulator-uitest`（`159439431234`）、`macos`（`159439432131`）、`ios`（`159439432948`）4 个 Job 因 `needs: environment` 全部 `skipped`。
- **第 2 轮（最后一轮，2/2）修复对策**：
  1. **拆分 XCUITest 为两个并行 Job 分摊单 Job 耗时**（不改已通过验证的 Swift 源码和测试断言、不删任何测试）：`Scripts/simulator-test.sh core` 用 `-skip-testing:AppleDevPlaygroundiOSUITests/PlaygroundUITests/testLightAndDarkAppearanceScreenshots` 跑 3 单测 + 2 个原 UI 测试（预计比单 Job 少约 105 秒 UI 测试时间，脚本硬超时设 **750 秒**——高于预期的约 674 秒 `xcodebuild` 完成时间，又确保极端超时时在 900 秒 Job 强杀前留出导出与上传时间）；`Scripts/simulator-test.sh appearance` 用 `-only-testing:.../testLightAndDarkAppearanceScreenshots` 只跑深浅色双启动方法（预计约 620~680 秒完成 `xcodebuild`，脚本硬超时设 **735 秒**，给约 20 秒收尾 + 40 秒附件导出 + 上传留足预算，远低于 Job 900 秒上限）。参数格式 `TestTarget/TestClass/TestMethod` 已按 `man xcodebuild` 核对。
  2. **去掉 `| tee`，杜绝管道悬挂与提前中止**：改为 `run_with_timeout "$TIMEOUT_SEC" xcodebuild ... > "$TEST_LOG" 2>&1 || RC=$?`，随后 `cat "$TEST_LOG"`。`run_with_timeout` 只 `wait` 直接子进程 `xcodebuild`，文件描述符重定向不存在 `tee` 等管道 EOF 的问题。无论 `$RC` 是否为 0（测试失败或超时），只要 `.xcresult` 存在都先执行 `run_with_timeout 40 xcrun xcresulttool export attachments`，最后再 `exit "$RC"`（或测试集校验失败码），绝不掩盖失败。
  3. **防「0 测试假绿」硬校验**：`-only-testing:` / `-skip-testing:` 若目标名拼错，Xcode 会静默执行 0 个测试并返回 0。因此脚本在导出后用 Python 扫描日志，强制核对本模式应有的全部 `Test Case ... passed` 行均存在（`core` 模式还要求深浅色方法未启动），否则返回非零退出码。
  4. **工作流与产物命名（遵守 Artifact v4 不可变、不同 Job 不得同名约束）**：`simulator-test.yml` 含 `simulator-uitest` 与 `simulator-appearance` 两个并行 Job（2 个并发 macOS Job）；`full-test.yml` 含 `environment` + 5 个 `needs: environment` 的并行 Job（共 6 个 Job，`environment` 完成后峰值恰好 5 个并发 macOS Job，不超 Free 账户 5 并发上限）。产物分别为 `uitest-screenshots` / `simulator-test-results` 与 `uitest-appearance-screenshots` / `simulator-appearance-test-results`。CI 触发顺序改为先单独跑完 `simulator-test.yml`，再跑 `full-test.yml`，避免两个工作流叠加超出 5 并发导致排队。
  5. **修复 `inspect-environment.sh` 无限阻塞风险**：不 `source common.sh`（保持容错），设 `HOMEBREW_NO_AUTO_UPDATE=1`、`HOMEBREW_NO_ENV_HINTS=1`，新增 `run_to` 函数（Python `subprocess.Popen(..., start_new_session=True)` + `communicate(timeout=...)`，超时 `os.killpg` 杀整个进程组），所有外部探测命令统一走 `run_to` 并受全局 210 秒截止预算约束（预算耗尽即停止发起新探测，用已收集信息写完报告并退出 0），确保环境检测步骤在 15 分钟 Job 上限之前很久必然结束。
- **第 2 轮 CI 实测结果**：待第 2 轮 CI 运行完成后如实填写（未出结果前不预填成功；第 2 轮结束后不再触发任何第 3 轮 CI）。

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
