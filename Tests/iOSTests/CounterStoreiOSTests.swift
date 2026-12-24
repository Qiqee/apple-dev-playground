import XCTest
@testable import AppleDevPlaygroundiOS

final class CounterStoreiOSTests: XCTestCase {
    func testInitialValueIsZero() {
        let store = CounterStore()
        XCTAssertEqual(store.value, 0)
        XCTAssertEqual(store.displayValue, "0")
    }

    func testIncrementAndReset() {
        let store = CounterStore()
        store.increment()
        store.increment()
        store.increment()
        XCTAssertEqual(store.value, 3)
        store.reset()
        XCTAssertEqual(store.value, 0)
    }

    func testAppInfoProvidesRuntimeDetails() {
        let info = AppInfo()
        XCTAssertFalse(info.version.isEmpty)
        XCTAssertFalse(info.osName.isEmpty)
        XCTAssertFalse(info.cpuArchitecture.isEmpty)
    }
}
