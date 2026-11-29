import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class PhotoTextToolUITests: XCTestCase {
    @MainActor
    func testAddChineseTextFontsColorStrokeShadowReeditSaveRestartAndAppearances() throws {
        continueAfterFailure = false
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let inputs = root.appendingPathComponent("Inputs", isDirectory: true)
        let outputs = root.appendingPathComponent("Outputs", isDirectory: true)
        let localData = root.appendingPathComponent("Local", isDirectory: true)
        try FileManager.default.createDirectory(at: inputs, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outputs, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }

        let source = inputs.appendingPathComponent("evening.png")
        try writeSyntheticBackdrop(to: source, width: 420, height: 280)
        let originalBytes = try Data(contentsOf: source)

        let app = XCUIApplication()
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = localData.path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer {
            if app.state != .notRunning {
                app.typeKey("q", modifierFlags: .command)
                _ = app.wait(for: .notRunning, timeout: 5)
            }
        }

        let window = openPhotoEditor(in: app)
        app.buttons["photo-editor-select"].click()
        chooseFile(source, in: app)
        expectEditorSize(app, width: 420, height: 280)

        // 1. Open Text Tool, paste Chinese blessing via clipboard, switch font & color, enable Stroke + Shadow.
        let textToolButton = app.buttons["photo-editor-text-tool"]
        waitUntilEnabled(textToolButton)
        textToolButton.click()

        let textInput = app.textFields["photo-editor-text-input"]
        XCTAssertTrue(textInput.waitForExistence(timeout: 10))
        textInput.click()
        app.typeKey("a", modifierFlags: .command)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("生日快乐 · 岁岁常安", forType: .string)
        app.typeKey("v", modifierFlags: .command)

        let songtiButton = app.buttons["photo-editor-text-font-songti"]
        XCTAssertTrue(songtiButton.waitForExistence(timeout: 5))
        songtiButton.click()

        let goldColor = app.buttons["photo-editor-text-color-gold"]
        XCTAssertTrue(goldColor.waitForExistence(timeout: 5))
        goldColor.click()

        let bottomAnchor = app.buttons["photo-editor-text-anchor-bottom"]
        XCTAssertTrue(bottomAnchor.waitForExistence(timeout: 5))
        bottomAnchor.click()

        let strokeToggle = toggleElement(named: "photo-editor-text-stroke-toggle", in: app)
        XCTAssertTrue(strokeToggle.waitForExistence(timeout: 5))
        strokeToggle.click()

        let shadowToggle = toggleElement(named: "photo-editor-text-shadow-toggle", in: app)
        XCTAssertTrue(shadowToggle.waitForExistence(timeout: 5))
        shadowToggle.click()

        attach(XCTAttachment(screenshot: window.screenshot()), named: "text-panel-light")

        // 2. Apply text layer, verify single undo step & editable text layer entry, test Undo/Redo.
        let applyButton = app.buttons["photo-editor-text-apply"]
        waitUntilEnabled(applyButton)
        applyButton.click()

        expectHistoryCount(app, undo: 1, redo: 0)
        let editExisting = app.buttons["photo-editor-edit-text-0"]
        XCTAssertTrue(editExisting.waitForExistence(timeout: 10))

        let undoButton = app.buttons["photo-editor-undo"]
        waitUntilEnabled(undoButton)
        undoButton.click()
        expectHistoryCount(app, undo: 0, redo: 1)

        let redoButton = app.buttons["photo-editor-redo"]
        waitUntilEnabled(redoButton)
        redoButton.click()
        expectHistoryCount(app, undo: 1, redo: 0)
        XCTAssertTrue(editExisting.waitForExistence(timeout: 8))

        // 3. Save .comp project, graceful quit, relaunch in dark mode, verify text layer still editable & screenshot.
        let savedProject = outputs.appendingPathComponent("text-blessing.comp", isDirectory: true)
        app.buttons["photo-editor-save"].click()
        saveFile(savedProject, in: app)
        waitForEditorSaved(app)

        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))

        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "dark"
        app.launch()
        let darkWindow = openPhotoEditor(in: app)
        expectEditorSize(app, width: 420, height: 280)
        XCTAssertTrue(app.buttons["photo-editor-edit-text-0"].waitForExistence(timeout: 10))
        attach(XCTAttachment(screenshot: darkWindow.screenshot()), named: "text-applied-dark")

        XCTAssertEqual(try Data(contentsOf: source), originalBytes)
        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
    }

    @MainActor
    private func toggleElement(named identifier: String, in app: XCUIApplication) -> XCUIElement {
        let checkbox = app.checkBoxes[identifier]
        if checkbox.waitForExistence(timeout: 3) {
            return checkbox
        }
        return app.switches[identifier]
    }

    @MainActor
    private func openPhotoEditor(in app: XCUIApplication) -> XCUIElement {
        let window = app.windows["IOSPS"]
        if !window.waitForExistence(timeout: 5) {
            app.typeKey("n", modifierFlags: .command)
        }
        XCTAssertTrue(app.staticTexts["birthday-title"].waitForExistence(timeout: 15), app.debugDescription)
        let entry = window.toolbars.buttons.matching(identifier: "photo-editor-entry").firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.click()
        XCTAssertTrue(app.staticTexts["photo-editor-title"].waitForExistence(timeout: 10))
        return window
    }

    @MainActor
    private func expectEditorSize(_ app: XCUIApplication, width: Int, height: Int) {
        let label = app.staticTexts["photo-editor-pixel-size"]
        let expected = "\(width) × \(height) 像素"
        XCTAssertTrue(label.waitForExistence(timeout: 12), "Missing size \(expected)")
        let match = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@ OR value == %@", expected, expected),
            object: label
        )
        XCTAssertEqual(XCTWaiter.wait(for: [match], timeout: 10), .completed, label.debugDescription)
    }

    @MainActor
    private func expectHistoryCount(_ app: XCUIApplication, undo: Int, redo: Int) {
        let label = app.staticTexts["photo-editor-history-count"]
        let expected = "可撤销 \(undo) 步 · 可重做 \(redo) 步"
        XCTAssertTrue(label.waitForExistence(timeout: 12))
        let match = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@ OR value == %@", expected, expected),
            object: label
        )
        XCTAssertEqual(XCTWaiter.wait(for: [match], timeout: 10), .completed, label.debugDescription)
    }

    @MainActor
    private func waitUntilEnabled(_ element: XCUIElement, timeout: TimeInterval = 15) {
        let ready = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND enabled == true"),
            object: element
        )
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: timeout), .completed, element.debugDescription)
    }

    @MainActor
    private func waitForEditorSaved(_ app: XCUIApplication) {
        let saved = app.staticTexts.matching(NSPredicate(
            format: "identifier == %@ AND (label CONTAINS %@ OR value CONTAINS %@)",
            "photo-editor-status", "工程已保存", "工程已保存"
        )).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 15))
    }

    @MainActor
    private func goTo(_ url: URL, in app: XCUIApplication) {
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(url.path)
        app.typeKey(.return, modifierFlags: [])
    }

    @MainActor
    private func chooseFile(_ url: URL, in app: XCUIApplication) {
        let panel = app.sheets.firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 15))
        goTo(url, in: app)
        confirm(panel, fallbackTitle: "打开")
        XCTAssertTrue(panel.waitForNonExistence(timeout: 15))
    }

    @MainActor
    private func saveFile(_ url: URL, in app: XCUIApplication) {
        let panel = app.sheets.firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 15))
        goTo(url.deletingLastPathComponent(), in: app)
        let field = panel.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText(url.lastPathComponent)
        confirm(panel, fallbackTitle: "保存")
        let written = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            FileManager.default.fileExists(atPath: url.path)
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [written], timeout: 25), .completed)
    }

    @MainActor
    private func confirm(_ panel: XCUIElement, fallbackTitle: String) {
        let predicate = NSPredicate(format: "(identifier == 'OKButton' OR label == %@) AND enabled == true", fallbackTitle)
        let button = panel.buttons.matching(predicate).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 20), panel.debugDescription)
        button.click()
    }

    @MainActor
    private func attach(_ attachment: XCTAttachment, named name: String) {
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func writeSyntheticBackdrop(to url: URL, width: Int, height: Int) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        // Twilight sky & warm lantern hill so gold/white stroked Chinese text pops crisply.
        context.setFillColor(red: 0.22, green: 0.30, blue: 0.48, alpha: 1)
        context.fill(CGRect(x: 0, y: height / 2, width: width, height: height / 2))
        context.setFillColor(red: 0.96, green: 0.80, blue: 0.42, alpha: 1)
        context.fillEllipse(in: CGRect(x: width / 5, y: (height * 2) / 3, width: 52, height: 52))
        context.setFillColor(red: 0.30, green: 0.38, blue: 0.34, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }
}
