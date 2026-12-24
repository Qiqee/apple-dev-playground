# 真机安装与 TestFlight 自动更新指南（零基础版）

> 前提：本指南中的签名、TestFlight、Ad Hoc 功能**需要付费的 Apple Developer Program（$99/年）**。
> 未购买前，仓库内所有模拟器构建与测试仍可免费运行。本项目**不会**自动购买会员或自动发布应用。

## 第一部分：需要准备的账号与凭据

1. 加入 [Apple Developer Program](https://developer.apple.com/programs/)（个人账号即可，需年费）。
2. 登录 [App Store Connect](https://appstoreconnect.apple.com/) → 用户与访问 → **集成** → **App Store Connect API** → 生成 API Key（权限选 **App Manager** 或 **Admin**）：
   - 下载 `AuthKey_XXXXXXXXXX.p8`（**只下载一次**，妥善保管）
   - 记录 **Key ID** 与 **Issuer ID**
3. 在 [Apple Developer 证书页](https://developer.apple.com/account/resources/certificates/list) 创建 **Apple Distribution** 证书，导出为 `.p12` 并设置密码。
4. 在 Identifiers 中注册 App ID（与本项目 Bundle ID 一致或自行修改 `project.yml`）：
   - iOS/iPadOS：`com.qiqee.apple-dev-playground.ios`
   - watchOS：`com.qiqee.apple-dev-playground.ios.watchkitapp`
5. 创建 Provisioning Profiles：
   - **App Store** 类型（iOS 一份，用于 iPhone / iPad 的 TestFlight 上传）
   - **Ad Hoc** 类型（iOS 一份；如需单独给 Apple Watch 打包，再准备 watchOS 的 Ad Hoc Profile 一份。都需提前在 Devices 中登记目标设备的 UDID）
6. 在 App Store Connect 创建 App 记录（Bundle ID 与版本号必须和 `project.yml` 一致），并创建 TestFlight 内部测试组。

## 第二部分：配置 GitHub Secrets（绝不写入代码）

进入仓库 → **Settings → Secrets and variables → Actions → New repository secret**，添加：

| Secret 名称 | 值 |
| --- | --- |
| `APPLE_TEAM_ID` | Apple Developer Team ID（10 位字符） |
| `IOS_DISTRIBUTION_CERT_P12_BASE64` | `base64 -i Certificates.p12` 的输出 |
| `IOS_DISTRIBUTION_CERT_PASSWORD` | 导出 .p12 时设置的密码 |
| `IOS_APPSTORE_PROFILE_BASE64` | `base64 -i iOS_AppStore.mobileprovision` |
| `IOS_APPSTORE_PROFILE_NAME` | Profile 名称（如 `ADP iOS AppStore`） |
| `IOS_ADHOC_PROFILE_BASE64` | `base64 -i iOS_AdHoc.mobileprovision` |
| `IOS_ADHOC_PROFILE_NAME` | Profile 名称 |
| `WATCHOS_PROFILE_BASE64` | watchOS Ad Hoc Profile 的 Base64（`base64 -i Watch_AdHoc.mobileprovision`） |
| `WATCHOS_PROFILE_NAME` | Profile 名称 |
| `APPLE_API_KEY_ID` | API Key ID |
| `APPLE_API_ISSUER_ID` | Issuer ID |
| `APPLE_API_KEY_P8_BASE64` | `base64 -i AuthKey_XXXXXXXXXX.p8` |

生成 Base64 示例（输出仅粘贴到 GitHub Secrets，勿发到聊天或日志）：

Mac / Linux 终端：

```bash
base64 -i Certificates.p12 | tr -d '\n'
```

Windows PowerShell（没有 Mac 时在本地电脑执行）：

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\Certificates.p12"))
```

> 生成后建议用 `Set-Clipboard` 或直接复制粘贴到 GitHub Secret 输入框，不要保存到公开文件里。

## 第三部分：创建受保护 Environment（重要）

进入 **Settings → Environments → New environment**，名称填 `apple-signing`：

1. 点击该 Environment → **Add secret**：把上面所有签名相关 Secret 移到 Environment 级别（更安全，仅该工作流可访问）。
2. 勾选 **Required reviewers**，添加你自己的 GitHub 账号作为审批人。
3. 勾选 **Deployment branches and tags → Selected branches → `main`**。

这样签名凭据只会在你手动审批后才对工作流可见，且不受信任的 Pull Request 永远无法读取。

## 第四部分：触发真机构建

1. 打开 **Actions → 发布 · iOS/iPadOS TestFlight (需开发者账号)**
2. 点击 **Run workflow**，选择 `main` 分支
3. 选择平台 `ios` 或 `watchos`、分发方式 `app-store` 或 `ad-hoc`
4. 审批 Environment 后开始构建
5. Build Number 自动递增（公式 `1000 + GITHUB_RUN_NUMBER`），每次上传唯一

## 第五部分：把应用装到 iPhone / iPad / Apple Watch

### 方式 A：TestFlight（推荐，最简单）

1. 构建上传成功后，等待 Apple 处理（通常 5–30 分钟，会收到邮件）。
2. 在 iPhone 上打开 **TestFlight** App，使用受邀 Apple ID 登录。
3. 点击应用 → **安装**；开启「自动更新」即可在后续 CI 上传后自动收到新构建。
4. 若应用内嵌了 Watch 配套应用，TestFlight 会自动在 Apple Watch 上提供配套版本。

> **watchOS 单独上传 TestFlight 的重要限制**：Apple 的 `altool` 没有 `watchos` 类型（只支持 `macos/ios/appletvos/visionos`），Xcode 26 对**独立 watchOS Archive** 也不提供 App Store 导出方式。因此本工作流中 `platform: watchos` **仅支持 `distribution: ad-hoc`**（脚本会在 app-store 模式下提前明确报错，不会白跑）。若你想通过 TestFlight 把表盘应用装到手表上，标准做法是在 Xcode 里把 Watch Target 嵌入 iOS Target（打进 `Payload/你的App.app/Watch/`），随 iOS 包一起上传；或选择下方的 Ad Hoc 方式。

### 方式 B：Ad Hoc 分发（备选）

1. 在 Apple Developer → Devices 中登记目标设备（iPhone / iPad / Apple Watch）的 UDID，并生成包含该设备的 **Ad Hoc** Provisioning Profile（watchOS 使用这份包含 Watch UDID 的 Profile 配置 `WATCHOS_PROFILE_BASE64`）。
2. 运行工作流选择 `distribution: ad-hoc`，下载 Artifact 中的 `.ipa`。
3. 安装到设备通常需要 **Apple Configurator（Mac）** 或企业级 MDM / OTA 分发清单；**纯 Windows 无 Mac 环境下 Ad Hoc 安装比较麻烦**，优先推荐方式 A（TestFlight）。

## 第六部分：iPhone ↔ Apple Watch 通信验证

1. 确保 iPhone 与 Apple Watch 已配对，且两端都安装了同一构建号的应用。
2. iPhone 与 Watch 两端的「加 1 / 加号」「重置」按钮均已调用 `sendCount`，通过 `WCSession.transferUserInfo(["count": value])` 发送计数；对端在 `didReceiveUserInfo` 中接收并调用 `setValueFromCompanion` 更新本地计数。
3. 注意：Apple 官方明确 **Simulator 不支持 transferUserInfo**，因此模拟器构建与 UI 测试只验证「按钮调用不崩溃、本地计数与界面流程正常」，**跨设备同步数值只能在配对的真机 iPhone + Apple Watch 上验证**（本项目当前未在真机验证该同步效果）。

## 安全与授权说明

- 所有签名材料仅存于 GitHub Secrets / 受保护 Environment，绝不进入公开仓库或日志。
- 临时钥匙串在每次任务结束时销毁。
- 工作流不直接提交 App Store 审核，仅上传到 TestFlight；是否发布由你在 App Store Connect 手动决定。
