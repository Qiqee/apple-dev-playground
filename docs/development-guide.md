# 开发指南（零基础友好）

## 1. 修改应用界面

- 首页计数器：`Sources/iOS/AppleDevPlaygroundiOSApp.swift`
- macOS 窗口：`Sources/macOS/AppleDevPlaygroundMacApp.swift`
- Apple Watch 页面：`Sources/watchOS/AppleDevPlaygroundWatchApp.swift`
- 共享计数逻辑：`Sources/Shared/CounterStore.swift`

例如把按钮文字从「加 1」改成「+1」，只需修改对应 SwiftUI `Label` 文本，然后提交推送并运行 `gh workflow run full-test.yml`。

## 2. 新增 Target

在 `project.yml` 的 `targets:` 下新增条目，并在 `schemes:` 中登记，再运行 `xcodegen generate`（CI 会自动执行）。

## 3. 本地静态检查（Windows / Linux 也可做）

```bash
bash -n Scripts/*.sh
python3 -c "import yaml,glob; [yaml.safe_load(open(f,encoding='utf-8')) for f in glob.glob('.github/workflows/*.yml')+['project.yml']]"
```

## 4. GitHub CLI 常用命令

```bash
gh workflow list
gh workflow run full-test.yml
gh run list --limit 10
gh run watch <RUN_ID>
gh run view <RUN_ID> --log-failed
gh run download <RUN_ID> -D artifacts
```

## 5. AI 自动修复循环

AI Agent 遵循 `AGENTS.md`：修改 → 提交 → 触发 → 看失败日志 → 修复 → 重跑，最多 3 次。超过 3 次会停下来向你报告，避免浪费资源。
