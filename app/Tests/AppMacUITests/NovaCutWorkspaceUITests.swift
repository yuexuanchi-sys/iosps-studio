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

        for (name, ext) in [("source-a", "mov"), ("source-b", "mp4")] {
            let source = try XCTUnwrap(fixtures.url(forResource: name, withExtension: ext,
                                                  subdirectory: "VideoEditorFixtures"))
            let input = root.appendingPathComponent(source.lastPathComponent)
            try FileManager.default.copyItem(at: source, to: input)
            app.buttons["novacut-import"].click()
            let panel = app.sheets.firstMatch
            XCTAssertTrue(panel.fastExists(timeout: 10))
            UITestFastIO.goTo(input, in: app)
            UITestFastIO.confirmPanel(panel, in: app)
            let clip = app.descendants(matching: .any).matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "novacut-clip-", name
            )).firstMatch
            XCTAssertTrue(clip.fastExists(timeout: 12), app.debugDescription)
        }

        app.buttons["novacut-transitions"].click()
        let transitions = app.sheets.firstMatch
        XCTAssertTrue(transitions.buttons["novacut-transition-apply"].fastExists(timeout: 8))
        attach(window, as: "b4-transition-light-960x640")
        transitions.buttons["novacut-transition-apply"].click()
        XCTAssertTrue(transitions.fastGone(timeout: 6))

        app.buttons["novacut-audio"].click()
        let audio = app.sheets.firstMatch
        XCTAssertTrue(audio.sliders["novacut-volume-original"].fastExists(timeout: 8))
        attach(window, as: "b4-mix-light-960x640")
        audio.buttons["novacut-audio-close"].click()
        XCTAssertTrue(audio.fastGone(timeout: 6))

        app.buttons["novacut-subtitles"].click()
        let subtitles = app.sheets.firstMatch
        XCTAssertTrue(subtitles.buttons["novacut-subtitle-add"].fastExists(timeout: 8))
        subtitles.buttons["novacut-subtitle-add"].click()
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
        let output = root.appendingPathComponent("verified.mp4")
        let exported = XCTAttachment(data: try Data(contentsOf: output),
                                     uniformTypeIdentifier: UTType.mpeg4Movie.identifier)
        exported.name = "b4-native-export"
        exported.lifetime = .keepAlways
        add(exported)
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
        let edge = reopened.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            .withOffset(CGVector(dx: -2, dy: 0))
        edge.click(forDuration: 0.2, thenDragTo: edge.withOffset(CGVector(dx: 760 - reopened.frame.width, dy: 0)))
        XCTAssertLessThanOrEqual(reopened.frame.width, 800, reopened.debugDescription)
        attach(reopened, as: "b4-workspace-dark-760x640")
        app.buttons["novacut-subtitles"].click()
        XCTAssertTrue(app.buttons["novacut-subtitle-close"].fastExists(timeout: 8))
        attach(reopened, as: "b4-subtitles-dark-760x640")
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
    private func attach(_ window: XCUIElement, as name: String) {
        let shot = XCTAttachment(screenshot: window.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
