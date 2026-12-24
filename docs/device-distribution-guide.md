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
   - **App Store** 类型（iOS / watchOS 各一份）
   - **Ad Hoc** 类型（iOS 一份，需提前在 Devices 中登记设备的 UDID）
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
| `WATCHOS_PROFILE_BASE64` | `base64 -i Watch_AppStore.mobileprovision` |
| `WATCHOS_PROFILE_NAME` | Profile 名称 |
| `APPLE_API_KEY_ID` | API Key ID |
| `APPLE_API_ISSUER_ID` | Issuer ID |
| `APPLE_API_KEY_P8_BASE64` | `base64 -i AuthKey_XXXXXXXXXX.p8` |

生成 Base64 示例（在你的 Mac 或云端 Mac 上执行，输出仅粘贴到 GitHub Secrets，勿发到聊天或日志）：

```bash
base64 -i Certificates.p12 | tr -d '\n'
```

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
4. 若同时上传了 watchOS 构建，TestFlight 会自动提示在 Apple Watch 上安装配套版本。
5. 在 iPhone 上打开 **Watch** App → 找到「Apple Dev Playground」→ 点击「安装」。

### 方式 B：Ad Hoc 分发（备选）

1. 在 Apple Developer → Devices 中登记目标设备的 UDID，并重新生成包含该设备的 Ad Hoc Profile。
2. 运行工作流选择 `distribution: ad-hoc`，下载 Artifact 中的 `.ipa`。
3. 通过 Xcode Organizer（Devices）或 Apple Configurator 将 IPA 安装到已登记设备。

## 第六部分：iPhone ↔ Apple Watch 通信验证

1. 确保 iPhone 与 Apple Watch 已配对，且两端都安装了同一构建号的应用。
2. 在 iPhone 上点「加 1」，通过 `WCSession.transferUserInfo` 同步到 Watch。
3. 注意：Apple 官方明确 **Simulator 不支持 transferUserInfo**，因此本功能只能在真机验证。

## 安全与授权说明

- 所有签名材料仅存于 GitHub Secrets / 受保护 Environment，绝不进入公开仓库或日志。
- 临时钥匙串在每次任务结束时销毁。
- 工作流不直接提交 App Store 审核，仅上传到 TestFlight；是否发布由你在 App Store Connect 手动决定。
