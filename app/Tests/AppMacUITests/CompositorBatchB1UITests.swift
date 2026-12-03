import CoreGraphics
import Foundation
import XCTest

final class CompositorBatchB1UITests: CompositorNavigationUITestCase {
    @MainActor
    func testFileWorkflowInLightAppearance() throws {
        try verifyBatch(appearance: "light")
    }

    @MainActor
    func testFileWorkflowInDarkAppearance() throws {
        try verifyBatch(appearance: "dark")
    }

    @MainActor
    private func verifyBatch(appearance: String) throws {
        continueAfterFailure = false
        let directory = try UITestFastIO.makeShortDirectory()
        let inputs = directory.appendingPathComponent("in", isDirectory: true)
        try FileManager.default.createDirectory(at: inputs, withIntermediateDirectories: true)
        for (origin, ext, output) in [("synthetic", "dng", "1.dng"), ("layers", "psd", "2.psd"), ("motion", "gif", "3.gif")] {
            let source = try XCTUnwrap(Bundle(for: Self.self).url(forResource: origin, withExtension: ext,
                                                                 subdirectory: "CompositorBatchB1Fixtures"))
            try FileManager.default.copyItem(at: source, to: inputs.appendingPathComponent(output))
        }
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
        XCTAssertTrue(importer.fastExists(timeout: 10), window.debugDescription)
        importer.click()
        let open = app.sheets.containing(.button, identifier: "OKButton").firstMatch
        XCTAssertTrue(open.fastExists(timeout: 10))
        UITestFastIO.goTo(inputs, in: app)
        let firstFile = open.textFields.matching(NSPredicate(format: "value == %@", "1.dng")).firstMatch
        XCTAssertTrue(firstFile.fastExists(timeout: 10), open.debugDescription)
        firstFile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        app.typeKey("a", modifierFlags: .command)
        UITestFastIO.confirmPanel(open, in: app)

        let develop = app.buttons["raw-develop-import"]
        XCTAssertTrue(develop.fastExists(timeout: 20), app.debugDescription)
        let preset = app.buttons["raw-develop-preset-lowLight"]
        XCTAssertTrue(preset.exists)
        preset.click()
        let exposure = app.staticTexts["raw-develop-value-exposure"]
        XCTAssertTrue(exposure.exists)
        XCTAssertTrue(exposure.label.contains("0.70") || (exposure.value as? String)?.contains("0.70") == true)
        assertEnabled(develop)
        capture(window, name: "raw-develop", appearance: appearance)
        develop.click()

        let convert = app.buttons["psd-conversion-confirm"]
        XCTAssertTrue(convert.fastExists(timeout: 20), app.debugDescription)
        assertEnabled(convert)
        let conversion = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "普通模式", "普通模式")
        XCTAssertTrue(app.staticTexts.matching(conversion).firstMatch.fastExists(timeout: 10), app.debugDescription)
        capture(window, name: "psd-conversion", appearance: appearance)
        convert.click()

        let rawTab = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "1")).firstMatch
        XCTAssertTrue(rawTab.fastExists(timeout: 15), window.debugDescription)
        rawTab.click()
        openFilter("camera-raw-filter", in: app)
        let grade = app.buttons["camera-raw-preset-portrait"]
        XCTAssertTrue(grade.fastExists(timeout: 20), app.debugDescription)
        grade.click()
        XCTAssertTrue(app.textFields["camera-raw-value-exposure"].exists)
        capture(window, name: "camera-raw", appearance: appearance)
        attach(app.descendants(matching: .dialog)["filterPanel"], name: "batch-b1-camera-raw-panel-\(appearance)")
        app.buttons["filter-cancel"].click()

        openFilter("volumetric-light", in: app)
        let backlit = app.buttons["volumetric-preset-backlit"]
        XCTAssertTrue(backlit.fastExists(timeout: 10), app.debugDescription)
        backlit.click()
        capture(window, name: "volumetric-light", appearance: appearance)
        attach(app.descendants(matching: .dialog)["filterPanel"], name: "batch-b1-volumetric-light-panel-\(appearance)")
        app.buttons["filter-cancel"].click()

        let gifTab = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "3")).firstMatch
        XCTAssertTrue(gifTab.fastExists(timeout: 10), window.debugDescription)
        gifTab.click()
        let frame = window.descendants(matching: .any).matching(identifier: "gif-frame-1").firstMatch
        XCTAssertTrue(frame.fastExists(timeout: 10), window.debugDescription)
        frame.click()
        XCTAssertTrue(window.descendants(matching: .any).matching(identifier: "gif-timing").firstMatch.exists)
        capture(window, name: "gif-timeline", appearance: appearance)

        app.menuBars.menuBarItems["compositor-menu-file"].click()
        let export = app.menuItems["compositor-export-as"]
        XCTAssertTrue(export.fastExists(timeout: 5))
        export.click()
        let sheet = window.sheets.firstMatch
        let exportPreset = sheet.buttons["export-preset-chat"]
        XCTAssertTrue(exportPreset.fastExists(timeout: 15), window.debugDescription)
        exportPreset.click()
        XCTAssertTrue(sheet.descendants(matching: .any).matching(identifier: "export-jpeg-quality").firstMatch.exists)
        capture(window, name: "export-as", appearance: appearance)
        if appearance == "dark" {
            sheet.buttons["exportAsCancel"].click()
            XCTAssertTrue(sheet.fastGone(timeout: 10))
            return
        }
        let confirm = sheet.buttons["exportAsConfirm"]
        assertEnabled(confirm)
        confirm.click()
        let save = app.sheets.containing(.button, identifier: "OKButton").firstMatch
        XCTAssertTrue(save.fastExists(timeout: 10), app.debugDescription)
        UITestFastIO.goTo(directory, in: app)
        UITestFastIO.replaceText(in: save.textFields.firstMatch, with: "share.jpg", app: app)
        UITestFastIO.confirmPanel(save, in: app)
        let done = app.buttons["export-receipt-done"]
        XCTAssertTrue(done.fastExists(timeout: 15), app.debugDescription)
        XCTAssertTrue(app.buttons["export-receipt-reveal"].exists)
        XCTAssertTrue(app.buttons["export-receipt-share"].exists)
        let file = directory.appendingPathComponent("share.jpg")
        let attachment = XCTAttachment(data: try Data(contentsOf: file), uniformTypeIdentifier: "public.jpeg")
        attachment.name = "batch-b1-exported-jpeg"
        attachment.lifetime = .keepAlways
        add(attachment)
        done.click()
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
    private func openFilter(_ id: String, in app: XCUIApplication) {
        app.menuBars.menuBarItems["compositor-menu-filter"].click()
        let option = app.menuItems["compositor-filter-" + id]
        XCTAssertTrue(option.fastExists(timeout: 5), app.menuBars.debugDescription)
        XCTAssertTrue(option.isEnabled)
        option.click()
    }

    @MainActor
    private func capture(_ window: XCUIElement, name: String, appearance: String) {
        XCTAssertEqual(window.frame.width, 960, accuracy: 1)
        XCTAssertEqual(window.frame.height, 640, accuracy: 1)
        attach(window, name: "batch-b1-\(name)-\(appearance)")
    }
}
