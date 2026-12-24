import XCTest

final class PlaygroundUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testCounterFlowWithScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments = ["- ui-testing"]
        app.launch()

        XCTAssertTrue(app.staticTexts["app-title"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.staticTexts["counter-value"].label, "0")
        attachScreenshot(app, named: "01-initial-light")

        let increment = app.buttons["increment-button"]
        XCTAssertTrue(increment.exists)
        increment.tap()
        increment.tap()
        XCTAssertEqual(app.staticTexts["counter-value"].label, "2")
        attachScreenshot(app, named: "02-after-increment")

        app.buttons["reset-button"].tap()
        XCTAssertEqual(app.staticTexts["counter-value"].label, "0")
        attachScreenshot(app, named: "03-after-reset")

        // 深色模式截图
        app.activate()
        let settings = app.buttons["settings-button"]
        if settings.exists { settings.tap() }
        attachScreenshot(app, named: "04-settings-sheet")
    }

    func testNavigationToAbout() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["counter-value"].waitForExistence(timeout: 15))
        app.navigationBars["Playground"].buttons["设置"].tap()
        XCTAssertTrue(app.staticTexts["应用信息"].waitForExistence(timeout: 5))
    }

    private func attachScreenshot(_ app: XCUIApplication, named name: String) {
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(image: screenshot.image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
