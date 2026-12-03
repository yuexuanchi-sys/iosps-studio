import CoreGraphics
import Foundation
import XCTest

final class CompositorBatchB2UITests: CompositorNavigationUITestCase {
    @MainActor
    func testPrecisionColorAndBatchInLightAppearance() throws {
        try verifyBatch(appearance: "light")
    }

    @MainActor
    func testPrecisionColorAndBatchInDarkAppearance() throws {
        try verifyBatch(appearance: "dark")
    }

    @MainActor
    private func verifyBatch(appearance: String) throws {
        continueAfterFailure = false
        let directory = try UITestFastIO.makeShortDirectory()
        let working = directory.appendingPathComponent("edit", isDirectory: true)
        let inputs = directory.appendingPathComponent("in", isDirectory: true)
        let outputs = directory.appendingPathComponent("out", isDirectory: true)
        for folder in [working, inputs, outputs] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        }
        let source = working.appendingPathComponent("1.png")
        try writePhoto(source, size: CGSize(width: 240, height: 180),
                       color: CGColor(srgbRed: 0.91, green: 0.31, blue: 0.66, alpha: 1))
        let psd = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "layers", withExtension: "psd",
                                                          subdirectory: "CompositorBatchB1Fixtures"))
        try FileManager.default.copyItem(at: psd, to: working.appendingPathComponent("2.psd"))
        for number in [1, 2, 3] {
            try FileManager.default.copyItem(at: source, to: inputs.appendingPathComponent("a\(number).png"))
        }
        try Data("损坏样本".utf8).write(to: inputs.appendingPathComponent("a0.png"))

        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = appearance
        app.launch()
        defer {
            if app.state != .notRunning { app.terminate() }
            try? FileManager.default.removeItem(at: directory)
        }
        let (window, _) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.fastExists(timeout: 10))
        importer.click()
        let open = app.sheets.containing(.button, identifier: "OKButton").firstMatch
        XCTAssertTrue(open.fastExists(timeout: 10))
        UITestFastIO.goTo(working, in: app)
        UITestFastIO.confirmPanel(open, in: app)

        let report = control("psd-conversion-report", in: app)
        XCTAssertTrue(report.fastExists(timeout: 20), app.debugDescription)
        capture(window, name: "psd-report", appearance: appearance)
        let cancel = app.buttons["psd-conversion-cancel"]
        XCTAssertTrue(cancel.isEnabled)
        cancel.click()
        XCTAssertTrue(report.fastGone(timeout: 10))

        let photoTab = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "1")).firstMatch
        XCTAssertTrue(photoTab.fastExists(timeout: 10), window.debugDescription)
        photoTab.click()
        verifyCanvas(window, size: "240 × 180 px", layer: "1")

        let pen = window.buttons["tool-pen"]
        XCTAssertTrue(pen.fastExists(timeout: 10))
        pen.click()
        let canvas = control("pen-path-canvas", in: window)
        XCTAssertTrue(canvas.fastExists(timeout: 10), window.debugDescription)
        for point in [CGVector(dx: 0.40, dy: 0.40), CGVector(dx: 0.63, dy: 0.45), CGVector(dx: 0.52, dy: 0.64)] {
            canvas.coordinate(withNormalizedOffset: point).click()
        }
        let closePath = window.buttons["pen-path-close"]
        assertEnabled(closePath)
        closePath.click()
        let toSelection = window.buttons["pen-path-to-selection"]
        assertEnabled(toSelection)
        toSelection.click()
        capture(window, name: "pen-path", appearance: appearance)

        window.buttons["alpha-channels-open"].click()
        let alpha = app.textFields["alpha-channel-name"]
        XCTAssertTrue(alpha.fastExists(timeout: 10))
        UITestFastIO.replaceText(in: alpha, with: "主体轮廓", app: app)
        app.buttons["alpha-channel-save"].click()
        assertEnabled(app.buttons["alpha-channel-load"])
        capture(window, name: "alpha-channels", appearance: appearance)
        app.typeKey(.escape, modifierFlags: [])
        if !alpha.fastGone(timeout: 3) {
            app.typeKey(.escape, modifierFlags: [])
        }
        if !alpha.fastGone(timeout: 3) {
            window.buttons["alpha-channels-open"].click()
        }
        XCTAssertTrue(alpha.fastGone(timeout: 10))

        let openRefine = window.buttons["selection-refinement-open"]
        assertEnabled(openRefine)
        openRefine.click()
        let refine = control("selection-refinement-background", in: app)
        XCTAssertTrue(refine.fastExists(timeout: 10), app.debugDescription)
        assertEnabled(app.buttons["selection-refinement-apply"])
        capture(window, name: "refine-edge", appearance: appearance)
        app.buttons["selection-refinement-cancel"].click()
        XCTAssertTrue(refine.fastGone(timeout: 10))
        window.buttons["tool-move"].click()

        let project = directory.appendingPathComponent("B2.comp")
        app.typeKey("s", modifierFlags: .command)
        saveProject(project, in: app)
        let savedTab = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@ AND value == 'clean'", "B2")).firstMatch
        XCTAssertTrue(savedTab.fastExists(timeout: 15), window.debugDescription)
        XCTAssertNotNil(try projectFields(project)["precisionSelections"])

        let smart = window.buttons["smart-source-open"]
        assertEnabled(smart)
        smart.click()
        let add = control("smart-stage-add", in: app)
        XCTAssertTrue(add.fastExists(timeout: 10))
        add.click()
        let blur = menuOption("smart-stage-add-blur", title: "高斯模糊", in: app)
        XCTAssertTrue(blur.fastExists(timeout: 10), app.debugDescription)
        blur.click()
        XCTAssertTrue(control("smart-stage-blur-radius", in: app).fastExists(timeout: 10))
        capture(window, name: "smart-filters", appearance: appearance)
        let apply = app.buttons["smart-source-apply"]
        apply.click()
        XCTAssertTrue(apply.fastGone(timeout: 15))
        saveInPlace(cleanTitle: "B2", app: app, window: window)

        window.buttons["photo-color-status"].click()
        let color = control("compositor-color-panel", in: app)
        XCTAssertTrue(color.fastExists(timeout: 10))
        XCTAssertTrue(control("photo-output-color", in: app).exists)
        let proof = control("photo-proof-enabled", in: app)
        assertEnabled(proof)
        proof.click()
        let warning = control("photo-proof-warning", in: app)
        assertEnabled(warning)
        warning.click()
        capture(window, name: "color-proof", appearance: appearance)
        app.buttons["photo-color-close"].click()
        XCTAssertTrue(color.fastGone(timeout: 10))

        app.menuBars.menuBarItems["compositor-menu-file"].click()
        let export = app.menuItems["compositor-export-as"]
        XCTAssertTrue(export.fastExists(timeout: 5))
        export.click()
        let colorExport = control("export-color-profile", in: app)
        XCTAssertTrue(colorExport.fastExists(timeout: 15), app.debugDescription)
        assertEnabled(app.buttons["exportAsConfirm"])
        capture(window, name: "color-export", appearance: appearance)
        let formats = control("exportMoreFormats", in: app)
        XCTAssertTrue(formats.exists)
        formats.click()
        let psdFormat = menuOption("export-format-psd", title: "PSD", in: app)
        XCTAssertTrue(psdFormat.fastExists(timeout: 10), app.debugDescription)
        psdFormat.click()
        let notes = control("psd-export-conversion-notes", in: app)
        XCTAssertTrue(notes.fastExists(timeout: 15), app.debugDescription)
        assertEnabled(app.buttons["exportAsConfirm"])
        capture(window, name: "psd-export-report", appearance: appearance)
        app.buttons["exportAsCancel"].click()
        XCTAssertTrue(notes.fastGone(timeout: 10))

        app.menuBars.menuBarItems["compositor-menu-file"].click()
        let batch = app.menuItems["compositor-batch-photo"]
        XCTAssertTrue(batch.fastExists(timeout: 5))
        batch.click()
        let title = control("batch-photo-panel", in: app)
        XCTAssertTrue(title.fastExists(timeout: 10))
        app.buttons["batch-photo-input"].click()
        let batchInput = openPanel(in: app)
        XCTAssertTrue(batchInput.fastExists(timeout: 10), app.debugDescription)
        UITestFastIO.goTo(inputs, in: app)
        UITestFastIO.confirmPanel(batchInput, in: app)
        XCTAssertTrue(batchInput.fastGone(timeout: 10))
        XCTAssertTrue(control("batch-photo-item", in: app).fastExists(timeout: 10), app.debugDescription)

        app.buttons["batch-photo-output"].click()
        let batchOutput = openPanel(in: app)
        XCTAssertTrue(batchOutput.fastExists(timeout: 10), app.debugDescription)
        UITestFastIO.goTo(outputs, in: app)
        UITestFastIO.confirmPanel(batchOutput, in: app)
        XCTAssertTrue(batchOutput.fastGone(timeout: 10))
        let start = app.buttons["batch-photo-start"]
        assertEnabled(start)
        start.click()
        let completed = app.staticTexts.matching(identifier: "batch-photo-summary").matching(
            NSPredicate(format: "(label CONTAINS %@ AND label CONTAINS %@) OR (value CONTAINS %@ AND value CONTAINS %@)",
                        "已导出 3 张", "跳过 1 张", "已导出 3 张", "跳过 1 张")
        ).firstMatch
        XCTAssertTrue(completed.fastExists(timeout: 20), app.debugDescription)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: outputs.path).count, 3)
        capture(window, name: "batch-receipt", appearance: appearance)
        app.buttons["batch-photo-close"].click()
        XCTAssertTrue(title.fastGone(timeout: 10))
    }

    @MainActor
    private func assertEnabled(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        guard !element.exists || !element.isEnabled else { return }
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND enabled == true"),
                                              object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 15), .completed, element.debugDescription,
                       file: file, line: line)
    }

    @MainActor
    private func openPanel(in app: XCUIApplication) -> XCUIElement {
        let sheet = app.sheets.containing(.button, identifier: "OKButton").firstMatch
        if sheet.fastExists(timeout: 4) { return sheet }
        return app.dialogs.containing(.button, identifier: "OKButton").firstMatch
    }

    @MainActor
    private func menuOption(_ identifier: String, title: String, in app: XCUIApplication) -> XCUIElement {
        let identified = control(identifier, in: app)
        if identified.fastExists(timeout: 2) { return identified }
        return app.menuItems[title]
    }

    @MainActor
    private func control(_ identifier: String, in root: XCUIElement) -> XCUIElement {
        root.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func capture(_ window: XCUIElement, name: String, appearance: String) {
        XCTAssertEqual(window.frame.width, 960, accuracy: 1)
        XCTAssertEqual(window.frame.height, 640, accuracy: 1)
        attach(window, name: "batch-b2-\(name)-\(appearance)")
    }
}
