import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class CompositorLayersTransformsUITests: CompositorNavigationUITestCase {
    @MainActor
    func testGroupBlendOpacityOrderAndMergeAfterReopen() throws {
        try withArtwork { app, window, directory in
            let list = window.tables["layersList"]
            let sun = list.staticTexts["Sun"]
            sun.click()
            let blend = window.popUpButtons["blendModePicker"]
            blend.click()
            let multiply = app.menuItems["layer-blend-multiply"]
            XCTAssertTrue(multiply.waitForExistence(timeout: 5))
            multiply.click()
            app.typeKey("]", modifierFlags: .command)
            let hills = list.staticTexts["Hills"]
            let reorderDeadline = Date().addingTimeInterval(5)
            while Date() < reorderDeadline && !(sun.exists && hills.exists && sun.frame.midY < hills.frame.midY) {
                RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            }
            XCTAssertLessThan(sun.frame.midY, hills.frame.midY, list.debugDescription)
            selectLayers(from: "Sun", through: "Lake", in: list)
            app.typeKey("g", modifierFlags: .command)
            let folder = list.staticTexts["Folder 1"]
            XCTAssertTrue(folder.waitForExistence(timeout: 10), list.debugDescription)
            let opacity = window.textFields["layerOpacityField"]
            enter("70", in: opacity, app: app)
            app.typeKey(.return, modifierFlags: [])
            let edited = try saveCopy("Grouped", in: directory, app: app, window: window)
            let records = try layers(in: edited)
            let group = try XCTUnwrap(records.first { $0["isGroup"] as? Bool == true })
            let groupID = try XCTUnwrap(group["id"] as? String)
            XCTAssertEqual(try XCTUnwrap(group["opacity"] as? Double), 0.7, accuracy: 0.001)
            let children = records.filter { $0["parentID"] as? String == groupID }
            XCTAssertEqual(children.compactMap { $0["name"] as? String }, ["Lake", "Hills", "Sun"])
            XCTAssertEqual(children.last?["blendMode"] as? String, "Multiply")
            captureWorkspace(window, name: "compositor-layers-light")

            // A fresh storage root forces the next launch to open the saved file from disk.
            app.terminate()
            app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Fresh").path
            app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "dark"
            app.launch()
            let (reopened, _) = enterWorkspace(app)
            openProject(edited, in: app, window: reopened)
            verifyCanvas(reopened, size: "320 × 200 px", layer: "Lake")
            let reopenedList = reopened.tables["layersList"]
            reopenedList.staticTexts["Sun"].click()
            waitForValue("正片叠底", on: reopened.popUpButtons["blendModePicker"], in: reopened)
            reopenedList.staticTexts["Folder 1"].click()
            waitForValue("70", on: reopened.textFields["layerOpacityField"], in: reopened)
            captureWorkspace(reopened, name: "compositor-layers-dark")
            app.typeKey("e", modifierFlags: .command)
            XCTAssertTrue(reopenedList.buttons["Select image: Lake"].waitForNonExistence(timeout: 10))
            XCTAssertEqual(reopenedList.tableRows.count, 1)
            app.typeKey("z", modifierFlags: .command)
            XCTAssertTrue(reopenedList.buttons["Select image: Lake"].waitForExistence(timeout: 10))
            XCTAssertEqual(reopenedList.tableRows.count, 4)
            waitForValue("70", on: reopened.textFields["layerOpacityField"], in: reopened)
        }
    }

    @MainActor
    func testAlignDistributeAndTransformGroupedLayers() throws {
        try withArtwork { app, window, directory in
            let list = window.tables["layersList"]
            selectLayers(from: "Hills", through: "Lake", in: list)
            app.typeKey("v", modifierFlags: [])
            let align = window.buttons["alignLayersButton"]
            reveal(align, in: window)
            align.click()
            let alignTop = app.buttons["transform-align.vertical.top"]
            XCTAssertTrue(alignTop.waitForExistence(timeout: 5), window.debugDescription)
            alignTop.click()
            let distribute = app.buttons["transform-distribute.horizontal.center"]
            if !distribute.exists { align.click() }
            XCTAssertTrue(distribute.waitForExistence(timeout: 5))
            XCTAssertTrue(distribute.isEnabled)
            distribute.click()
            if distribute.exists { app.typeKey(.escape, modifierFlags: []) }

            let aligned = try saveCopy("Aligned", in: directory, app: app, window: window)
            let alignedRecords = try layers(in: aligned)
            XCTAssertEqual(alignedRecords.count, 3)
            for (layer, x) in zip(alignedRecords, [10.0, 83.0, 156.0]) {
                let transform = try XCTUnwrap(layer["transform"] as? [String: Any])
                XCTAssertEqual(transform["origin"] as? [Double], [x, 20])
            }
            selectLayers(from: "Hills", through: "Lake", in: list)
            app.typeKey("g", modifierFlags: .command)
            let folder = list.staticTexts["Folder 1"]
            XCTAssertTrue(folder.waitForExistence(timeout: 10))
            folder.click()
            app.typeKey("t", modifierFlags: .command)
            let x = window.textFields["transformX"]
            reveal(x, in: window)
            enter("24", in: x, app: app)
            let rotation = window.textFields["transform°"]
            reveal(rotation, in: window)
            enter("15", in: rotation, app: app)
            let apply = window.buttons["applyTransform"]
            XCTAssertTrue(apply.isHittable)
            captureWorkspace(window, name: "compositor-transform")
            apply.click()

            saveInPlace(cleanTitle: "Aligned", app: app, window: window)
            let transformedChildren = try layers(in: aligned).filter { $0["parentID"] is String }
            XCTAssertEqual(transformedChildren.count, 3)
            for child in transformedChildren {
                let transform = try XCTUnwrap(child["transform"] as? [String: Any])
                XCTAssertEqual(try XCTUnwrap(transform["rotation"] as? Double), 15, accuracy: 0.001)
                if child["name"] as? String == "Sun" {
                    let origin = try XCTUnwrap(transform["origin"] as? [Double])
                    XCTAssertEqual(origin.count, 2)
                    // The middle layer rotates around its own center after the group moves by 14 px.
                    XCTAssertEqual(origin[0], 97, accuracy: 0.001)
                    XCTAssertEqual(origin[1], 20, accuracy: 0.001)
                }
            }
        }
    }

    @MainActor
    func testCropRatioPreviewApplyAndUndo() throws {
        try withArtwork { app, window, _ in
            app.typeKey("c", modifierFlags: [])
            let picker = window.popUpButtons["cropRatioPicker"]
            XCTAssertTrue(picker.waitForExistence(timeout: 10), window.debugDescription)
            func choose(_ title: String) {
                picker.click()
                let item = app.menuItems[title]
                XCTAssertTrue(item.waitForExistence(timeout: 5))
                item.click()
            }
            func preview(_ size: String) {
                let localized = size.replacingOccurrences(of: " px", with: " 像素")
                let text = window.staticTexts.matching(identifier: "cropDimensions")
                    .matching(NSPredicate(format: "label == %@ OR value == %@ OR label == %@ OR value == %@",
                                          size, size, localized, localized)).firstMatch
                XCTAssertTrue(text.waitForExistence(timeout: 5), window.debugDescription)
            }
            choose("3:2")
            preview("300 × 200 px")
            choose("2:1")
            preview("320 × 160 px")
            choose("3:4")
            preview("150 × 200 px")
            window.buttons["cropReset"].click()
            preview("320 × 200 px")
            choose("Custom…")
            let custom = app.textFields["cropCustomRatioField"]
            let setRatio = app.buttons["cropCustomRatioApply"]
            enter("4:0", in: custom, app: app)
            XCTAssertFalse(setRatio.isEnabled)
            enter("4:5", in: custom, app: app)
            XCTAssertTrue(setRatio.isEnabled)
            setRatio.click()
            preview("160 × 200 px")
            captureWorkspace(window, name: "compositor-crop")
            window.buttons["Apply Crop"].click()
            verifyCanvas(window, size: "160 × 200 px", layer: "Sun")
            app.typeKey("z", modifierFlags: .command)
            verifyCanvas(window, size: "320 × 200 px", layer: "Sun")
        }
    }

    @MainActor
    private func withArtwork(_ run: (XCUIApplication, XCUIElement, URL) throws -> Void) throws {
        continueAfterFailure = false
        let directory = try UITestFastIO.makeShortDirectory()
        let package = directory.appendingPathComponent("Landscape.comp", isDirectory: true)
        try writeArtwork(to: package)
        defer { try? FileManager.default.removeItem(at: directory) }
        let app = XCUIApplication()
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }
        let (window, _) = enterWorkspace(app)
        openProject(package, in: app, window: window)
        verifyCanvas(window, size: "320 × 200 px", layer: "Sun")
        try run(app, window, directory)
    }

    @MainActor
    private func captureWorkspace(_ window: XCUIElement, name: String) {
        XCTAssertEqual(window.frame.size, CGSize(width: 960, height: 640))
        attach(window, name: name)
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

    private func layers(in project: URL) throws -> [[String: Any]] {
        try XCTUnwrap(try projectFields(project)["layers"] as? [[String: Any]])
    }

    @MainActor
    private func waitForValue(_ expected: String, on control: XCUIElement, in window: XCUIElement,
                              file: StaticString = #filePath, line: UInt = #line) {
        let predicate = NSPredicate(format: "exists == true AND value == %@", expected)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 5), .completed,
                       "Expected \(expected), got \(String(describing: control.value))\n\(window.debugDescription)",
                       file: file, line: line)
    }

    @MainActor
    private func enter(_ value: String, in field: XCUIElement, app: XCUIApplication) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText(value)
    }

    @MainActor
    private func selectLayers(from first: String, through last: String, in list: XCUIElement) {
        list.staticTexts[first].click()
        XCUIElement.perform(withKeyModifiers: .shift) { list.staticTexts[last].click() }
    }

    @MainActor
    private func reveal(_ control: XCUIElement, in window: XCUIElement) {
        let scroll = window.descendants(matching: .any).matching(identifier: "transformFieldsScroll").firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 10), window.debugDescription)
        func visible() -> Bool {
            control.exists && control.isHittable && scroll.frame.contains(CGPoint(x: control.frame.midX, y: control.frame.midY))
        }
        // Search both ends because AppKit retains the horizontal offset after switching layers.
        for delta: CGFloat in [-480, -480, 480, 480, 480] {
            if visible() { return }
            scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).scroll(byDeltaX: delta, deltaY: 0)
        }
        XCTAssertTrue(visible(), window.debugDescription)
    }

    private func writeArtwork(to package: URL) throws {
        let images = package.appendingPathComponent("images", isDirectory: true)
        try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let names = ["Lake", "Sun", "Hills"]
        let origins = [[10, 64], [64, 20], [156, 72]]
        var records: [[String: Any]] = []
        for (index, name) in names.enumerated() {
            let bitmap = try XCTUnwrap(CGContext(data: nil, width: 144, height: 128, bitsPerComponent: 8,
                bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            switch index {
            case 0:
                bitmap.setFillColor(CGColor(srgbRed: 0.08, green: 0.58, blue: 0.68, alpha: 1))
                bitmap.fillEllipse(in: CGRect(x: 1, y: 10, width: 142, height: 92))
            case 1:
                bitmap.setFillColor(CGColor(srgbRed: 1, green: 0.66, blue: 0.16, alpha: 1))
                bitmap.fillEllipse(in: CGRect(x: 15, y: 7, width: 111, height: 111))
            default:
                bitmap.setFillColor(CGColor(srgbRed: 0.93, green: 0.35, blue: 0.29, alpha: 1))
                bitmap.move(to: CGPoint(x: 1, y: 3))
                bitmap.addLine(to: CGPoint(x: 79, y: 117))
                bitmap.addLine(to: CGPoint(x: 143, y: 3))
                bitmap.closePath()
                bitmap.fillPath()
            }
            let id = UUID().uuidString
            let filename = id + ".png"
            let image = try XCTUnwrap(bitmap.makeImage())
            let output = try XCTUnwrap(CGImageDestinationCreateWithURL(images.appendingPathComponent(filename) as CFURL,
                UTType.png.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(output, image, nil)
            XCTAssertTrue(CGImageDestinationFinalize(output))
            let transform: [String: Any] = ["origin": origins[index], "size": [144, 128], "rotation": 0,
                                            "flipX": false, "flipY": false, "sampling": "High quality"]
            records.append(["id": id, "name": name, "imageFile": filename, "isVisible": true, "transform": transform])
        }
        let manifest: [String: Any] = ["format": "com.compositor.project", "version": 22, "colorSpace": "sRGB",
            "documentID": UUID().uuidString, "width": 320, "height": 200, "layers": records,
            "activeLayerID": try XCTUnwrap(records.last?["id"] as? String)]
        try JSONSerialization.data(withJSONObject: manifest).write(to: package.appendingPathComponent("manifest.json"))
    }
}
