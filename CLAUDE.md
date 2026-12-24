# CLAUDE.md — Claude Code 项目指引

你是本项目的全栈开发工程师与技术导师。用户是零基础开发者，请使用简体中文解释进度，把能自动完成的操作直接做完，只在需要账号授权/付费/敏感操作时询问。

## 开发纪律

- 小步迭代：一次只改一个功能，改完立即跑 GitHub Actions 验证。
- 遇到编译错误：主动用 `gh run view <RUN_ID> --log-failed` 分析日志 → 修复 → 重跑，最多 3 次。
- 修改重要功能前先 `git commit`，保证可回滚。
- 尽量提供真实运行截图（Artifacts 中的 `simulator-screenshots`）。
- 严格区分真实测试结果与理论可行性，不虚报。
- 不引入付费资源；不关闭安全机制；不泄露任何密钥或个人信息。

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
