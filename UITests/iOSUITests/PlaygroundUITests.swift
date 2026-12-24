import XCTest
import UIKit
import CoreGraphics

final class PlaygroundUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testCounterFlowWithScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-ui-testing-color-scheme", "light"]
        app.launch()

        XCTAssertTrue(app.staticTexts["app-title"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.staticTexts["counter-value"].label, "0")
        attachScreenshot(app, named: "01-initial-light", expectedScheme: .light)

        let increment = app.buttons["increment-button"]
        XCTAssertTrue(increment.exists)
        increment.tap()
        increment.tap()
        XCTAssertEqual(app.staticTexts["counter-value"].label, "2")
        attachScreenshot(app, named: "02-after-increment", expectedScheme: .light)

        app.buttons["reset-button"].tap()
        XCTAssertEqual(app.staticTexts["counter-value"].label, "0")
        attachScreenshot(app, named: "03-after-reset", expectedScheme: .light)

        // 设置与关于弹窗（在浅色模式下打开，随后单独用例验证深色模式）
        let settings = app.buttons["settings-button"]
        XCTAssertTrue(settings.exists)
        settings.tap()
        XCTAssertTrue(app.staticTexts["应用信息"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "04-settings-sheet", expectedScheme: .light)
    }

    func testNavigationToAbout() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["counter-value"].waitForExistence(timeout: 15))
        app.navigationBars["Playground"].buttons["设置"].tap()
        XCTAssertTrue(app.staticTexts["应用信息"].waitForExistence(timeout: 5))
    }

    /// 使用已验证的 SwiftUI `preferredColorScheme(_:)`（仅测试启动参数激活）采集浅色/深色截图，
    /// 并用真实像素平均亮度断言验证外观确实切换成功，绝不把未切换的截图当成深色模式通过。
    func testLightAndDarkAppearanceScreenshots() throws {
        let app = XCUIApplication()

        app.launchArguments = ["-ui-testing", "-ui-testing-color-scheme", "light"]
        app.launch()
        XCTAssertTrue(app.staticTexts["counter-value"].waitForExistence(timeout: 20))
        XCTAssertEqual(app.staticTexts["counter-value"].label, "0")
        attachScreenshot(app, named: "05-light-mode-xcuitest", expectedScheme: .light)

        app.terminate()

        app.launchArguments = ["-ui-testing", "-ui-testing-color-scheme", "dark"]
        app.launch()
        XCTAssertTrue(app.staticTexts["counter-value"].waitForExistence(timeout: 20))
        XCTAssertEqual(app.staticTexts["counter-value"].label, "0")
        attachScreenshot(app, named: "06-dark-mode-xcuitest", expectedScheme: .dark)
    }

    private enum ExpectedScheme {
        case light
        case dark
    }

    private func attachScreenshot(_ app: XCUIApplication, named name: String, expectedScheme: ExpectedScheme) {
        let screenshot = app.screenshot()
        let brightness = averageBrightness(of: screenshot.image)
        let formatted = String(format: "%.4f", brightness)
        print("SCREENSHOT_LUMINANCE \(name) = \(formatted)")

        let luminanceNote = XCTAttachment(string: "name=\(name)\naverageLuminance=\(formatted)\n")
        luminanceNote.name = "\(name)-luminance"
        luminanceNote.lifetime = .keepAlways
        add(luminanceNote)

        // 先挂载截图附件再做断言：即使 continueAfterFailure = false 触发断言中断，失败现场截图也已保留供下载核对。
        let attachment = XCTAttachment(image: screenshot.image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        switch expectedScheme {
        case .light:
            XCTAssertGreaterThan(brightness, 0.6, "\(name) 预期为浅色外观，但实测平均亮度仅 \(formatted)")
        case .dark:
            XCTAssertLessThan(brightness, 0.35, "\(name) 预期为深色外观，但实测平均亮度达 \(formatted)（外观可能未切换）")
        }
    }

    /// 在 RGBA8 位图上下文中等间隔采样像素，计算 0~1 之间的真实平均亮度。
    private func averageBrightness(of image: UIImage) -> Double {
        guard let cgImage = image.cgImage, cgImage.width > 0, cgImage.height > 0 else { return -1 }
        let width = cgImage.width
        let height = cgImage.height
        let bytesPerPixel = 4
        // CGBitmapContext 要求 bytesPerRow 按 16 字节对齐，避免特定屏幕宽度下上下文创建失败。
        let bytesPerRow = ((width * bytesPerPixel + 15) / 16) * 16
        var buffer = [UInt8](repeating: 0, count: height * bytesPerRow)

        return buffer.withUnsafeMutableBytes { raw -> Double in
            guard let base = raw.baseAddress,
                  let context = CGContext(
                      data: base,
                      width: width,
                      height: height,
                      bitsPerComponent: 8,
                      bytesPerRow: bytesPerRow,
                      space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else { return -1 }

            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            var total = 0.0
            var count = 0
            let step = 16
            var y = 0
            while y < height {
                var x = 0
                while x < width {
                    let offset = y * bytesPerRow + x * bytesPerPixel
                    let r = Double(raw[offset])
                    let g = Double(raw[offset + 1])
                    let b = Double(raw[offset + 2])
                    total += (r + g + b) / (3.0 * 255.0)
                    count += 1
                    x += step
                }
                y += step
            }
            return count > 0 ? total / Double(count) : -1
        }
    }
}
