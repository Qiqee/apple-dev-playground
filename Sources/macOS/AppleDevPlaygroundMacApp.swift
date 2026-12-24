import SwiftUI

@main
struct AppleDevPlaygroundMacApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 420, minHeight: 480)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 480, height: 540)
    }
}

struct ContentView: View {
    @State private var store = CounterStore()
    @State private var isResetting = false
    private let info = AppInfo()

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                Text("Apple Dev Playground")
                    .font(.largeTitle.bold())
                    .accessibilityIdentifier("app-title")
                Text("由 GitHub Actions 免费云端 Mac 构建")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            GroupBox("运行环境") {
                VStack(alignment: .leading, spacing: 8) {
                    InfoRow(label: "应用版本", value: "\(info.version) (\(info.buildNumber))")
                    InfoRow(label: "操作系统", value: "\(info.osName) \(info.osVersion)")
                    InfoRow(label: "CPU 架构", value: info.cpuArchitecture)
                }
                .font(.system(size: 13, design: .monospaced))
                .padding(.vertical, 4)
            }

            VStack(spacing: 12) {
                Text("计数器")
                    .font(.headline)
                Text(store.displayValue)
                    .font(.system(size: 64, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                    .animation(.snappy, value: store.value)
                    .accessibilityIdentifier("counter-value")

                HStack(spacing: 16) {
                    Button {
                        withAnimation(.snappy) { store.increment() }
                    } label: {
                        Label("加 1", systemImage: "plus.circle.fill")
                            .frame(minWidth: 110)
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut("+", modifiers: [])
                    .accessibilityIdentifier("increment-button")

                    Button {
                        isResetting = true
                        withAnimation(.snappy) { store.reset() }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { isResetting = false }
                    } label: {
                        Label("重置", systemImage: "arrow.counterclockwise")
                            .frame(minWidth: 90)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("reset-button")
                }
            }
            .padding(20)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))

            Spacer(minLength: 0)
            Text("SwiftUI · macOS · 无需付费开发者账号")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(24)
        .preferredColorScheme(nil)
    }
}

private struct InfoRow: View {
    let label: String
    let value: String
    var body: some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).textSelection(.enabled)
        }
    }
}
