import AppKit
import CoreGraphics
import CoreImage
import Foundation
import XCTest

final class PhotoPrintTemplateUITests: XCTestCase {
    @MainActor
    func testChooseTemplatePasteChinesePreviewSaveAndRestore() throws {
        continueAfterFailure = false
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "chelsea", withExtension: "png", subdirectory: "PhotoBackgroundFixtures"
        ))
        let source = home.appendingPathComponent("chelsea.png")
        try FileManager.default.copyItem(at: fixture, to: source)
        let original = try Data(contentsOf: source)
        let app = XCUIApplication()
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = home.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer {
            if app.state != .notRunning {
                app.typeKey("q", modifierFlags: .command)
                _ = app.wait(for: .notRunning, timeout: 10)
            }
        }

        let window = enterEditor(app)
        app.buttons["photo-editor-select"].click()
        let openPanel = app.sheets.firstMatch
        XCTAssertTrue(openPanel.waitForExistence(timeout: 15))
        goTo(source, in: app)
        confirm(openPanel, title: "打开")
        XCTAssertTrue(openPanel.waitForNonExistence(timeout: 15))
        let tool = app.buttons["photo-editor-print-tool"]
        XCTAssertTrue(tool.waitForExistence(timeout: 15))
        tool.click()
        let card = app.buttons["photo-editor-print-choice-starlight-card"]
        XCTAssertTrue(card.waitForExistence(timeout: 30), app.debugDescription)
        card.click()
        let message = app.textFields["photo-editor-print-message"]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        message.click()
        app.typeKey("a", modifierFlags: .command)
        NSPasteboard.general.clearContents()
        XCTAssertTrue(NSPasteboard.general.setString("愿岁岁欢喜 · 生日快乐", forType: .string))
        app.typeKey("v", modifierFlags: .command)
        XCTAssertEqual(message.value as? String, "愿岁岁欢喜 · 生日快乐")
        attach(window, name: "print-panel-light")
        app.buttons["photo-editor-print-apply"].click()
        let history = app.staticTexts["photo-editor-history-count"]
        let applied = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label BEGINSWITH %@ OR value BEGINSWITH %@", "可撤销 1 步", "可撤销 1 步"),
            object: history
        )
        XCTAssertEqual(XCTWaiter.wait(for: [applied], timeout: 10), .completed, history.debugDescription)

        app.buttons["photo-editor-save"].click()
        let savePanel = app.sheets.firstMatch
        XCTAssertTrue(savePanel.waitForExistence(timeout: 15))
        goTo(home, in: app)
        let name = savePanel.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText("BirthdayCard.comp")
        confirm(savePanel, title: "保存")
        let status = app.staticTexts.matching(NSPredicate(
            format: "identifier == %@ AND (label CONTAINS %@ OR value CONTAINS %@)",
            "photo-editor-status", "工程已保存", "工程已保存"
        )).firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 15))
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.appendingPathComponent("BirthdayCard.comp").path))

        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "dark"
        app.launch()
        let restoredWindow = enterEditor(app)
        XCTAssertTrue(app.staticTexts["photo-editor-draft-badge"].waitForExistence(timeout: 15))
        attach(restoredWindow, name: "print-restored-dark")
        XCTAssertEqual(try Data(contentsOf: source), original)
    }

    @MainActor
    private func enterEditor(_ app: XCUIApplication) -> XCUIElement {
        let window = app.windows["IOSPS"]
        if !window.waitForExistence(timeout: 5) { app.typeKey("n", modifierFlags: .command) }
        let entry = window.toolbars.buttons.matching(identifier: "photo-editor-entry").firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 15), app.debugDescription)
        entry.click()
        XCTAssertTrue(app.staticTexts["photo-editor-title"].waitForExistence(timeout: 10))
        return window
    }

    @MainActor
    private func goTo(_ url: URL, in app: XCUIApplication) {
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(url.path)
        app.typeKey(.return, modifierFlags: [])
    }

    @MainActor
    private func confirm(_ panel: XCUIElement, title: String) {
        let predicate = NSPredicate(format: "(identifier == 'OKButton' OR label == %@) AND enabled == true", title)
        let button = panel.buttons.matching(predicate).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 20), panel.debugDescription)
        button.click()
    }

    @MainActor
    private func attach(_ window: XCUIElement, name: String) {
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
