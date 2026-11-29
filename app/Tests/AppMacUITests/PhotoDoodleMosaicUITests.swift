import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class PhotoDoodleMosaicUITests: XCTestCase {
    @MainActor
    func testDoodleAndMosaicCanvasStrokesUndoRedoSaveRestartAndAppearances() throws {
        continueAfterFailure = false
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let inputs = root.appendingPathComponent("Inputs", isDirectory: true)
        let outputs = root.appendingPathComponent("Outputs", isDirectory: true)
        let localData = root.appendingPathComponent("Local", isDirectory: true)
        try FileManager.default.createDirectory(at: inputs, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outputs, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }

        let source = inputs.appendingPathComponent("stripes.png")
        try writeSyntheticDoodleMosaicPhoto(to: source, width: 420, height: 280)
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

        // 1. Open Doodle Brush, pick rose color, drag a visible stroke across upper half of photo canvas.
        let doodleTool = app.buttons["photo-editor-doodle-tool"]
        waitUntilEnabled(doodleTool)
        doodleTool.click()

        let roseColor = app.buttons["photo-editor-paint-color-rose"]
        XCTAssertTrue(roseColor.waitForExistence(timeout: 10))
        roseColor.click()

        let canvas = app.descendants(matching: .any).matching(identifier: "photo-editor-canvas").firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        let doodleStart = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.34, dy: 0.38))
        let doodleEnd = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.66, dy: 0.38))
        doodleStart.click(forDuration: 0.1, thenDragTo: doodleEnd)
        expectHistoryCount(app, undo: 1, redo: 0)

        // 2. Switch to Mosaic mode, increase brush size, drag a mosaic stroke across lower striped half.
        let mosaicMode = app.buttons["photo-editor-paint-mode-mosaic"]
        XCTAssertTrue(mosaicMode.waitForExistence(timeout: 5))
        mosaicMode.click()

        let sizeSlider = app.sliders["photo-editor-paint-size"]
        XCTAssertTrue(sizeSlider.waitForExistence(timeout: 5))
        sizeSlider.adjust(toNormalizedSliderPosition: 0.35)
        app.sliders["photo-editor-mosaic-block"].adjust(toNormalizedSliderPosition: 0.57)

        let mosaicStart = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.34, dy: 0.62))
        let mosaicEnd = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.66, dy: 0.62))
        mosaicStart.click(forDuration: 0.1, thenDragTo: mosaicEnd)
        expectHistoryCount(app, undo: 2, redo: 0)

        attach(XCTAttachment(screenshot: window.screenshot()), named: "paint-panel-light")

        // 3. Test per-stroke Undo/Redo right from pinned history bar, then finish painting.
        let undoButton = app.buttons["photo-editor-undo"]
        waitUntilEnabled(undoButton)
        undoButton.click()
        expectHistoryCount(app, undo: 1, redo: 1)

        let redoButton = app.buttons["photo-editor-redo"]
        waitUntilEnabled(redoButton)
        redoButton.click()
        expectHistoryCount(app, undo: 2, redo: 0)

        app.buttons["photo-editor-paint-mode-doodle"].click()
        let eraser = app.checkBoxes["photo-editor-paint-eraser"]
        waitUntilEnabled(eraser)
        eraser.click()
        doodleStart.click(forDuration: 0.1, thenDragTo: doodleEnd)
        expectHistoryCount(app, undo: 3, redo: 0)
        undoButton.click()
        expectHistoryCount(app, undo: 2, redo: 1)

        let doneButton = app.buttons["photo-editor-paint-done"]
        waitUntilEnabled(doneButton)
        doneButton.click()

        // 4. Save .comp project, graceful quit, relaunch in dark mode, capture dark applied screenshot.
        let savedProject = outputs.appendingPathComponent("doodle-mosaic.comp", isDirectory: true)
        app.buttons["photo-editor-save"].click()
        saveFile(savedProject, in: app)
        waitForEditorSaved(app)

        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))

        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "dark"
        app.launch()
        let darkWindow = openPhotoEditor(in: app)
        expectEditorSize(app, width: 420, height: 280)
        attach(XCTAttachment(screenshot: darkWindow.screenshot()), named: "paint-applied-dark")

        XCTAssertEqual(try Data(contentsOf: source), originalBytes)
        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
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

    private func writeSyntheticDoodleMosaicPhoto(to url: URL, width: Int, height: Int) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        // Top half (CG y in height/2..<height): warm parchment sky for vivid rose doodle stroke.
        context.setFillColor(red: 0.96, green: 0.93, blue: 0.86, alpha: 1)
        context.fill(CGRect(x: 0, y: height / 2, width: width, height: height / 2))
        // Bottom half (CG y in 0..<height/2): vivid teal & gold vertical stripes so mosaic pixelation pops visually.
        let stripeW = 8
        for x in stride(from: 0, to: width, by: stripeW) {
            if (x / stripeW) % 2 == 0 {
                context.setFillColor(red: 0.18, green: 0.48, blue: 0.64, alpha: 1)
            } else {
                context.setFillColor(red: 0.95, green: 0.78, blue: 0.30, alpha: 1)
            }
            context.fill(CGRect(x: x, y: 0, width: stripeW, height: height / 2))
        }
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }
}
