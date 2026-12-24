import SwiftUI
import WatchConnectivity

@main
struct AppleDevPlaygroundiOSApp: App {
    @State private var store = CounterStore()
    @State private var watchBridge = WatchConnectivityBridge()

    /// 仅当 UI 测试显式传入 `-ui-testing-color-scheme light|dark` 时覆盖窗口外观；正式运行恒为 nil（跟随系统）。
    /// 采用 SwiftUI 官方 `preferredColorScheme(_:)`（iOS 13+）而非修改全局外观，避免污染模拟器或触发 xcodebuild 下静默失效的已知问题。
    private var uiTestingColorScheme: ColorScheme? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-ui-testing-color-scheme"), index + 1 < args.count else {
            return nil
        }
        switch args[index + 1] {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                ContentView(onCountChange: { newValue in
                    watchBridge.sendCount(newValue)
                })
                    .environment(store)
            }
            .preferredColorScheme(uiTestingColorScheme)
            .onAppear {
                watchBridge.activate()
                watchBridge.setStore(store)
            }
        }
    }
}

/// iPhone <-> Apple Watch 基础通信桥接（WatchConnectivity）。
/// - 模拟器：仅验证 WCSession 支持性/激活流程；Apple 官方文档明确 Simulator 不支持 transferUserInfo。
/// - 真机：通过 transferUserInfo 同步计数器数值，Watch 端通过 didReceiveUserInfo 接收。
@available(iOS 17.0, *)
final class WatchConnectivityBridge: NSObject, WCSessionDelegate {
    private var store: CounterStore?

    func setStore(_ store: CounterStore) {
        self.store = store
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    func sendCount(_ value: Int) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        session.transferUserInfo(["count": value])
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error {
            print("WCSession activation error: \(error.localizedDescription)")
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let count = userInfo["count"] as? Int {
            DispatchQueue.main.async { self.store?.setValueFromCompanion(count) }
        }
    }
}

struct ContentView: View {
    @Environment(CounterStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    let onCountChange: (Int) -> Void
    @State private var isResetting = false
    @State private var showSettings = false
    private let info = AppInfo()

    var body: some View {
        List {
            Section {
                VStack(spacing: 12) {
                    Text("Apple Dev Playground")
                        .font(.title.bold())
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("app-title")
                    Text("SwiftUI · 全平台共享业务逻辑")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }

            Section("计数器") {
                VStack(spacing: 14) {
                    Text(store.displayValue)
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                        .animation(.snappy, value: store.value)
                        .accessibilityIdentifier("counter-value")

                    HStack(spacing: 16) {
                        Button {
                            withAnimation(.snappy) { store.increment() }
                            onCountChange(store.value)
                        } label: {
                            Label("加 1", systemImage: "plus.circle.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .accessibilityIdentifier("increment-button")

                        Button {
                            isResetting = true
                            withAnimation(.snappy) { store.reset() }
                            onCountChange(store.value)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { isResetting = false }
                        } label: {
                            Label("重置", systemImage: "arrow.counterclockwise")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .accessibilityIdentifier("reset-button")
                    }
                }
                .padding(.vertical, 8)
            }

            Section("运行环境") {
                DetailRow(label: "应用版本", value: "\(info.version) (\(info.buildNumber))")
                DetailRow(label: "操作系统", value: "\(info.osName) \(info.osVersion)")
                DetailRow(label: "CPU 架构", value: info.cpuArchitecture)
            }

            Section {
                NavigationLink("设置与关于") {
                    AboutView(info: info)
                }
                .accessibilityIdentifier("settings-link")
            }
        }
        .navigationTitle("Playground")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("设置", systemImage: "gearshape") { showSettings = true }
                    .accessibilityIdentifier("settings-button")
            }
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack { AboutView(info: info) }
                .preferredColorScheme(colorScheme)
        }
    }
}

private struct DetailRow: View {
    let label: String
    let value: String
    var body: some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(.secondary)
        }
    }
}

private struct AboutView: View {
    let info: AppInfo
    var body: some View {
        List {
            Section("应用信息") {
                DetailRow(label: "名称", value: info.appName)
                DetailRow(label: "版本", value: info.version)
                DetailRow(label: "构建号", value: info.buildNumber)
            }
            Section("设备信息") {
                DetailRow(label: "系统", value: "\(info.osName) \(info.osVersion)")
                DetailRow(label: "架构", value: info.cpuArchitecture)
            }
            Section("说明") {
                Text("由 GitHub Actions 免费云端 Mac 编译。模拟器构建产物不能安装到实体 iPhone，真机安装需要 Apple Developer Program 签名。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("设置与关于")
    }
}
