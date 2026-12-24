# PIOS 技术验证路线图（Apple 平台通用技术实验室规划）

> **文档性质与当前边界（务必先读）**
> - 本仓库 `apple-dev-playground` 定位为未来 **PIOS（Personal Intelligence OS，个人智能操作系统）的通用苹果技术实验室**。
> - PIOS 当前仍处于**产品规划阶段**。本文档**只是技术验证路线图**：截至目前，下列 17 个独立技术验证项目**均未在本仓库实现 PoC、未做真机或云端服务联调**，文中所有方法、接口与验收标准均为**规划方案（理论可行 / 待验证）**，不代表已经测试通过。
> - 本文档**不授权、也不包含**任何 PIOS 正式业务功能开发；不在本仓库创建 PIOS 正式项目、正式 Target 或业务模块。
> - PIOS 背景范围（仅作场景映射参考）：AI All-in-One（多模型对话、Agent、MCP、Skills、深度研究、远程 Claude Code、自动化、多模态、长期记忆）、Study All-in-One（考研、考公、托福、期末考与自定义考试）、Research All-in-One（AI 论文阅读、文献综述、数学推导、科学计算、代码复现、科研管理）、Knowledge All-in-One（统一知识库、笔记、知识图谱、记忆卡片、题库、错题本），支持 Notion 资料接入、iCloud 同步、本地文件上传；后端部署在用户自己的私人服务器；客户端覆盖 iPhone、iPad、Apple Watch、macOS、Web。

---

## 一、全局验证原则、成本口径与隐私红线

### 1. 验证状态五分类（所有报告与本文档统一使用）

| 状态标签 | 含义 |
| --- | --- |
| 已实际验证通过 | 已在真实 GitHub Actions Run / 真实设备上执行并拿到通过证据（日志、断言、产物或截图已核对） |
| 部分验证通过 | 其中一部分链路已实测通过，其余部分未通过或未执行（必须写清哪部分过、哪部分没过） |
| 理论可行但未验证 | 官方文档或 API 支持，但尚未在目标环境实际运行验证 |
| 当前不支持 | 平台、模拟器、硬件或账号条件明确不支持（例如免费 Intel 无头 Runner 上的某些硬件依赖能力） |
| 需要付费或用户授权 | 需要购买 Apple Developer Program、配置付费服务，或需要用户提供账号/凭据/私人数据访问授权 |

### 2. CI、Runner 与成本硬约束

- 只使用 GitHub 官方**标准免费 Hosted Runner**：默认 `${{ vars.ADP_MACOS_RUNNER || 'macos-26-intel' }}`。若未来因硬件门槛（如 APNs 模拟器真推送）需要改用 `macos-26`（arm64），也必须先确认它是标准免费 Runner，并事先征得用户同意；**严禁** `-large`、`-xlarge`、Larger Runner 或任何付费 Runner。
- 所有工作流保持 `on: workflow_dispatch` 手动触发；顶层 `permissions: contents: read`；每个 Job `timeout-minutes: 15`；Artifact `retention-days: 3`。
- 并发上限：Free 账户最多 5 个并发 macOS Job；超出会显示 `queued` 排队（排队不占 15 分钟执行超时），规划 PoC 工作流时避免同一轮堆叠超过 5 个并行 Job。
- 单次 PoC 工作流建议控制在「编译 + 1 组聚焦测试」内，单条 `xcodebuild` 或外部命令必须用 `Scripts/common.sh` 的 `run_with_timeout` 加硬超时，给上传日志/产物预留至少 60~120 秒。
- 不购买任何服务、不绑定付款方式、不自动购买 Apple Developer Program（$99/年）。涉及任何付费或外部服务开通时，必须先获得用户明确同意。
- 重试纪律：默认最多重试 3 次；**当用户在当轮指令中给出更严格上限（例如「最多两次实际 CI 修复重试」）时，严格按用户当轮上限执行**，达到上限立即停止并如实汇报。

### 3. 隐私、凭据与外部账号红线（不可违反）

- **绝不读取或上传**用户的私人服务器凭据、Notion 内容、iCloud 数据以及任何 API Key。
- 测试服务器接口时，默认使用**本地 Mock（如自定义 `URLProtocol`）**、本机临时回环服务（`127.0.0.1`）或**公开无敏感测试端点**（如 `https://httpbin.org`、GitHub 公开只读 API）。未经用户当轮明确授权，**绝不连接用户的私人服务器**，更不把私人服务器地址、Token 写进公开仓库或 CI 日志。
- **绝不**为了测试 CloudKit、iCloud Drive、iCloud Keychain 或 APNs 在 GitHub 无头云端 Runner 上登录用户的私人 Apple ID。需要云端账号验证时，只能使用用户专门指定并明确授权的测试账号/测试容器，并在执行前单独征得同意。
- APNs 的 `.p8` Auth Key、Key ID、Team ID、推送证书、设备 token 等敏感材料只能通过 **GitHub Actions Secrets 或受保护 Environment** 管理；禁止提交到公开仓库，禁止在日志中明文打印 `.p8` 或完整私钥。未配置 Secrets 时工作流必须明确跳过并标记「未验证（缺少授权/凭据）」，不得伪造成功。
- 第三方测试数据一律使用自制合成数据或公有领域/明确许可的公开样张（例如自制 PDF/EPUB、程序合成音频），不使用用户私人 PDF、私人笔记、私人录音。
- 不关闭 Gatekeeper、SIP 或任何设备安全保护机制；模拟器 `.app` 永远如实标注为模拟器产物，不能安装到实体 iPhone/iPad/Watch。

### 4. 四项环境门槛的判断口径

下文每项技术的第 2~5 点按统一口径回答：
- **免费验证**：最低限度验证能否在 0 元成本下完成（区分「代码/本地逻辑免费」与「端到端云服务免费」）。
- **模拟器**：区分「模拟器完全支持」「模拟器部分支持/行为与真机不同」与「模拟器不支持」。
- **Apple Developer Program（ADP）**：区分「编译与模拟器运行无需 ADP」与「entitlement/真机签名/云端容器需要付费 ADP」。Apple 官方明确说明：模拟器构建与测试在未加入付费计划时仍可免费执行。
- **真机**：区分「最小代码验收不需要真机」与「硬件能力/完整端到端验收必须真机」。真机安装本身需要签名（免费开发者账号可 7 天个人调试签名，受设备与有效期限制；TestFlight / 长期分发与多数云能力需付费 ADP）。

---

## 二、17 项独立技术验证路线图

> 下列 17 项**当前状态全部为「理论可行但未验证（仅路线图，未实现 PoC）」**，唯一例外是第 16 项 WatchConnectivity 在本仓库已有基础桥接代码并编译通过（见该项说明），但其跨设备同步仍未验证。

### 1. HTTPS REST API

1. **在 PIOS 中的用途**：作为所有客户端（iPhone/iPad/Watch/macOS/Web）与用户私人服务器后端通信的基础通道，承载 AI All-in-One 的对话/模型列表/Agent 任务提交、Study 题库拉取与答题提交、Research 文献元数据同步、Knowledge 笔记 CRUD，以及 Notion 导入任务触发。Mac/iOS 端的 MCP/远程工具调用通常也封装在 HTTPS 接口之上。
2. **是否可以免费验证**：**最小验证完全免费（0 元）**。代码编译、本地 Mock 单元测试、访问公网免费 HTTPS 测试端点均不花钱；连接用户自己的私人服务器也不需要向 Apple 付费，但需要服务器本身可用且经过用户明确授权。
3. **是否支持模拟器**：**完全支持**。iOS/iPadOS/watchOS 模拟器与 macOS 原生进程均支持 `URLSession` 标准 HTTPS 请求；模拟器与宿主机 Mac 共享网络命名空间，也可访问本机 `https://127.0.0.1`（自签名证书仍需 ATS 处理，见第 8 点）。
4. **是否需要 Apple Developer Program**：**不需要**。普通 HTTPS 网络请求不需要特殊付费 entitlement 或付费签名；模拟器与 macOS ad-hoc 构建均可直接运行。
5. **是否需要真机**：**最小代码验收不需要真机**。只有验证蜂窝网络切换、真机弱网/后台网络行为、watchOS 独立蜂窝联网等场景时才需要真机。
6. **推荐的最小验证方法**：新建独立的实验 Target（规划中，不在本轮实施）或复用测试 Bundle，使用 `URLSession.shared.data(for:request)`（官方文档：[URLSession.data(for:delegate:)](https://developer.apple.com/documentation/foundation/urlsession/data(for:delegate:))）。分三层：① 用自定义 `URLProtocol` 子类注入 Mock 响应，离线断言请求方法、Header、JSON 编解码与错误分支；② 在模拟器/CI 请求公开受信 HTTPS 端点（如 `https://httpbin.org/get` 或 `https://api.github.com`），断言 HTTP 200 与 JSON 字段；③ 使用公开专门提供 4xx/5xx/超时/重定向的测试路径验证错误处理。全程不读取任何私人 Token。
7. **明确的验收标准**：① Mock 单测断言请求 URL、Method、Content-Type 和超时参数准确，解码后的 Swift 模型字段完全相等；② 公网测试端点返回 HTTP 200，响应可解码为预期结构，且断言为非空有效 JSON；③ 故意请求 404/500 与触发超时（如 httpbin delay 超过客户端 `timeoutIntervalForRequest`）时，抛出预期的错误类型而非崩溃或静默吞错；④ 明文 `http://` 请求默认被 ATS 拦截（报错而非静默发出明文）。
8. **潜在技术风险**：**ATS（App Transport Security）**默认强制 TLS 1.2+、SHA-2 签名证书与受信 CA 证书链（官方：[Preventing insecure network connections](https://developer.apple.com/documentation/security/preventing-insecure-network-connections)）。若用户私人服务器使用自签名证书或仅提供 `http://`，默认会被系统拦截；正确做法是**在服务器侧配置受信 CA 证书（如 Let's Encrypt）**，而不是在 Info.plist 里图省事设置全局 `NSAllowsArbitraryLoads=YES`（会削弱全部网络的安全保护，且上架审核需说明理由）。其他风险：证书固定（Pinning）配置错误导致升级后全部断连、JSON 字段命名不一致（`snake_case` 与 `camelCase`）、大响应体一次性 `Data` 加载占用内存、主线程解码阻塞。

### 2. SSE 流式输出

1. **在 PIOS 中的用途**：AI All-in-One 多模型对话逐 token 打字机输出、深度研究/远程 Claude Code 实时进度与工具调用日志流；Research 文献综述与数学推导的长文本增量生成；后端主动下发的任务阶段状态事件。
2. **是否可以免费验证**：**最小验证完全免费（0 元）**。可用公开 SSE 测试流或本地临时 HTTP 流式服务验证，不需要付费开发者账号或付费 API Key。
3. **是否支持模拟器**：**完全支持**。`URLSession.bytes(for:delegate:)` 在 iOS 15+/macOS 12+ 可用，本项目部署目标 iOS 17/macOS 14 完全满足；iOS/macOS 模拟器均支持。
4. **是否需要 Apple Developer Program**：**不需要**（普通 HTTPS 流式网络，无特殊 entitlement）。
5. **是否需要真机**：**最小代码验收不需要真机**。但验证 App 切后台/锁屏后长连接被挂起或断开的行为，建议在真机上补测。
6. **推荐的最小验证方法**：使用 `URLSession.bytes(for:delegate:)` 返回的 `URLSession.AsyncBytes`，通过 `bytes.lines` 按行迭代解析 SSE 协议（`data: ...` 行、空行表示事件结束、`:` 开头的心跳注释行忽略）。官方接口依据：[URLSession.bytes(for:delegate:)](https://developer.apple.com/documentation/foundation/urlsession/bytes(for:delegate:))。最小 PoC：在本地启动一个极简 Python/Node 测试 HTTP 服务（仅监听 `127.0.0.1`、只发送写死的假文本「你好，PIOS 流式测试」，不涉及任何 API Key），按 50~100ms 间隔分块发送 5~10 个 SSE 事件后主动关闭流；用 XCTest `async` 测试消费该流。
7. **明确的验收标准**：① 测试断言**按顺序**收到全部 N 个完整事件（不因 TCP 分包/粘包出现半行或拼接错乱），且正确忽略 `: ping` 心跳注释；② 收到 `[DONE]` 或流自然结束（EOF）后消费循环正常退出，不永久挂起；③ 调用方取消 Swift `Task`（`task.cancel()`）后，底层网络任务及时取消、资源释放；④ 客户端设置合理的空闲超时后，服务端静默不发字节时能触发预期超时错误而非无限等待。
8. **潜在技术风险**：① **反向代理缓冲**：用户私人服务器前若挂 Nginx/Caddy，未关闭代理缓冲会导致「攒一批才吐出」的假流式（Nginx 常需响应头 `X-Accel-Buffering: no` 或配置关闭 `proxy_buffering`）；② **空闲超时与代理 read timeout**：思考型模型长时间不出 token 会被中间代理或 `timeoutIntervalForRequest` 误判断连，需要服务端心跳注释行配合；③ **后台挂起**：iOS 应用进入后台数秒内网络任务会被暂停/终止，不能假设 SSE 在后台持续运行；④ **断线重连与幂等**：重连时需考虑 `Last-Event-ID` 或服务端任务 ID 去重，否则重连会导致 AI 回答重复拼接。

### 3. WebSocket

1. **在 PIOS 中的用途**：AI All-in-One 远程 Claude Code 终端双向交互（输入命令 + 实时回传终端输出）、Agent 多步执行的人机协同确认（服务端主动询问用户确认）、多设备实时协作状态同步；必要时承载双向 MCP/实时语音流通道。
2. **是否可以免费验证**：**最小验证完全免费（0 元）**。使用本机 `127.0.0.1` 回环测试服务即可完整验证协议，无需公网服务器或付费账号。
3. **是否支持模拟器**：**完全支持**。`URLSessionWebSocketTask`（iOS 13+/macOS 10.15+）在模拟器与 macOS 上均受支持。
4. **是否需要 Apple Developer Program**：**不需要**（无特殊付费 entitlement）。
5. **是否需要真机**：**最小验收不需要真机**；蜂窝 NAT 超时、后台 Socket 被系统回收、网络切换（Wi-Fi ↔ 5G）重连必须在真机上补测。
6. **推荐的最小验证方法**：使用官方 `URLSessionWebSocketTask`（文档：[URLSessionWebSocketTask](https://developer.apple.com/documentation/foundation/urlsessionwebsockettask)）。在本地起一个极简回显（echo）WebSocket 服务绑定 `127.0.0.1`（或 macOS 上直接测试），模拟器连接 `ws://127.0.0.1:<port>` 验证收发文本与二进制帧；再补充 TLS 测试验证 `wss://` 配置路径。调用 `sendPing` 验证心跳回调。不建议依赖公网免费 echo 服务作为唯一 CI 依据（第三方服务不稳定且会把测试内容发往外部）。
7. **明确的验收标准**：① 发送 3 条不同长度的文本消息（含中文/Emoji）和 1 段二进制 `Data`，断言按序收到完全相同内容的回显（处理分片拼帧）；② 发送后立即调用 `cancel(with: .normalClosure, reason: nil)` 或 `.goingAway`，断言 `receive` 抛出/结束且不残留挂起 Task；③ `sendPing` 的 completion 在超时前正常返回（或超时路径正确报错）；④ 主动断开服务端连接后，客户端能收到关闭码并触发有上限的指数退避重连逻辑（单测断言重连次数上限）。
8. **潜在技术风险**：① **ATS 与明文限制**：生产环境应使用 `wss://`，`ws://` 明文同样受 ATS 约束，不要在正式配置里全局放行明文；② **NAT/代理空闲超时**：家用路由器、蜂窝运营商 NAT 与反向代理常在 30~120 秒无流量时静默断链，必须实现应用层 `sendPing` 心跳与断线检测；③ **后台连接失效**：iOS 后台无法长期维持普通 WebSocket，恢复前台必须重连并同步状态；④ **大消息内存**：默认 `maximumMessageSize` 与单帧缓冲限制，传大文件不应走 WebSocket 文本帧，建议文件走 HTTPS 分块上传、WebSocket 只传控制与增量消息；⑤ 重连风暴（多端同时退避不足造成雪崩）。

### 4. Keychain

1. **在 PIOS 中的用途**：安全存储后端登录 Access Token / Refresh Token、可选的模型服务 API Key（若用户选择存于本机而非仅服务端）、加密数据库本地密钥；配合生物识别保护敏感操作（如查看私人研究笔记密钥）。
2. **是否可以免费验证**：**单 App 本地 Keychain 增删改查最小验证完全免费（0 元）**。跨 App Access Group 共享、iCloud Keychain 同步或特定生产签名链路通常需要付费开发者团队签名（需单独确认签名方式）。
3. **是否支持模拟器**：**部分支持**。模拟器支持 `SecItemAdd` / `SecItemCopyMatching` / `SecItemUpdate` / `SecItemDelete` 基本增删改查；但模拟器的 Keychain 持久化（卸载 App 后残留、抹除模拟器才清空）、设备锁定后的 `kSecAttrAccessible` 保护行为、真实生物识别弹窗与 enclave 密钥保护均与真机不同。模拟器上也不应假设能真实测试指纹/面容硬件识别。
4. **是否需要 Apple Developer Program**：**基础单 App 读写不需要**（模拟器无需付费签名）；**跨 App `keychain-access-groups` 共享、特定 Access Group 与生产推送配套签名一般需要付费 ADP** 生成带正确 `application-identifier`（Team ID 前缀）的 profile。
5. **是否需要真机**：**基础 CRUD 不需要真机**；验证卸载后数据策略、`kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly`、设备锁定访问限制与 Face ID/Touch ID 真实生物识别**必须真机**（真机安装本身需开发者签名）。
6. **推荐的最小验证方法**：基于 Security 框架 `SecItem*` C API（官方：[SecItemAdd](https://developer.apple.com/documentation/security/secitemadd(_:_:))）或轻量自封装 `KeychainStore`，在 XCTest 中完成「添加 → 查询读取 → 更新 → 再次查询 → 删除 → 确认查无此项（`errSecItemNotFound`）」闭环。测试项使用独立 `kSecAttrService`（如 `com.example.playground.poc.keychain`）与 `kSecAttrAccount`，测试结束 `tearDown` 中彻底清理，避免污染后续用例。
7. **明确的验收标准**：① 写入字符串后读回的 `Data` 与 UTF-8 解码结果完全一致（含中文与长随机串）；② 重复添加相同主键时按预期返回 `errSecDuplicateItem` 或走更新分支（明确测试 `kSecAttrAccessible` 与 `kSecAttrAccessGroup` 默认值行为）；③ 更新后旧值不再返回；④ 删除后再查询返回 `OSStatus` 等于 `errSecItemNotFound`；⑤ 在非主线程/后台队列执行 `SecItem*` 调用不卡死主线程。
8. **潜在技术风险**：① `SecItem*` 是**同步阻塞调用**，密集读写放在主线程会卡顿甚至触发看门狗，应放后台队列或用 `async` 封装；② 查询条件漏写 `kSecAttrAccessible`/`kSecAttrAccessGroup` 默认值差异导致模拟器能查到、真机查不到（常见 `errSecItemNotFound` 与 `errSecInteractionNotAllowed`）；③ **Access Group 与 App Groups 混淆**：Keychain Sharing 用的是 `keychain-access-groups`（格式 `$(AppIdentifierPrefix)...`），与 App Groups 容器 entitlement 不是一回事；④ 卸载重装后 Keychain 残留导致「新装用户读到旧 Token」；⑤ 生物识别保护密钥时模拟器通过 ≠ 真机锁屏状态通过。

### 5. SwiftData / SQLite

1. **在 PIOS 中的用途**：客户端本地结构化存储与离线缓存：Knowledge 的笔记元数据、标签、知识图谱节点边索引与记忆卡片调度状态；Study 的题库、作答记录、错题本与考试统计；Research 的文献库元数据与批注索引；AI 会话与本地长期记忆索引（向量检索可结合 SQLite 扩展或独立向量方案评估）。
2. **是否可以免费验证**：**完全免费（0 元）**。SwiftData（iOS 17+，本项目部署目标 iOS 17 满足）与系统 `libsqlite3` 均内置在系统 SDK 中，本地与模拟器使用不收任何费用。
3. **是否支持模拟器**：**完全支持**。SwiftData `ModelContainer` 与 SQLite 在 iOS/iPadOS/watchOS（注意存储容量与内存限制）及 macOS 模拟器上均可正常运行，数据库文件直接落在模拟器沙盒内。
4. **是否需要 Apple Developer Program**：**纯本地数据库不需要**。注意：如果给 SwiftData 的 `ModelConfiguration` 开启 CloudKit 私有库同步（`cloudKitDatabase: .private(...)`），则会引入 CloudKit entitlement 要求（见第 12 项）。
5. **是否需要真机**：**最小本地持久化与查询验收不需要真机**；真机低存储空间告警、长时间磁盘 IO 功耗与性能基准建议真机补测。
6. **推荐的最小验证方法**：双路线对比验证（同一组测试用例分别跑两种实现）：
   - **SwiftData**：参考官方 `ModelContainer`（[ModelContainer](https://developer.apple.com/documentation/swiftdata/modelcontainer)），定义 2 个带关系的 `@Model`（例如 `Note` 与 `Tag`），使用内存容器 `ModelConfiguration(isStoredInMemoryOnly: true)` 跑 CRUD 单测；再用磁盘临时目录 `URL` 创建容器，写入后销毁容器并重新打开同一文件 URL，验证真实落盘持久化。
   - **SQLite**：直接链接系统 `SQLite3` 模块（C API `sqlite3_open_v2` / `sqlite3_prepare_v2` / `sqlite3_bind_*` / `sqlite3_step`），官方参考 [SQLite Documentation](https://www.sqlite.org/docs.html)。在临时目录建表、开启 WAL（`PRAGMA journal_mode=WAL`），用预编译语句写入 1000 行并做参数化查询。
7. **明确的验收标准**：① SwiftData 内存模式与磁盘重开模式下，插入、条件查询、更新、删除、级联关系读取的断言结果完全一致；② 关闭并重新创建 `ModelContainer` 后，之前写入的 N 条记录一条不少、字段无丢失；③ SQLite 全程使用绑定参数（`?` 占位）而非字符串拼接 SQL（用含单引号/注入样字符串的数据断言表结构未被破坏）；④ 并发读写下无未捕获的数据库锁死异常，事务中断时回滚干净。
8. **潜在技术风险**：① **Schema 演进与迁移**：SwiftData 轻量自动迁移只覆盖简单加字段等场景，改字段名、改类型、拆表或加非空约束必须显式设计 `SchemaMigrationPlan`，否则用户升级后打不开库；② **CloudKit 约束耦合**：若未来要给 SwiftData 开 CloudKit 自动同步，模型不能随意使用 `.unique`、非可选关系或复杂自定义删除规则，会反过来限制本地模型设计；③ SwiftData 模型对象跨 `ModelActor` / 线程传递的并发隔离问题；④ 大文本/大 PDF 直接存数据库导致库文件膨胀与查询变慢（大文件应存文件系统、库里只存路径与元数据）；⑤ 数据库损坏与备份恢复策略缺失。

### 6. iPad 自适应布局

1. **在 PIOS 中的用途**：PIOS 在 iPad 上的主力生产力界面：Research 左侧论文列表 + 中间 PDF 阅读 + 右侧 AI 问答/笔记三栏布局；Knowledge 知识库侧边栏 + 文档列表 + 笔记详情；Study 左侧章节/题号导航 + 右侧题干与答题区；外接键盘与触控板操作体验。
2. **是否可以免费验证**：**基础自适应布局与 Size Classes 验证完全免费（0 元）**。iPad 模拟器支持、多尺寸截图与 XCUITest 均可免费跑。
3. **是否支持模拟器**：**大部分支持**。模拟器支持 iPhone/iPad 各尺寸、横竖屏旋转、紧凑/常规 Size Class 切换、Split View 分屏比例调整模拟；多窗口（Scene 多开）基础行为也可测，但 Stage Manager 完整窗口拖拽、外接显示器与真机多任务手势手感在模拟器上不完全等价。
4. **是否需要 Apple Developer Program**：**不需要**。本仓库 iOS Target 已配置 `TARGETED_DEVICE_FAMILY = "1,2"`（同时支持 iPhone 与 iPad），模拟器编译测试无需付费账号。
5. **是否需要真机**：**最小响应式布局验收不需要真机**；Apple Pencil 悬停配合、多窗口拖拽流畅度、外接键盘快捷键与 Stage Manager 实际体验建议真机补测。
6. **推荐的最小验证方法**：以官方 `NavigationSplitView`（[NavigationSplitView 官方文档](https://developer.apple.com/documentation/swiftui/navigationsplitview)）构建两栏或三栏测试页面，窄宽度下验证自动折叠为 `NavigationStack`；内容区用 `ViewThatFits` / `horizontalSizeClass` / 自适应 `LazyVGrid`（`GridItem(.adaptive(minimum:))`）。最小验收方法：在 XCTest 中对同一视图分别指定紧凑宽度（如 375pt）与常规宽度（如 1024pt）渲染快照或用 XCUITest 选择 iPad 模拟器目标（可复用 `Scripts/common.sh` 中已有的 `select_ipad_simulator` 函数构造 `-destination`），分别采集横屏、竖屏与分屏宽度截图。
7. **明确的验收标准**：① iPhone（紧凑宽度）模拟器下侧边栏折叠为单列导航且返回按钮可用；② iPad 横屏常规宽度下双栏/三栏同时可见、无横向溢出与文字截断（断言关键控件 `frame` 在屏幕边界内且互不重叠）；③ iPad 竖屏与分屏窄宽度下自动降级布局不崩溃；④ 旋转前后数据状态（例如选中项与滚动位置）不丢失。截图必须真实下载目验。
8. **潜在技术风险**：① **历史未实测**：本仓库虽然在 `project.yml` 声明支持 iPad（`1,2`），但**截至目前从未在 iPad 模拟器上跑过构建或测试**（当前状态为「理论支持但未在本仓库验证」），首次跑 iPad 目标需额外拉取/启动 iPad 模拟器，注意 15 分钟 Job 上限；② 硬编码固定宽高在 iPad 分屏或动态字体放大时溢出；③ `NavigationSplitView` 在紧凑宽度折叠时的选中状态同步 bug（iOS 各版本行为细节有差异）；④ 键盘弹出遮挡底部输入框（需用系统键盘避让与安全区，避免手工硬编码键盘高度）。

### 7. PDFKit

1. **在 PIOS 中的用途**：Research All-in-One 的学术论文 PDF 阅读（页面渲染、缩略图侧栏、文本选择与搜索、跳转到引用页码）；Study 的真题/讲义 PDF 阅读与分页定位；配合 PencilKit 实现手写批注叠加层（批注与 PDF 页面坐标映射）。
2. **是否可以免费验证**：**最小验证完全免费（0 元）**。PDFKit 为系统内置框架，测试用 PDF 可由程序用 Core Graphics PDF Context 直接生成，无需购买样张或账号。
3. **是否支持模拟器**：**支持（iOS 与 macOS 模拟器均支持）**。注意 `PDFView` 在 iOS 上是 UIKit 视图（`UIView`），在 SwiftUI 中需用 `UIViewRepresentable` 包装；在 macOS 上是 AppKit 视图（`NSView`），需用 `NSViewRepresentable` 包装。
4. **是否需要 Apple Developer Program**：**不需要**（无特殊付费 entitlement）。
5. **是否需要真机**：**基础渲染与文本提取不需要真机**；大 PDF 滚动帧率、内存峰值与手势跟手度建议真机测试。
6. **推荐的最小验证方法**：使用 `PDFView`（官方：[PDFKit PDFView](https://developer.apple.com/documentation/pdfkit/pdfview)）与 `PDFDocument`。最小 PoC：用 `UIGraphicsPDFRenderer`（或 macOS 对应 PDF context）在测试代码里生成一份 3 页、每页带已知文字（如 `PIOS-Page-1` 等）与简单图形的 PDF 写入临时目录；加载进 `PDFDocument` 断言页数与文本，再渲染 `page(at:)` 缩略图 `UIImage` 并计算非空白像素比例，最后在 SwiftUI 中通过 `UIViewRepresentable` 展示并用 XCUITest 截图。
7. **明确的验收标准**：① `PDFDocument(url:)` 非空且 `pageCount == 3`；② `document.string` 包含程序预写入的每页标记文本；③ 第 2 页渲染出的位图非全白（采样亮度/非背景像素比例达标）且尺寸大于 0；④ `PDFView` 的 `currentPage` 切换（`goToPage`）后索引正确变化；⑤ 对无效/损坏 PDF 数据初始化返回 `nil` 时 UI 展示友好错误而不是崩溃。
8. **潜在技术风险**：① 数百页扫描版大 PDF 一次性加载或连续渲染缩略图导致**内存峰值过高被系统杀死（Jetsam）**，必须按需渲染并限制缓存；② 在主线程做大图缩放/文本搜索导致滚动卡顿；③ **加密/密码保护 PDF**：`isLocked` / `unlock(withPassword:)` 流程与密码错误处理必须单独测，扫描版无文本层 PDF 提取不出文字（需要 OCR，属于另一项独立技术）；④ 手写批注叠加层坐标系（PDF 页面坐标 vs `PDFView` 视图坐标在缩放/旋转下的换算）容易错位；⑤ 扫描件图片版权与隐私：测试只用自制/公有领域 PDF，绝不上传用户私人 PDF 到公共仓库。

### 8. EPUB 阅读

1. **在 PIOS 中的用途**：Knowledge All-in-One 导入电子书/讲义/教材做知识摘录与双向链接；Study All-in-One 阅读无 DRM 的参考教材并跳转章节做题；Research 阅读长篇综述书籍。
2. **是否可以免费验证**：**最小验证免费（0 元）**。用自制无 DRM 的 `.epub` 测试包（EPUB 本质是 ZIP 压缩包，可用标准 ZIP 工具按 OCF 结构打包）即可免费验证解析与渲染。若采用开源库（如 Readium），其本身开源免费，但需核对许可证与集成成本；若未来要阅读商店购买的 DRM 版权书籍，则需合法 DRM 授权服务（通常涉及付费/版权授权）。
3. **是否支持模拟器**：**支持**。无论采用「自解析 ZIP + `WKWebView` 渲染 XHTML/CSS」还是开源阅读引擎，核心解析与 `WKWebView` 渲染都能在 iOS 模拟器与 macOS 上运行。
4. **是否需要 Apple Developer Program**：**基础自研解析与开源库集成不需要 ADP**。使用 `WKWebView` 不需要特殊付费 entitlement。
5. **是否需要真机**：**最小解析与章节渲染验收不需要真机**；翻页手势流畅度、字体渲染细节与大书性能建议真机补测。
6. **推荐的最小验证方法**：
   - **先明确关键平台事实**：Apple **没有**向第三方开发者提供可直接拿来渲染 EPUB 的原生公开框架（Apple Books 的内部解析渲染器不开放给普通 App 直接调用），切勿依赖私有 API。
   - **路线 A（最小可控自研）**：选一个小型纯 Swift ZIP 解压库（需先核对许可证与维护状态）或系统 Compression 能力组合，解析 EPUB 标准结构：`mimetype`、`META-INF/container.xml` → 定位 `.opf`（Package Document）→ 读取 manifest 与 spine 阅读顺序、解析 `toc.ncx` 或 EPUB 3 `nav.xhtml` 目录 → 用 `WKWebView`（官方：[WKWebView](https://developer.apple.com/documentation/webkit/wkwebview)）加载本地解包目录的章节 XHTML。
   - **路线 B（开源引擎评估）**：评估 [Readium Swift toolkit](https://github.com/readium/swift-toolkit)（开源阅读器工具包），适合需要完整分页/重排与多格式支持的长期方案，但依赖较重。
   - 测试数据：在测试 Setup 阶段用代码生成一个包含 2 个 XHTML 章节、1 张 SVG/PNG 插图与中文段落的合法 `.epub` 包（自造内容，无版权问题）。
7. **明确的验收标准**：① 正确解析 `container.xml` 找到 OPF 根文件路径（含子目录相对路径解析正确）；② 解析出 spine 顺序的 2 个章节 URL 与目录标题数组；③ `WKWebView` 加载第 1 章后，通过 `evaluateJavaScript("document.body.innerText")` 断言返回文本包含预置的中文句子；④ 跳转到第 2 章后网页内容随之更新；⑤ 对损坏 ZIP 或缺失 `container.xml` 的文件抛出明确错误而不崩溃。
8. **潜在技术风险**：① **DRM 版权红线**：带 DRM 的商业电子书不能自行破解或绕过保护（法律与合规风险），必须明确声明「最小 PoC 仅支持无 DRM 内容」，商业 DRM 需走官方授权 SDK/服务；② **解压安全**：恶意构造的 ZIP 可能包含 `../../` **路径穿越（Zip Slip）**覆盖沙盒外文件，或解压炸弹（体积极小压缩包解压出数 GB），必须校验目标路径前缀并限制解压总大小与文件数；③ **HTML/XSS 安全**：EPUB 内嵌脚本或外部资源请求应使用 `WKWebView` 配置限制（如限制导航代理只允许本地章节跳转、不自动加载不可信远程脚本）；④ 不同出版社 CSS 字体/竖排/固定版式（Fixed Layout）兼容性差异大，自研解析器做到「能读复杂排版」成本极高；⑤ 阅读位置记录（CFI 或百分比）跨字体大小调整后的精确恢复。

### 9. Markdown 与 LaTeX 渲染

1. **在 PIOS 中的用途**：AI All-in-One 的模型回答渲染（列表、代码块、表格、加粗链接与数学公式）；Research 的文献综述、数学推导笔记与 LaTeX 公式展示；Knowledge 的 Markdown 笔记编辑与预览；Study 的题干公式显示。
2. **是否可以免费验证**：**最小验证免费（0 元）**。Foundation 自带 `AttributedString(markdown:)` 与开源 KaTeX（MIT 许可）/ SwiftMath（需核对仓库许可证）均可免费使用。离线打包进 App 后不产生任何按次渲染费用。
3. **是否支持模拟器**：**完全支持**。`AttributedString` 富文本渲染与 `WKWebView` 内运行本地 KaTeX/MathJax 在模拟器上均可工作。
4. **是否需要 Apple Developer Program**：**不需要**。本地 HTML/JS 资源打包在 App Bundle 中通过 `loadFileURL` 加载即可，不需要付费 entitlement。
5. **是否需要真机**：**最小渲染正确性验收不需要真机**；超长笔记滚动性能、复杂公式排版视觉细节建议真机核对。
6. **推荐的最小验证方法**：分两层做最小验证，避免一上来就重依赖：
   - **Markdown 基础层**：使用 Foundation 原生 `AttributedString(markdown:options:baseURL:)`（官方创建方法列表已明确包含该方法：[Foundation Creation methods](https://developer.apple.com/documentation/foundation/creation-methods)，SwiftUI 展示见 [Text init(_:)](https://developer.apple.com/documentation/swiftui/text/init(_:)-1a4oh)）。需要完整 GFM 表格/代码高亮时可评估 `swift-markdown` 解析 AST + 自绘/AttributedString 转换（第三方库集成前须核对许可证与 Swift 版本兼容）。
   - **LaTeX 层（二选一或对比）**：
     - 路线 A：离线打包 KaTeX（官网：[KaTeX](https://katex.org/)，含 CSS/字体与 `katex.min.js`）到 `WKWebView` 本地 HTML 模板中，通过 `evaluateJavaScript` 调用 `katex.render(formula, element, {throwOnError: false})` 渲染，配合严格 CSP（`default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'` 或本地哈希白名单）禁止一切远程请求。
     - 路线 B：原生排版库 [SwiftMath](https://github.com/mgriebling/SwiftMath)（基于 iosMath 思路的 Swift 数学排版库，仓库已确认存在；**许可证、维护状态与当前 Xcode/Swift 6 编译兼容性必须在 PoC 前实测核实**），优点是不依赖 WebView、原生文字清晰度好。
7. **明确的验收标准**：① 输入含粗体、斜体、链接与列表的 Markdown 字符串，断言生成的 `AttributedString` 对应区间带有正确 `inlinePresentationIntent` / `link` 属性，且原始 `**` 标记不残留在纯文本显示中；② 输入行内公式 `$E=mc^2$` 与块级公式 `\frac{a}{b}`，KaTeX 方案通过 JS 返回值断言渲染后 DOM 内存在 `.katex` 节点且无 `.katex-error`（若配置 `throwOnError: true` 则断言合法公式不抛异常）；③ 对故意错误的 LaTeX（如未闭合 `\frac{`）界面显示降级提示而不是白屏崩溃；④ 截图目验公式上下标与分数线位置正确。
8. **潜在技术风险**：① **原生 `AttributedString(markdown:)` 能力边界**：适合基础行内样式与部分块级样式，对 GFM 表格、代码语法高亮和 LaTeX 数学排版**支持不完整**，不能指望它单独完成 PIOS 的公式渲染；② **WKWebView 安全风险**：如果把 AI 输出的未清洗 HTML/JS 直接塞进 HTML 字符串，可能造成脚本注入与隐私泄露，必须把公式/文本以参数形式传给 JS 渲染函数并对 HTML 转义、启用严格 CSP、拦截非本地导航；③ 离线打包 KaTeX 全套字体会增加 App 体积（数 MB 到十几 MB），需按需精简字体子集；④ 流式输出过程中公式定界符 `$...$` 尚未闭合会导致公式区闪烁报错（需增量渲染缓冲策略）；⑤ 超长一行公式横向溢出与复制公式源文本的可访问性。

### 10. PencilKit

1. **在 PIOS 中的用途**：Research 的数学推导手写草稿、论文 PDF 手写批注与公式圈画；Study 的手写解题步骤与错题订正；Knowledge 的手写灵感笔记与草图。
2. **是否可以免费验证**：**模拟器基础画布与数据模型验证完全免费（0 元）**。PencilKit 框架本身免费内置。
3. **是否支持模拟器**：**iPhone/iPad 模拟器支持 `PKCanvasView` 与 `PKDrawing`**（注意默认只响应 Apple Pencil，模拟器测试需设置 `drawingPolicy = .anyInput` 才能用鼠标/手指绘制）；**macOS 平台差异极大**：官方明确 `PKDrawing` 数据模型可在 macOS 使用（生成图像、序列化存取数据），但 `PKCanvasView` 是面向 iOS/iPadOS 与 Mac Catalyst 的 UIKit 控件（`UIScrollView` 子类），**不能默认原生 AppKit macOS 直接复用同一套画布视图**；原生 macOS 的画布实现需按目标 macOS SDK 单独核实或自研 AppKit 画布。
4. **是否需要 Apple Developer Program**：**不需要**（PencilKit 本身不需要特殊付费 entitlement）。
5. **是否需要真机**：**数据模型与模拟器绘制逻辑不需要真机**；但 **Apple Pencil 压感、倾斜角、低延迟跟手度、悬停预览（支持悬停的机型）与手掌防误触（palm rejection）必须在真实 iPad + 兼容 Apple Pencil 硬件上验证**（真机安装需开发者签名）。
6. **推荐的最小验证方法**：参考官方 `PKCanvasView`（[PKCanvasView](https://developer.apple.com/documentation/pencilkit/pkcanvasview)）。最小 PoC：在 iPad 模拟器 Target 中用 `UIViewRepresentable` 包装 `PKCanvasView`，设 `drawingPolicy = .anyInput`；测试中用代码构造 `PKStroke` / `PKDrawing`（或用 `UIBezierPath` + 自定义路径直接生成笔画数据 `PKDrawing(data:)` / 序列化往返）设置到 `canvasView.drawing`，验证 `drawing.dataRepresentation()` 编码与解码往返一致；调用 `drawing.image(from:scale:)` 渲染为 `UIImage` 保存 PNG 附件；XCUITest 中用鼠标拖拽手势在画布划一笔并断言 `drawing.strokes.count` 增加（若模拟器合成触摸手势笔画触发不稳定，以代码注入笔画 + 图像非空白像素断言作为硬验收，拖拽仅作辅助截图）。
7. **明确的验收标准**：① `PKDrawing` 序列化为 `Data` 再反序列化后，`strokes.count` 与非空字节长度保持一致；② 空白 `PKDrawing` 与画了一笔后的 `image(from:scale:)` 图像非空白像素数量明显增加；③ 用 XCUITest 在模拟器执行一次拖拽绘制后，若笔画数未增长则记录为「模拟器手势输入限制」而非谎报通过；④ 深浅色背景下导出的批注图片背景透明/叠加位置正确（截图核对）。
8. **潜在技术风险**：① **跨端误以为一套视图通吃**：把 iOS 的 `PKCanvasView` 当成 macOS 原生通用控件会直接编译失败或行为异常，macOS 端架构需单独设计（可考虑 Catalyst，但 Catalyst 与原生 AppKit 的分发、签名和窗口体验是另一条路线）；② 模拟器默认 `drawingPolicy = .pencilOnly` 导致鼠标画不出笔画的低级误判；③ 大画布长时间书写产生数百 MB 笔画数据，直接全量塞进 SwiftData 字段会拖慢加载（建议存独立文件/增量数据）；④ Pencil 压感/倾斜只在真机硬件生效，模拟器测试通过绝不等于 Apple Pencil 体验达标；⑤ 手写批注叠加 PDF 时的坐标变换（缩放/翻页/旋转）漂移。

### 11. iCloud Drive

1. **在 PIOS 中的用途**：Knowledge 笔记库与附件通过 iCloud Drive 在多设备间存放与同步；Research 论文 PDF 放入 iCloud Drive 后跨 Mac/iPad/iPhone 阅读与上传导入；用户通过系统文件选择器从 iCloud Drive 选取 Notion 导出包、题库文件或文献上传到 PIOS。
2. **是否可以免费验证**：**分两层**：① 本地沙盒文件 + 文件选择器代码逻辑：免费；② 真实 iCloud 云端容器同步（ubiquity container）：需要登录 iCloud 账号且涉及 iCloud capability 签名（通常需要付费 ADP）。**绝不**把在 GitHub 无头 Runner 登录私人 Apple ID 当作免费验证手段（安全红线禁止）。
3. **是否支持模拟器**：**部分支持**。模拟器支持本地文件系统与 `UIDocumentPickerViewController` 打开文件 App（可导入模拟器「文件」App 本地「在我的 iPhone/iPad 上」目录中的测试文件）；模拟器设置里虽然能登录 iCloud 并开启 iCloud Drive，但同步稳定性、后台下载与真机存在差异，且**云端 CI 不登录任何私人 iCloud 账号**。
4. **是否需要 Apple Developer Program**：**区分场景**：① 通过 Document Picker 让用户主动选一个外部文件并导入 App 沙盒：**不需要 ADP**；② 声明 App 自有 ubiquity container（`com.apple.developer.ubiquity-container-identifiers` entitlement）实现 App 文档自动出现在 iCloud Drive 并跨设备同步：**需要 iCloud capability 与签名 profile，通常需付费 ADP**（[FileManager.url(forUbiquityContainerIdentifier:)](https://developer.apple.com/documentation/foundation/filemanager/url(forubiquitycontaineridentifier:)) 文档明确要求在 `.entitlements` 声明 `com.apple.developer.ubiquity-container-identifiers`）。
5. **是否需要真机**：**最小「本地导入/导出与安全作用域文件访问」验收不需要真机**；真实 iCloud Drive 多设备文件同步、弱网/未下载占位文件下载体验**必须在登录测试 iCloud 账号的真机或已授权本地环境验证**。
6. **推荐的最小验证方法**：分两档（本轮只规划，均不登录私人账号）：
   - **免费档（无 iCloud 登录）**：验证 App 沙盒 Documents 目录读写 + 自定义 `UIDocumentPickerViewController`（官方：[UIDocumentPickerViewController](https://developer.apple.com/documentation/uikit/uidocumentpickerviewcontroller)）导入逻辑。针对外部文件 URL 必须走 `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()` 配对调用，读取用 `NSFileCoordinator` 协调；若需持久访问权限保存 **security-scoped bookmark**（`bookmarkData`）而非直接存 URL。在单元测试中直接调用导入函数传入本地测试 PDF/文本 URL，验证复制进沙盒与 bookmark 创建/解析恢复。
   - **授权档（仅在用户明确提供测试 iCloud 环境时）**：本地 Xcode 登录专用测试 Apple ID，在模拟器或真机验证 ubiquity container 写入、`NSMetadataQuery` 查询、`startDownloadingUbiquitousItem` 下载占位文件与冲突版本处理。
7. **明确的验收标准**：① 导入测试文件后，目标沙盒目录存在同名文件且 SHA-256 哈希与源文件完全一致；② security-scoped resource 访问前后 `start`/`stop` 严格配对（不泄露文件句柄/权限），对无权限直接读取的路径能捕获错误并提示；③ 保存 bookmark 后重新通过 `URL(resolvingBookmarkData:)` 解析能拿到可访问 URL（或正确标记 bookmark 失效并清理）；④ 开启 ubiquity container 的授权档验收标准（待授权后执行）：设备 A 写入测试文件后，设备 B 在限定时间内通过 metadata query 观察到文件并下载成功、内容哈希一致。
8. **潜在技术风险**：① **Security-scoped URL 陷阱**：文件选择器回调返回的 URL 离开回调或重启后不能直接访问，不调用 `startAccessingSecurityScopedResource` 会报权限拒绝；② **占位文件未下载**：iCloud 优化存储下文件可能只有元数据没有本地内容（dataless file），直接 `Data(contentsOf:)` 可能触发同步阻塞下载或超时失败，必须先检查下载状态并用 `NSFileCoordinator` 协调；③ 多设备同时离线编辑同一文件产生冲突副本（`NSFileVersion` 冲突解决）；④ **隐私与账号风险**：在公共 CI 登录私人 iCloud 会暴露私人云端文件并可能触发 Apple ID 安全锁定，必须严格禁止；⑤ ubiquity 目录查询首次调用慢，官方明确要求 `url(forUbiquityContainerIdentifier:)` **不要放主线程调用**。

### 12. CloudKit

1. **在 PIOS 中的用途**：作为 iCloud 同步方案之一，用于 Knowledge 笔记/卡片结构化记录跨苹果设备同步（`CKRecord`）、Research 文献元数据同步、Study 答题进度与错题记录同步；可选 `CKAsset` 同步小附件；与 PIOS 自部署私人服务器后端的关系需明确（纯 iCloud 同步走 CloudKit，跨平台含 Web 则 CloudKit Web Services 又是另一套鉴权方案）。
2. **是否可以免费验证**：**完整 CloudKit 容器读写验证需要付费 Apple Developer Program（$99/年）**（CloudKit 服务本身有免费配额，但**开启 CloudKit capability 与 iCloud Container 的前提是有效的付费 ADP 会员资格**）。因此当前未购买 ADP、未获付费授权的状态下，**本项目阶段只能免费验证纯数据序列化与本地 Mock 层，不能验证真实 CloudKit 链路**。另需专门测试 Apple ID（绝不能使用用户私人 iCloud 数据）。
3. **是否支持模拟器**：**有条件支持**。在已正确配置 iCloud capability + CloudKit entitlement 并完成签名的 App 中，模拟器登录测试 iCloud 账号后可连接 CloudKit Development（Sandbox）环境；但未签名 entitlement 的免费模拟器构建会缺少 container 授权而失败，模拟器同步还常需要前后台切换触发拉取。
4. **是否需要 Apple Developer Program**：**是，完整验证必须**。Apple 官方文档 [Enabling CloudKit in your app](https://developer.apple.com/documentation/cloudkit/enabling-cloudkit-in-your-app) 明确要求确认有效的 Apple Developer Program 会员资格与相应权限，并配置 iCloud capability、CloudKit 服务与 Container 标识符。
5. **是否需要真机**：**最小 CloudKit 联调可在配置好 entitlement 的模拟器上做**，但正式同步可靠性、订阅推送唤醒、后台同步与配额行为必须真机验证（真机需签名安装，通常需付费 ADP）。
6. **推荐的最小验证方法**：
   - **当前免费阶段（不需要 ADP、不需要 iCloud 登录）**：只把 CloudKit 的 `CKRecord` ↔ PIOS 本地模型（如笔记标题、正文、标签、更新时间、记录 ID）的**双向映射与冲突合并纯函数**抽出来做单元测试（`CKRecord` 本身作为数据容器在本地可创建与读写键值，不联网就不需要容器授权），并抽象 `SyncBackend` 协议用内存 Fake 实现测试同步状态机。此阶段结论只能写「同步数据映射逻辑本地单测通过（如未来执行）」，**不得写成 CloudKit 已验证**。
   - **未来付费且获授权阶段**：使用 `CKContainer`（官方：[CKContainer](https://developer.apple.com/documentation/cloudkit/ckcontainer)）指定专用测试 container，调用 `privateCloudDatabase` 执行 `save` / `fetch(withRecordID:)` / `modifyRecords` 与 `CKQuery` 查询，并订阅 `CKDatabaseSubscription` 验证增量变更。
7. **明确的验收标准**：① 免费阶段：模型转 `CKRecord` 再转回模型的往返测试字段 100% 一致（含 Date、Double、数组与中文长文本），冲突合并函数按版本/时间戳规则幂等；② 付费授权阶段：向测试 `privateCloudDatabase` 保存一条 `CKRecord` 成功返回 `recordID`；立即用 `fetch` 按 `recordID` 取回，断言字段值一致；更新后再删除，删除后 `fetch` 返回预期 `CKError.unknownItem`；③ 断网/未登录 iCloud 时正确返回 `CKError.notAuthenticated` 或网络错误并在 UI 层给出可理解提示，不静默丢数据。
8. **潜在技术风险**：① **付费门槛与账号风险**：未购买 ADP 前真实 CloudKit 不可验证；在无头 CI 登录私人 iCloud 有隐私与封号风险，必须只用专门授权的测试账号；② **Schema 部署不可逆细节**：CloudKit Dashboard 中 Development 环境可以方便改 schema，但**部署（Deploy）到 Production 后字段/记录类型只能新增不能随意删除或改类型**，早期设计错误会长期遗留；③ **记录大小与字段类型限制**：单条 `CKRecord` 有大小上限（超大正文不能整条硬塞字符串，附件必须走 `CKAsset`），且 `CKAsset` 临时文件生命周期若被提前清理会导致上传失败；④ **配额与限流**：iCloud 账户存储配额、API 请求速率限制（`CKError.requestRateLimited` / `quotaExceeded`）需要退避处理；⑤ **同步延迟与模拟器怪癖**：CloudKit 不是实时强一致数据库，多设备同步有秒级到分钟级延迟，模拟器常需手动切后台再切回才触发同步；⑥ **Web 端与跨平台限制**：CloudKit 原生面向 Apple 生态，PIOS 还要支持 Web 客户端，若选择 CloudKit 需额外评估 CloudKit JS / Web Services 的 Apple ID 登录限制，或改为「私人服务器为主、CloudKit 仅为可选苹果端同步层」。

### 13. 音频录制与播放

1. **在 PIOS 中的用途**：AI All-in-One 的语音输入（配合语音识别转文字）与语音播报/多模态语音对话；Study 的英语/托福听力材料播放、口语跟读录音与对比；Knowledge 的语音速记备忘录；Watch 端的快捷语音备忘。
2. **是否可以免费验证**：**播放解码与播放器状态机验证基本可免费做；真实麦克风录音在无头云端 Runner 上存在硬件不确定性，不能保证免费验证成功**。若模拟器音频会话/输入设备在 CI 不可用，录音链路需在本机或真机验证（真机安装需开发者签名）。
3. **是否支持模拟器**：**部分支持**。播放（`AVPlayer` / `AVAudioPlayer`）在模拟器上一般可用（依赖 macOS 宿主机音频输出设备/音频会话路由）；录音（`AVAudioRecorder`）依赖宿主机是否有可用麦克风输入源。**GitHub 无头云端 macOS VM 很可能没有真实麦克风硬件或输入路由**，因此模拟器上「录音文件生成且包含非静音声波」在云端 CI 上属于**未验证、存在失败风险**的项目。
4. **是否需要 Apple Developer Program**：**模拟器编译与录音权限声明不需要 ADP**。注意：iOS 必须在 Info.plist 配置 `NSMicrophoneUsageDescription` 并运行时请求麦克风权限；若要真机**后台持续录音/后台播放音频**，需声明 Background Modes（`audio`），模拟器基础调试不需要付费，但分发真机仍需开发者签名。
5. **是否需要真机**：**真实拾音质量、麦克风权限弹窗全流程、蓝牙耳机路由切换、来电中断恢复、后台音频与 watchOS 扬声器外放限制必须真机验证**。真机安装本身需签名（免费 7 天签名可本地调试或付费 ADP）。
6. **推荐的最小验证方法**：
   - 录音官方接口是 **AVFAudio** 下的 `AVAudioRecorder`（官方：[AVAudioRecorder](https://developer.apple.com/documentation/avfaudio/avaudiorecorder)），不要写错为 `avfoundation/avaudiorecorder`。
   - 配置 `AVAudioSession` category 为 `.record` 或 `.playAndRecord`（播放测试用 `.playback`），Info.plist 加入 `NSMicrophoneUsageDescription`。
   - **测试拆两路**：① **播放硬验收（不依赖麦克风）**：测试 Bundle 内置一段代码程序合成的短 WAV 文件（例如用 PCM 正弦波公式在代码里生成 1 秒 440Hz 单声道 WAV，避免版权与素材文件问题），用 `AVAudioPlayer` / `AVPlayer` 播放，断言 `duration` 约等于 1 秒、`play()` 返回 `true` 或播放进度推进；② **录音软/条件验收**：在模拟器调用 `AVAudioRecorder` 录制 2 秒，先请求 `AVAudioSession.sharedInstance().requestRecordPermission`（新系统 API 版本注意使用 `AVAudioApplication.requestRecordPermission`），检查是否授予权限及是否生成非空 `.m4a` 文件；若无麦克风输入源或权限/会话失败，**如实输出诊断日志并将「真实麦克风拾音」标记为未验证**（在无头 CI 不让整条流水线因此挂死，或将录音测试做成显式独立可选项）。
7. **明确的验收标准**：① 合成 WAV 能被播放器成功加载，断言 `duration` 误差在 ±0.05 秒内，`currentTime` 在播放后推进；② 录音授权被拒（`.denied`）时 App 不崩溃且给出引导去设置页的提示；③ 若环境支持录音，停止录制后输出文件存在、`AVAudioFile`/`AVAudioPlayer` 能读出时长大于 0，且音频数据峰值/平均振幅高于纯静音阈值（证明不是录了一段全 0 空数据）——**这一条在无头 CI 未实测前不得预填通过**；④ 播放结束后 `AVAudioSession` 能正确 deactivate，不抢占其他音频。
8. **潜在技术风险**：① **无头 CI 无声卡/无麦克风**：云端 Linux/Windows 思维不适用于 macOS 音频栈，`AVAudioSession` 激活失败或输入端口为空是常见现象，必须设计「环境探测失败时如实报告而非伪造音频文件」；② `AVAudioRecorder` 模块归属写错（AVFAudio）或混淆模拟器与真机的权限弹窗行为；③ **音频会话 category/模式冲突**：`.record` 会默认关闭扬声器外放（需配 `.defaultToSpeaker` 选项）并压低其他 App 音量；④ **后台录音合规**：声明 `audio` 后台模式却做非音频用途会被 App Store 审核拒绝；⑤ 手表端播放 API 陷阱：watchOS 旧的 `WKAudioFilePlayer` 已自 watchOS 6 起废弃（官方：[WKAudioFilePlayer](https://developer.apple.com/documentation/watchkit/wkaudiofileplayer)），Watch 端应评估 `AVPlayer` 播放方案并核对真机外放/蓝牙耳机限制；⑥ 录音格式（`.m4a` AAC）转码耗时与采样率设置影响文件大小。

### 14. WidgetKit

1. **在 PIOS 中的用途**：Study 今日待复习记忆卡片数量与快捷翻卡预览、今日考试倒计时与打卡连续天数；Knowledge 每日知识回顾卡片；AI All-in-One 后台研究任务完成状态速览与点击 Deep Link 直达结果。
2. **是否可以免费验证**：**Widget Extension 编译 + Timeline 逻辑纯函数单测完全免费（0 元）**；跨进程 App Groups 数据共享与桌面端到端体验建议付费 ADP 签名并真机验证（详见第 4 点）。
3. **是否支持模拟器**：**支持**。Widget Extension 可以构建到模拟器 SDK，模拟器桌面（SpringBoard）支持添加小组件；但在**无头 CI Runner 上自动把小组件加到桌面并肉眼核对截图非常繁琐且不稳定**（涉及与模拟器 SpringBoard 交互、桌面编辑手势与坐标），不作为无头 CI 的首选硬验收。
4. **是否需要 Apple Developer Program**：**基础编译与 Extension 本身不需要 ADP**（模拟器 Target 构建 `CODE_SIGNING_ALLOWED=NO` 可编译 Extension）；**App Groups 共享容器跨进程读写**依赖 `com.apple.security.application-groups` entitlement，通常需要配置 App ID 与开发者团队 profile（付费 ADP 更稳妥；模拟器本地 ad-hoc/开发签名对 App Groups 的支持需按具体 entitlement 实测，不预先承诺）。
5. **是否需要真机**：**Timeline 逻辑与 Extension 编译不需要真机**；真实桌面刷新调度、后台刷新预算、点击小组件跳转 App 指定页面与 StandBy/锁屏小组件效果需真机验证。
6. **推荐的最小验证方法**：采用官方 `TimelineProvider`（文档：[TimelineProvider](https://developer.apple.com/documentation/widgetkit/timelineprovider)）。最小 PoC：① 新建一个最小 Widget Extension Target（仅在未来获批实施时创建），把 entry 构造、未来时间点生成、空数据占位逻辑全部写成**不依赖 WidgetKit 运行环境的纯 Swift 函数/结构体**；② 在普通 XCTest 单测里直接调用纯函数生成 timeline entries，并用普通 SwiftUI 预览渲染逻辑或把 View 截图（可借助测试宿主 App 渲染 Widget 的 entry view 或用 `ImageRenderer` 生成位图验证非空）；③ 编译 Widget Extension Target 确认 `xcodebuild` 成功。
7. **明确的验收标准**：① 纯函数 `entries(for:)` 对给定「3 张待复习卡片」输入返回正确数量的 entry、日期单调递增、非空文案正确；② `getSnapshot` 与 `getTimeline` 的纯逻辑层在无网络/无共享数据时返回兜底 entry 而不是崩溃；③ Widget Extension Target 在模拟器 SDK 下 `BUILD SUCCEEDED`；④ `ImageRenderer` 渲染出的小组件视图位图尺寸非零且非纯色（仅作辅助，真桌面显示仍标未验证）。
8. **潜在技术风险**：① **刷新预算是系统控制的**：官方文档说明用户正常使用情况下系统会限制每日 timeline 刷新次数（例如每天几十次量级，具体由系统决定，Xcode 调试时宽松），不能设计成「每分钟精确刷新 AI 进度」；② **小组件内存上限严格**：复杂 SwiftUI 视图或大图片解码超出小组件内存限额会被系统直接杀掉显示空白占位，图片必须提前降采样；③ **时间线政策误用**：把 `TimelineReloadPolicy` 设成 `.never` 或时间戳不合理导致小组件一直不更新；④ **主 App 与 Extension 数据隔离**：App 直接写在自家沙盒的文件，Widget Extension **读不到**，跨进程共享必须配 App Groups 共享容器或共享 UserDefaults（suiteName），而 App Groups 又牵涉签名 entitlement；⑤ 无头 CI 自动化桌面添加小组件的 XCUITest 极不稳定。

### 15. App Intents

1. **在 PIOS 中的用途**：让用户通过 Siri 语音、快捷指令（Shortcuts App）、Spotlight 搜索快捷操作直接触发 PIOS 功能：AI All-in-One「问 PIOS 一个问题 / 新建 Agent 任务」；Knowledge「快速记一条笔记 / 记录灵感」；Study「开始今日 10 道错题复习」；Research「把这篇文献加入待读列表」。
2. **是否可以免费验证**：**App Intent 的 `perform()` 业务逻辑与参数解析单元测试完全免费（0 元）**；`AppShortcutsProvider` 编译免费；Siri 语音唤醒、Spotlight 完整索引与系统级 Shortcuts 端到端触发需要真机测试，免费开发者个人签名可在真机调试，上架分发需 ADP。
3. **是否支持模拟器**：**部分支持、系统级入口行为不稳定**。App Intents 代码编译与普通 XCTest 直接调用 `perform()` 完全支持；但在模拟器里通过 Shortcuts App 查看/执行 App Shortcuts、Spotlight 索引展示、Siri 语音端到端识别的表现随 iOS 版本存在差异和不稳定性（社区有模拟器 App Shortcuts 执行异常反馈，未经官方确认），**模拟器系统入口验收只能作参考，不能替代真机**。
4. **是否需要 Apple Developer Program**：**基础 App Intent 本身不需要特殊付费 entitlement**（`AppIntent` / `AppShortcutsProvider` 属于框架能力，不像 CloudKit 那样强制付费容器）。但真机安装需要签名（免费个人开发者账号可做基础调试，受 Apple ID 限制；TestFlight/分发需付费 ADP）。
5. **是否需要真机**：**代码层 `perform()` 验收不需要真机**；**Siri 语音意图识别、真实 Spotlight 搜索建议、快捷指令自动化与锁屏执行权限（`authenticationPolicy`）必须真机验证**。
6. **推荐的最小验证方法**：参考官方 `AppIntent` 协议（文档：[AppIntent](https://developer.apple.com/documentation/appintents/appintent)）。最小 PoC：定义一个简单 `struct CreateQuickNoteIntent: AppIntent`（iOS 16+ 核心能力，项目 iOS 17 满足），声明 `static let title`、一个 `@Parameter(title: "内容") var content: String` 与可选 `@Parameter` 数量，实现 `func perform() async throws -> some IntentResult` 调用纯 Swift 的 `NoteStore` 写入一条假笔记（测试时注入内存仓储，避免碰真实用户数据库）；声明一个最小 `AppShortcutsProvider` 提供 1 条短语。XCTest 中直接实例化该 Intent、设置 `content = "测试灵感"`，调用 `try await intent.perform()`。
7. **明确的验收标准**：① 代码层单测：调用 `perform()` 后断言注入的测试存储中新增了 1 条笔记且文本精确等于 `"测试灵感"`，返回结果类型符合声明；② 参数校验：传入空字符串（若业务不允许为空）时按预期抛出 `ValidationError` 或自定义错误而非写入脏数据；③ 编译层：包含 `AppShortcutsProvider` 的 App Target 在模拟器 SDK 下 `BUILD SUCCEEDED`，且 `perform()` 函数保持轻量快速（不含主线程死锁）；④ 真机层（单独标注）：在真机 Shortcuts App 能搜索到该 Shortcut、手动运行成功、Siri 说出指定短语能触发——**无真机测试时一律标「未验证」**。
8. **潜在技术风险**：① **代码单测通过 ≠ Siri/Spotlight 通过**：`perform()` 只是一个普通 Swift 异步函数，单测全绿完全不能证明 Siri 能正确识别参数或系统索引已收录；② **模拟器系统级入口不稳定**：Shortcuts App 在模拟器中索引刷新慢或执行报错，容易让新手误判为自己的代码写错；③ **执行环境与并发隔离**：App Intent 在系统扩展/后台进程环境执行时可能独立于主 App 进程，`perform()` 里不能直接假设主 App 内存单例已初始化或主界面已加载，数据访问要自包含、线程安全；④ **认证与隐私**：涉及读取私人笔记的 Intent 若未合理设置 `authenticationPolicy`（如要求设备解锁），可能在锁屏 Siri 场景泄露隐私；⑤ `@available` 版本差异：部分新参数类型、`parameterSummary` 语法与 `supportedModes`（如新版后台执行模式）有较高系统版本要求，部署目标 iOS 17 下使用 iOS 26 新 API 需加 `if #available` 或放弃低版本支持，必须按当时目标 SDK 核对。

### 16. WatchConnectivity

1. **在 PIOS 中的用途**：iPhone 与 Apple Watch 客户端之间的数据同步：Study 在手表上刷几道口算/单词卡并同步进度到手机；Knowledge 手表端快速记录灵感和计数；AI All-in-One 手表端发起简短语音提问并把结果推回手表显示；当前仓库则用计数器数值演示手机 ↔ 手表同步。
2. **是否可以免费验证**：**代码编译、会话激活状态机与本地消息合并逻辑可以免费验证**；**跨设备真实投递验证需要真机签名安装（免费个人开发者签名理论可用于本地调试，但配对配置繁琐，长期稳定调试通常用付费 ADP）**，真机硬件（iPhone + Apple Watch）是硬成本。
3. **是否支持模拟器**：**有限支持**。模拟器支持 `WCSession.isSupported()` 检查与 `activate()` 激活回调流程；**模拟器不支持 `transferUserInfo` / `transferFile` 的真实跨设备投递**（本项目既有结论与官方说明一致），双向配对模拟器链路也不能替代真机同步验收。
4. **是否需要 Apple Developer Program**：**模拟器内编译与激活测试不需要 ADP**；**把 iOS App 与配套 Watch App 安装到真机需要开发者签名与配对 Provisioning Profile**（免费个人团队签名在真机调试受 7 天有效、设备数与配套安装限制影响，付费 ADP 流程完整可靠）。
5. **是否需要真机**：**跨设备数据同步验收必须真机**：需要一台真实 iPhone 与一块已配对的 Apple Watch。
6. **推荐的最小验证方法**：基于 `WCSession`（官方：[WCSession](https://developer.apple.com/documentation/watchconnectivity/wcsession)）。
   - **免费模拟器层**：单测验证 `WatchConnectivityBridge` 的状态判断（未激活时 `sendCount` 安全返回不崩溃、`activationState` 判断正确）、消息字典键值编解码（`["count": value]`），并在模拟器运行 XCUITest 确认 App 内调用 `activate()` 不崩溃。可复用本仓库已有的 `CounterStore.setValueFromCompanion` 合并函数做纯逻辑单测。
   - **真机层（未来获授权时）**：在已配对的真 iPhone + Apple Watch 上安装 iOS 与 watchOS App，手机点击 +1 后调用 `transferUserInfo(["count": value])`，手表端 `session(_:didReceiveUserInfo:)` 接收并更新 UI；再测手表端反向 `transferUserInfo` 回传手机。
7. **明确的验收标准**：① 模拟器层：模拟器 `xcodebuild build` 对 iOS 与 watchOS Target 均成功；`CounterStore` 接收伴生值合并后 `displayValue` 正确；`WCSession` 未激活时不调用发送 API（断言无异常）；② 真机层（未做前必须标「未验证」）：手机端计数从 0 改为 5 后，手表端在合理时间窗（例如 60 秒内）收到回调并显示 5；手表端反向修改后手机端一致；③ iOS 端 `WCSessionDelegate` 完整实现 `sessionDidBecomeInactive` / `sessionDidDeactivate`（并在 deactivate 后重新 `activate()`）以支持多手表配对切换。
8. **潜在技术风险**：① **当前仓库真实状态**：本仓库 `Sources/iOS/AppleDevPlaygroundiOSApp.swift` 的 `WatchConnectivityBridge` 与 watchOS 对应桥接代码已在 `62180dd` **iOS 与 watchOS 模拟器构建中编译通过**（✅ 编译验证），但 `transferUserInfo` 跨设备同步**从未在真机验证**（模拟器不支持），属于「部分验证通过（仅编译与框架接入）」；② `activationState != .activated` 时直接调用 `sendMessage`/`transferUserInfo` 会抛异常或静默丢弃，发送前必须检查状态或排队；③ 高频连续点击计数若用 `sendMessage` 容易丢包/限流，而 `transferUserInfo` 是排队传输有延迟，需明确选用语义（当前计数合并可用 `updateApplicationContext` 只保留最新状态更适合防积压）；④ 后台/锁屏延迟与手表 App 未启动时 `isWatchAppInstalled` 判断；⑤ 两端 schema 版本不一致导致旧版手表解析新版字典字段失败。

### 17. APNs（远程推送）与本地通知 / 模拟推送区分

> **极易混淆的三层能力，规划时必须严格分开，不能用低层通过冒充高层 APNs 已验证。**
> - **第 A 层 · 本地通知**（`UNUserNotificationCenter` 本地 `UNTimeIntervalNotificationTrigger`）：不联网、不需要服务器、不需要 APNs。
> - **第 B 层 · `.apns` payload 文件模拟推送**（`xcrun simctl push <device> <bundle-id> payload.apns`）：只是把一段写好的通知 payload **直接注入模拟器的通知子系统**，不经过 APNs 服务器、不需要 device token、不需要 Push Notifications entitlement。
> - **第 C 层 · 真实 APNs 远程推送**：App 调用 `registerForRemoteNotifications()` → 从 APNs 获得 device token → 上传给后端 → 后端使用 APNs Auth Key（`.p8`）向 Apple 推送服务器（Sandbox 或 Production）发请求 → APNs 真实下发到设备。**只有这一层才是真正的 APNs 链路验证**。

1. **在 PIOS 中的用途**：AI All-in-One 深度研究/远程 Claude Code 长任务在私人服务器跑完后，向手机发送「任务已完成，点击查看结果」推送（点击 Deep Link 直达会话）；Study 每日记忆卡片复习提醒与考试倒计时提醒（适合本地通知或定时服务端推送）；后端自动化监控告警推送到用户设备。
2. **是否可以免费验证**：
   - 第 A 层本地通知：**完全免费（0 元）**。
   - 第 B 层 `simctl push` 本地注入：**完全免费（0 元）**。
   - 第 C 层真实 APNs：**需要付费 Apple Developer Program**（开启 App ID 的 Push Notifications 服务与 `aps-environment` entitlement，并生成 APNs Auth Key `.p8`）；此外云端模拟器接收真实 APNs 还受宿主机硬件芯片门槛约束（见第 3 点），因此在当前免费 Intel 无头 Runner 上**不能当作已可免费验证**。
3. **是否支持模拟器**：
   - 第 A 层：**支持**（需处理通知权限授权，可写测试辅助或在模拟器预授权）。
   - 第 B 层：**支持**（专门机制就是给模拟器测试 payload 展示与点击路由用的）。
   - 第 C 层（真 APNs Sandbox 注册到模拟器）：Xcode 14 起 Apple 允许满足条件的模拟器向 APNs Sandbox 注册，但官方条件要求 **iOS 16+ 模拟器、macOS 13+ 主机，且 Mac 为 Apple silicon 或带 T2 安全芯片的机型**。**本仓库默认 Runner `macos-26-intel` 已实测 CPU 是 Intel Core i7-8700B（非 Apple silicon）**，是否具备 T2 未实测确认，且社区有云端虚拟化环境收不到 APNs token 回调的反馈。因此：**在当前 `macos-26-intel` Runner 上，真实 APNs→模拟器链路按「当前不支持 / 未验证（受硬件门槛限制，不能承诺支持）」处理**；若未来改用 `macos-26`（arm64 标准免费 Runner）也必须先征得用户同意并实测 token 回调是否可用。
4. **是否需要 Apple Developer Program**：
   - 第 A、B 层：**不需要**（不需要 `aps-environment` entitlement，模拟器 `CODE_SIGNING_ALLOWED=NO` 即可测通知展示与回调）。
   - 第 C 层：**需要付费 ADP**。Apple 官方 [Registering your app with APNs](https://developer.apple.com/documentation/usernotifications/registering-your-app-with-apns) 明确要求在开发者账号启用 Push Notifications 服务并启用 App 的 Push Notifications capability（`aps-environment` entitlement）。
5. **是否需要真机**：
   - 第 A 层：**最小基本验收不需要真机**（模拟器可收本地通知），但真实锁屏/静音开关/专注模式行为建议真机核对。
   - 第 B 层：**不需要真机**（它本来就是模拟器机制；真机对应的是 Xcode Devices 窗口或 Push Notification Console 之外的本地工具流程，不走 `simctl push`）。
   - 第 C 层：**强烈建议直接以真机为最终验收标准**（真 iPhone + 付费签名安装 + APNs Sandbox/Production 推送）。真机才能完整验证后台唤醒、通知扩展（Notification Service Extension）真实远程触发、锁屏推送可靠性与 Production 环境。
6. **推荐的最小验证方法**：
   - **第 A 层（本地通知，免费首选）**：使用 `UNUserNotificationCenter.current()` 请求 `.alert, .sound` 权限，构造 `UNMutableNotificationContent`（标题 `"PIOS 学习提醒"`、正文测试字符串、`userInfo = ["deepLink": "pios://review/today"]`）与 5 秒 `UNTimeIntervalNotificationTrigger`，XCUITest 中用拦截/处理系统通知权限弹窗（或模拟器预授权策略），把 App 切到后台，等待通知横幅出现，再点击横幅断言 App 回到前台并打开对应路由页面。
   - **第 B 层（`.apns` 注入，免费补充）**：在测试脚本里生成一个临时 `payload.apns` JSON 文件（含 `"aps": {"alert": {"title": "模拟推送测试", "body": "仅本地注入，未走 APNs"}, "sound": "default"}`，**不提交含敏感数据的文件**，测试完清理），执行 `xcrun simctl push booted <bundle-id> payload.apns`；随后在 `UNUserNotificationCenterDelegate` 的前台接收回调（`willPresent`）或 XCUITest 通知断言中验证收到该标题与 `userInfo`。**报告中必须明确写「验证的是本地注入展示与路由，不是 APNs 服务器链路」**。可参考官方通知测试工具说明 [Testing notifications using the Push Notification Console](https://developer.apple.com/documentation/usernotifications/testing-notifications-using-the-push-notification-console)（Console 也可用于向已注册真机发测试推送，但仍需 entitlement 与 token）与 [Setting up a remote notification server](https://developer.apple.com/documentation/usernotifications/setting-up-a-remote-notification-server)。
   - **第 C 层（真 APNs，仅在用户购买 ADP 并明确授权后执行）**：启用 Push Notifications capability；App 启动时调用 `registerForRemoteNotifications()`，在 `didRegisterForRemoteNotificationsWithDeviceToken` 获取 token（转 hex 字符串但**不落公开日志明文**，通过 GitHub Secrets/受保护变量传给后端测试脚本）；后端用 APNs Auth Key `.p8`（存 GitHub Secrets，JWT 签名 ES256）向 `https://api.sandbox.push.apple.com` 发送 HTTP/2 POST 推送，断言 Apple 返回 HTTP **200** 且响应头含 `apns-id`，随后真机收到系统通知并验证点击 Deep Link。
7. **明确的验收标准**：
   - **第 A 层验收**：① 授权后本地通知在触发时间到达时进入 `UNUserNotificationCenter` 已交付通知列表（`getDeliveredNotifications` 非空或回调命中）；② 点击通知后 App 解析 `userInfo["deepLink"]` 跳转到指定页面（断言目标页面标识控件出现）。
   - **第 B 层验收**：① `simctl push` 命令退出码为 0；② App 的通知 delegate 收到 `title == "模拟推送测试"` 且 `body` 匹配的 `UNNotification`，或模拟器通知中心真实出现该横幅（截图目验）；③ 测试报告文字明确标注「B 层本地注入通过，C 层真实 APNs 未验证」。
   - **第 C 层验收（未授权/未实测前绝不打勾）**：① 真机成功回调 device token（长度不硬编码，以实际返回 `Data` 为准）；② 服务端收到 APNs 返回 HTTP 200 与有效 `apns-id`（若返回 400/403/410 必须读取 `reason` 如 `BadDeviceToken`、`InvalidProviderToken` 并如实判失败）；③ 真机在锁屏/后台状态下实际收到推送横幅并可点击跳转指定页面，附真机实拍截图。
8. **潜在技术风险**：① **三层混淆虚报**：最常见错误就是拿 `simctl push` 成功去汇报「APNs 推送已验证」，本项目严格禁止；② **模拟器硬件门槛与云端差异**：`macos-26-intel`（Intel i7-8700B）不满足官方「Apple silicon 或 T2」的明确条件，即使在本地 Mac 跑通模拟器 APNs，也不代表云端 VM 能拿到 token；③ **device token 不固定**：Apple 官方强调 token 可能变化、**不应硬编码长度、不应永久缓存复用**，每次启动都调用 `registerForRemoteNotifications()`，收到新 token 要更新到服务器（注意去重上传）；④ **Sandbox 与 Production 环境错配**：Debug 签名（`aps-environment = development`）对应 `api.sandbox.push.apple.com`，TestFlight/Release（`production`）对应 `api.push.apple.com`，发错环境会收到 `BadDeviceToken`；⑤ **APNs token（JWT）鉴权细节**：`.p8` ES256 签名、JWT `kid` 与 `iss`（Team ID）正确，token 缓存有效期限制（Apple 要求不要过频重建 token，一般缓存 50 分钟内刷新），且 `.p8` **一旦下载只能妥善保管、泄露需立即吊销轮换**；⑥ **权限被拒与静默通知限制**：用户拒绝通知权限后不再弹系统授权框，必须引导去设置；无 `alert` 的纯后台静默推送（`content-available: 1`）不保证每次立即送达，系统会根据电量与使用频率限流；⑦ **通知扩展（Notification Service Extension）误区**：`simctl push` 本地注入与真实远程推送给扩展的生命周期行为不完全等价，富媒体推送（图片/附件）必须在真实 APNs 链路下验收。

---

## 三、17 项横向速查总表

> 表中「当前仓库验证状态」截至本文档撰写时如实填写：除第 16 项外均未编写任何 PoC；表中「免费/模拟器/ADP/真机」结论来自官方文档核对（**理论可行但未验证**，具体见各项正文）。

| # | 技术 | 最小本地验证是否免费 | 模拟器支持程度 | 完整形态是否需 ADP | 是否需真机 | 当前仓库验证状态 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | HTTPS REST API | 免费（Mock + 公开测试端点） | 完全支持 | 不需要 | 最小不需要 | 仅路线图，未实现 PoC |
| 2 | SSE 流式输出 | 免费（本地流式 Mock 服务） | 完全支持 | 不需要 | 最小不需要（后台断流建议真机） | 仅路线图，未实现 PoC |
| 3 | WebSocket | 免费（本地回环 echo 服务） | 完全支持 | 不需要 | 最小不需要（NAT/后台建议真机） | 仅路线图，未实现 PoC |
| 4 | Keychain | 单 App CRUD 免费 | 部分支持（持久化/锁屏/生物识别与真机不同） | 基础不需要；跨 App Access Group 通常需要 | 基础不需要；生物识别/锁屏保护需真机 | 仅路线图，未实现 PoC |
| 5 | SwiftData / SQLite | 完全免费 | 完全支持 | 纯本地不需要；开 CloudKit 同步则需要 | 最小不需要 | 仅路线图，未实现 PoC |
| 6 | iPad 自适应布局 | 免费（模拟器多尺寸 + XCUITest） | 大部分支持（分屏/多窗口部分行为有限） | 不需要 | 最小不需要（Stage Manager 手感建议真机） | 仅路线图，未实现 PoC（声明支持 iPad 但从未跑过 iPad 模拟器测试） |
| 7 | PDFKit | 免费（程序生成测试 PDF） | 支持（iOS/macOS 均需 Representable 包装） | 不需要 | 最小不需要 | 仅路线图，未实现 PoC |
| 8 | EPUB 阅读 | 最小免费（自制无 DRM EPUB） | 支持（自解析 + WKWebView 或开源引擎） | 不需要（商业 DRM 另需合法授权） | 最小不需要 | 仅路线图，未实现 PoC |
| 9 | Markdown 与 LaTeX 渲染 | 免费（原生 AttributedString / 离线 KaTeX） | 完全支持 | 不需要 | 最小不需要 | 仅路线图，未实现 PoC |
| 10 | PencilKit | 模拟器画布与数据模型免费 | iOS/iPad 支持（需 `.anyInput`）；原生 macOS 画布不能默认复用 | 不需要 | 压感/倾斜/掌触拒绝必须真机 | 仅路线图，未实现 PoC |
| 11 | iCloud Drive | 本地导入导出 + 文件选择器免费；真实云端同步需账号签名 | 部分支持（不登私人 iCloud 时仅测本地与本地文件 App） | 自有 ubiquity 容器需要；用户手动选文件不需要 | 真实云端多设备同步需要 | 仅路线图，未实现 PoC |
| 12 | CloudKit | 仅本地模型映射可单测免费；真实 CloudKit 需付费 | 有条件支持（需 entitlement 签名 + 测试 iCloud 账号） | **需要（付费 ADP）** | 最小联调可用模拟器，正式同步建议真机 | 仅路线图，未实现 PoC（且需付费授权，当前未验证） |
| 13 | 音频录制与播放 | 合成音频播放免费；无头 CI 录音受硬件限制不保证 | 部分支持（播放一般可用，麦克风输入依赖宿主硬件） | 模拟器不需要；后台音频分发需签名 | 真实拾音/蓝牙/后台必须真机 | 仅路线图，未实现 PoC |
| 14 | WidgetKit | Extension 编译 + Timeline 纯函数单测免费 | 支持（无头 CI 桌面摆放验收不稳定） | 基础不需要；跨进程 App Groups 建议付费签名 | Timeline 不需要；真实桌面刷新建议真机 | 仅路线图，未实现 PoC |
| 15 | App Intents | `perform()` 与参数逻辑单测免费 | 代码层支持；Shortcuts/Spotlight/Siri 入口不稳定 | 基础不需要；分发需 ADP | `perform()` 不需要；Siri/Shortcuts 端到端需真机 | 仅路线图，未实现 PoC |
| 16 | WatchConnectivity | 编译、激活与本地合并逻辑免费 | 有限支持（不支持跨设备 `transferUserInfo` 投递） | 真机配对安装需开发者签名（免费调试有限制） | 跨设备同步必须配对真机 iPhone + Watch | **部分验证通过（仅编译通过）**：桥接代码在 `62180dd` iOS/watchOS 编译通过；跨设备数值同步未验证 |
| 17 | APNs（含本地通知） | A 层本地通知与 B 层 `simctl push` 免费；C 层真 APNs 需付费 | A/B 支持；C 在 Intel 非 T2 无头 Runner 不满足官方芯片门槛 | A/B 不需要；C **需要付费 ADP** | A 最小不需要；C 完整验收需真 iPhone | 仅路线图，未实现 PoC（真 APNs 属「需要付费或用户授权」，默认 Runner 模拟器 APNs 为「当前不支持/未验证」） |

---

## 四、推荐验证批次建议（仅规划顺序，当前绝不开始实施）

> 再次强调：以下只是未来获得用户明确批准后建议的**先后顺序**，不代表现在开始执行。每一批都只新增最小实验代码与手动触发测试工作流，跑完拿到真实证据（单测、日志、截图）后再更新对应项的状态标签。

1. **第一批（纯本地/模拟器，零隐私风险，适合验证实验工作流模板）**：
   - #5 SwiftData / SQLite、#1 HTTPS REST API（Mock + 公开端点）、#9 Markdown 与 LaTeX 渲染。
   - 理由：完全不碰账号、证书、麦克风和外部私人服务器，验收标准全部可机器断言。
2. **第二批（纯模拟器 UI/渲染与本地硬件接口基础层）**：
   - #7 PDFKit、#8 EPUB 阅读（无 DRM 自制包）、#6 iPad 自适应布局、#3 WebSocket（本地回环）、#2 SSE 流式输出（本地流式服务）。
3. **第三批（需要硬件行为分层说明或特殊配置，模拟器做代码层、真机留待授权）**：
   - #4 Keychain（基础 CRUD）、#10 PencilKit（模拟器 `.anyInput`）、#13 音频录制与播放（播放硬验收 + 录音环境探测如实汇报）、#14 WidgetKit（Timeline 纯函数 + Extension 编译）、#15 App Intents（`perform()` 单测层）。
4. **第四批（必须付费 ADP / 真机硬件 / 用户专门授权的测试账号，未获授权前只做本地协议层 Mock 或直接保持未验证）**：
   - #11 iCloud Drive（云端 ubiquity 部分）、#12 CloudKit、#16 WatchConnectivity（配对真机同步）、#17 APNs（第 C 层真实远程推送）。
   - 执行前必须先确认：用户已明确购买并授权 ADP（或用户自备其他已授权签名途径）、已提供专门测试账号/测试设备（绝不使用私人 iCloud 内容）、APNs 密钥只存 GitHub Secrets。

---

## 五、参考的官方文档与工具索引（已在规划阶段核实 URL 存在）

- 网络与安全：[URLSession.data(for:delegate:)](https://developer.apple.com/documentation/foundation/urlsession/data(for:delegate:))、[URLSession.bytes(for:delegate:)](https://developer.apple.com/documentation/foundation/urlsession/bytes(for:delegate:))、[URLSessionWebSocketTask](https://developer.apple.com/documentation/foundation/urlsessionwebsockettask)、[Preventing insecure network connections（ATS）](https://developer.apple.com/documentation/security/preventing-insecure-network-connections)
- 安全存储与数据库：[SecItemAdd](https://developer.apple.com/documentation/security/secitemadd(_:_:))、[ModelContainer（SwiftData）](https://developer.apple.com/documentation/swiftdata/modelcontainer)、[SQLite 官方文档](https://www.sqlite.org/docs.html)
- 布局、文档与渲染：[NavigationSplitView](https://developer.apple.com/documentation/swiftui/navigationsplitview)、[PDFKit PDFView](https://developer.apple.com/documentation/pdfkit/pdfview)、[WKWebView](https://developer.apple.com/documentation/webkit/wkwebview)、[Readium Swift toolkit](https://github.com/readium/swift-toolkit)、[Foundation 富文本创建方法（含 Markdown）](https://developer.apple.com/documentation/foundation/creation-methods)、[KaTeX](https://katex.org/)、[SwiftMath](https://github.com/mgriebling/SwiftMath)、[PencilKit PKCanvasView](https://developer.apple.com/documentation/pencilkit/pkcanvasview)
- 云服务、音频与系统扩展：[UIDocumentPickerViewController](https://developer.apple.com/documentation/uikit/uidocumentpickerviewcontroller)、[FileManager.url(forUbiquityContainerIdentifier:)](https://developer.apple.com/documentation/foundation/filemanager/url(forubiquitycontaineridentifier:))、[CKContainer](https://developer.apple.com/documentation/cloudkit/ckcontainer)、[Enabling CloudKit in your app](https://developer.apple.com/documentation/cloudkit/enabling-cloudkit-in-your-app)、[AVAudioRecorder（AVFAudio）](https://developer.apple.com/documentation/avfaudio/avaudiorecorder)、[WKAudioFilePlayer（已废弃说明）](https://developer.apple.com/documentation/watchkit/wkaudiofileplayer)、[TimelineProvider（WidgetKit）](https://developer.apple.com/documentation/widgetkit/timelineprovider)、[AppIntent](https://developer.apple.com/documentation/appintents/appintent)、[WCSession](https://developer.apple.com/documentation/watchconnectivity/wcsession)
- 通知与推送：[Registering your app with APNs](https://developer.apple.com/documentation/usernotifications/registering-your-app-with-apns)、[Setting up a remote notification server](https://developer.apple.com/documentation/usernotifications/setting-up-a-remote-notification-server)、[Testing notifications using the Push Notification Console](https://developer.apple.com/documentation/usernotifications/testing-notifications-using-the-push-notification-console)
