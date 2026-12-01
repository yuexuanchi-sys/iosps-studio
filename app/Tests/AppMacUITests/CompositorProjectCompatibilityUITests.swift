import Foundation
import XCTest

final class CompositorProjectCompatibilityUITests: XCTestCase {
    @MainActor
    func testOpenHistoricalProjectsAndSaveCopyThroughNormalEntry() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fixtures = try XCTUnwrap(Bundle(for: Self.self).resourceURL)
            .appendingPathComponent("CompositorMigrationFixtures", isDirectory: true)
        let original = directory.appendingPathComponent("Legacy Prototype.comp", isDirectory: true)
        let product = directory.appendingPathComponent("Legacy IOSPS.comp", isDirectory: true)
        try FileManager.default.copyItem(at: fixtures.appendingPathComponent("prototype/baseline.comp"), to: original)
        try FileManager.default.copyItem(at: fixtures.appendingPathComponent("iosps/baseline.comp"), to: product)
        let unsupported = directory.appendingPathComponent("Unsupported.comp", isDirectory: true)
        try FileManager.default.copyItem(at: original, to: unsupported)
        let unsupportedManifest = unsupported.appendingPathComponent("manifest.json")
        var manifest = try manifestFields(unsupported)
        manifest["version"] = 999
        try JSONSerialization.data(withJSONObject: manifest).write(to: unsupportedManifest, options: .atomic)

        let damaged = directory.appendingPathComponent("Unreadable Layer.comp", isDirectory: true)
        try FileManager.default.copyItem(at: original, to: damaged)
        let layers = try XCTUnwrap(try manifestFields(damaged)["layers"] as? [[String: Any]])
        let imageName = try XCTUnwrap(layers.compactMap { $0["imageFile"] as? String }.first)
        try Data("invalid PNG".utf8).write(to: damaged.appendingPathComponent("images/" + imageName), options: .atomic)

        let originalID = try projectID(original)
        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let window = app.windows["IOSPS"]
        if !window.waitForExistence(timeout: 5) { app.typeKey("n", modifierFlags: .command) }
        XCTAssertTrue(window.waitForExistence(timeout: 15))
        window.toolbars.buttons["photo-editor-entry"].click()
        open(original, in: app, window: window)
        XCTAssertTrue(window.tables["layersList"].buttons["Select image: synthetic"].waitForExistence(timeout: 15))
        open(product, in: app, window: window)
        XCTAssertTrue(window.tables["layersList"].buttons["Select image: chelsea"].waitForExistence(timeout: 15))
        let prototype = window.buttons.matching(identifier: "compositor-project-tab").matching(NSPredicate(format: "label == %@", "Legacy Prototype")).firstMatch
        XCTAssertTrue(prototype.exists)
        prototype.click()
        XCTAssertTrue(window.tables["layersList"].buttons["Select image: synthetic"].waitForExistence(timeout: 15))

        for (project, problem) in [(unsupported, "format version 999"), (damaged, "missing or damaged")] {
            open(project, in: app, window: window, expectingProblem: problem)
            XCTAssertTrue(prototype.isSelected)
            XCTAssertEqual(window.buttons.matching(identifier: "compositor-project-tab").count, 2)
            XCTAssertTrue(window.tables["layersList"].buttons["Select image: synthetic"].exists)
            verifySize("320 × 224 px", in: window)
        }

        rotate(in: app)
        app.typeKey("s", modifierFlags: [.command, .shift])
        let save = app.sheets.firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 10), "Save As must open a save panel for the active Compositor project.")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(save.waitForNonExistence(timeout: 10))
        XCTAssertEqual(try projectID(original), originalID)
        let exported = directory.appendingPathComponent("export-only.png")
        exportPNG(to: exported, in: app, window: window)
        let memories = window.toolbars.buttons["memories-entry"]
        memories.click()
        XCTAssertTrue(window.staticTexts["还没有已保存的修图作品"].waitForExistence(timeout: 15), window.debugDescription)
        window.toolbars.buttons["photo-editor-entry"].click()
        XCTAssertTrue(prototype.isSelected)
        verifySize("224 × 320 px", in: window)

        app.typeKey("s", modifierFlags: [.command, .shift])
        XCTAssertTrue(save.waitForExistence(timeout: 15))
        let fork = directory.appendingPathComponent("Legacy Copy.comp")
        saveFile(fork, through: save, in: app)
        let saved = window.buttons.matching(identifier: "compositor-project-tab").matching(NSPredicate(format: "label == %@", "Legacy Copy")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 20), window.debugDescription)
        let forkID = try projectID(fork)
        XCTAssertNotEqual(forkID, originalID)
        XCTAssertEqual(try projectID(original), originalID)
        let persisted = try Data(contentsOf: fork.appendingPathComponent("manifest.json"))

        let close = window.buttons["Close Legacy Copy"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        close.click()
        XCTAssertTrue(saved.waitForNonExistence(timeout: 15))

        memories.click()
        let entry = window.buttons["memory-row-edit-0"]
        XCTAssertTrue(entry.waitForExistence(timeout: 20), window.debugDescription)
        entry.click()
        XCTAssertTrue(saved.waitForExistence(timeout: 15))
        XCTAssertEqual(window.buttons.matching(identifier: "compositor-project-tab").count, 2)
        XCTAssertTrue(window.tables["layersList"].buttons["Select image: synthetic"].waitForExistence(timeout: 15))
        verifySize("224 × 320 px", in: window)
        capture(window, name: "legacy-workspace-light")
        rotate(in: app)
        verifySize("320 × 224 px", in: window)

        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 15))
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "dark"
        app.launch()
        if !window.waitForExistence(timeout: 5) { app.typeKey("n", modifierFlags: .command) }
        XCTAssertTrue(window.waitForExistence(timeout: 15))
        window.toolbars.buttons["photo-editor-entry"].click()
        XCTAssertTrue(window.staticTexts["compositor-draft-restored"].waitForExistence(timeout: 15))
        XCTAssertEqual(window.buttons.matching(identifier: "compositor-project-tab").count, 2)
        XCTAssertTrue(saved.isSelected)
        verifySize("320 × 224 px", in: window)
        XCTAssertEqual(try projectID(fork), forkID)
        XCTAssertEqual(try Data(contentsOf: fork.appendingPathComponent("manifest.json")), persisted)
        capture(window, name: "legacy-draft-dark")
    }

    @MainActor
    private func rotate(in app: XCUIApplication) {
        app.menuBars.menuBarItems["图像"].click()
        let command = app.menuItems["顺时针旋转 90°"]
        XCTAssertTrue(command.exists && command.isEnabled)
        command.click()
    }

    @MainActor
    private func verifySize(_ size: String, in window: XCUIElement) {
        let status = window.staticTexts.matching(identifier: "canvasDimensions")
            .matching(NSPredicate(format: "label == %@ OR value == %@", size, size)).firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 15), window.debugDescription)
    }

    @MainActor
    private func capture(_ window: XCUIElement, name: String) {
        let capture = XCTAttachment(screenshot: window.screenshot())
        capture.name = name
        capture.lifetime = .keepAlways
        add(capture)
    }

    @MainActor
    private func open(_ url: URL, in app: XCUIApplication, window: XCUIElement, expectingProblem: String? = nil) {
        let button = window.buttons["打开工程…"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.click()
        let panel = app.sheets.firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 15))
        goTo(url, in: app)
        confirm(panel, title: "打开")
        if let expectingProblem {
            let warning = app.sheets.containing(.staticText, identifier: "无法打开工程").firstMatch
            XCTAssertTrue(warning.waitForExistence(timeout: 15), app.debugDescription)
            let detail = warning.staticTexts.matching(NSPredicate(
                format: "label CONTAINS %@ OR value CONTAINS %@", expectingProblem, expectingProblem
            )).firstMatch
            XCTAssertTrue(detail.exists, warning.debugDescription)
            let dismiss = warning.buttons["action-button-1"]
            XCTAssertTrue(dismiss.waitForExistence(timeout: 15), warning.debugDescription)
            dismiss.click()
            XCTAssertTrue(warning.waitForNonExistence(timeout: 15))
        }
        XCTAssertTrue(panel.waitForNonExistence(timeout: 15))
    }

    @MainActor
    private func exportPNG(to url: URL, in app: XCUIApplication, window: XCUIElement) {
        let export = [window.popUpButtons["导出"], window.menuButtons["导出"], window.buttons["导出"]]
            .first { $0.exists && $0.isHittable }
        XCTAssertNotNil(export, window.debugDescription)
        export?.click()
        let command = (export ?? window).menuItems["导出 PNG…"]
        XCTAssertTrue(command.waitForExistence(timeout: 10), window.debugDescription)
        command.click()
        let panel = app.sheets.firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 15))
        saveFile(url, through: panel, in: app)
        let pngHeader = Data([137, 80, 78, 71, 13, 10, 26, 10])
        let written = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (try? Data(contentsOf: url).prefix(8)) == pngHeader
        }, object: nil)
        wait(for: [written], timeout: 15)
    }

    @MainActor
    private func saveFile(_ url: URL, through panel: XCUIElement, in app: XCUIApplication) {
        goTo(url.deletingLastPathComponent(), in: app)
        let filename = panel.textFields.firstMatch
        XCTAssertTrue(filename.waitForExistence(timeout: 10))
        filename.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText(url.lastPathComponent)
        confirm(panel, title: "保存")
    }

    @MainActor
    private func goTo(_ url: URL, in app: XCUIApplication) {
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(url.path)
        app.typeKey(.return, modifierFlags: [])
    }

    @MainActor
    private func confirm(_ panel: XCUIElement, title: String) {
        let button = panel.buttons.matching(NSPredicate(
            format: "(identifier == 'OKButton' OR label == %@) AND enabled == true", title
        )).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 15), panel.debugDescription)
        button.click()
    }

    private func projectID(_ project: URL) throws -> String {
        try XCTUnwrap(try manifestFields(project)["documentID"] as? String)
    }

    private func manifestFields(_ project: URL) throws -> [String: Any] {
        let manifest = try Data(contentsOf: project.appendingPathComponent("manifest.json"))
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: manifest) as? [String: Any])
    }
}
