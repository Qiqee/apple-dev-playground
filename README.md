# Apple Dev Playground · 零 Mac 苹果全平台 AI 自动化开发实验平台

用 **GitHub Actions 免费云端 Mac + Claude Code**，无需实体 Mac，即可开发、编译、测试 macOS / iOS / iPadOS / watchOS 原生应用，查看真实模拟器截图，并在配置开发者账号后自动签名上传 TestFlight 安装到自己的 iPhone、iPad 和 Apple Watch。

> **面向零基础开发者**：你只需用自然语言描述需求，AI Agent 会按 `AGENTS.md` 完成修改、提交、构建、看日志、修复和截图验证。

---

## 一、整体架构

```mermaid
flowchart LR
  You["你 (自然语言需求)"] --> Claude["Claude Code / AI Agent"]
  Claude --> Repo["GitHub 公开仓库<br/>project.yml + SwiftUI 源码"]
  Repo --> Actions["GitHub Actions<br/>macos-26 标准免费 arm64 Runner"]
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
| Runner 标签 | `macos-26`（标准 arm64 / Apple M1 3 核 / 7 GB 内存 / 14 GB SSD） |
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
| `simulator-test.yml` | 启动 iPhone 模拟器、安装、XCUITest 点击/重置、浅色/深色截图 | 否 |
| `full-test.yml` | 一键执行全平台验证 | 否 |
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
- **下载 watchOS 模拟器应用**：Artifacts → `watchos-simulator-app`。
- **查看模拟器截图**：Artifacts → `simulator-screenshots`，包含初始界面、浅色模式、深色模式及 XCUITest 交互附件。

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

点击右上角 **Use this template → Create a new repository**（或 Fork），然后全局替换 `project.yml` 中的 `bundleIdPrefix`、Target 名称与 `WKCompanionAppBundleIdentifier`，提交后运行 `full-test.yml`。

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

> 以下表格由实际 CI 运行后更新，未执行的项目会明确标注「未验证」。

| 工作流 | 状态 | 说明 |
| --- | --- | --- |
| `inspect-macos.yml` | 待实际运行 | — |
| `build-macos.yml` | 待实际运行 | — |
| `build-ios.yml` | 待实际运行 | — |
| `build-watchos.yml` | 待实际运行 | — |
| `simulator-test.yml` | 待实际运行 | — |
| `release-ios-testflight.yml` | 未验证 | 需要 Apple Developer Program 与 Secrets |

## 十三、官方参考资料

- [GitHub-hosted runners 规格与免费政策](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)
- [actions/runner-images（macOS 26 镜像软件清单）](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-Readme.md)
- [XcodeGen 项目配置规范](https://github.com/yonaskolb/XcodeGen)
- [Apple WatchConnectivity 文档](https://developer.apple.com/documentation/watchconnectivity/wcsession)
- [Apple App Store Connect API](https://developer.apple.com/app-store-connect/api/)
- [TestFlight 分发指南](https://developer.apple.com/help/app-store-connect/test-a-beta-version/)

## 许可证

MIT — 见 [LICENSE](LICENSE)。
