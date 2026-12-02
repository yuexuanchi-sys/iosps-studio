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

        let imageMenu = app.menuBars.menuBarItems["compositor-menu-image"]
        XCTAssertTrue(imageMenu.fastExists(timeout: 5), app.menuBars.debugDescription)
        imageMenu.click()
        let levels = app.menuItems["compositor-image-levels"]
        XCTAssertTrue(levels.fastExists(timeout: 5), app.menuBars.debugDescription)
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

        openCommand("compositor-image-curves", in: "compositor-menu-image", app: app)
        let filter = dialog("filterPanel", in: app)
        XCTAssertTrue(filter.buttons["curves-reset"].fastExists(timeout: 10), app.debugDescription)
        filter.buttons["filter-cancel"].click()
        XCTAssertTrue(filter.fastGone(timeout: 10))
        openCommand("compositor-image-color-balance", in: "compositor-menu-image", app: app)
        XCTAssertTrue(filter.textFields["filter-colorBalance-shadowCyanRed"].fastExists(timeout: 10), app.debugDescription)
        XCTAssertTrue(filter.textFields["filter-colorBalance-highlightYellowBlue"].isHittable)
        filter.buttons["filter-cancel"].click()
        XCTAssertTrue(filter.fastGone(timeout: 10))
        XCTAssertTrue(selection.exists)

        let adjust = window.buttons["addAdjustmentLayer"]
        XCTAssertTrue(adjust.fastExists(timeout: 10))
        adjust.click()
        let newCurves = app.menuItems["footer-adjustment-curves"]
        XCTAssertTrue(newCurves.fastExists(timeout: 5), app.debugDescription)
        newCurves.click()
        let graph = filter.descendants(matching: .any).matching(identifier: "curves-graph").firstMatch
        XCTAssertTrue(graph.fastExists(timeout: 10), filter.debugDescription)
        graph.coordinate(withNormalizedOffset: CGVector(dx: 0.47, dy: 0.28)).click()
        filter.buttons["filter-apply"].click()
        XCTAssertTrue(filter.fastGone(timeout: 10))
        let row = window.tables["layersList"].buttons["adjustment-layer-curves"]
        XCTAssertTrue(row.fastExists(timeout: 10), window.debugDescription)
        row.doubleClick()
        XCTAssertTrue(graph.fastExists(timeout: 10), filter.debugDescription)
        filter.buttons["filter-cancel"].click()
        XCTAssertTrue(filter.fastGone(timeout: 10))
    }

    @MainActor
    func testNativeFilterMenusAndLayerEffects() throws {
        continueAfterFailure = false
        let directory = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("Filter Source.png")
        try writePhoto(source, size: CGSize(width: 320, height: 220),
                       color: CGColor(srgbRed: 0.25, green: 0.55, blue: 0.6, alpha: 0.8))
        let app = XCUIApplication()
        launch(app, directory: directory, appearance: "light")
        defer { if app.state != .notRunning { app.terminate() } }
        let (window, _) = enterWorkspace(app)
        importPhoto(source, app: app, importer: window.buttons["compositor-workspace-import"])
        verifyCanvas(window, size: "320 × 220 px", layer: "Filter Source")
        let filter = dialog("filterPanel", in: app)
        let cases = [
            ("gaussian-blur", "filter-radius"), ("motion-blur", "filter-distance"),
            ("progressive-blur", "filter-progressiveFrom"), ("sharpen", "filter-sharpenAmount"),
            ("reduce-noise", "filter-reduceNoiseLuminance"), ("add-noise", "filter-amount"),
            ("vignette", "filter-vignetteAmount"), ("bloom-glow", "filter-bloom-threshold"),
            ("dither", "filter-dither-style"), ("scanlines", "scanline-direction"),
            ("rgb-split", "filter-rgbSplitDistance"), ("lens-effects", "filter-lens-effect"),
            ("tonal-contrast", "filter-tonalAmount"), ("rim-light", "filter-rimLight-glow"),
            ("lens-correction", "filter-lens-red"),
        ]
        for (command, control) in cases {
            openCommand("compositor-filter-" + command, in: "compositor-menu-filter", app: app)
            let parameter = filter.descendants(matching: .any).matching(identifier: control).firstMatch
            XCTAssertTrue(parameter.fastExists(timeout: 10), filter.debugDescription)
            filter.buttons["filter-cancel"].click()
            XCTAssertTrue(filter.fastGone(timeout: 10))
        }

        openCommand("compositor-filter-gaussian-blur", in: "compositor-menu-filter", app: app)
        XCTAssertTrue(filter.textFields["filter-radius"].fastExists(timeout: 10))
        UITestFastIO.replaceText(in: filter.textFields["filter-radius"], with: "3", app: app)
        app.typeKey(.tab, modifierFlags: [])
        filter.buttons["filter-apply"].click()
        XCTAssertTrue(filter.fastGone(timeout: 15))
        openCommand("compositor-filter-repeat", in: "compositor-menu-filter", app: app)

        let effectButton = window.buttons["layerEffects"]
        XCTAssertTrue(effectButton.fastExists(timeout: 10), window.debugDescription)
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == YES"), object: effectButton)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 15), .completed, window.debugDescription)
        effectButton.click()
        let stroke = app.menuItems["footer-effect-stroke"]
        XCTAssertTrue(stroke.fastExists(timeout: 5), app.debugDescription)
        stroke.click()
        let effect = dialog("effectsPanel", in: app)
        XCTAssertTrue(effect.textFields["effect-size"].fastExists(timeout: 10), effect.debugDescription)
        UITestFastIO.replaceText(in: effect.textFields["effect-size"], with: "9", app: app)
        app.typeKey(.tab, modifierFlags: [])
        effect.buttons["effect-apply"].click()
        XCTAssertTrue(effect.fastGone(timeout: 10))
        let row = window.tables["layersList"].descendants(matching: .any).matching(identifier: "effect-layer-stroke").firstMatch
        XCTAssertTrue(row.fastExists(timeout: 10), window.debugDescription)
        row.doubleClick()
        XCTAssertTrue(effect.textFields["effect-size"].fastExists(timeout: 10))
        XCTAssertEqual(effect.textFields["effect-size"].value as? String, "9")
        attach(window, name: "compositor-layer-effects-light")
        attach(effect, name: "compositor-layer-effects-panel-light")
        effect.buttons["effect-cancel"].click()
        XCTAssertTrue(effect.fastGone(timeout: 10))
    }

    @MainActor
    func testNativeQuickAdjustmentsReeditAndExport() throws {
        continueAfterFailure = false
        let directory = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("Tone Source.png")
        let size = CGSize(width: 320, height: 220)
        try writePhoto(source, size: size, color: CGColor(srgbRed: 0.36, green: 0.53, blue: 0.64, alpha: 1))
        let project = directory.appendingPathComponent("Tone.comp")
        let app = XCUIApplication()
        launch(app, directory: directory, appearance: "light")
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        importPhoto(source, app: app, importer: window.buttons["compositor-workspace-import"])
        verifyCanvas(window, size: "320 × 220 px", layer: "Tone Source")
        openCommand("compositor-image-basic-adjustments", in: "compositor-menu-image", app: app)
        let filter = dialog("filterPanel", in: app)
        let backlit = filter.buttons["basic-preset-backlit"]
        XCTAssertTrue(backlit.fastExists(timeout: 10), app.debugDescription)
        backlit.click()
        XCTAssertEqual(filter.textFields["basic-shadows"].value as? String, "45")
        XCTAssertEqual(filter.textFields["basic-highlights"].value as? String, "-22")
        let compare = filter.buttons["basic-compare"]
        compare.click()
        XCTAssertEqual(filter.textFields["basic-shadows"].value as? String, "45")
        compare.click()
        filter.buttons["basic-reset"].click()
        XCTAssertEqual(filter.textFields["basic-shadows"].value as? String, "0")
        filter.buttons["basic-preset-warmFilm"].click()
        XCTAssertEqual(filter.textFields["basic-temperature"].value as? String, "28")
        attach(window, name: "compositor-basic-adjustments-light")
        attach(filter, name: "compositor-basic-adjustments-panel-light")
        filter.buttons["filter-apply"].click()
        XCTAssertTrue(filter.fastGone(timeout: 10))

        app.typeKey("s", modifierFlags: .command)
        saveProject(project, in: app)
        let savedTab = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@ AND value == 'clean'", "Tone")).firstMatch
        XCTAssertTrue(savedTab.fastExists(timeout: 15), window.debugDescription)
        app.terminate()
        launch(app, directory: directory.appendingPathComponent("DarkSession"), appearance: "dark")
        let (reopenedWindow, _) = enterWorkspace(app)
        openProject(project, in: app, window: reopenedWindow)
        let diskTab = reopenedWindow.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@ AND value == 'clean'", "Tone")).firstMatch
        XCTAssertTrue(diskTab.fastExists(timeout: 15), reopenedWindow.debugDescription)
        let adjustment = reopenedWindow.tables["layersList"].buttons["adjustment-layer-basic-adjustments"]
        XCTAssertTrue(adjustment.fastExists(timeout: 10), reopenedWindow.debugDescription)
        adjustment.doubleClick()
        XCTAssertTrue(filter.textFields["basic-temperature"].fastExists(timeout: 10), app.debugDescription)
        XCTAssertEqual(filter.textFields["basic-temperature"].value as? String, "28")
        attach(reopenedWindow, name: "compositor-basic-adjustments-dark")
        attach(filter, name: "compositor-basic-adjustments-panel-dark")
        filter.buttons["basic-preset-portrait"].click()
        XCTAssertEqual(filter.textFields["basic-temperature"].value as? String, "6")
        filter.buttons["filter-apply"].click()
        XCTAssertTrue(filter.fastGone(timeout: 10))
        saveInPlace(cleanTitle: "Tone", app: app, window: reopenedWindow)

        let manifest = try projectFields(project)
        let layers = try XCTUnwrap(manifest["layers"] as? [[String: Any]])
        let adjustments = layers.compactMap { $0["adjustment"] as? [String: Any] }
        XCTAssertEqual(adjustments.count, 1)
        let value = try XCTUnwrap(adjustments.first)
        XCTAssertEqual(value["kind"] as? String, "Basic Adjustments")
        let settings = try XCTUnwrap(value["basicAdjustmentSettings"] as? [String: Any])
        XCTAssertEqual(settings["temperature"] as? Double, 6)
        let png = directory.appendingPathComponent("Tone.png")
        app.typeKey("e", modifierFlags: [.command, .shift])
        saveProject(png, in: app)
        let exportedFile = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            FileManager.default.fileExists(atPath: png.path)
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [exportedFile], timeout: 10), .completed)
        let export = XCTAttachment(data: try Data(contentsOf: png), uniformTypeIdentifier: "public.png")
        export.name = "compositor-adjustments-exported-png"
        export.lifetime = .keepAlways
        add(export)
    }

    @MainActor
    private func launch(_ app: XCUIApplication, directory: URL, appearance: String) {
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = appearance
        app.launch()
    }

    @MainActor
    private func dialog(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .dialog).matching(identifier: id).firstMatch
    }

    @MainActor
    private func openCommand(_ id: String, in menu: String, app: XCUIApplication) {
        let category = app.menuBars.menuBarItems[menu]
        XCTAssertTrue(category.fastExists(timeout: 5), app.menuBars.debugDescription)
        category.click()
        let command = app.menuItems[id]
        XCTAssertTrue(command.fastExists(timeout: 5), app.menuBars.debugDescription)
        XCTAssertTrue(command.isEnabled)
        command.click()
    }
}
