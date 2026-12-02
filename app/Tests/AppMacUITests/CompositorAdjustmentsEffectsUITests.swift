import CoreGraphics
import Foundation
import XCTest

final class CompositorAdjustmentsEffectsUITests: CompositorNavigationUITestCase {
    @MainActor
    func testNativeColorMenusSelectionAndLayerEditing() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let image = directory.appendingPathComponent("Adjustment Source.png")
        let color = CGColor(srgbRed: 0.28, green: 0.46, blue: 0.64, alpha: 1)
        try writePhoto(image, size: CGSize(width: 320, height: 220), color: color)

        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.waitForExistence(timeout: 10), window.debugDescription)
        importPhoto(image, app: app, importer: importer)
        verifyCanvas(window, size: "320 × 220 px", layer: "Adjustment Source")

        let canvas = window.images["editorCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), window.debugDescription)
        window.buttons["tool-marquee"].click()
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.31, dy: 0.4))
        let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.63, dy: 0.61))
        start.click(forDuration: 0.15, thenDragTo: end)
        let selection = window.staticTexts["selectionDimensions"]
        XCTAssertTrue(selection.waitForExistence(timeout: 8))

        let imageMenu = app.menuBars.menuBarItems["图像"]
        XCTAssertTrue(imageMenu.waitForExistence(timeout: 5))
        imageMenu.click()
        let levels = app.menuItems["色阶…"]
        XCTAssertTrue(levels.waitForExistence(timeout: 5), "The active photo workspace must expose Levels from the Image menu.")
        XCTAssertTrue(levels.isEnabled)
        levels.click()
        let panel = app.descendants(matching: .dialog).matching(identifier: "levelsPanel").firstMatch
        let cancel = panel.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10), app.debugDescription)
        cancel.click()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 10))
        XCTAssertTrue(selection.exists)
    }
}
