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

        app.typeKey("s", modifierFlags: [.command, .shift])
        let save = app.sheets.firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 10), "Save As must open a save panel for the active Compositor project.")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(save.waitForNonExistence(timeout: 10))
        XCTAssertEqual(try projectID(original), originalID)

        app.typeKey("s", modifierFlags: [.command, .shift])
        XCTAssertTrue(save.waitForExistence(timeout: 15))
        goTo(directory, in: app)
        let filename = save.textFields.firstMatch
        XCTAssertTrue(filename.waitForExistence(timeout: 10))
        filename.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText("Legacy Copy.comp")
        confirm(save, title: "保存")
        let saved = window.buttons.matching(identifier: "compositor-project-tab").matching(NSPredicate(format: "label == %@", "Legacy Copy")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 20), window.debugDescription)
        XCTAssertNotEqual(try projectID(directory.appendingPathComponent("Legacy Copy.comp")), originalID)
        XCTAssertEqual(try projectID(original), originalID)
    }

    @MainActor
    private func open(_ url: URL, in app: XCUIApplication, window: XCUIElement) {
        let button = window.buttons["打开工程…"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.click()
        let panel = app.sheets.firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 15))
        goTo(url, in: app)
        confirm(panel, title: "打开")
        XCTAssertTrue(panel.waitForNonExistence(timeout: 15))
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
        let manifest = try Data(contentsOf: project.appendingPathComponent("manifest.json"))
        let fields = try XCTUnwrap(try JSONSerialization.jsonObject(with: manifest) as? [String: Any])
        return try XCTUnwrap(fields["documentID"] as? String)
    }
}
