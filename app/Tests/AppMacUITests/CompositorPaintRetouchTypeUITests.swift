import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class CompositorPaintRetouchTypeUITests: CompositorNavigationUITestCase {
    @MainActor
    func testNativeMosaicAndRetouchCommands() throws {
        continueAfterFailure = false
        let directory = try makeFolder()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("Paint Source.png")
        try writeRetouchFixture(source)
        let original = try Data(contentsOf: source)
        let app = XCUIApplication()
        launch(app, appearance: "light", directory: directory.appendingPathComponent("Local"))
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        importSource(source, in: app, window: window)
        verifyCanvas(window, size: "320 × 200 px", layer: "Paint Source")
        app.typeKey("0", modifierFlags: .command)

        let editMenu = app.menuBars.menuBarItems["编辑"]
        XCTAssertTrue(editMenu.waitForExistence(timeout: 5))
        editMenu.click()
        let fill = app.menuItems["内容感知填充…"]
        XCTAssertTrue(fill.waitForExistence(timeout: 5), "Content-Aware Fill must be discoverable in the Edit menu.")
        XCTAssertFalse(fill.isEnabled, "Filling without a selection must be disabled.")
        app.typeKey(.escape, modifierFlags: [])

        let canvas = window.images["editorCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), window.debugDescription)
        window.buttons["tool-marquee"].click()
        drag(canvas, from: CGVector(dx: 0.42, dy: 0.40), to: CGVector(dx: 0.58, dy: 0.60))
        XCTAssertTrue(window.staticTexts["selectionDimensions"].waitForExistence(timeout: 5))

        editMenu.click()
        XCTAssertTrue(fill.waitForExistence(timeout: 5))
        XCTAssertTrue(fill.isEnabled)
        fill.click()
        let panel = app.descendants(matching: .dialog).matching(identifier: "filterPanel").firstMatch
        let cancel = panel.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10), app.debugDescription)
        cancel.click()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 10))
        XCTAssertTrue(window.staticTexts["selectionDimensions"].exists)

        window.buttons["tool-hand"].click()
        runCommand("Content-Aware Fill", in: app)
        let apply = panel.buttons.matching(NSPredicate(format: "label == %@ AND enabled == YES", "OK")).firstMatch
        XCTAssertTrue(apply.waitForExistence(timeout: 15), app.debugDescription)
        apply.click()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 15))
        app.typeKey("d", modifierFlags: .command)
        XCTAssertTrue(window.staticTexts["selectionDimensions"].waitForNonExistence(timeout: 10))

        window.buttons["tool-cloneStamp"].click()
        let sample = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.36, dy: 0.32))
        XCUIElement.perform(withKeyModifiers: .option) { sample.click() }
        drag(canvas, from: CGVector(dx: 0.48, dy: 0.46), to: CGVector(dx: 0.57, dy: 0.46))
        requireVisible(window.textFields["brushHardnessField"], in: window)
        let opacity = window.textFields["brushOpacityField"]
        requireVisible(opacity, in: window)
        let target = window.descendants(matching: .any).matching(identifier: "editTargetBadge").firstMatch
        XCTAssertTrue(target.exists)
        XCTAssertLessThanOrEqual(opacity.frame.maxX, target.frame.minX - 8)
        capture(window, named: "compositor-retouch-light")

        window.buttons["tool-type"].click()
        let fontSize = window.textFields["Size"]
        requireVisible(fontSize, in: window)
        setField(fontSize, to: "24", in: app)
        let point = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.37))
        point.click()
        let done = window.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 8), window.debugDescription)
        paste("春日", into: app)
        done.click()
        XCTAssertTrue(window.tables["layersList"].staticTexts["春日"].waitForExistence(timeout: 10))
        let before = try saveCopy("BeforeMosaic", in: directory, app: app, window: window)

        runCommand("Mosaic Brush", in: app)
        let size = window.textFields["mosaicBlockSize"]
        XCTAssertTrue(size.waitForExistence(timeout: 10), window.debugDescription)
        requireVisible(size, in: window)
        requireVisible(window.textFields["brushOpacityField"], in: window)
        let badge = window.descendants(matching: .any).matching(identifier: "editTargetBadge").firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 5))
        XCTAssertTrue(badge.label.contains("Paint Source") || (badge.value as? String)?.contains("Paint Source") == true)
        let notice = window.descendants(matching: .any).matching(identifier: "mosaicTargetNotice").firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 5))
        drag(canvas, from: CGVector(dx: 0.28, dy: 0.62), to: CGVector(dx: 0.72, dy: 0.62))
        capture(window, named: "compositor-mosaic-light")
        let mosaicked = try saveCopy("Mosaicked", in: directory, app: app, window: window)
        XCTAssertNotEqual(try fileData(for: "Paint Source", in: mosaicked), try fileData(for: "Paint Source", in: before))
        XCTAssertEqual(try fileData(for: "春日", in: mosaicked), try fileData(for: "春日", in: before))

        app.typeKey("z", modifierFlags: .command)
        let undone = try saveCopy("Undone", in: directory, app: app, window: window)
        XCTAssertEqual(try fileData(for: "Paint Source", in: undone), try fileData(for: "Paint Source", in: before))
        app.typeKey("z", modifierFlags: [.command, .shift])
        let redone = try saveCopy("Redone", in: directory, app: app, window: window)
        XCTAssertEqual(try fileData(for: "Paint Source", in: redone), try fileData(for: "Paint Source", in: mosaicked))
        XCTAssertEqual(try Data(contentsOf: source), original)
    }

    @MainActor
    func testNativeTypeShapeGradientSaveAndReopen() throws {
        continueAfterFailure = false
        let directory = try makeFolder()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("Canvas Seed.png")
        try writePhoto(source, size: CGSize(width: 320, height: 220),
                       color: CGColor(srgbRed: 0.86, green: 0.78, blue: 0.63, alpha: 1))
        let app = XCUIApplication()
        launch(app, appearance: "light", directory: directory.appendingPathComponent("Local"))
        defer { if app.state != .notRunning { app.terminate() } }
        let (window, _) = enterWorkspace(app)
        importSource(source, in: app, window: window)
        verifyCanvas(window, size: "320 × 220 px", layer: "Canvas Seed")
        let canvas = window.images["editorCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))

        window.buttons["tool-gradient"].click()
        let newGradient = window.buttons["newEditableGradientLayer"]
        XCTAssertTrue(newGradient.waitForExistence(timeout: 5))
        newGradient.click()
        drag(canvas, from: CGVector(dx: 0.27, dy: 0.58), to: CGVector(dx: 0.70, dy: 0.44))
        let apply = window.buttons["gradientApply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        apply.click()
        XCTAssertTrue(window.buttons["editSavedGradient"].waitForExistence(timeout: 10))

        window.buttons["tool-shape"].click()
        drag(canvas, from: CGVector(dx: 0.34, dy: 0.51), to: CGVector(dx: 0.53, dy: 0.69))
        let layers = window.tables["layersList"]
        XCTAssertTrue(layers.staticTexts["Rectangle 1"].waitForExistence(timeout: 8))
        window.buttons["tool-type"].click()
        let size = window.textFields["Size"]
        XCTAssertTrue(size.waitForExistence(timeout: 5))
        setField(size, to: "20", in: app)
        drag(canvas, from: CGVector(dx: 0.52, dy: 0.32), to: CGVector(dx: 0.76, dy: 0.64))
        let done = window.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 8), window.debugDescription)
        paste("生日快乐\n平安喜乐 🎉", into: app)
        capture(window, named: "compositor-type-light")
        done.click()
        XCTAssertTrue(layers.staticTexts["生日快乐 平安喜乐 🎉"].waitForExistence(timeout: 8), layers.debugDescription)
        let saved = try saveCopy("PaintArtwork", in: directory, app: app, window: window)
        let before = try XCTUnwrap(try projectFields(saved)["layers"] as? [[String: Any]])
        let gradient = try XCTUnwrap(before.first { $0["gradient"] != nil })
        let gradientName = try XCTUnwrap(gradient["name"] as? String)
        XCTAssertNotNil(before.first { $0["shape"] != nil })
        let type = try XCTUnwrap(before.first { $0["text"] != nil }?["text"] as? [String: Any])
        XCTAssertEqual(type["content"] as? String, "生日快乐\n平安喜乐 🎉")
        XCTAssertNotNil(type["boxSize"])

        app.terminate()
        launch(app, appearance: "dark", directory: directory.appendingPathComponent("Fresh"))
        let (reopened, _) = enterWorkspace(app)
        openProject(saved, in: app, window: reopened)
        verifyCanvas(reopened, size: "320 × 220 px", layer: "Rectangle 1")
        let reopenedLayers = reopened.tables["layersList"]
        reopenedLayers.staticTexts[gradientName].click()
        reopened.buttons["tool-gradient"].click()
        let edit = reopened.buttons["editSavedGradient"]
        XCTAssertTrue(edit.waitForExistence(timeout: 8))
        edit.click()
        requireVisible(reopened.buttons["gradientApply"], in: reopened)
        requireVisible(reopened.buttons["gradientCancel"], in: reopened)
        requireVisible(reopened.textFields["gradientOpacityField"], in: reopened)
        capture(reopened, named: "compositor-gradient-dark")
        drag(reopened.images["editorCanvas"], from: CGVector(dx: 0.24, dy: 0.77), to: CGVector(dx: 0.77, dy: 0.25))
        reopened.buttons["gradientApply"].click()
        XCTAssertTrue(edit.waitForExistence(timeout: 10))
        reopenedLayers.staticTexts["Rectangle 1"].click()
        reopened.buttons["tool-shape"].click()
        let radius = reopened.textFields["shapeRadiusField"]
        requireVisible(radius, in: reopened)
        requireVisible(reopened.textFields["shapeStrokeWidthField"], in: reopened)
        for (name, minimumWidth) in [("Fill", CGFloat(16)), ("Stroke", 31), ("Radius", 32)] {
            let label = reopened.staticTexts[name]
            XCTAssertTrue(label.exists && label.frame.width >= minimumWidth, name)
            XCTAssertLessThanOrEqual(label.frame.height, 19, name)
        }
        setField(radius, to: "12", in: app)
        capture(reopened, named: "compositor-shape-dark")

        reopenedLayers.staticTexts["生日快乐 平安喜乐 🎉"].click()
        reopened.buttons["tool-type"].click()
        let editText = reopened.buttons["Edit Text"]
        XCTAssertTrue(editText.waitForExistence(timeout: 5))
        editText.click()
        let finish = reopened.buttons["Done"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        paste("！", into: app)
        finish.click()
        let edited = try saveCopy("EditedArtwork", in: directory, app: app, window: reopened)
        let after = try XCTUnwrap(try projectFields(edited)["layers"] as? [[String: Any]])
        let newGradientStyle = try XCTUnwrap(after.first { $0["gradient"] != nil }?["gradient"] as? NSDictionary)
        XCTAssertNotEqual(newGradientStyle, gradient["gradient"] as? NSDictionary)
        let newShape = try XCTUnwrap(after.first { $0["shape"] != nil }?["shape"] as? [String: Any])
        XCTAssertEqual(newShape["cornerRadius"] as? Double, 12)
        let newType = try XCTUnwrap(after.first { $0["text"] != nil }?["text"] as? [String: Any])
        XCTAssertEqual(newType["content"] as? String, "生日快乐\n平安喜乐 🎉！")

        let png = directory.appendingPathComponent("EditedArtwork.png")
        app.typeKey("e", modifierFlags: [.command, .shift])
        saveProject(png, in: app)
        let written = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            FileManager.default.fileExists(atPath: png.path)
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [written], timeout: 15), .completed)
        let pngSource = try XCTUnwrap(CGImageSourceCreateWithURL(png as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(pngSource, 0, nil))
        XCTAssertEqual(image.width, 320)
        XCTAssertEqual(image.height, 220)
        let attachment = XCTAttachment(data: try Data(contentsOf: png), uniformTypeIdentifier: UTType.png.identifier)
        attachment.name = "compositor-edited-png"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func makeFolder() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    @MainActor
    private func launch(_ app: XCUIApplication, appearance: String, directory: URL) {
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = appearance
        app.launch()
    }

    @MainActor
    private func importSource(_ source: URL, in app: XCUIApplication, window: XCUIElement) {
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.waitForExistence(timeout: 10), window.debugDescription)
        importPhoto(source, app: app, importer: importer)
    }

    @MainActor
    private func drag(_ canvas: XCUIElement, from start: CGVector, to end: CGVector) {
        canvas.coordinate(withNormalizedOffset: start).click(forDuration: 0.15, thenDragTo: canvas.coordinate(withNormalizedOffset: end))
    }

    @MainActor
    private func paste(_ text: String, into app: XCUIApplication) {
        NSPasteboard.general.clearContents()
        XCTAssertTrue(NSPasteboard.general.setString(text, forType: .string))
        app.typeKey("v", modifierFlags: .command)
    }

    @MainActor
    private func setField(_ field: XCUIElement, to value: String, in app: XCUIApplication) {
        field.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText(value)
        app.typeKey(.return, modifierFlags: [])
    }

    @MainActor
    private func requireVisible(_ control: XCUIElement, in window: XCUIElement,
                                file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(control.waitForExistence(timeout: 5), window.debugDescription, file: file, line: line)
        XCTAssertTrue(control.isHittable && window.frame.contains(control.frame), control.debugDescription,
                      file: file, line: line)
        XCTAssertGreaterThanOrEqual(control.frame.width, 34, file: file, line: line)
    }

    @MainActor
    private func capture(_ window: XCUIElement, named name: String) {
        XCTAssertEqual(window.frame.size, CGSize(width: 960, height: 640))
        attach(window, name: name)
    }

    @MainActor
    private func saveCopy(_ title: String, in directory: URL, app: XCUIApplication, window: XCUIElement) throws -> URL {
        let package = directory.appendingPathComponent(title + ".comp", isDirectory: true)
        app.typeKey("s", modifierFlags: [.command, .shift])
        saveProject(package, in: app)
        let tab = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@", title)).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 15), window.debugDescription)
        return package
    }

    private func fileData(for name: String, in package: URL) throws -> Data {
        let layers = try XCTUnwrap(try projectFields(package)["layers"] as? [[String: Any]])
        let file = try XCTUnwrap(layers.first { $0["name"] as? String == name }?["imageFile"] as? String)
        return try Data(contentsOf: package.appendingPathComponent("images").appendingPathComponent(file))
    }

    private func writeRetouchFixture(_ url: URL) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(data: nil, width: 320, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 0.78, green: 0.86, blue: 0.90, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 320, height: 200))
        for x in stride(from: 0, to: 320, by: 4) {
            context.setFillColor(CGColor(srgbRed: 0.16, green: 0.43, blue: 0.62, alpha: 1))
            context.fill(CGRect(x: x, y: 0, width: 2, height: 76))
        }
        context.setFillColor(CGColor(srgbRed: 0.88, green: 0.18, blue: 0.23, alpha: 1))
        context.fillEllipse(in: CGRect(x: 154, y: 94, width: 12, height: 12))
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }
}
