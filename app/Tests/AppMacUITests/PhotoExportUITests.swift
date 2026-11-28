import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class PhotoExportUITests: XCTestCase {
    @MainActor
    func testFullResolutionExportSheetResultBarShareReadyAndMemoriesUntouched() throws {
        continueAfterFailure = false
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let inputs = root.appendingPathComponent("Inputs", isDirectory: true)
        let outputs = root.appendingPathComponent("Outputs", isDirectory: true)
        let localData = root.appendingPathComponent("Local", isDirectory: true)
        try FileManager.default.createDirectory(at: inputs, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outputs, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }

        let source = inputs.appendingPathComponent("keepsake.png")
        try writeSyntheticPNG(to: source, width: 640, height: 480)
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
        expectEditorSize(app, width: 640, height: 480)

        // 1. Apply 16:9 crop -> 640 x 360.
        app.buttons["photo-editor-crop-16-9"].click()
        let applyCrop = app.buttons["photo-editor-apply-crop"]
        XCTAssertTrue(applyCrop.waitForExistence(timeout: 8))
        applyCrop.click()
        expectEditorSize(app, width: 640, height: 360)

        // 2. Open Export sheet, verify full resolution readout, capture export-sheet-light screenshot.
        let exportButton = app.buttons["photo-editor-export"]
        waitUntilEnabled(exportButton)
        exportButton.click()

        let resolutionLabel = app.staticTexts["photo-editor-export-resolution"]
        XCTAssertTrue(resolutionLabel.waitForExistence(timeout: 10))
        XCTAssertTrue(textContains("640 × 360 像素", in: resolutionLabel), resolutionLabel.debugDescription)
        attach(XCTAttachment(screenshot: window.screenshot()), named: "export-sheet-light")

        // 3. Confirm export, wait for options sheet dismissal, and save as JPEG via NSSavePanel.
        let exportedFile = outputs.appendingPathComponent("final-photo.jpg")
        app.buttons["photo-editor-export-confirm"].click()
        XCTAssertTrue(resolutionLabel.waitForNonExistence(timeout: 10))
        saveFile(exportedFile, in: app)

        let receipt = app.staticTexts["photo-editor-export-receipt"]
        XCTAssertTrue(receipt.waitForExistence(timeout: 15))
        XCTAssertTrue(textContains("final-photo.jpg", in: receipt), receipt.debugDescription)
        XCTAssertTrue(textContains("640 × 360 像素", in: receipt), receipt.debugDescription)

        let revealButton = app.buttons["photo-editor-reveal-export"]
        let shareButton = app.buttons["photo-editor-share-export"]
        waitUntilEnabled(revealButton)
        waitUntilEnabled(shareButton)
        attach(XCTAttachment(screenshot: window.screenshot()), named: "export-result-light")

        // 4. Independently decode the exported JPEG on disk and verify exact full pixel dimensions & format.
        let imgSource = try XCTUnwrap(CGImageSourceCreateWithURL(exportedFile as CFURL, nil))
        XCTAssertEqual(CGImageSourceGetType(imgSource) as String?, UTType.jpeg.identifier)
        let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imgSource, 0, nil))
        XCTAssertEqual(img.width, 640)
        XCTAssertEqual(img.height, 360)

        // 5. Verify standalone export did NOT create any Memories Timeline entry, and original stays untouched.
        let memoriesEntry = window.toolbars.buttons.matching(identifier: "memories-entry").firstMatch
        XCTAssertTrue(memoriesEntry.waitForExistence(timeout: 5))
        memoriesEntry.click()
        XCTAssertTrue(app.buttons["memories-go-edit"].waitForExistence(timeout: 10))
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
    private func textContains(_ expected: String, in element: XCUIElement) -> Bool {
        element.label.contains(expected) || (element.value as? String)?.contains(expected) == true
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
        confirm(panel, fallbackTitle: "导出")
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

    private func writeSyntheticPNG(to url: URL, width: Int, height: Int) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: 0.94, green: 0.72, blue: 0.42, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(red: 0.24, green: 0.48, blue: 0.76, alpha: 1)
        context.fill(CGRect(x: width / 6, y: height / 6, width: (width * 2) / 3, height: (height * 2) / 3))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }
}
