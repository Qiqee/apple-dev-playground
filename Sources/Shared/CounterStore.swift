import Foundation
import Observation

/// 共享业务逻辑：所有平台（macOS、iOS、iPadOS、watchOS）复用同一份计数器状态。
/// 使用 @Observable 维护单一数据源，便于单元测试与 UI 自动化测试。
@available(macOS 14.0, iOS 17.0, watchOS 10.0, *)
@Observable
public final class CounterStore {
    public private(set) var value: Int
    public private(set) var lastUpdated: Date?

    public init(initialValue: Int = 0) {
        self.value = initialValue
    }

    public func increment() {
        value += 1
        lastUpdated = Date()
    }

    public func reset() {
        value = 0
        lastUpdated = Date()
    }

    /// 由 WatchConnectivity 对端同步过来的数值
    public func setValueFromCompanion(_ newValue: Int) {
        value = newValue
        lastUpdated = Date()
    }

    public var displayValue: String {
        "\(value)"
    }
}
