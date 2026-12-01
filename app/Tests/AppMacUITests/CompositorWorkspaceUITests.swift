import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class CompositorWorkspaceUITests: XCTestCase {
    @MainActor
    func testActiveProjectAndKeyboardRoutingThroughProductNavigation() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let wide = directory.appendingPathComponent("Wide.png")
        let tall = directory.appendingPathComponent("Tall.png")
        try writePhoto(wide, size: CGSize(width: 360, height: 240), color: CGColor(srgbRed: 0.78, green: 0.33, blue: 0.19, alpha: 1))
        try writePhoto(tall, size: CGSize(width: 180, height: 320), color: CGColor(srgbRed: 0.13, green: 0.57, blue: 0.64, alpha: 1))
        let original = try Data(contentsOf: wide)
        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, entry) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.waitForExistence(timeout: 10), "The product’s photo entry must open the derived workspace.")
        importPhoto(wide, app: app, importer: importer)
        verifyCanvas(window, size: "360 × 240 px", layer: "Wide")
        importPhoto(tall, app: app, importer: importer)

        let wideTab = window.buttons.matching(identifier: "compositor-project-tab").matching(NSPredicate(format: "label == %@", "Wide")).firstMatch
        let tallTab = window.buttons.matching(identifier: "compositor-project-tab").matching(NSPredicate(format: "label == %@", "Tall")).firstMatch
        XCTAssertTrue(wideTab.waitForExistence(timeout: 10))
        XCTAssertTrue(tallTab.waitForExistence(timeout: 10))
        verifyCanvas(window, size: "180 × 320 px", layer: "Tall")
        wideTab.click()
        verifyCanvas(window, size: "360 × 240 px", layer: "Wide")
        rotate(app)
        verifyCanvas(window, size: "240 × 360 px", layer: "Wide")

        tallTab.click()
        verifyCanvas(window, size: "180 × 320 px", layer: "Tall")
        entry.click()
        XCTAssertTrue(app.buttons["birthday-easter-egg"].waitForExistence(timeout: 10))
        app.menuBars.menuBarItems["图像"].click()
        XCTAssertFalse(app.menuItems["顺时针旋转 90°"].isEnabled)
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey("z", modifierFlags: .command)
        entry.click()
        verifyCanvas(window, size: "180 × 320 px", layer: "Tall")
        app.typeKey("c", modifierFlags: [])
        XCTAssertTrue(window.buttons["Apply Crop"].waitForExistence(timeout: 10))
        wideTab.click()
        verifyCanvas(window, size: "240 × 360 px", layer: "Wide")
        app.typeKey("z", modifierFlags: .command)
        verifyCanvas(window, size: "360 × 240 px", layer: "Wide")
        attach(window, name: "compositor-workspace-light")
        XCTAssertEqual(try Data(contentsOf: wide), original)
    }

    @MainActor
    func testCompactDarkWorkspaceKeepsTabsAndLayersVisible() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let wide = directory.appendingPathComponent("Wide.png")
        let tall = directory.appendingPathComponent("Tall.png")
        try writePhoto(wide, size: CGSize(width: 360, height: 240), color: CGColor(srgbRed: 0.78, green: 0.33, blue: 0.19, alpha: 1))
        try writePhoto(tall, size: CGSize(width: 180, height: 320), color: CGColor(srgbRed: 0.13, green: 0.57, blue: 0.64, alpha: 1))
        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "dark"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.waitForExistence(timeout: 10))
        importPhoto(wide, app: app, importer: importer)
        verifyCanvas(window, size: "360 × 240 px", layer: "Wide")
        importPhoto(tall, app: app, importer: importer)
        verifyCanvas(window, size: "180 × 320 px", layer: "Tall")

        let originalSize = window.frame.size
        let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: -2, dy: 0))
        edge.click(forDuration: 0.2, thenDragTo: edge.withOffset(CGVector(dx: 760 - originalSize.width, dy: 0)))
        XCTAssertLessThanOrEqual(window.frame.width, 800, window.debugDescription)
        XCTAssertLessThan(window.frame.width, originalSize.width)
        XCTAssertEqual(window.buttons.matching(identifier: "compositor-project-tab").count, 2)
        XCTAssertTrue(window.buttons.matching(identifier: "compositor-project-tab").matching(NSPredicate(format: "label == %@", "Wide")).firstMatch.isHittable)
        verifyCanvas(window, size: "180 × 320 px", layer: "Tall")
        attach(window, name: "compositor-workspace-dark-compact")
    }

    @MainActor
    func testCommandSearchEditsTheActiveProjectAndReturnsKeyboardFocus() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let firstImage = directory.appendingPathComponent("First.png")
        let secondImage = directory.appendingPathComponent("Second.png")
        let blue = CGColor(srgbRed: 0.15, green: 0.54, blue: 0.7, alpha: 1)
        try writePhoto(firstImage, size: CGSize(width: 360, height: 240), color: blue)
        try writePhoto(secondImage, size: CGSize(width: 180, height: 320), color: blue)
        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.waitForExistence(timeout: 10))
        importPhoto(firstImage, app: app, importer: importer)
        importPhoto(secondImage, app: app, importer: importer)
        verifyCanvas(window, size: "180 × 320 px", layer: "Second")

        runCommand("rotate clockwise", in: app)
        verifyCanvas(window, size: "320 × 180 px", layer: "Second")

        let first = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@", "First")).firstMatch
        first.click()
        verifyCanvas(window, size: "360 × 240 px", layer: "First")
        app.typeKey("z", modifierFlags: .command)
        verifyCanvas(window, size: "360 × 240 px", layer: "First")
        let second = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@", "Second")).firstMatch
        second.click()
        app.typeKey("z", modifierFlags: .command)
        verifyCanvas(window, size: "180 × 320 px", layer: "Second")

        runCommand("顺时针旋转", in: app)
        verifyCanvas(window, size: "320 × 180 px", layer: "Second")
        app.typeKey("z", modifierFlags: .command)
        verifyCanvas(window, size: "180 × 320 px", layer: "Second")

        first.click()
        runCommand("group layers", in: app)
        let layers = window.tables["layersList"]
        let folder = layers.staticTexts["Folder 1"]
        XCTAssertTrue(folder.waitForExistence(timeout: 10), layers.debugDescription)
        app.typeKey("c", modifierFlags: .command)
        second.click()
        app.typeKey("v", modifierFlags: .command)
        XCTAssertTrue(folder.waitForExistence(timeout: 10), layers.debugDescription)
        XCTAssertTrue(layers.buttons["Select image: First"].waitForExistence(timeout: 10), layers.debugDescription)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(folder.waitForNonExistence(timeout: 10))
        verifyCanvas(window, size: "180 × 320 px", layer: "Second")
        first.click()
        XCTAssertTrue(folder.waitForExistence(timeout: 10))
        verifyCanvas(window, size: "360 × 240 px", layer: "First")
    }

    @MainActor
    func testRulersNavigatorAndCanvasOnlyWithPersistentShortcut() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("Guide.png")
        try writePhoto(source, size: CGSize(width: 360, height: 240), color: CGColor(srgbRed: 0.25, green: 0.56, blue: 0.71, alpha: 1))
        let suite = "org.iosps.tests.shortcuts." + directory.lastPathComponent
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_SHORTCUT_SUITE"] = suite
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        importPhoto(source, app: app, importer: importer)
        verifyCanvas(window, size: "360 × 240 px", layer: "Guide")
        runCommand("键盘快捷键", in: app)
        let shortcuts = app.dialogs["Keyboard Shortcuts"]
        let query = shortcuts.textFields["compositor-shortcut-query"]
        XCTAssertTrue(query.waitForExistence(timeout: 15), app.debugDescription)
        query.click()
        app.typeText("Show Rulers")
        let recorder = shortcuts.buttons["compositor-shortcut-Menus:Show Rulers"]
        XCTAssertTrue(recorder.waitForExistence(timeout: 10), shortcuts.debugDescription)
        recorder.click()
        app.typeKey("s", modifierFlags: .command)
        let save = shortcuts.buttons["Save"]
        XCTAssertFalse(save.isEnabled)
        let conflict = shortcuts.staticTexts.matching(NSPredicate(
            format: "label CONTAINS %@ OR value CONTAINS %@", "assigned to both", "assigned to both"
        )).firstMatch
        XCTAssertTrue(conflict.waitForExistence(timeout: 5), shortcuts.debugDescription)
        recorder.click()
        app.typeKey("k", modifierFlags: [.command, .shift])
        recordShortcut("New Canvas", key: "n", in: app, panel: shortcuts)
        recordShortcut("Close Project", key: "w", in: app, panel: shortcuts)
        XCTAssertTrue(save.isEnabled, shortcuts.debugDescription)
        save.click()
        XCTAssertTrue(shortcuts.waitForNonExistence(timeout: 10))

        let ruler = window.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ OR label == %@", "Horizontal ruler", "Horizontal ruler"
        )).firstMatch
        app.typeKey("k", modifierFlags: [.command, .shift])
        XCTAssertTrue(ruler.waitForExistence(timeout: 10), window.debugDescription)
        let canvas = window.images["editorCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), window.debugDescription)
        app.typeKey("'", modifierFlags: .command)
        runCommand("吸附到 网格", in: app)
        let grip = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        grip.click(forDuration: 0.2, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)))
        let guideProject = directory.appendingPathComponent("Guide.comp", isDirectory: true)
        app.typeKey("s", modifierFlags: .command)
        saveProject(guideProject, in: app)
        let written = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            FileManager.default.fileExists(atPath: guideProject.appendingPathComponent("manifest.json").path)
        }, object: nil)
        wait(for: [written], timeout: 15)
        let guides = try XCTUnwrap(try projectFields(guideProject)["guides"] as? [[String: Any]])
        XCTAssertEqual(guides.count, 1)
        XCTAssertEqual(guides.first?["axis"] as? String, "horizontal")

        app.typeKey("1", modifierFlags: .command)
        for _ in 0..<5 { app.typeKey("=", modifierFlags: .command) }
        let navigator = window.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ OR label == %@", "Navigator", "Navigator"
        )).firstMatch
        if !navigator.exists { runCommand("导航缩略图", in: app) }
        XCTAssertTrue(navigator.waitForExistence(timeout: 10), window.debugDescription)
        let windowFrame = window.frame
        attach(window, name: "compositor-command-tools-light")
        canvas.click()
        app.typeKey("f", modifierFlags: [])
        XCTAssertTrue(window.tables["layersList"].waitForNonExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(window.frame.width, windowFrame.width)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(window.tables["layersList"].waitForExistence(timeout: 10))
        XCTAssertEqual(window.frame.size, windowFrame.size)
        XCTAssertTrue(ruler.exists)
        XCTAssertTrue(navigator.exists)
        app.typeKey("k", modifierFlags: [.command, .shift])
        XCTAssertTrue(ruler.waitForNonExistence(timeout: 10))

        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 15))
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "dark"
        app.launch()
        let (reopened, _) = enterWorkspace(app)
        verifyCanvas(reopened, size: "360 × 240 px", layer: "Guide")
        let savedGuides = try XCTUnwrap(try projectFields(guideProject)["guides"] as? [[String: Any]])
        XCTAssertEqual(savedGuides.first?["position"] as? Double, guides.first?["position"] as? Double)
        app.menuBars.menuBarItems["显示"].click()
        XCTAssertTrue(app.menuItems["清除参考线"].isEnabled)
        app.typeKey(.escape, modifierFlags: [])
        let reopenedRuler = reopened.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ OR label == %@", "Horizontal ruler", "Horizontal ruler"
        )).firstMatch
        app.typeKey("k", modifierFlags: [.command, .shift])
        XCTAssertTrue(reopenedRuler.waitForExistence(timeout: 10), reopened.debugDescription)
        let blank = reopened.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@", "Untitled")).firstMatch
        app.typeKey("n", modifierFlags: [.command, .control])
        XCTAssertTrue(blank.waitForExistence(timeout: 10), reopened.debugDescription)
        app.typeKey("w", modifierFlags: [.command, .control])
        XCTAssertTrue(blank.waitForNonExistence(timeout: 10))
        verifyCanvas(reopened, size: "360 × 240 px", layer: "Guide")
        attach(reopened, name: "compositor-command-tools-dark")
    }

    @MainActor
    private func recordShortcut(_ title: String, key: String, in app: XCUIApplication, panel: XCUIElement) {
        let query = panel.textFields["compositor-shortcut-query"]
        query.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText(title)
        let recorder = panel.buttons["compositor-shortcut-Menus:" + title]
        XCTAssertTrue(recorder.waitForExistence(timeout: 10), panel.debugDescription)
        recorder.click()
        app.typeKey(key, modifierFlags: [.command, .control])
    }

    @MainActor
    func testExternalPackageChangeReloadsAndPreservesAnEditableCopy() throws {
        continueAfterFailure = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let sample = try XCTUnwrap(Bundle(for: Self.self).resourceURL)
            .appendingPathComponent("CompositorMigrationFixtures/prototype/baseline.comp", isDirectory: true)
        let project = directory.appendingPathComponent("Watched.comp", isDirectory: true)
        try FileManager.default.copyItem(at: sample, to: project)
        let manifestURL = project.appendingPathComponent("manifest.json")
        var fields = try projectFields(project)
        let originalID = try XCTUnwrap(fields["documentID"] as? String)

        let app = XCUIApplication()
        app.launchArguments = ["--compositor-workspace"]
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        openProject(project, in: app, window: window)
        verifyCanvas(window, size: "320 × 224 px", layer: "synthetic")
        fields["width"] = 384
        try JSONSerialization.data(withJSONObject: fields).write(to: manifestURL, options: .atomic)
        verifyCanvas(window, size: "384 × 224 px", layer: "synthetic")
        rotate(app)
        verifyCanvas(window, size: "224 × 384 px", layer: "synthetic")

        fields["width"] = 416
        let externallySaved = try JSONSerialization.data(withJSONObject: fields)
        try externallySaved.write(to: manifestURL, options: .atomic)
        let alert = app.sheets.containing(.staticText, identifier: "磁盘上的工程已修改").firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 15), window.debugDescription)
        XCTAssertTrue(alert.buttons["action-button-1"].exists, alert.debugDescription)
        let reload = alert.buttons["action-button-2"]
        XCTAssertTrue(reload.exists, alert.debugDescription)
        reload.click()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 10))
        verifyCanvas(window, size: "416 × 224 px", layer: "synthetic")

        let copy = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@", "Watched（恢复副本）")).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 10), window.debugDescription)
        copy.click()
        verifyCanvas(window, size: "224 × 384 px", layer: "synthetic")
        app.typeKey("s", modifierFlags: .command)
        let saved = directory.appendingPathComponent("Recovered.comp", isDirectory: true)
        saveProject(saved, in: app)
        let close = window.buttons["Close Recovered"]
        XCTAssertTrue(close.waitForExistence(timeout: 15), window.debugDescription)
        let copied = try projectFields(saved)
        XCTAssertNotEqual(copied["documentID"] as? String, originalID)
        XCTAssertEqual(copied["width"] as? Int, 224)
        XCTAssertEqual(copied["height"] as? Int, 384)
        XCTAssertEqual(try Data(contentsOf: manifestURL), externallySaved)
        close.click()
        XCTAssertTrue(close.waitForNonExistence(timeout: 15))
        openProject(saved, in: app, window: window)
        verifyCanvas(window, size: "224 × 384 px", layer: "synthetic")
    }

    private func projectFields(_ package: URL) throws -> [String: Any] {
        let bytes = try Data(contentsOf: package.appendingPathComponent("manifest.json"))
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: bytes) as? [String: Any])
    }

    @MainActor
    private func openProject(_ url: URL, in app: XCUIApplication, window: XCUIElement) {
        let button = window.buttons["打开工程…"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        importPhoto(url, app: app, importer: button)
    }

    @MainActor
    private func saveProject(_ url: URL, in app: XCUIApplication) {
        let sheet = app.sheets.firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 15))
        goTo(url.deletingLastPathComponent(), in: app)
        let name = sheet.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText(url.lastPathComponent)
        let save = sheet.buttons.matching(NSPredicate(
            format: "(identifier == 'OKButton' OR label == %@) AND enabled == true", "保存"
        )).firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 15), sheet.debugDescription)
        save.click()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 15))
    }

    @MainActor
    private func runCommand(_ query: String, in app: XCUIApplication) {
        app.typeKey("f", modifierFlags: .command)
        let search = app.textFields["compositor-command-query"]
        XCTAssertTrue(search.waitForExistence(timeout: 10), "Command Search must open from the active photo workspace.")
        if query.utf8.allSatisfy({ $0 < 128 }) {
            app.typeText(query)
        } else {
            NSPasteboard.general.clearContents()
            XCTAssertTrue(NSPasteboard.general.setString(query, forType: .string))
            app.typeKey("v", modifierFlags: .command)
        }
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(search.waitForNonExistence(timeout: 10))
    }

    @MainActor
    private func enterWorkspace(_ app: XCUIApplication) -> (XCUIElement, XCUIElement) {
        let window = app.windows["IOSPS"]
        if !window.waitForExistence(timeout: 5) {
            app.typeKey("n", modifierFlags: .command)
        }
        XCTAssertTrue(window.waitForExistence(timeout: 15), app.debugDescription)
        let entry = window.toolbars.buttons.matching(identifier: "photo-editor-entry").firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 10), window.debugDescription)
        entry.click()
        return (window, entry)
    }

    @MainActor
    private func importPhoto(_ url: URL, app: XCUIApplication, importer: XCUIElement) {
        importer.click()
        let sheet = app.sheets.firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 15))
        goTo(url, in: app)
        let confirm = sheet.buttons.matching(NSPredicate(
            format: "(identifier == 'OKButton' OR label == %@) AND enabled == true", "打开"
        )).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 15), sheet.debugDescription)
        confirm.click()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 15))
    }

    @MainActor
    private func goTo(_ url: URL, in app: XCUIApplication) {
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(url.path)
        app.typeKey(.return, modifierFlags: [])
    }

    @MainActor
    private func verifyCanvas(_ window: XCUIElement, size: String, layer: String) {
        let dimensions = window.staticTexts.matching(identifier: "canvasDimensions")
            .matching(NSPredicate(format: "label == %@ OR value == %@", size, size)).firstMatch
        XCTAssertTrue(dimensions.waitForExistence(timeout: 15), window.debugDescription)
        let layers = window.tables["layersList"]
        XCTAssertTrue(layers.waitForExistence(timeout: 10))
        XCTAssertTrue(layers.staticTexts[layer].exists || layers.buttons["Select image: \(layer)"].exists, layers.debugDescription)
    }

    @MainActor
    private func rotate(_ app: XCUIApplication) {
        app.menuBars.menuBarItems["图像"].click()
        let command = app.menuItems["顺时针旋转 90°"]
        XCTAssertTrue(command.exists)
        XCTAssertTrue(command.isEnabled)
        command.click()
    }

    @MainActor
    private func attach(_ window: XCUIElement, name: String) {
        let capture = XCTAttachment(screenshot: window.screenshot())
        capture.name = name
        capture.lifetime = .keepAlways
        add(capture)
    }

    private func writePhoto(_ url: URL, size: CGSize, color: CGColor) throws {
        let colorSpace = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let bitmap = try XCTUnwrap(CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
            bytesPerRow: 0, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        bitmap.setFillColor(color)
        bitmap.fill(CGRect(origin: .zero, size: size))
        let image = try XCTUnwrap(bitmap.makeImage())
        let output = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(output))
    }
}
