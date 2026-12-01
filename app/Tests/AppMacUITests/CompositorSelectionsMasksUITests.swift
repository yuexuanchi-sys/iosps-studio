import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class CompositorSelectionsMasksUITests: CompositorNavigationUITestCase {
    @MainActor
    func testSelectionsMasksClippingAndTargetBadgeLightAndDark() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let package = directory.appendingPathComponent("StudioMasks.comp", isDirectory: true)
        try writeStudioArtwork(to: package)
        defer { try? FileManager.default.removeItem(at: directory) }

        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        openProject(package, in: app, window: window)
        verifyCanvas(window, size: "320 × 200 px", layer: "Accent")

        let list = window.tables["layersList"]
        let canvas = window.images["editorCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), window.debugDescription)

        // Select Marquee tool from ToolRail, draw selection on canvas, and feather it from LassoControls.
        let marqueeTool = window.buttons["tool-marquee"]
        XCTAssertTrue(marqueeTool.waitForExistence(timeout: 10), window.debugDescription)
        marqueeTool.click()
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.30, dy: 0.25))
        let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.75))
        start.click(forDuration: 0.15, thenDragTo: end)

        let selectionStatus = window.staticTexts["selectionDimensions"]
        XCTAssertTrue(selectionStatus.waitForExistence(timeout: 10), window.debugDescription)
        let featherButton = window.buttons["selectionModifyFeather"]
        XCTAssertTrue(featherButton.waitForExistence(timeout: 5), window.debugDescription)
        featherButton.click()
        let featheredStatus = window.staticTexts.matching(identifier: "selectionDimensions")
            .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "Feather 5 px", "Feather 5 px")).firstMatch
        XCTAssertTrue(featheredStatus.waitForExistence(timeout: 5), window.debugDescription)

        // Create layer mask from feathered selection -> mask thumbnail & toolbar target badge update immediately.
        let addMaskButton = window.buttons["addLayerMask"]
        XCTAssertTrue(addMaskButton.waitForExistence(timeout: 5))
        addMaskButton.click()
        let accentMask = list.buttons["Select mask: Accent"]
        XCTAssertTrue(accentMask.waitForExistence(timeout: 10), list.debugDescription)
        waitForTarget("蒙版 · Accent", in: window)

        // Switch to Brush tool and verify Black / Gray 50% / White mask tone picker & pinned target badge.
        let brushTool = window.buttons["tool-brush"]
        brushTool.click()
        let tonePicker = window.popUpButtons["maskPaintTonePicker"]
        XCTAssertTrue(tonePicker.waitForExistence(timeout: 5), window.debugDescription)
        tonePicker.click()
        let grayOption = app.menuItems["Gray · 50%"]
        XCTAssertTrue(grayOption.waitForExistence(timeout: 5))
        grayOption.click()
        waitForTarget("蒙版 · Accent", in: window)

        // Switch target back to Accent's pixels and then to mask -> badge tracks target accurately.
        list.buttons["Select image: Accent"].click()
        waitForTarget("图层 · Accent", in: window)
        accentMask.click()
        waitForTarget("蒙版 · Accent", in: window)

        // Select Card and clip it to Sky via Layer menu -> verify clipping indicator & target badge.
        list.staticTexts["Card"].click()
        waitForTarget("图层 · Card", in: window)
        app.menuBars.menuBarItems["图层"].click()
        let clipItem = app.menuItems["创建剪贴蒙版"]
        XCTAssertTrue(clipItem.waitForExistence(timeout: 5))
        XCTAssertTrue(clipItem.isEnabled)
        clipItem.click()
        XCTAssertTrue(list.staticTexts["Clipped to Sky"].waitForExistence(timeout: 10), list.debugDescription)
        waitForTarget("剪贴层 · Card", in: window)

        // Switch back to Accent's mask so the screenshot shows both mask editing toolbar and clipping indicator.
        accentMask.click()
        waitForTarget("蒙版 · Accent", in: window)
        captureWorkspace(window, name: "compositor-selections-light")

        // Save copy and verify maskFile & maskSourceID persisted in manifest.
        let savedURL = try saveCopy("MaskedStudio", in: directory, app: app, window: window)
        let savedLayers = try XCTUnwrap(try projectFields(savedURL)["layers"] as? [[String: Any]])
        let accentRecord = try XCTUnwrap(savedLayers.first { $0["name"] as? String == "Accent" })
        let cardRecord = try XCTUnwrap(savedLayers.first { $0["name"] as? String == "Card" })
        let skyRecord = try XCTUnwrap(savedLayers.first { $0["name"] as? String == "Sky" })
        XCTAssertNotNil(accentRecord["maskFile"])
        XCTAssertEqual(cardRecord["maskSourceID"] as? String, skyRecord["id"] as? String)

        // Reopen in dark appearance with clean storage root.
        app.terminate()
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Fresh").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "dark"
        app.launch()
        let (reopened, _) = enterWorkspace(app)
        openProject(savedURL, in: app, window: reopened)
        verifyCanvas(reopened, size: "320 × 200 px", layer: "Accent")
        let reopenedList = reopened.tables["layersList"]
        XCTAssertTrue(reopenedList.buttons["Select mask: Accent"].waitForExistence(timeout: 10))
        XCTAssertTrue(reopenedList.staticTexts["Clipped to Sky"].waitForExistence(timeout: 10))
        reopenedList.buttons["Select mask: Accent"].click()
        reopened.buttons["tool-brush"].click()
        waitForTarget("蒙版 · Accent", in: reopened)

        // Verify Select menu › Load Layer Pixels and Deselect (⌘D), plus Invert Mask (⌘I) & Undo (⌘Z).
        app.menuBars.menuBarItems["图像"].click()
        let invertMask = app.menuItems["反相蒙版"]
        XCTAssertTrue(invertMask.waitForExistence(timeout: 5))
        XCTAssertTrue(invertMask.isEnabled)
        invertMask.click()
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        app.typeKey("z", modifierFlags: .command)

        app.menuBars.menuBarItems["选择"].click()
        let loadPixels = app.menuItems["载入图层像素"]
        XCTAssertTrue(loadPixels.waitForExistence(timeout: 5))
        XCTAssertTrue(loadPixels.isEnabled)
        loadPixels.click()
        XCTAssertTrue(reopened.staticTexts["selectionDimensions"].waitForExistence(timeout: 10))
        captureWorkspace(reopened, name: "compositor-selections-dark")

        app.typeKey("d", modifierFlags: .command)
        XCTAssertTrue(reopened.staticTexts["selectionDimensions"].waitForNonExistence(timeout: 10))
    }

    @MainActor
    func testChannelPackMappingPreviewCancelAndSplitChannels() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let channelsPackage = directory.appendingPathComponent("ChannelSources.comp", isDirectory: true)
        try writeFourGrayscaleChannelsProject(to: channelsPackage)
        let splitSource = directory.appendingPathComponent("RGBAQuad.png")
        try writeRGBAQuad(to: splitSource)
        defer { try? FileManager.default.removeItem(at: directory) }

        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        openProject(channelsPackage, in: app, window: window)
        verifyCanvas(window, size: "240 × 160 px", layer: "Red")
        let list = window.tables["layersList"]
        XCTAssertEqual(list.tableRows.count, 4)

        // Open File › Export As… and switch to Channel Pack to verify channel mapping before export.
        app.menuBars.menuBarItems["文件"].click()
        let exportAs = app.menuItems["导出为…"]
        XCTAssertTrue(exportAs.waitForExistence(timeout: 5))
        XCTAssertTrue(exportAs.isEnabled)
        exportAs.click()

        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 15), window.debugDescription)
        let summary = sheet.staticTexts["channelPackMappingSummary"]
        if !summary.exists {
            let more = sheet.descendants(matching: .any).matching(identifier: "exportMoreFormats").firstMatch
            XCTAssertTrue(more.waitForExistence(timeout: 10), sheet.debugDescription)
            more.click()
            let channelPackItem = app.menuItems["Channel Pack"]
            XCTAssertTrue(channelPackItem.waitForExistence(timeout: 5), app.debugDescription)
            channelPackItem.click()
        }
        XCTAssertTrue(summary.waitForExistence(timeout: 10), sheet.debugDescription)
        let expectedSummary = "R: Red · G: Green · B: Blue · A: Alpha"
        let summaryPredicate = NSPredicate(format: "label == %@ OR value == %@", expectedSummary, expectedSummary)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: summaryPredicate, object: summary)], timeout: 10),
                       .completed, sheet.debugDescription)

        let confirm = sheet.buttons["exportAsConfirm"]
        let readyPredicate = NSPredicate(format: "enabled == true")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: readyPredicate, object: confirm)], timeout: 10),
                       .completed, sheet.debugDescription)
        let cancel = sheet.buttons["exportAsCancel"]
        XCTAssertTrue(cancel.exists)
        XCTAssertGreaterThan(sheet.staticTexts["channelPackLabelRed"].frame.width, 10, sheet.debugDescription)
        XCTAssertGreaterThan(sheet.staticTexts["channelPackLabelGreen"].frame.width, 10, sheet.debugDescription)
        XCTAssertGreaterThan(sheet.staticTexts["channelPackLabelBlue"].frame.width, 10, sheet.debugDescription)
        XCTAssertGreaterThan(sheet.staticTexts["channelPackLabelAlpha"].frame.width, 10, sheet.debugDescription)
        XCTAssertLessThanOrEqual(cancel.frame.maxY, window.frame.maxY, sheet.debugDescription)
        XCTAssertLessThanOrEqual(confirm.frame.maxY, window.frame.maxY, sheet.debugDescription)
        captureWorkspace(window, name: "compositor-channel-pack")

        // Cancel preserves the document completely untouched.
        cancel.click()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 10))
        XCTAssertEqual(list.tableRows.count, 4)
        verifyCanvas(window, size: "240 × 160 px", layer: "Red")

        // Open a new tab with a single RGBA image and test Image › Split Channels + Undo.
        app.typeKey("n", modifierFlags: .command)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.waitForExistence(timeout: 10), window.debugDescription)
        importPhoto(splitSource, app: app, importer: importer)
        verifyCanvas(window, size: "160 × 120 px", layer: "RGBAQuad")
        XCTAssertEqual(list.tableRows.count, 1)

        app.menuBars.menuBarItems["图像"].click()
        let splitItem = app.menuItems["拆分 RGBA 通道为图层"]
        XCTAssertTrue(splitItem.waitForExistence(timeout: 5))
        XCTAssertTrue(splitItem.isEnabled)
        splitItem.click()
        let splitDeadline = Date().addingTimeInterval(10)
        while Date() < splitDeadline && list.tableRows.count != 5 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertEqual(list.tableRows.count, 5, list.debugDescription)
        XCTAssertTrue(list.staticTexts["Red"].exists)
        XCTAssertTrue(list.staticTexts["Green"].exists)
        XCTAssertTrue(list.staticTexts["Blue"].exists)
        XCTAssertTrue(list.staticTexts["Alpha"].exists)

        app.typeKey("z", modifierFlags: .command)
        let undoDeadline = Date().addingTimeInterval(10)
        while Date() < undoDeadline && list.tableRows.count != 1 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertEqual(list.tableRows.count, 1, list.debugDescription)
    }

    // MARK: - Helpers

    @MainActor
    private func captureWorkspace(_ window: XCUIElement, name: String) {
        XCTAssertEqual(window.frame.size, CGSize(width: 960, height: 640))
        attach(window, name: name)
    }

    @MainActor
    private func waitForTarget(_ expected: String, in window: XCUIElement,
                               file: StaticString = #filePath, line: UInt = #line) {
        let badge = window.descendants(matching: .any).matching(identifier: "editTargetBadge").firstMatch
        let predicate = NSPredicate(format: "exists == true AND (value == %@ OR label CONTAINS %@)", expected, expected)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: badge)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed,
                       "Expected edit target \(expected), got value=\(String(describing: badge.value)) label=\(badge.label)\n\(window.debugDescription)",
                       file: file, line: line)
    }

    @MainActor
    private func saveCopy(_ name: String, in directory: URL, app: XCUIApplication, window: XCUIElement) throws -> URL {
        let file = directory.appendingPathComponent(name + ".comp", isDirectory: true)
        app.typeKey("s", modifierFlags: [.command, .shift])
        saveProject(file, in: app)
        let tab = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@", name)).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 15), window.debugDescription)
        return file
    }

    private func writeStudioArtwork(to package: URL) throws {
        let images = package.appendingPathComponent("images", isDirectory: true)
        try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let specs: [(String, CGRect, CGColor)] = [
            ("Sky", CGRect(x: 24, y: 20, width: 272, height: 160), CGColor(srgbRed: 0.16, green: 0.56, blue: 0.78, alpha: 1)),
            ("Card", CGRect(x: 56, y: 36, width: 208, height: 128), CGColor(srgbRed: 0.96, green: 0.72, blue: 0.24, alpha: 1)),
            ("Accent", CGRect(x: 84, y: 28, width: 152, height: 144), CGColor(srgbRed: 0.88, green: 0.30, blue: 0.38, alpha: 1)),
        ]
        var records: [[String: Any]] = []
        for (name, rect, color) in specs {
            let bitmap = try XCTUnwrap(CGContext(data: nil, width: 320, height: 200, bitsPerComponent: 8,
                bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            bitmap.clear(CGRect(x: 0, y: 0, width: 320, height: 200))
            bitmap.setFillColor(color)
            bitmap.fillEllipse(in: rect)
            let id = UUID().uuidString
            let filename = id + ".png"
            let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(images.appendingPathComponent(filename) as CFURL,
                UTType.png.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, try XCTUnwrap(bitmap.makeImage()), nil)
            XCTAssertTrue(CGImageDestinationFinalize(destination))
            let transform: [String: Any] = ["origin": [0, 0], "size": [320, 200], "rotation": 0,
                                            "flipX": false, "flipY": false, "sampling": "High quality"]
            records.append(["id": id, "name": name, "imageFile": filename, "isVisible": true, "transform": transform])
        }
        let manifest: [String: Any] = ["format": "com.compositor.project", "version": 22, "colorSpace": "sRGB",
            "documentID": UUID().uuidString, "width": 320, "height": 200, "layers": records,
            "activeLayerID": try XCTUnwrap(records.last?["id"] as? String)]
        try JSONSerialization.data(withJSONObject: manifest).write(to: package.appendingPathComponent("manifest.json"))
    }

    private func writeFourGrayscaleChannelsProject(to package: URL) throws {
        let images = package.appendingPathComponent("images", isDirectory: true)
        try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let specs: [(String, CGFloat, CGRect)] = [
            ("Alpha", 0.90, CGRect(x: 10, y: 10, width: 220, height: 140)),
            ("Blue", 0.35, CGRect(x: 20, y: 80, width: 100, height: 60)),
            ("Green", 0.55, CGRect(x: 120, y: 20, width: 100, height: 60)),
            ("Red", 0.80, CGRect(x: 20, y: 20, width: 100, height: 60)),
        ]
        var records: [[String: Any]] = []
        for (name, gray, rect) in specs {
            let bitmap = try XCTUnwrap(CGContext(data: nil, width: 240, height: 160, bitsPerComponent: 8,
                bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            bitmap.setFillColor(CGColor(srgbRed: 0.15, green: 0.15, blue: 0.15, alpha: 1))
            bitmap.fill(CGRect(x: 0, y: 0, width: 240, height: 160))
            bitmap.setFillColor(CGColor(srgbRed: gray, green: gray, blue: gray, alpha: 1))
            bitmap.fill(rect)
            let id = UUID().uuidString
            let filename = id + ".png"
            let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(images.appendingPathComponent(filename) as CFURL,
                UTType.png.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, try XCTUnwrap(bitmap.makeImage()), nil)
            XCTAssertTrue(CGImageDestinationFinalize(destination))
            let transform: [String: Any] = ["origin": [0, 0], "size": [240, 160], "rotation": 0,
                                            "flipX": false, "flipY": false, "sampling": "High quality"]
            records.append(["id": id, "name": name, "imageFile": filename, "isVisible": true, "transform": transform])
        }
        let manifest: [String: Any] = ["format": "com.compositor.project", "version": 22, "colorSpace": "sRGB",
            "documentID": UUID().uuidString, "width": 240, "height": 160, "layers": records,
            "activeLayerID": try XCTUnwrap(records.last?["id"] as? String)]
        try JSONSerialization.data(withJSONObject: manifest).write(to: package.appendingPathComponent("manifest.json"))
    }

    private func writeRGBAQuad(to url: URL) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let bitmap = try XCTUnwrap(CGContext(data: nil, width: 160, height: 120, bitsPerComponent: 8,
            bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        bitmap.setFillColor(CGColor(srgbRed: 0.85, green: 0.25, blue: 0.15, alpha: 1))
        bitmap.fill(CGRect(x: 0, y: 0, width: 80, height: 60))
        bitmap.setFillColor(CGColor(srgbRed: 0.20, green: 0.78, blue: 0.30, alpha: 1))
        bitmap.fill(CGRect(x: 80, y: 0, width: 80, height: 60))
        bitmap.setFillColor(CGColor(srgbRed: 0.18, green: 0.36, blue: 0.90, alpha: 1))
        bitmap.fill(CGRect(x: 0, y: 60, width: 80, height: 60))
        bitmap.setFillColor(CGColor(srgbRed: 0.92, green: 0.72, blue: 0.18, alpha: 0.6))
        bitmap.fill(CGRect(x: 80, y: 60, width: 80, height: 60))
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(bitmap.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }
}
