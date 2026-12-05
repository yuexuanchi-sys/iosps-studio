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
        setWidth(960, of: window)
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
        chooseFile("晨光.mov", inside: inputFolder, from: panel, in: app)
        app.typeKey("a", modifierFlags: .command)
        UITestFastIO.confirmPanel(panel, in: app)
        for name in ["晨光", "手机竖拍", "相册照片"] {
            XCTAssertTrue(clips(named: name, in: app).firstMatch.fastExists(timeout: 12), app.debugDescription)
        }
        app.buttons["novacut-timeline-fit"].click()
        let elapsed = app.staticTexts["novacut-program-time"]
        XCTAssertTrue(elapsed.fastExists(timeout: 8))
        let beforePlayback = elapsed.value as? String ?? elapsed.label
        let play = app.buttons["novacut-play"]
        play.click()
        let advanced = XCTNSPredicateExpectation(predicate: NSPredicate(
            format: "value != %@ AND value != nil", beforePlayback
        ), object: elapsed)
        XCTAssertEqual(XCTWaiter.wait(for: [advanced], timeout: 10), .completed, elapsed.debugDescription)
        let playbackEnded = XCTNSPredicateExpectation(predicate: NSPredicate(
            format: "label == %@", "播放预览"
        ), object: play)
        XCTAssertEqual(XCTWaiter.wait(for: [playbackEnded], timeout: 15), .completed, play.debugDescription)
        app.buttons["novacut-timeline-fit"].click()
        let morning = clips(named: "晨光", in: app).firstMatch
        morning.click()
        let scrubber = app.sliders["novacut-program-scrubber"]
        XCTAssertTrue(scrubber.fastExists(timeout: 6))
        let ruler = app.descendants(matching: .any)["novacut-timeline-ruler"]
        let previousTime = try XCTUnwrap(elapsed.value as? String)
        let rulerX = (morning.frame.midX - ruler.frame.minX) / ruler.frame.width
        XCTAssertTrue((0...1).contains(rulerX))
        let start = ruler.coordinate(withNormalizedOffset: CGVector(dx: rulerX / 2, dy: 0.5))
        let middle = ruler.coordinate(withNormalizedOffset: CGVector(dx: rulerX, dy: 0.5))
        start.click(forDuration: 0.15, thenDragTo: middle)
        let moved = XCTNSPredicateExpectation(predicate: NSPredicate(
            format: "value != %@ AND value BEGINSWITH %@", previousTime, "00:00:0"
        ), object: elapsed)
        XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 8), .completed, elapsed.debugDescription)
        app.buttons["novacut-split"].click()
        expectStatus("分割 2 个片段", in: app.staticTexts["novacut-status"])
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

        let firstVideo = clips(named: "晨光", in: app).firstMatch
        let phoneVideo = clips(named: "手机竖拍", in: app).firstMatch
        let earlier = firstVideo.frame.midX < phoneVideo.frame.midX ? firstVideo : phoneVideo
        let later = firstVideo.frame.midX < phoneVideo.frame.midX ? phoneVideo : firstVideo
        let clipCenter = CGVector(dx: 0.5, dy: 0.5)
        later.coordinate(withNormalizedOffset: clipCenter).click(
            forDuration: 0.15, thenDragTo: earlier.coordinate(withNormalizedOffset: clipCenter)
        )
        XCTAssertLessThan(later.frame.midX, earlier.frame.midX)
        app.buttons["novacut-undo"].click()
        XCTAssertLessThan(earlier.frame.midX, later.frame.midX)
        app.buttons["novacut-redo"].click()
        XCTAssertLessThan(later.frame.midX, earlier.frame.midX)

        phoneVideo.click()
        let speed = openSpeed(in: app)
        attach(window, as: "b4-speed-light-960x640")
        speed.descendants(matching: .any)["novacut-speed-menu"].click()
        let halfSpeed = app.menuItems["novacut-speed-0.5"]
        XCTAssertTrue(halfSpeed.fastExists(timeout: 8), app.debugDescription)
        halfSpeed.click()
        let adjusted = speed.staticTexts["novacut-speed-status"]
        expectStatus("已调整片段倍速", in: adjusted)
        speed.buttons["novacut-speed-close"].click()
        XCTAssertTrue(speed.fastGone(timeout: 8))
        app.buttons["novacut-undo"].click()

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
        expectStatus("配乐已放入时间轴", in: audio.staticTexts["novacut-audio-status"])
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
        let cueEditor = subtitles.textViews["novacut-subtitle-text"].firstMatch
        let cueText = cueEditor.fastExists(timeout: 8)
            ? cueEditor
            : subtitles.descendants(matching: .any)["novacut-subtitle-text"].firstMatch
        XCTAssertTrue(cueText.fastExists(timeout: 4), subtitles.debugDescription)
        UITestFastIO.replaceText(in: cueText, with: "把这一天留下来", app: app)
        app.buttons["novacut-subtitle-save-text"].click()
        attach(window, as: "b4-subtitles-light-960x640")
        subtitles.buttons["novacut-subtitle-close"].click()
        XCTAssertTrue(subtitles.fastGone(timeout: 6))
        attach(window, as: "b4-workspace-light-960x640")

        app.buttons["novacut-export"].click()
        XCTAssertTrue(app.buttons["novacut-export-choose"].fastExists(timeout: 8))
        app.buttons["novacut-export-choose"].click()
        let save = app.sheets.containing(.button, identifier: "OKButton").firstMatch
        XCTAssertTrue(save.fastExists(timeout: 12), app.debugDescription)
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
        app.buttons["novacut-share-export"].click()
        XCTAssertTrue(app.popovers.firstMatch.fastExists(timeout: 4) || app.menus.firstMatch.fastExists(timeout: 6),
                      app.debugDescription)
        app.typeKey(.escape, modifierFlags: [])
        app.buttons["novacut-show-export"].click()
        let finder = XCUIApplication(bundleIdentifier: "com.apple.finder")
        let reveal = finder.windows[root.lastPathComponent]
        XCTAssertTrue(reveal.fastExists(timeout: 10), finder.debugDescription)
        let revealedMovie = reveal.descendants(matching: .any).matching(NSPredicate(
            format: "label BEGINSWITH %@ OR value BEGINSWITH %@", "verified", "verified"
        )).firstMatch
        XCTAssertTrue(revealedMovie.fastExists(timeout: 8), reveal.debugDescription)
        finder.typeKey("w", modifierFlags: .command)
        app.activate()
        setWidth(760, of: window)
        attach(window, as: "b4-workspace-light-760x640")

        let dropFolder = root.appendingPathComponent("Drop")
        try FileManager.default.createDirectory(at: dropFolder, withIntermediateDirectories: false)
        let thirdVideo = try XCTUnwrap(fixtures.url(forResource: "source-b", withExtension: "mp4",
                                                   subdirectory: "VideoEditorFixtures"))
        let title = "暮色"
        let source = dropFolder.appendingPathComponent(title + ".mp4")
        try FileManager.default.copyItem(at: thirdVideo, to: source)
        setWidth(960, of: window)
        try dropFromFinder(title, in: dropFolder, onto: window)
        app.activate()
        XCTAssertTrue(clips(named: title, in: app).firstMatch.fastExists(timeout: 12))
        XCTAssertEqual(try Data(contentsOf: source), try Data(contentsOf: thirdVideo))
    }

    @MainActor
    func testDarkWorkspaceRestoresDraftAndFitsCompactWindow() throws {
        continueAfterFailure = false
        let root = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let app = launch(in: root, appearance: "dark")
        defer { app.terminate() }
        let window = try openWorkspace(in: app)
        setWidth(960, of: window)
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

        let documents = root.appendingPathComponent("Projects")
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: false)
        let project = documents.appendingPathComponent("birthday.editorcito")
        more.click()
        app.descendants(matching: .any)["novacut-save"].click()
        let save = app.sheets.containing(.button, identifier: "OKButton").firstMatch
        XCTAssertTrue(save.fastExists(timeout: 10))
        UITestFastIO.goTo(documents, in: app)
        UITestFastIO.replaceText(in: save.textFields.firstMatch, with: project.lastPathComponent, app: app)
        UITestFastIO.confirmPanel(save, in: app)
        XCTAssertTrue(save.fastGone(timeout: 10))
        let saved = try Data(contentsOf: project)
        XCTAssertGreaterThan(saved.count, 0)

        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 12))
        app.launch()
        let reopened = try openWorkspace(in: app)
        setWidth(960, of: reopened)
        XCTAssertTrue(clip.fastExists(timeout: 15))

        let stored = try JSONDecoder().decode(SavedProject.self, from: saved)
        let relocated = root.appendingPathComponent("Moved", isDirectory: true)
        try FileManager.default.createDirectory(at: relocated, withIntermediateDirectories: false)
        let moving = Array(stored.medios.prefix(2))
        XCTAssertEqual(moving.count, 2)
        for media in moving {
            let source = URL(fileURLWithPath: media.ruta).standardizedFileURL
            XCTAssertTrue(source.path.hasPrefix(root.appendingPathComponent("Local").standardizedFileURL.path + "/"))
            try FileManager.default.moveItem(at: source, to: relocated.appendingPathComponent(media.nombreDeArchivo))
        }
        more.click()
        app.descendants(matching: .any)["novacut-open"].click()
        let open = app.sheets.containing(.button, identifier: "OKButton").firstMatch
        XCTAssertTrue(open.fastExists(timeout: 10))
        UITestFastIO.goTo(project, in: app)
        UITestFastIO.confirmPanel(open, in: app)
        let status = app.staticTexts["novacut-status"]
        expectStatus("已打开工程。2 份素材离线", in: status)
        XCTAssertTrue(clip.exists)
        more.click()
        let relink = app.descendants(matching: .any)["novacut-relink"]
        XCTAssertTrue(relink.isEnabled)
        relink.click()
        let folder = app.sheets.containing(.button, identifier: "OKButton").firstMatch
        XCTAssertTrue(folder.fastExists(timeout: 10))
        UITestFastIO.goTo(relocated, in: app)
        UITestFastIO.confirmPanel(folder, in: app)
        expectStatus("已重连 2 份素材", in: status)
        XCTAssertEqual(try Data(contentsOf: project), saved)
        app.buttons["novacut-transitions"].click()
        XCTAssertTrue(app.buttons["novacut-transition-close"].fastExists(timeout: 8))
        attach(reopened, as: "b4-transition-dark-960x640")
        app.buttons["novacut-transition-close"].click()
        app.buttons["novacut-subtitles"].click()
        XCTAssertTrue(app.buttons["novacut-subtitle-close"].fastExists(timeout: 8))
        attach(reopened, as: "b4-subtitles-dark-960x640")
        app.buttons["novacut-subtitle-close"].click()
        app.buttons["novacut-audio"].click()
        XCTAssertTrue(app.buttons["novacut-audio-close"].fastExists(timeout: 8))
        attach(reopened, as: "b4-mix-dark-960x640")
        app.buttons["novacut-audio-close"].click()

        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "source-a", withExtension: "mov",
                                                              subdirectory: "VideoEditorFixtures"))
        let local = root.appendingPathComponent("Speed", isDirectory: true)
        try FileManager.default.createDirectory(at: local, withIntermediateDirectories: false)
        try FileManager.default.copyItem(at: fixture, to: local.appendingPathComponent("夜景.mov"))
        app.buttons["novacut-import"].click()
        let importPanel = app.sheets.firstMatch
        XCTAssertTrue(importPanel.fastExists(timeout: 8))
        chooseFile("夜景.mov", inside: local, from: importPanel, in: app)
        UITestFastIO.confirmPanel(importPanel, in: app)
        app.buttons["novacut-timeline-fit"].click()
        let video = clips(named: "夜景", in: app).firstMatch
        XCTAssertTrue(video.fastExists(timeout: 12))
        video.click()
        let speed = openSpeed(in: app)
        attach(reopened, as: "b4-speed-dark-960x640")
        speed.buttons["novacut-speed-close"].click()
        XCTAssertTrue(speed.fastGone(timeout: 8))
        setWidth(760, of: reopened)
        attach(reopened, as: "b4-workspace-dark-760x640")
    }

    @MainActor
    private func chooseFile(_ filename: String, inside folder: URL, from panel: XCUIElement, in app: XCUIApplication) {
        UITestFastIO.goTo(folder, in: app)
        let viewOptions = panel.menuButtons["View Options"]
        XCTAssertTrue(viewOptions.fastExists(timeout: 8), panel.debugDescription)
        if !viewOptions.label.contains("列表") {
            viewOptions.click()
            let listView = viewOptions.menuItems["cmdViewAsList:"]
            XCTAssertTrue(listView.fastExists(timeout: 8), viewOptions.debugDescription)
            listView.click()
        }
        let file = fileEntry(named: filename, in: panel)
        XCTAssertTrue(file.fastExists(timeout: 10), panel.debugDescription)
        XCTAssertTrue(file.isHittable, file.debugDescription)
        file.click()
    }

    @MainActor
    private func fileEntry(named filename: String, in container: XCUIElement) -> XCUIElement {
        let name = (filename as NSString).deletingPathExtension
        return container.descendants(matching: .any).matching(NSPredicate(
            format: "label == %@ OR value == %@ OR label == %@ OR value == %@", filename, filename, name, name
        )).firstMatch
    }

    @MainActor
    private func expectStatus(_ text: String, in element: XCUIElement) {
        let matches = NSPredicate(format: "exists == true AND (label CONTAINS %@ OR value CONTAINS %@)", text, text)
        let expectation = XCTNSPredicateExpectation(predicate: matches, object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 15), .completed, element.debugDescription)
    }

    @MainActor
    private func openSpeed(in app: XCUIApplication) -> XCUIElement {
        let button = app.buttons["novacut-speed"]
        XCTAssertTrue(button.fastExists(timeout: 8))
        XCTAssertTrue(button.isEnabled, button.debugDescription)
        button.click()
        let speed = app.sheets.firstMatch
        XCTAssertTrue(speed.buttons["novacut-freeze"].fastExists(timeout: 8), speed.debugDescription)
        return speed
    }

    private struct SavedProject: Decodable {
        struct Media: Decodable {
            let ruta: String
            let nombreDeArchivo: String
        }
        let medios: [Media]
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
    private func dropFromFinder(_ title: String, in folder: URL, onto workspace: XCUIElement) throws {
        let finder = XCUIApplication(bundleIdentifier: "com.apple.finder")
        finder.activate()
        finder.typeKey("n", modifierFlags: .command)
        let browser = finder.windows.firstMatch
        XCTAssertTrue(browser.fastExists(timeout: 8))
        defer {
            finder.activate()
            finder.typeKey("w", modifierFlags: .command)
        }
        UITestFastIO.goTo(folder, in: finder)
        finder.typeKey("2", modifierFlags: .command)
        let file = browser.descendants(matching: .any).matching(NSPredicate(
            format: "label == %@ OR value == %@ OR label == %@ OR value == %@",
            title, title, title + ".mp4", title + ".mp4"
        )).firstMatch
        XCTAssertTrue(file.fastExists(timeout: 10), browser.debugDescription)

        let destination = workspace.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.17))
        let hiddenWidth = browser.frame.maxX - destination.screenPoint.x
        if hiddenWidth >= -24 {
            let titleBar = browser.coordinate(withNormalizedOffset: CGVector(dx: 0.48, dy: 0))
                .withOffset(CGVector(dx: 0, dy: 14))
            titleBar.click(forDuration: 0.15, thenDragTo: titleBar.withOffset(CGVector(dx: -hiddenWidth - 45, dy: 0)))
        }
        XCTAssertFalse(browser.frame.contains(destination.screenPoint))
        file.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .click(forDuration: 0.2, thenDragTo: destination)
    }

    @MainActor
    private func setWidth(_ width: CGFloat, of window: XCUIElement) {
        let delta = width - window.frame.width
        if abs(delta) > 3 {
            let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
                .withOffset(CGVector(dx: -2, dy: 0))
            edge.click(forDuration: 0.2, thenDragTo: edge.withOffset(CGVector(dx: delta, dy: 0)))
        }
        XCTAssertEqual(window.frame.width, width, accuracy: 1, window.debugDescription)
        XCTAssertEqual(window.frame.height, 640, accuracy: 1, window.debugDescription)
    }

    @MainActor
    private func attach(_ window: XCUIElement, as name: String) {
        let shot = XCTAttachment(screenshot: window.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
