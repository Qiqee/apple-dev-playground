import XCTest
@testable import AppleDevPlaygroundMac

final class CounterStoreMacTests: XCTestCase {
    func testInitialValueIsZero() {
        let store = CounterStore()
        XCTAssertEqual(store.value, 0)
        XCTAssertEqual(store.displayValue, "0")
        XCTAssertNil(store.lastUpdated)
    }

    func testIncrementUpdatesValue() {
        let store = CounterStore()
        store.increment()
        store.increment()
        XCTAssertEqual(store.value, 2)
        XCTAssertNotNil(store.lastUpdated)
    }

    func testResetReturnsToZero() {
        let store = CounterStore(initialValue: 9)
        store.reset()
        XCTAssertEqual(store.value, 0)
    }

    func testCompanionSync() {
        let store = CounterStore()
        store.setValueFromCompanion(42)
        XCTAssertEqual(store.displayValue, "42")
    }
}
