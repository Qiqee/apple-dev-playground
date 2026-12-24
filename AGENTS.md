# AGENTS.md — AI Agent 自动化开发规范

本文件面向所有 AI 编程 Agent（Claude Code、Codex 等），定义在本仓库中开发苹果原生应用的标准流程与安全边界。

## 一、项目事实

- 所有工作流默认使用 GitHub 官方标准免费 macOS Runner：`macos-26-intel`（Intel 4 核 / 14 GB 内存 / 实测 325 Gi 磁盘，公开仓库免费且不限时长），可通过仓库变量 `ADP_MACOS_RUNNER` 切换为 `macos-26`（arm64）等其他标准免费 Runner；严禁 Larger Runner。
- 严禁使用 `-large` / `-xlarge` / `xcode-27-xlarge` 等 Larger Runner 或任何付费 Runner。
- 工程由 `project.yml` 通过 XcodeGen 生成，不手工编辑 `.pbxproj`。
- 共享业务逻辑位于 `Sources/Shared/`，四个平台（macOS、iOS、iPadOS、watchOS）复用同一份 `CounterStore` 与 `AppInfo`。
- 所有工作流仅 `workflow_dispatch` 手动触发，每个 Job `timeout-minutes: 15`，Artifact 默认 `retention-days: 3`。

## 二、安全红线（不可违反）

1. 绝对禁止把证书、`.p12`、`.p8`、`.mobileprovision`、Token、环境变量提交到公开仓库或写入日志。
2. 签名材料只能通过 GitHub Actions Secrets 或受保护 Environment `apple-signing` 提供。
3. 签名/发布工作流只允许 `main` 分支手动触发；禁止 `pull_request` 触发。
4. 不得自动购买 Apple Developer Program，不得未经用户明确授权向 App Store / TestFlight 发布。
5. 不得关闭 Gatekeeper、SIP 或任何设备安全机制。
6. 模拟器构建产物不得描述为可安装到实体 iPhone 的正式 IPA。

## 三、标准闭环（最大重试 3 次）

1. 阅读需求与 `README.md`、`project.yml`、相关 Swift 源码。
2. 分析现有代码，确定最小改动范围。
3. 修改 `Sources/`、`Tests/`、`UITests/` 或 `project.yml`。
4. 静态检查：确认 YAML 语法、Shell 语法（`bash -n`）、Swift 文件括号配对。
5. 提交并推送到 `main`（保留可回滚的 Git 历史）。
6. 触发对应工作流：`gh workflow run <name>`。
7. 等待完成：`gh run watch <RUN_ID>`。
8. 失败时获取日志：`gh run view <RUN_ID> --log-failed`，分析根因并修复。
9. 重新触发构建；默认**最多重试 3 次**，超过则停止并报告用户，避免浪费免费额度；**若用户当轮指令给出更严格上限（例如「最多允许两次实际 CI 修复重试」），严格按用户当轮上限执行**。
10. 成功后下载截图：`gh run download <RUN_ID>`，核验实际 UI 效果。当前模拟器截图统一由 XCUITest 产出：交互 4 张在 `uitest-screenshots`，深浅色 2 张在 `uitest-appearance-screenshots`（均带像素亮度断言）；不再依赖独立 `simctl install` 截图 Job（`Scripts/simulator-screenshots.sh` 保留备查）。
11. 必要时优化 UI 并复测，直到所有测试通过。
12. 输出最终构建产物路径与验证结论（区分已验证 / 未验证）。

## 四、可复用命令

```bash
gh workflow list
gh workflow run inspect-macos.yml
gh workflow run build-macos.yml
gh workflow run build-ios.yml
gh workflow run build-watchos.yml
gh workflow run simulator-test.yml
gh workflow run full-test.yml
gh run list --limit 10
gh run watch RUN_ID
gh run view RUN_ID --log-failed
gh run download RUN_ID
```

## 五、测试与验证纪律

- 明确区分「已实际验证」与「需要开发者账号后才能验证」，不得虚报测试结果。
- 每次修改后优先运行 `full-test.yml` 做全平台回归。
- 截图必须通过 `xcrun simctl io` 或 XCUITest 真实采集，禁止伪造。
