import CoreGraphics
import Foundation
import XCTest

final class CompositorAdjustmentsEffectsUITests: CompositorNavigationUITestCase {
    @MainActor
    func testNativeColorMenusSelectionAndLayerEditing() throws {
        continueAfterFailure = false
        let directory = try UITestFastIO.makeShortDirectory()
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
        XCTAssertTrue(importer.fastExists(timeout: 10), window.debugDescription)
        importPhoto(image, app: app, importer: importer)
        verifyCanvas(window, size: "320 × 220 px", layer: "Adjustment Source")

        let canvas = window.images["editorCanvas"]
        XCTAssertTrue(canvas.fastExists(timeout: 10), window.debugDescription)
        window.buttons["tool-marquee"].click()
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.31, dy: 0.4))
        let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.63, dy: 0.61))
        start.click(forDuration: 0.15, thenDragTo: end)
        let selection = window.staticTexts["selectionDimensions"]
        XCTAssertTrue(selection.fastExists(timeout: 8))

        let imageMenu = app.menuBars.menuBarItems["图像"]
        XCTAssertTrue(imageMenu.fastExists(timeout: 5))
        imageMenu.click()
        let levels = app.menuItems["compositor-image-levels"]
        XCTAssertTrue(levels.fastExists(timeout: 5), "The active photo workspace must expose Levels from the Image menu.")
        XCTAssertTrue(levels.isEnabled)
        levels.click()
        let panel = app.descendants(matching: .dialog).matching(identifier: "levelsPanel").firstMatch
        let cancel = panel.buttons["levels-cancel"]
        XCTAssertTrue(cancel.fastExists(timeout: 10), app.debugDescription)
        XCTAssertTrue(panel.textFields["levels-input-black"].exists)
        XCTAssertTrue(panel.buttons["levels-auto-contrast"].exists)
        XCTAssertTrue(panel.buttons["levels-apply"].exists)
        cancel.click()
        XCTAssertTrue(panel.fastGone(timeout: 10))
        XCTAssertTrue(selection.exists)
    }
}
