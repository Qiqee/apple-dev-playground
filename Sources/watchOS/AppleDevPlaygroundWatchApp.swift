import SwiftUI
import WatchConnectivity

@main
struct AppleDevPlaygroundWatchApp: App {
    @State private var store = CounterStore()
    @StateObject private var connectivity = WatchConnectivityReceiver()

    var body: some Scene {
        WindowGroup {
            ContentView(onCountChange: { newValue in
                connectivity.sendCount(newValue)
            })
                .environment(store)
                .onAppear { connectivity.configure(with: store) }
        }
    }
}

/// watchOS 端接收来自 iPhone 的计数同步。
/// 注意：Apple 文档声明 Simulator 不支持 transferUserInfo，因此自动同步仅能在配对真机上验证。
final class WatchConnectivityReceiver: NSObject, ObservableObject, WCSessionDelegate {
    private var store: CounterStore?

    func configure(with store: CounterStore) {
        self.store = store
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
            print("watchOS WCSession activation error: \(error.localizedDescription)")
        }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let count = userInfo["count"] as? Int {
            DispatchQueue.main.async { self.store?.setValueFromCompanion(count) }
        }
    }
}

struct ContentView: View {
    @Environment(CounterStore.self) private var store
    let onCountChange: (Int) -> Void
    private let info = AppInfo()

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Text("Playground")
                    .font(.headline)
                    .accessibilityIdentifier("watch-title")

                Text(store.displayValue)
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                    .animation(.snappy, value: store.value)
                    .accessibilityIdentifier("counter-value")

                HStack(spacing: 8) {
                    Button {
                        withAnimation(.snappy) { store.increment() }
                        onCountChange(store.value)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("increment-button")

                    Button {
                        withAnimation(.snappy) { store.reset() }
                        onCountChange(store.value)
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.title3)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("reset-button")
                }
            }
            .navigationTitle("Watch")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
