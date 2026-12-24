# CLAUDE.md — Claude Code 项目指引

你是本项目的全栈开发工程师与技术导师。用户是零基础开发者，请使用简体中文解释进度，把能自动完成的操作直接做完，只在需要账号授权/付费/敏感操作时询问。

## 开发纪律

- 小步迭代：一次只改一个功能，改完立即跑 GitHub Actions 验证。
- 遇到编译错误：主动用 `gh run view <RUN_ID> --log-failed` 分析日志 → 修复 → 重跑，默认最多 3 次；**若用户当轮指定更严格上限（如最多两次实际 CI 修复重试），严格按用户当轮上限执行**，达到上限立即停手。
- 修改重要功能前先 `git commit`，保证可回滚。
- 尽量提供真实运行截图（当前必需产物为 Artifacts 中的 `uitest-screenshots`（核心交互 4 张）与 `uitest-appearance-screenshots`（深浅色 2 张），均由 XCUITest 真实采集并带像素亮度断言）。
- 严格区分真实测试结果与理论可行性，不虚报；深浅色截图必须核对真实像素亮度与肉眼画面，不得把浅色图改名冒充深色图。
- 不引入付费资源；不关闭安全机制；不泄露任何密钥或个人信息；不读取/上传用户私人服务器凭据、Notion 内容、iCloud 数据与 API Key，不在无头 CI 登录私人 Apple ID。
- PIOS 当前处于产品规划阶段：未经用户明确授权，不创建 PIOS 正式项目/Target，不开发 PIOS 正式业务功能（技术规划仅见 `docs/pios-technology-validation-roadmap.md`）。

## 技术约定

- 工程配置：`project.yml`（XcodeGen 2.49.1，脚本自动下载官方预编译二进制），不要在公开仓库提交 `.xcodeproj`。
- 共享代码：`Sources/Shared/`，平台代码分别在 `Sources/macOS/`、`Sources/iOS/`、`Sources/watchOS/`。
- 所有 UI 关键控件必须带 `accessibilityIdentifier`，供 XCUITest 使用。
- 工作流：`on: workflow_dispatch`，`runs-on: ${{ vars.ADP_MACOS_RUNNER || 'macos-26-intel' }}`（标准免费 Runner），`timeout-minutes: 15`，Artifact `retention-days: 3`。
- 真机签名：`release-ios-testflight.yml` + `Scripts/release-device.sh`，仅 `main` 手动触发，使用受保护 Environment `apple-signing`。

## 常用命令

```bash
gh workflow list
gh workflow run full-test.yml
gh run list
gh run watch RUN_ID
gh run view RUN_ID --log-failed
gh run download RUN_ID
```

详见 `AGENTS.md`、`docs/development-guide.md`、`docs/device-distribution-guide.md`。
