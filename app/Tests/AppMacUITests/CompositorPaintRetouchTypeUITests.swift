import CoreGraphics
import Foundation
import XCTest

final class CompositorPaintRetouchTypeUITests: CompositorNavigationUITestCase {
    @MainActor
    func testNativeMosaicAndRetouchCommands() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("Paint Source.png")
        try writePhoto(source, size: CGSize(width: 320, height: 200),
                       color: CGColor(srgbRed: 0.27, green: 0.54, blue: 0.72, alpha: 1))
        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.waitForExistence(timeout: 10), window.debugDescription)
        importPhoto(source, app: app, importer: importer)
        verifyCanvas(window, size: "320 × 200 px", layer: "Paint Source")

        let editMenu = app.menuBars.menuBarItems["编辑"]
        XCTAssertTrue(editMenu.waitForExistence(timeout: 5))
        editMenu.click()
        let fill = app.menuItems["内容感知填充…"]
        XCTAssertTrue(fill.waitForExistence(timeout: 5), "Content-Aware Fill must be discoverable in the Edit menu.")
        XCTAssertFalse(fill.isEnabled, "Filling without a selection must be disabled.")
        app.typeKey(.escape, modifierFlags: [])

        let canvas = window.images["editorCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), window.debugDescription)
        window.buttons["tool-marquee"].click()
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.42, dy: 0.40))
        let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.58, dy: 0.60))
        start.click(forDuration: 0.15, thenDragTo: end)
        XCTAssertTrue(window.staticTexts["selectionDimensions"].waitForExistence(timeout: 5))

        editMenu.click()
        XCTAssertTrue(fill.waitForExistence(timeout: 5))
        XCTAssertTrue(fill.isEnabled)
        fill.click()
        let cancel = window.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10), window.debugDescription)
        cancel.click()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 10))
        XCTAssertTrue(window.staticTexts["selectionDimensions"].exists)
    }
}
