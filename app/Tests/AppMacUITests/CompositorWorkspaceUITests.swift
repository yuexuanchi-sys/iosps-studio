import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class CompositorWorkspaceUITests: XCTestCase {
    @MainActor
    func testActiveProjectAndKeyboardRoutingThroughProductNavigation() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let wide = directory.appendingPathComponent("Wide.png")
        let tall = directory.appendingPathComponent("Tall.png")
        try writePhoto(wide, size: CGSize(width: 360, height: 240), color: CGColor(srgbRed: 0.78, green: 0.33, blue: 0.19, alpha: 1))
        try writePhoto(tall, size: CGSize(width: 180, height: 320), color: CGColor(srgbRed: 0.13, green: 0.57, blue: 0.64, alpha: 1))
        let original = try Data(contentsOf: wide)
        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, entry) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.waitForExistence(timeout: 10), "The product’s photo entry must open the derived workspace.")
        importPhoto(wide, app: app, importer: importer)
        verifyCanvas(window, size: "360 × 240 px", layer: "Wide")
        importPhoto(tall, app: app, importer: importer)

        let wideTab = window.buttons.matching(identifier: "compositor-project-tab").matching(NSPredicate(format: "label == %@", "Wide")).firstMatch
        let tallTab = window.buttons.matching(identifier: "compositor-project-tab").matching(NSPredicate(format: "label == %@", "Tall")).firstMatch
        XCTAssertTrue(wideTab.waitForExistence(timeout: 10))
        XCTAssertTrue(tallTab.waitForExistence(timeout: 10))
        verifyCanvas(window, size: "180 × 320 px", layer: "Tall")
        wideTab.click()
        verifyCanvas(window, size: "360 × 240 px", layer: "Wide")
        rotate(app)
        verifyCanvas(window, size: "240 × 360 px", layer: "Wide")

        tallTab.click()
        verifyCanvas(window, size: "180 × 320 px", layer: "Tall")
        entry.click()
        XCTAssertTrue(app.buttons["birthday-easter-egg"].waitForExistence(timeout: 10))
        app.menuBars.menuBarItems["图像"].click()
        XCTAssertFalse(app.menuItems["顺时针旋转 90°"].isEnabled)
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey("z", modifierFlags: .command)
        entry.click()
        verifyCanvas(window, size: "180 × 320 px", layer: "Tall")
        app.typeKey("c", modifierFlags: [])
        XCTAssertTrue(window.buttons["Apply Crop"].waitForExistence(timeout: 10))
        wideTab.click()
        verifyCanvas(window, size: "240 × 360 px", layer: "Wide")
        app.typeKey("z", modifierFlags: .command)
        verifyCanvas(window, size: "360 × 240 px", layer: "Wide")
        attach(window, name: "compositor-workspace-light")
        XCTAssertEqual(try Data(contentsOf: wide), original)
    }

    @MainActor
    func testCompactDarkWorkspaceKeepsTabsAndLayersVisible() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let wide = directory.appendingPathComponent("Wide.png")
        let tall = directory.appendingPathComponent("Tall.png")
        try writePhoto(wide, size: CGSize(width: 360, height: 240), color: CGColor(srgbRed: 0.78, green: 0.33, blue: 0.19, alpha: 1))
        try writePhoto(tall, size: CGSize(width: 180, height: 320), color: CGColor(srgbRed: 0.13, green: 0.57, blue: 0.64, alpha: 1))
        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "dark"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.waitForExistence(timeout: 10))
        importPhoto(wide, app: app, importer: importer)
        verifyCanvas(window, size: "360 × 240 px", layer: "Wide")
        importPhoto(tall, app: app, importer: importer)
        verifyCanvas(window, size: "180 × 320 px", layer: "Tall")

        let originalSize = window.frame.size
        let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: -2, dy: 0))
        edge.click(forDuration: 0.2, thenDragTo: edge.withOffset(CGVector(dx: 760 - originalSize.width, dy: 0)))
        XCTAssertLessThanOrEqual(window.frame.width, 800, window.debugDescription)
        XCTAssertLessThan(window.frame.width, originalSize.width)
        XCTAssertEqual(window.buttons.matching(identifier: "compositor-project-tab").count, 2)
        XCTAssertTrue(window.buttons.matching(identifier: "compositor-project-tab").matching(NSPredicate(format: "label == %@", "Wide")).firstMatch.isHittable)
        verifyCanvas(window, size: "180 × 320 px", layer: "Tall")
        attach(window, name: "compositor-workspace-dark-compact")
    }

    @MainActor
    func testCommandSearchEditsTheActiveProjectAndReturnsKeyboardFocus() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let firstImage = directory.appendingPathComponent("First.png")
        let secondImage = directory.appendingPathComponent("Second.png")
        let blue = CGColor(srgbRed: 0.15, green: 0.54, blue: 0.7, alpha: 1)
        try writePhoto(firstImage, size: CGSize(width: 360, height: 240), color: blue)
        try writePhoto(secondImage, size: CGSize(width: 180, height: 320), color: blue)
        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.waitForExistence(timeout: 10))
        importPhoto(firstImage, app: app, importer: importer)
        importPhoto(secondImage, app: app, importer: importer)
        verifyCanvas(window, size: "180 × 320 px", layer: "Second")

        app.typeKey("f", modifierFlags: .command)
        let search = app.textFields["compositor-command-query"]
        XCTAssertTrue(search.waitForExistence(timeout: 10), "Command Search must open from the active photo workspace.")
        app.typeText("rotate clockwise")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(search.waitForNonExistence(timeout: 10))
        verifyCanvas(window, size: "320 × 180 px", layer: "Second")

        let first = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@", "First")).firstMatch
        first.click()
        verifyCanvas(window, size: "360 × 240 px", layer: "First")
        app.typeKey("z", modifierFlags: .command)
        verifyCanvas(window, size: "360 × 240 px", layer: "First")
        let second = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@", "Second")).firstMatch
        second.click()
        app.typeKey("z", modifierFlags: .command)
        verifyCanvas(window, size: "180 × 320 px", layer: "Second")
    }

    @MainActor
    private func enterWorkspace(_ app: XCUIApplication) -> (XCUIElement, XCUIElement) {
        let window = app.windows["IOSPS"]
        if !window.waitForExistence(timeout: 5) {
            app.typeKey("n", modifierFlags: .command)
        }
        XCTAssertTrue(window.waitForExistence(timeout: 15), app.debugDescription)
        let entry = window.toolbars.buttons.matching(identifier: "photo-editor-entry").firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 10), window.debugDescription)
        entry.click()
        return (window, entry)
    }

    @MainActor
    private func importPhoto(_ url: URL, app: XCUIApplication, importer: XCUIElement) {
        importer.click()
        let sheet = app.sheets.firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 15))
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(url.path)
        app.typeKey(.return, modifierFlags: [])
        let confirm = sheet.buttons.matching(NSPredicate(
            format: "(identifier == 'OKButton' OR label == %@) AND enabled == true", "打开"
        )).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 15), sheet.debugDescription)
        confirm.click()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 15))
    }

    @MainActor
    private func verifyCanvas(_ window: XCUIElement, size: String, layer: String) {
        let dimensions = window.staticTexts.matching(identifier: "canvasDimensions")
            .matching(NSPredicate(format: "label == %@ OR value == %@", size, size)).firstMatch
        XCTAssertTrue(dimensions.waitForExistence(timeout: 15), window.debugDescription)
        let layers = window.tables["layersList"]
        XCTAssertTrue(layers.waitForExistence(timeout: 10))
        XCTAssertTrue(layers.staticTexts[layer].exists || layers.buttons["Select image: \(layer)"].exists, layers.debugDescription)
    }

    @MainActor
    private func rotate(_ app: XCUIApplication) {
        app.menuBars.menuBarItems["图像"].click()
        let command = app.menuItems["顺时针旋转 90°"]
        XCTAssertTrue(command.exists)
        XCTAssertTrue(command.isEnabled)
        command.click()
    }

    @MainActor
    private func attach(_ window: XCUIElement, name: String) {
        let capture = XCTAttachment(screenshot: window.screenshot())
        capture.name = name
        capture.lifetime = .keepAlways
        add(capture)
    }

    private func writePhoto(_ url: URL, size: CGSize, color: CGColor) throws {
        let colorSpace = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let bitmap = try XCTUnwrap(CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
            bytesPerRow: 0, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        bitmap.setFillColor(color)
        bitmap.fill(CGRect(origin: .zero, size: size))
        let image = try XCTUnwrap(bitmap.makeImage())
        let output = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(output))
    }
}
