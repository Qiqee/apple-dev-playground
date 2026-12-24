# Apple Dev Playground · 零 Mac 苹果全平台 AI 自动化开发实验平台

用 **GitHub Actions 免费云端 Mac + Claude Code**，无需实体 Mac，即可开发、编译、测试 macOS / iOS / iPadOS / watchOS 原生应用，查看真实模拟器截图，并在配置开发者账号后自动签名上传 TestFlight 安装到自己的 iPhone、iPad 和 Apple Watch。

> **面向零基础开发者**：你只需用自然语言描述需求，AI Agent 会按 `AGENTS.md` 完成修改、提交、构建、看日志、修复和截图验证。
>
> **长期定位（PIOS 通用苹果技术实验室）**：本仓库同时作为未来 **PIOS（Personal Intelligence OS）** 的通用苹果技术实验室。PIOS 当前仍处于**产品规划阶段**，本仓库**不包含也不擅自开发 PIOS 正式业务功能或正式项目**。未来各能力的验证计划见 [PIOS 技术验证路线图](docs/pios-technology-validation-roadmap.md)（仅路线图，未实现 PoC）。

---

## 一、整体架构

```mermaid
flowchart LR
  You["你 (自然语言需求)"] --> Claude["Claude Code / AI Agent"]
  Claude --> Repo["GitHub 公开仓库<br/>project.yml + SwiftUI 源码"]
  Repo --> Actions["GitHub Actions<br/>macos-26-intel 标准免费 Runner<br/>(可由 ADP_MACOS_RUNNER 指定其他标准免费 Runner)"]
  Actions --> XcodeGen["XcodeGen 生成 .xcodeproj"]
  XcodeGen --> Build["xcodebuild 四平台编译"]
  Build --> Sim["xcrun simctl + XCUITest<br/>安装 / 点击 / 截图"]
  Sim --> Artifacts["Artifacts<br/>.app / .dmg / 截图 / 日志"]
  Artifacts --> Claude
  Build --> Release["可选：Release 签名<br/>TestFlight / Ad Hoc"]
  Release --> Devices["iPhone / iPad / Apple Watch"]
```

## 二、GitHub Actions 免费使用条件

| 项目 | 说明 |
| --- | --- |
| Runner 标签 | 默认 `macos-26-intel`（标准 Intel x64 / 4 核 / 14 GB 内存，实测磁盘 325 Gi 总量、约 132 Gi 可用，排队更快）；可通过仓库变量 `ADP_MACOS_RUNNER` 切换为 `macos-26`（arm64）等其他**标准免费** Runner |
| 费用 | **公开仓库**使用标准 GitHub Hosted Runner 免费且不限分钟数 |
| 并发上限 | Free 账户最多 5 个并发 macOS Job |
| 禁止 | `-large` / `-xlarge` 等 Larger Runner、付费 Runner、绑定付款方式 |
| 默认触发 | 全部 `workflow_dispatch` 手动触发，每个 Job `timeout-minutes: 15` |
| Artifact | 默认保存 3 天 |
| 官方依据 | [GitHub-hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)、[actions/runner-images](https://github.com/actions/runner-images) |

> 云端 Mac 的 Xcode 与 SDK 版本由 `inspect-macos.yml` 实测生成 `environment-report.md`，不依赖记忆假设。

## 三、工作流一览

| 工作流 | 用途 | 需要付费账号 |
| --- | --- | --- |
| `inspect-macos.yml` | 采集真实云端 Mac 硬件与工具链报告 | 否 |
| `build-macos.yml` | 编译 macOS SwiftUI 应用、生成 .app / zip / dmg、单元测试 | 否 |
| `build-ios.yml` | 编译 iOS / iPadOS 模拟器应用与单元测试 | 否 |
| `build-watchos.yml` | 编译 watchOS 模拟器应用 | 否 |
| `simulator-test.yml` | 2 个并行 XCUITest Job（均不用独立 `simctl install`）：① `单元测试与核心交互截图` 跑 3 个 iOS 单测 + 点击/重置/设置与导航 2 个 XCUITest，产出 `uitest-screenshots` 与 `simulator-test-results`；② `深浅色截图专项 XCUITest` 用 SwiftUI `preferredColorScheme`（仅测试启动参数生效）采集浅色与深色截图（附像素平均亮度断言），产出 `uitest-appearance-screenshots` 与 `simulator-appearance-test-results` | 否 |
| `full-test.yml` | 一键执行全平台验证（1 个 `环境检测` Job + 5 个 `needs: environment` 并行 Job：`macOS 构建与单元测试`、`iOS / iPadOS 构建`、`iPhone 单元测试与交互截图`、`iPhone 深浅色截图 XCUITest`、`watchOS 构建`；共 6 个 Job，峰值 5 个并发 macOS Job，不超免费上限） | 否 |
| `release-ios-testflight.yml` | 真机 Release 签名、TestFlight 上传 / Ad Hoc 导出 | **是** |

## 四、网页端启动工作流

1. 打开仓库 → **Actions** 标签
2. 左侧选择工作流（例如 `实验五 · 全平台一键验证`）
3. 点击右侧 **Run workflow** → 选择 `main` → 再点 **Run workflow**

## 五、命令行启动（GitHub CLI）

```bash
gh workflow list
gh workflow run inspect-macos.yml
gh workflow run build-macos.yml
gh workflow run build-ios.yml
gh workflow run build-watchos.yml
gh workflow run simulator-test.yml
gh workflow run full-test.yml
gh run list
gh run watch RUN_ID
gh run view RUN_ID --log-failed
gh run download RUN_ID
```

## 六、查看实时日志与下载产物

- **实时日志**：Actions → 点击某次 Run → 点击 Job → 展开步骤即可实时查看。
- **下载 macOS 应用**：在该 Run 页面底部 **Artifacts → `macos-app-and-installer`**，解压 `AppleDevPlayground-macOS.zip` 得到 `Apple Dev Playground.app`，或下载未公证的 `.dmg`。
  - 未签名/未公证应用受 Gatekeeper 限制，首次打开需手动在「系统设置 → 隐私与安全性」放行。**不要关闭系统安全保护机制**；正式分发请加入 Apple Developer Program 并公证。
- **下载 iOS 模拟器应用**：Artifacts → `ios-simulator-app`。注意这是模拟器 `.app`，**不能安装到实体 iPhone**。
- **下载 watchOS 模拟器应用**：Artifacts → `watchos-simulator-app`（`build-watchos.yml`）。
- **查看模拟器截图（当前版本）**：完整 6 张截图拆在两个并行 Job 的 Artifact 中（`simulator-test.yml` 和 `full-test.yml` 产物名相同）：
  - **`uitest-screenshots`**（来自核心交互 Job）：4 张交互 PNG（`01-initial-light`、`02-after-increment`、`03-after-reset`、`04-settings-sheet`）+ 对应 4 个 `-luminance` 亮度文本附件；测试日志与 `.xcresult` 在同 Run 的 `simulator-test-results`。
  - **`uitest-appearance-screenshots`**（来自深浅色专项 Job）：2 张深浅色 PNG（`05-light-mode-xcuitest`、`06-dark-mode-xcuitest`）+ 对应 2 个 `-luminance` 亮度文本附件；测试日志与 `.xcresult` 在同 Run 的 `simulator-appearance-test-results`。
  - 导出的 PNG 文件名是 UUID，可读名称请打开各自目录里的 `manifest.json`，查看每项的 `suggestedHumanReadableName` 与 `exportedFileName` 对应关系。
  - 深浅色截图在测试代码里带有真实像素平均亮度断言（浅色 `> 0.6`、深色 `< 0.35`），不通过会直接判测试失败，不会把浅色截图改名冒充深色。
  - 为什么拆成两个 Job：第 1 轮实测 3 个 XCUITest 方法在一个 Job 内串行跑完后，`xcodebuild` 收尾阶段超过脚本内 780 秒超时线被强杀，导致附件未导出。拆成 `core` 与 `appearance` 两个并行 Job（各自独立云端 Mac VM、各自 15 分钟预算）后，测试用例与断言一个不少，只分摊到两台机器并行执行。
  - **`simulator-screenshots` 仅存在于历史 Run**（旧版独立 `simctl install` 截图 Job）。当前版本已从必需验收链中移除该 Job，`Scripts/simulator-screenshots.sh` 文件保留备查但不再被工作流调用。
- **不同工作流的产物名差异（避免按错名字下载）**：
  - `full-test.yml`：`environment-report`、`macos-build`（macOS `.zip`/`.dmg` 与日志）、`ios-build`（iOS 模拟器 `.zip` 与日志）、`watchos-build`（watchOS 模拟器 `.zip` 与日志）、`uitest-screenshots`、`uitest-appearance-screenshots`、`simulator-test-results` 与 `simulator-appearance-test-results`（各自的 `logs` 目录与 `TestResults.xcresult`）。
  - 单独运行各构建工作流：`build-macos.yml` 上传 `macos-app-and-installer` 与 `macos-logs`；`build-ios.yml` 上传 `ios-simulator-app`（只跑 `clean build` 打 zip）与 `ios-logs-and-tests`（`build-ios.yml` 额外跑的 `xcodebuild test` 报告在 `logs/iOSTests.xcresult`）；`build-watchos.yml` 上传 `watchos-simulator-app` 与 `watchos-logs`。

## 七、修改应用源代码

| 想改什么 | 改哪个文件 |
| --- | --- |
| 共享计数逻辑 | `Sources/Shared/CounterStore.swift` |
| iPhone / iPad 界面 | `Sources/iOS/AppleDevPlaygroundiOSApp.swift` |
| Mac 界面 | `Sources/macOS/AppleDevPlaygroundMacApp.swift` |
| Apple Watch 界面 | `Sources/watchOS/AppleDevPlaygroundWatchApp.swift` |
| 版本号 / Bundle ID / 部署目标 | `project.yml` |

改完后提交推送，再运行 `full-test.yml` 验证。

## 八、让 Claude Code 自动开发新功能

在 Claude Code 中直接说：「给计数器的加 1 按钮加一个长按连续递增效果，然后跑 CI 看截图」。Claude Code 会读取 `CLAUDE.md` 和 `AGENTS.md`，完成修改、提交、触发工作流、分析失败日志（最多重试 3 次）、下载截图并汇报结果。

## 九、复制本仓库创建新项目

点击右上角 **Fork** 复制到你自己的账号（本仓库未开启 Template 开关；如需 **Use this template** 按钮，可在仓库 Settings → General 勾选 Template repository），然后全局替换 `project.yml` 中的 `bundleIdPrefix`、Target 名称与 `WKCompanionAppBundleIdentifier`，提交后运行 `full-test.yml`。

## 十、真机安装与 TestFlight 自动更新

完整配置步骤（证书、Provisioning Profile、App Store Connect API Key、受保护 Environment、TestFlight 与 Ad Hoc 安装）见 **[docs/device-distribution-guide.md](docs/device-distribution-guide.md)**。

简要说明：
1. 需要付费 Apple Developer Program（本项目不会自动购买）。
2. 所有签名材料只存于 GitHub Secrets / 受保护 Environment `apple-signing`，不进入公开仓库。
3. 仅 `main` 分支可手动触发发布，不受信任的 PR 无法访问签名凭据。
4. Build Number 自动递增，上传 TestFlight 后可开启自动更新。

## 十一、已知限制

- 模拟器构建的 `.app` 不能安装到实体 iPhone / iPad / Apple Watch。
- `WCSession.transferUserInfo` 不受 Simulator 支持，iPhone ↔ Watch 同步需在配对真机验证。
- 未公证的 macOS `.app` / `.dmg` 会触发 Gatekeeper 提示。
- Artifact 默认 3 天后过期，需长期保留请自行下载。
- 每次 Job 上限 15 分钟；首次下载 Simulator Runtime 可能超时，重跑即可（Runner 已预装常用 Runtime）。

## 十二、实际测试结果

> 以下结果均来自真实 GitHub Actions Run（2026-12-24，标准免费 `macos-26-intel` Runner）；标注「未验证」的项目未执行，绝不虚报。

### 实测云端 Mac 环境（`inspect-macos.yml` · [Run 51566903922](https://github.com/Qiqee/apple-dev-playground/actions/runs/51566903922)，早期另见 [Run 51542107982](https://github.com/Qiqee/apple-dev-playground/actions/runs/51542107982)）

| 项目 | 实测值 |
| --- | --- |
| 系统 | macOS 26.7.3 (25G342)，Darwin 25.6.0 x86_64 |
| CPU | Intel Core i7-8700B @ 3.20GHz，4 核 / 4 线程 |
| 内存 / 磁盘 | 14 GB 内存；325 Gi 总容量、132 Gi 可用 |
| Xcode / Swift | Xcode 26.6 (17F113)，Swift 6.3.3 (swift-driver 1.148.6) |
| SDK | MacOSX26.5 / iPhoneSimulator26.5 / WatchSimulator26.5 |
| 工具 | Homebrew 7.0.21，Git 2.55.0，XcodeGen 2.49.1（官方预编译包） |
| 预装模拟器 | iPhone 17 系列 / iPhone Air / 16e、iPad Pro M5、Apple Watch Series 11 / Ultra 3 / SE 3（Runtime：iOS 26.2/26.4.1/26.5、watchOS 26.2/26.4/26.5） |

### 工作流验证结论

| 工作流 | 状态 | 真实结果与 Run 链接 |
| --- | --- | --- |
| `inspect-macos.yml` | ✅ 已验证 | 生成 `environment-report.md` + Job Summary + Artifact；修复设备版本与 Runner 名称显示后再次验证通过：[Run 51566903922](https://github.com/Qiqee/apple-dev-playground/actions/runs/51566903922)（提交 `e8c43ef`，墙钟约 3 分 46 秒，含排队）；早期运行 [Run 51542107982](https://github.com/Qiqee/apple-dev-playground/actions/runs/51542107982)（约 1 分 39 秒） |
| `build-macos.yml` | ✅ 已验证 | `** BUILD SUCCEEDED **`，ad-hoc 签名，产出 `AppleDevPlayground-macOS.zip` 与 `.dmg`；4/4 `CounterStoreMacTests` 通过，[Run 51547532352](https://github.com/Qiqee/apple-dev-playground/actions/runs/51547532352)（约 1 分 36 秒） |
| `build-ios.yml` | ✅ 已验证 | `** BUILD SUCCEEDED **`，产出模拟器 `.app` Zip；3/3 单元测试 + 2/2 XCUITest 通过（`testCounterFlowWithScreenshots`、`testNavigationToAbout`，采集 4 张真实截图附件），[Run 51547539041](https://github.com/Qiqee/apple-dev-playground/actions/runs/51547539041)（约 9 分 38 秒） |
| `build-watchos.yml` | ✅ 已验证 | watchOS 模拟器 `.app` 构建成功并上传，[Run 51546517204](https://github.com/Qiqee/apple-dev-playground/actions/runs/51546517204)（约 1 分 52 秒） |
| `simulator-test.yml`（早期单 Job 脚本 `cb95094`） | ✅ 曾完整通过（非当前脚本） | `** TEST SUCCEEDED **`，3/3 单元测试 + 2/2 XCUITest 通过；真实采集 `01-simctl-initial.png`、`02-light-mode.png`、`03-dark-mode.png` 和 4 张 XCUITest 交互截图，[Run 51551191033](https://github.com/Qiqee/apple-dev-playground/actions/runs/51551191033)（墙钟 13 分 0 秒，测试前手动 `simctl boot` 的旧版单 Job 脚本） |
| `full-test.yml`（首次尝试） | ❌ 未通过 | [Run 51551212479](https://github.com/Qiqee/apple-dev-playground/actions/runs/51551212479) 结论为 `cancelled`：环境 / macOS / iOS / watchOS 4 个 Job 通过，模拟器 Job 因测试前手动 `simctl boot` 导致编译争用，超过 15 分钟超时取消 |
| `simulator-test.yml` / `full-test.yml`（移除测试前手动 boot 后） | ⚠️ 测试通过、截图步骤失败 | [Run 51562249872](https://github.com/Qiqee/apple-dev-playground/actions/runs/51562249872)（`xcodebuild test` 613 秒全绿）与 [Run 51562258071](https://github.com/Qiqee/apple-dev-playground/actions/runs/51562258071)（`xcodebuild test` 553 秒全绿，其余 4 个 Job 也全部成功）：均已消除超时；但 `xcodebuild test` 结束后会自动关闭它启动的模拟器，导致随后的截图命令报 `SimError 405 (Shutdown)`。已在后续提交补上测试后重新 `simctl boot` + 有界等待，复验结果见下一行 |
| `simulator-test.yml` / `full-test.yml`（测试后重开机方案，`e8c43ef`） | ⚠️ 测试与截图均已真实产出，但 Job 超 15 分钟被取消 | [Run 51566887904](https://github.com/Qiqee/apple-dev-playground/actions/runs/51566887904)（`cancelled`，墙钟约 17 分 53 秒）：`xcodebuild test` 766 秒全绿，重开机约 20 秒进入 `Booted`，但 SpringBoard/installd 未就绪导致后续 `simctl` 阻塞至超时；[Run 51566895885](https://github.com/Qiqee/apple-dev-playground/actions/runs/51566895885)（`cancelled`，墙钟约 22 分 23 秒）：`环境检测`、`macOS`、`iOS`、`watchOS` 4 个 Job 全部 `success`（其中 `iOS` 与 `watchOS` 验证了新的计数同步 Swift 代码编译通过）；模拟器 Job `xcodebuild test` 646 秒全绿、3 张 simctl 截图与 4 张 XCUITest 附件均已真实生成上传（已下载人工核对），但收尾前撞上 15 分钟上限。根因是「单次 test 10.8~12.8 分钟 + 测试后二次冷启动安装 3~5 分钟」串行叠加超过 900 秒。随后（第 3 次修复）改为拆分为两个并行独立 Job 并为每条 `simctl` 加硬超时，复验结果见后续最新记录 |
| `build-macos.yml`（pipefail 加固后） | ✅ 已验证 | 启用 `set -o pipefail` 后单元测试仍通过，[Run 51551942023](https://github.com/Qiqee/apple-dev-playground/actions/runs/51551942023)（墙钟约 3 分 22 秒） |
| `simulator-test.yml` / `full-test.yml`（当前 `main` 拆分方案 `62180dd`，第 3 次修复） | ⚠️ 部分通过（整 Run 结论 `failure`；已达 3 次重试上限，停止重跑） | 拆成两个独立并行 Job 后，**测试 Job 稳定通过**，**独立截图 Job 卡在 `simctl install`**：[Run 51574017039](https://github.com/Qiqee/apple-dev-playground/actions/runs/51574017039)（墙钟 12 分 43 秒）与 [Run 51574025596](https://github.com/Qiqee/apple-dev-playground/actions/runs/51574025596)（墙钟 14 分 50 秒）中，`单元测试与 XCUITest` Job 分别 **success**（752s / 731s，`xcodebuild test` 694s / 647s，3/3 单测 + 2/2 XCUITest 全过，4 张 `uitest-screenshots` 已下载人工核对）；`full-test` 其余 `环境检测`、`iOS`、`macOS`、`watchOS` 4 个 Job 也全部 **success**。但两个 `模拟器安装与深浅色截图` Job 均 **failure**（496s / 508s）：`xcodebuild build` 仅 45~69 秒成功，模拟器进入 `Booted` 且界面探测通过后，`simctl install` 连续 3 次超过 60 秒被 `run_with_timeout` 强杀（客户端被杀后服务端 `installd` 事务仍在执行/卡住，后续重试继续排队超时），脚本最终主动以退出码 1 结束而未被 15 分钟强杀。已按 `AGENTS.md`「最大重试 3 次」纪律停止重试，保留此真实状态。 |
| `simulator-test.yml` / `full-test.yml`（方向 A 第 1 轮，提交 `ed299c4`） | ❌ / ⚠️ 第 1 轮未通过（已用 1/2 轮额度；但全部测试与深浅色亮度断言本身已实测通过） | **① `simulator-test.yml` [Run 51582717386](https://github.com/Qiqee/apple-dev-playground/actions/runs/51582717386) 结论 `failure`**（墙钟 14 分 24 秒，Job `159428506928` 839 秒，步骤退出码 `124`）：日志核实 **3/3 单测 + 3/3 XCUITest 全部 passed（0 failures）**，`testCounterFlowWithScreenshots` 42.227s、`testLightAndDarkAppearanceScreenshots` 104.377s、`testNavigationToAbout` 69.095s；6 张截图实测平均亮度为 `0.9487`、`0.9491`、`0.9487`、`0.9419`、`0.9487`、`0.0840`（深色远低于 0.35 阈值，证明 `preferredColorScheme` 深浅色方案在命令行下真实有效）。**未通过的直接原因**：编译+模拟器启动安装花约 491 秒，测试观察器在脚本启动后约 759 秒结束，而 `xcodebuild` 打印 `** TEST SUCCEEDED **` 前还需约 20 秒收尾，撞上脚本内 `run_with_timeout 780` 硬超时，在打印成功标志前约 1~2 秒被强杀；叠加 `\| tee` 管道因子进程残留悬挂约 22 秒并在 `pipefail` 下中止脚本，导出附件代码未执行，故 `uitest-screenshots` Artifact 为空（仅有警告）。从 `simulator-test-results` 的 `.xcresult` 中本地抢救出 **5 张完整 1260×2736 PNG**（含深色图）并已逐张目验通过，第 6 张因强杀未写入。 **② `full-test.yml` [Run 51582726699](https://github.com/Qiqee/apple-dev-playground/actions/runs/51582726699) 结论 `cancelled`**（墙钟 20 分 07 秒）：`环境检测` Job `159428535367` 在 `12:14:20Z` 进入 `bash Scripts/inspect-environment.sh environment-report.md` 后一直未完成，被 GitHub 以注解 `The job has exceeded the maximum execution time of 15m0s` 强制取消（Runner 于 `12:34:13Z` 释放）；该 Job 日志 API 返回 HTTP 404 `BlobNotFound`（无日志 Blob 落盘），因缺少步骤内输出，具体卡在 `inspect-environment.sh` 内哪条无超时保护的探测命令无法 100% 定位；下游 `macos`、`ios`、`simulator-uitest`、`watchos` 4 个 `needs: environment` 的 Job 全部 `skipped`。 |
| `simulator-test.yml` / `full-test.yml`（方向 A 第 2 轮 / 最后一轮：拆 2 个 XCUITest Job + 环境探测超时预算） | ⏳ 代码已提交，CI 待验证（第 2/2 轮，跑完后无论成败不再触发 CI） | 第 2 轮改动（不动已通过验证的 Swift 源码与测试断言）：① `Scripts/simulator-test.sh` 支持 `core`（3 单测 + 2 个原 XCUITest，`-skip-testing` 跳过深浅色方法，硬超时 750s）与 `appearance`（仅 `testLightAndDarkAppearanceScreenshots`，`-only-testing` 过滤，硬超时 735s）两种模式；去掉 `\| tee` 改为日志写文件后 `cat`，消除管道悬挂；无论测试成败均先尝试导出附件（40s 超时）再如实返回退出码，并新增「预期测试用例必须全部真实执行且 passed」日志校验（防 `-only-testing` 拼错导致 0 测试假绿）。② `simulator-test.yml` 改为上述 2 个并行 Job；`full-test.yml` 改为 `environment` + 5 个并行 Job（峰值恰好 5 个并发 macOS Job，产物名互不冲突）。③ `Scripts/inspect-environment.sh` 禁止 Homebrew 自动更新（`HOMEBREW_NO_AUTO_UPDATE=1`），所有外部探测统一经 Python 进程组超时包装器执行，并设全局 210 秒探测截止预算，确保约 3.5 分钟内必定写出报告退出，不再卡死 `full-test.yml`。真实 Run 链接、耗时与 6 张截图核对结果待第 2 轮 CI 跑完后如实填入。 |
| `release-ios-testflight.yml` | ⏸ 未验证（需授权与付费账号） | 需要付费 Apple Developer Program、证书 / Profile / API Key Secrets 与受保护 Environment；本项目未购买、未配置、未触发 |

### 真实运行截图（均已在本地人工核对）

以下截图在 iPhone 模拟器（`macos-26-intel` Runner，实测为 iPhone Air · iOS 26.5 Simulator，x86_64）上真实采集，无任何合成/伪造：

- **当前版本（方向 A 第 2 轮起）的截图来源**：交互 4 张来自 `uitest-screenshots` Artifact，深浅色 2 张来自 `uitest-appearance-screenshots` Artifact（均由 `Scripts/simulator-test.sh` 执行 `xcresulttool export attachments` 导出，无论测试成败只要结果包存在都会尝试导出）。第 2 轮 CI 截图核对结论待跑完后如实补充。
- **方向 A 第 1 轮（Run `51582717386`）抢救截图说明**：第 1 轮因 `xcodebuild` 在测试全部通过后、收尾阶段被 780 秒超时强杀，未执行 `xcresulttool export attachments`，故 `uitest-screenshots` Artifact 为空。但我们下载了 `simulator-test-results`（含 `TestResults.xcresult`），从结果包 `Data` 原始数据块中按 PNG 文件头尾完整提取出 **5 张 1260×2736 截图**（4 张浅色 + 1 张深色，已逐张肉眼核对内容真实正确）。结合状态栏时钟与各用例执行顺序可精确对应：① 计数为 `2`、状态栏 `12:24`（188586 字节）= `02-after-increment`；② 「设置与关于 / 应用信息」弹窗、`12:24`（166831 字节）= `04-settings-sheet`；③ 浅色计数 `0`、状态栏 `12:25`（189726 字节）= `05-light-mode-xcuitest`（该用例在前一用例约 `12:24:30` 结束后才开始，故 `12:25` 的浅色首页图必属于它）；④ 深色计数 `0`、状态栏 `12:26`（183113 字节）= `06-dark-mode-xcuitest`；⑤ 剩余 1 张浅色计数 `0`、状态栏 `12:24`（189263 字节）为 `01-initial-light` 或 `03-after-reset` 之一。因此缺失的第 6 张是 `01-initial-light` 与 `03-after-reset` 中未写入数据块的另一张。这 5 张抢救图证明深浅色拍摄画面本身真实有效，**但不等于第 1 轮工作流验收通过**。
- **历史最新代码 `62180dd` 的 4 张 XCUITest 交互截图**：来自 ✅ 通过的测试 Job，位于 Run [51574017039](https://github.com/Qiqee/apple-dev-playground/actions/runs/51574017039) 与 Run [51574025596](https://github.com/Qiqee/apple-dev-playground/actions/runs/51574025596) 的 **`uitest-screenshots`** Artifact（已下载人工核对）。注意当时第 4 张 `04-settings-sheet` 虽在旧注释中写「深色模式」，但实际是在浅色模式下拍摄（已目验确认），方向 A 已修正该误导性注释与逻辑。
- **历史 `simctl` 独立安装截图（浅色/深色 3 张）**：已在早期 ✅ Run [51551191033](https://github.com/Qiqee/apple-dev-playground/actions/runs/51551191033) 以及 ⚠️ Run [51566895885](https://github.com/Qiqee/apple-dev-playground/actions/runs/51566895885)（Job 被取消前由 `if: always()` 上传的 `simulator-screenshots` Artifact）中真实生成并下载核对；在 `62180dd` 的独立截图 Job 中未能产出，当前方向 A 已不再依赖该独立 Job。

| 附件逻辑名（对应 `uitest-screenshots` 内文件或历史产物） | 内容 |
| --- | --- |
| `01-initial-light`（XCUITest 附件） | 初始计数 0，强制浅色外观（`preferredColorScheme(.light)`），附亮度断言 |
| `02-after-increment`（XCUITest 附件） | 点击两次「+1」后计数为 2，浅色外观 |
| `03-after-reset`（XCUITest 附件） | 点击「重置」后计数回到 0，浅色外观 |
| `04-settings-sheet`（XCUITest 附件） | 点击工具栏「设置」打开「应用信息」弹窗（浅色外观，已断言弹窗文本真实出现） |
| `05-light-mode-xcuitest`（方向 A 新增 XCUITest 附件） | 独立启动参数 `light` 下的浅色首页截图，断言平均亮度 > 0.6 |
| `06-dark-mode-xcuitest`（方向 A 新增 XCUITest 附件） | `terminate()` 后以启动参数 `dark` 重启 App 拍摄的深色首页截图，断言平均亮度 < 0.35 |
| `<上述名称>-luminance`（方向 A 新增文本附件） | 记录对应截图的实测平均亮度（0~1 小数），便于离线核对断言 |
| `01-simctl-initial.png` / `02-light-mode.png` / `03-dark-mode.png`（仅历史 Run） | 旧版 `simctl` 独立安装方式采集的初始 / 浅色（`simctl ui appearance light`）/ 深色（`simctl ui appearance dark`）截图 |

> 导出的 PNG 文件名是 UUID，对应关系见同目录 `manifest.json` 的 `suggestedHumanReadableName` 与 `exportedFileName` 字段。`build-ios.yml` 的 `ios-logs-and-tests` Artifact 中 `logs/iOSTests.xcresult` 也包含 `build-ios.yml` 自身跑测试时的 XCUITest 附件。

## 十三、官方参考资料

- [GitHub-hosted runners 规格与免费政策](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)
- [actions/runner-images（macOS 26 镜像软件清单）](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-Readme.md)
- [XcodeGen 项目配置规范](https://github.com/yonaskolb/XcodeGen)
- [Apple WatchConnectivity 文档](https://developer.apple.com/documentation/watchconnectivity/wcsession)
- [Apple App Store Connect API](https://developer.apple.com/app-store-connect/api/)
- [TestFlight 分发指南](https://developer.apple.com/help/app-store-connect/test-a-beta-version/)

## 许可证

MIT — 见 [LICENSE](LICENSE)。
