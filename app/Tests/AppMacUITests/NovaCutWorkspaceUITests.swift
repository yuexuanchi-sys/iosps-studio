import CoreGraphics
import Foundation
import UniformTypeIdentifiers
import XCTest

final class NovaCutWorkspaceUITests: XCTestCase {
    @MainActor
    func testImportEditAndExportFromTheChineseWorkspace() throws {
        continueAfterFailure = false
        let root = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let app = launch(in: root, appearance: "light")
        defer { app.terminate() }
        let window = try openWorkspace(in: app)
        let fixtures = Bundle(for: Self.self)

        let inputFolder = root.appendingPathComponent("Inputs")
        try FileManager.default.createDirectory(at: inputFolder, withIntermediateDirectories: false)
        for (name, ext, title) in [("source-a", "mov", "晨光"), ("source-vfr", "mov", "手机竖拍")] {
            let source = try XCTUnwrap(fixtures.url(forResource: name, withExtension: ext,
                                                  subdirectory: "VideoEditorFixtures"))
            try FileManager.default.copyItem(at: source, to: inputFolder.appendingPathComponent(title + "." + ext))
        }
        let photo = try XCTUnwrap(fixtures.url(forResource: "chelsea", withExtension: "png",
                                              subdirectory: "PhotoBackgroundFixtures"))
        try FileManager.default.copyItem(at: photo, to: inputFolder.appendingPathComponent("相册照片.png"))

        app.buttons["novacut-import"].click()
        let panel = app.sheets.firstMatch
        XCTAssertTrue(panel.fastExists(timeout: 10))
        UITestFastIO.goTo(inputFolder, in: app)
        app.typeKey("a", modifierFlags: .command)
        UITestFastIO.confirmPanel(panel, in: app)
        for name in ["晨光", "手机竖拍", "相册照片"] {
            XCTAssertTrue(clips(named: name, in: app).firstMatch.fastExists(timeout: 12), app.debugDescription)
        }
        app.buttons["novacut-timeline-fit"].click()
        let morning = clips(named: "晨光", in: app).firstMatch
        morning.click()
        let scrubber = app.sliders["novacut-program-scrubber"]
        XCTAssertTrue(scrubber.fastExists(timeout: 6))
        let ruler = app.descendants(matching: .any)["novacut-timeline-ruler"]
        let rulerX = (morning.frame.midX - ruler.frame.minX) / ruler.frame.width
        XCTAssertTrue((0...1).contains(rulerX))
        ruler.coordinate(withNormalizedOffset: CGVector(dx: rulerX, dy: 0.5)).click()
        app.buttons["novacut-split"].click()
        XCTAssertEqual(clips(named: "晨光", in: app).count, 2)
        app.buttons["novacut-delete"].click()
        XCTAssertEqual(clips(named: "晨光", in: app).count, 1)
        app.buttons["novacut-undo"].click()
        XCTAssertEqual(clips(named: "晨光", in: app).count, 2)
        app.buttons["novacut-redo"].click()
        XCTAssertEqual(clips(named: "晨光", in: app).count, 1)

        let still = clips(named: "相册照片", in: app).firstMatch
        still.click()
        let initialWidth = still.frame.width
        let edge = app.descendants(matching: .any)[still.identifier + "-end"]
        XCTAssertTrue(edge.fastExists(timeout: 8))
        let trim = edge.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        trim.click(forDuration: 0.15, thenDragTo: trim.withOffset(CGVector(dx: -32, dy: 0)))
        XCTAssertLessThan(still.frame.width, initialWidth)

        app.buttons["novacut-transitions"].click()
        let transitions = app.sheets.firstMatch
        XCTAssertTrue(transitions.buttons["novacut-transition-apply"].fastExists(timeout: 8))
        attach(window, as: "b4-transition-light-960x640")
        transitions.buttons["novacut-transition-all"].click()
        XCTAssertTrue(transitions.fastGone(timeout: 6))

        app.buttons["novacut-audio"].click()
        let audio = app.sheets.firstMatch
        XCTAssertTrue(audio.sliders["novacut-volume-original"].fastExists(timeout: 8))
        audio.descendants(matching: .any)["novacut-add-music"].click()
        let music = app.descendants(matching: .any)["novacut-music-music-box"]
        XCTAssertTrue(music.fastExists(timeout: 7))
        music.click()
        XCTAssertTrue(audio.staticTexts["novacut-audio-status"].fastExists(timeout: 8))
        attach(window, as: "b4-mix-light-960x640")
        audio.buttons["novacut-audio-close"].click()
        XCTAssertTrue(audio.fastGone(timeout: 6))

        app.buttons["novacut-subtitles"].click()
        let subtitles = app.sheets.firstMatch
        XCTAssertTrue(subtitles.buttons["novacut-subtitle-add"].fastExists(timeout: 8))
        subtitles.buttons["novacut-subtitle-add"].click()
        let editCue = subtitles.buttons["novacut-subtitle-edit"].firstMatch
        XCTAssertTrue(editCue.fastExists(timeout: 8))
        editCue.click()
        let cueText = app.descendants(matching: .any)["novacut-subtitle-text"]
        XCTAssertTrue(cueText.fastExists(timeout: 8))
        UITestFastIO.replaceText(in: cueText, with: "把这一天留下来", app: app)
        app.buttons["novacut-subtitle-save-text"].click()
        attach(window, as: "b4-subtitles-light-960x640")
        subtitles.buttons["novacut-subtitle-close"].click()
        XCTAssertTrue(subtitles.fastGone(timeout: 6))
        attach(window, as: "b4-workspace-light-960x640")

        app.buttons["novacut-export"].click()
        XCTAssertTrue(app.buttons["novacut-export-choose"].fastExists(timeout: 8))
        app.buttons["novacut-export-choose"].click()
        let save = app.sheets.firstMatch
        XCTAssertTrue(save.textFields.firstMatch.fastExists(timeout: 12))
        UITestFastIO.goTo(root, in: app)
        UITestFastIO.replaceText(in: save.textFields.firstMatch, with: "verified.mp4", app: app)
        UITestFastIO.confirmPanel(save, in: app)
        XCTAssertTrue(app.buttons["novacut-show-export"].fastExists(timeout: 45))
        XCTAssertTrue(app.buttons["novacut-share-export"].exists)
        attach(window, as: "b4-exported-light-960x640")
        let output = root.appendingPathComponent("verified.mp4")
        let exported = XCTAttachment(data: try Data(contentsOf: output),
                                     uniformTypeIdentifier: UTType.mpeg4Movie.identifier)
        exported.name = "b4-native-export"
        exported.lifetime = .keepAlways
        add(exported)
        setWidth(760, of: window)
        attach(window, as: "b4-workspace-light-760x640")
    }

    @MainActor
    func testDarkWorkspaceRestoresDraftAndFitsCompactWindow() throws {
        continueAfterFailure = false
        let root = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let app = launch(in: root, appearance: "dark")
        defer { app.terminate() }
        let window = try openWorkspace(in: app)
        let more = app.descendants(matching: .any)["novacut-more"]
        XCTAssertTrue(more.fastExists(timeout: 7))
        more.click()
        let example = app.descendants(matching: .any)["novacut-example"]
        XCTAssertTrue(example.fastExists(timeout: 7))
        example.click()
        let clip = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "novacut-clip-", "向日葵"
        )).firstMatch
        XCTAssertTrue(clip.fastExists(timeout: 15))
        attach(window, as: "b4-workspace-dark-960x640")

        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 12))
        app.launch()
        let reopened = try openWorkspace(in: app)
        XCTAssertTrue(clip.fastExists(timeout: 15))
        setWidth(760, of: reopened)
        attach(reopened, as: "b4-workspace-dark-760x640")
        app.buttons["novacut-subtitles"].click()
        XCTAssertTrue(app.buttons["novacut-subtitle-close"].fastExists(timeout: 8))
        attach(reopened, as: "b4-subtitles-dark-760x640")
        app.buttons["novacut-subtitle-close"].click()
        app.buttons["novacut-audio"].click()
        XCTAssertTrue(app.buttons["novacut-audio-close"].fastExists(timeout: 8))
        attach(reopened, as: "b4-mix-dark-760x640")
    }

    @MainActor
    private func launch(in root: URL, appearance: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = root.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = appearance
        app.launch()
        return app
    }

    @MainActor
    private func openWorkspace(in app: XCUIApplication) throws -> XCUIElement {
        let window = app.windows["IOSPS"]
        if !window.fastExists(timeout: 5) { app.typeKey("n", modifierFlags: .command) }
        let entry = window.toolbars.buttons["video-editor-entry"]
        XCTAssertTrue(entry.fastExists(timeout: 8), app.debugDescription)
        if !app.buttons["novacut-import"].exists { entry.click() }
        XCTAssertTrue(app.buttons["novacut-import"].fastExists(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["novacut-timeline-ruler"].fastExists(timeout: 10))
        return window
    }

    @MainActor
    private func clips(named name: String, in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier MATCHES %@ AND label CONTAINS %@ AND label CONTAINS %@",
            "novacut-clip-[0-9A-Fa-f-]{36}", name, "视频片段"
        ))
    }

    @MainActor
    private func setWidth(_ width: CGFloat, of window: XCUIElement) {
        let delta = width - window.frame.width
        if abs(delta) > 3 {
            let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
                .withOffset(CGVector(dx: -2, dy: 0))
            edge.click(forDuration: 0.2, thenDragTo: edge.withOffset(CGVector(dx: delta, dy: 0)))
        }
        XCTAssertEqual(window.frame.width, width, accuracy: 12, window.debugDescription)
    }

    @MainActor
    private func attach(_ window: XCUIElement, as name: String) {
        let shot = XCTAttachment(screenshot: window.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
