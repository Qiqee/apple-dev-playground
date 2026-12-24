# 架构设计

## 分层与平台映射

```mermaid
flowchart TB
  subgraph Shared["Sources/Shared — 共享业务逻辑"]
    CounterStore["CounterStore (@Observable)"]
    AppInfo["AppInfo (运行时环境信息)"]
  end
  subgraph Apps["平台 UI 层 (SwiftUI)"]
    Mac["macOS App"]
    iOS["iOS / iPadOS App"]
    Watch["watchOS App"]
  end
  subgraph WC["WatchConnectivity (配对真机)"]
    Bridge["iOS WCSessionBridge"]
    Receiver["watchOS WCSessionReceiver"]
  end
  subgraph CI["GitHub Actions (macos-26-intel 标准免费 Runner)"]
    XG["XcodeGen 2.49.1 → .xcodeproj"]
    Sim["xcodebuild + xcrun simctl + XCUITest"]
    Rel["Release 签名 + TestFlight / Ad Hoc"]
  end
  CounterStore --> Mac
  CounterStore --> iOS
  CounterStore --> Watch
  AppInfo --> Mac
  AppInfo --> iOS
  AppInfo --> Watch
  iOS <-->|transferUserInfo| Bridge
  Bridge <--> Receiver
  XG --> Mac & iOS & Watch
  Mac & iOS & Watch --> Sim
  iOS & Watch --> Rel
```

## 为什么用 XcodeGen

`.pbxproj` 是数百行带随机 UUID 的复杂格式，AI Agent 修改容易出错且合并冲突频繁。`project.yml` 是声明式 YAML，AI 只需修改几十行配置即可增删 Target、调整版本或部署目标，再由 `xcodegen generate` 生成标准工程。

## 构建与分发边界

| 场景 | 签名 | 是否可装实体设备 | 所需账号 |
| --- | --- | --- | --- |
| macOS 本地 .app / .dmg | ad-hoc | 仅 Mac（未公证受 Gatekeeper 限制） | 免费 |
| iOS / iPadOS 模拟器 .app | 无 | 否 | 免费 |
| watchOS 模拟器 .app | 无 | 否 | 免费 |
| iOS / iPadOS / watchOS Release IPA | Apple Distribution | 是（TestFlight / Ad Hoc / App Store） | 付费 Apple Developer Program |

## 模拟器通信限制

Apple 官方文档明确：`WCSession.transferUserInfo(_:)` 在 Simulator 上不受支持。因此 CI 中可验证编译、激活与 UI 计数器，但 iPhone ↔ Apple Watch 真实数据同步必须在配对真机上验证。
