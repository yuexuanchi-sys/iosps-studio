import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class GiftExperienceUITests: XCTestCase {
    @MainActor
    func testFullscreenCelebrationNavigationHandoffCandleAndWishNotesPersistence() throws {
        continueAfterFailure = false
        let root = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let localData = root.appendingPathComponent("Local", isDirectory: true)
        let giftDir = root.appendingPathComponent("EmptyGift", isDirectory: true)
        let inputA = root.appendingPathComponent("InA", isDirectory: true)
        let inputB = root.appendingPathComponent("InB", isDirectory: true)
        let outputs = root.appendingPathComponent("Out", isDirectory: true)
        for dir in [localData, giftDir, inputA, inputB, outputs] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let photoA = inputA.appendingPathComponent("warm-a.png")
        let photoB = inputB.appendingPathComponent("warm-b.png")
        try writePNG(to: photoA, primary: (0.88, 0.45, 0.30), accent: (0.98, 0.84, 0.44))
        try writePNG(to: photoB, primary: (0.24, 0.56, 0.52), accent: (0.94, 0.72, 0.42))

        let suite = "org.iosps.b5.light.\(UUID().uuidString)"
        let app = launch(
            localData: localData,
            giftDir: giftDir,
            defaultsSuite: suite,
            date: "2026-07-01",
            appearance: "light",
            reduceMotion: false
        )
        defer { terminateIfRunning(app) }

        let window = mainWindow(in: app)
        setWidth(960, of: window)
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 12))

        // T-0707 AC1: 4 Chinese direct entries on home + 5 fixed Chinese toolbar items, no MediaImportView.
        for id in ["home-entry-photo", "home-entry-video", "home-entry-movie", "home-entry-memories"] {
            XCTAssertTrue(window.buttons[id].fastExists(timeout: 6), "Missing home entry \(id)")
        }
        for id in ["birthday-home-entry", "memories-entry", "photo-editor-entry", "photo-movie-entry", "video-editor-entry"] {
            XCTAssertTrue(window.toolbars.buttons[id].fastExists(timeout: 6), "Missing toolbar entry \(id)")
        }
        XCTAssertFalse(window.toolbars.buttons.matching(identifier: "shared-media-entry").firstMatch.exists)
        attach(window, as: "b5-home-light-960x640")

        // T-0709 AC2: Interactive birthday cake candle blow-out and re-light.
        let candleToggle = window.buttons["birthday-candle-toggle"]
        XCTAssertTrue(candleToggle.fastExists(timeout: 6))
        candleToggle.click()
        let candleBanner = window.staticTexts["birthday-candle-wish-banner"]
        XCTAssertTrue(candleBanner.fastExists(timeout: 6))
        candleToggle.click()
        XCTAssertTrue(candleBanner.fastGone(timeout: 6))

        // T-0709 AC2: Multi-slip default Easter Egg browsing.
        app.typeKey("e", modifierFlags: [.command, .shift])
        let counter = app.staticTexts["birthday-egg-counter"]
        XCTAssertTrue(counter.fastExists(timeout: 6))
        XCTAssertTrue(textContains("1 / 4", in: counter), counter.debugDescription)
        app.buttons["birthday-egg-next"].click()
        XCTAssertTrue(textContains("2 / 4", in: counter), counter.debugDescription)
        app.buttons["birthday-easter-egg-dismiss"].click()
        XCTAssertTrue(counter.fastGone(timeout: 6))

        // T-0709 AC2: Offline wish notes creation (persisted across restart below).
        window.buttons["birthday-wish-notes-entry"].click()
        let wishInput = app.textFields["birthday-wish-input"]
        XCTAssertTrue(wishInput.fastExists(timeout: 8))
        UITestFastIO.replaceText(in: wishInput, with: "今年一起去看海", app: app)
        app.buttons["birthday-wish-save"].click()
        let savedWish = app.staticTexts["birthday-wish-row-0"]
        XCTAssertTrue(savedWish.fastExists(timeout: 8))
        XCTAssertTrue(textContains("今年一起去看海", in: savedWish), savedWish.debugDescription)
        attach(window, as: "b5-wish-notes-light-960x640")
        app.buttons["birthday-wish-close"].click()
        XCTAssertTrue(wishInput.fastGone(timeout: 6))

        // T-0705 AC1 & AC2: Non-birthday fullscreen birthday mode via home button & menu + Esc restore.
        let fullscreenButton = window.buttons["birthday-fullscreen-entry"]
        XCTAssertTrue(fullscreenButton.fastExists(timeout: 6))
        fullscreenButton.click()
        let celebration = app.windows["生日祝福"]
        let animatedClose = app.buttons["birthday-celebration-close"]
        XCTAssertTrue(animatedClose.fastExists(timeout: 8), app.debugDescription)
        XCTAssertTrue(celebration.exists)
        app.buttons["birthday-celebration-wish-button"].click()
        XCTAssertTrue(app.staticTexts["birthday-celebration-wish-banner"].fastExists(timeout: 6))
        attach(celebration, as: "b5-fullscreen-light-960x640")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(animatedClose.fastGone(timeout: 8))
        XCTAssertTrue(fullscreenButton.isHittable)

        let birthdayMenu = app.menuBars.menuBarItems["生日"]
        birthdayMenu.click()
        let menuFullscreen = birthdayMenu.menuItems["进入全屏生日模式"]
        XCTAssertTrue(menuFullscreen.fastExists(timeout: 5), birthdayMenu.debugDescription)
        menuFullscreen.click()
        XCTAssertTrue(animatedClose.fastExists(timeout: 8))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(animatedClose.fastGone(timeout: 8))

        // T-0707 & T-0708: Home direct entry -> Photo Editor -> save 2 photos -> Memories multi-select -> Movie -> exported MP4 -> Video Editor.
        window.buttons["home-entry-photo"].click()
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.fastExists(timeout: 12), window.debugDescription)
        importPhoto(photoA, app: app, importer: importer)
        expectCanvasSize(window, width: 320, height: 240)
        window.buttons["quick-bar-rotate"].click()
        expectCanvasSize(window, width: 240, height: 320)
        app.typeKey("s", modifierFlags: .command)
        savePanelFile(outputs.appendingPathComponent("b5-a.comp"), in: app)
        waitForCleanTab("b5-a", in: window)

        importPhoto(photoB, app: app, importer: importer)
        expectCanvasSize(window, width: 320, height: 240)
        window.buttons["quick-bar-rotate"].click()
        expectCanvasSize(window, width: 240, height: 320)
        app.typeKey("s", modifierFlags: .command)
        savePanelFile(outputs.appendingPathComponent("b5-b.comp"), in: app)
        waitForCleanTab("b5-b", in: window)
        attach(window, as: "b5-photo-light-960x640")

        // Switch to Works & Memories -> capture light shot -> multi-select both -> batch handoff to Movie.
        window.toolbars.buttons["memories-entry"].click()
        XCTAssertTrue(window.buttons["memory-card-0"].fastExists(timeout: 15))
        XCTAssertTrue(window.buttons["memory-card-1"].fastExists(timeout: 10))
        attach(window, as: "b5-memories-light-960x640")

        window.buttons["memory-select-0"].click()
        window.buttons["memory-select-1"].click()
        let batchMovie = window.buttons["memories-batch-make-movie"]
        XCTAssertTrue(batchMovie.fastExists(timeout: 8))
        batchMovie.click()

        XCTAssertTrue(app.staticTexts["photo-movie-title"].fastExists(timeout: 10))
        XCTAssertTrue(app.buttons["photo-movie-photo-0"].fastExists(timeout: 10))
        XCTAssertTrue(app.buttons["photo-movie-photo-1"].fastExists(timeout: 10))
        attach(window, as: "b5-movie-light-960x640")

        // Export movie MP4 -> send exported MP4 directly into NovaCut timeline.
        let exportedMovie = outputs.appendingPathComponent("b5-movie.mp4")
        app.buttons["photo-movie-export"].click()
        savePanelFile(exportedMovie, in: app)
        let sendExportToVideo = app.buttons["photo-movie-send-export-to-video"]
        XCTAssertTrue(sendExportToVideo.fastExists(timeout: 35), app.debugDescription)
        sendExportToVideo.click()

        XCTAssertTrue(app.buttons["novacut-import"].fastExists(timeout: 12))
        let handedOffClip = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "novacut-clip-", "b5-movie"
        )).firstMatch
        XCTAssertTrue(handedOffClip.fastExists(timeout: 15), app.debugDescription)
        attach(window, as: "b5-video-light-960x640")

        // T-0708 AC1: Shortcut isolation & preserved Compositor tabs after round-trip across modules.
        window.toolbars.buttons["birthday-home-entry"].click()
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 10))
        app.menuBars.menuBarItems["图像"].click()
        XCTAssertFalse(app.menuItems["顺时针旋转 90°"].isEnabled)
        app.typeKey(.escape, modifierFlags: [])
        window.toolbars.buttons["photo-editor-entry"].click()
        XCTAssertTrue(window.buttons["compositor-workspace-import"].fastExists(timeout: 12))
        XCTAssertEqual(window.buttons.matching(identifier: "compositor-project-tab").count, 2)

        // T-0709 AC1: Official Chinese app name & About window.
        let appMenu = app.menuBars.menuBarItems["拾光簿"]
        appMenu.click()
        appMenu.menuItems["关于拾光簿"].click()
        let aboutWindow = app.windows["关于拾光簿"]
        XCTAssertTrue(aboutWindow.fastExists(timeout: 8))
        XCTAssertTrue(aboutWindow.staticTexts["about-app-name"].fastExists(timeout: 6))
        attach(aboutWindow, as: "b5-about-light-960x640")
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(aboutWindow.fastGone(timeout: 6))

        // Restart persistence check for local offline wish notes.
        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 12))
        app.launch()
        let relaunchedWindow = mainWindow(in: app)
        XCTAssertTrue(relaunchedWindow.buttons["birthday-wish-notes-entry"].fastExists(timeout: 12))
        relaunchedWindow.buttons["birthday-wish-notes-entry"].click()
        let persistedWish = app.staticTexts["birthday-wish-row-0"]
        XCTAssertTrue(persistedWish.fastExists(timeout: 8))
        XCTAssertTrue(textContains("今年一起去看海", in: persistedWish), persistedWish.debugDescription)
        app.buttons["birthday-wish-close"].click()
        captureCompactNavigation(relaunchedWindow, appearance: "light")
    }

    @MainActor
    func testDarkModeReducedMotionCelebrationAndCompactNavigation() throws {
        continueAfterFailure = false
        let root = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let localData = root.appendingPathComponent("Local", isDirectory: true)
        let giftDir = root.appendingPathComponent("Gift", isDirectory: true)
        try FileManager.default.createDirectory(at: localData, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: giftDir, withIntermediateDirectories: true)

        let manifest = #"{"schemaVersion":1,"birthday":"2000-06-15","metOn":"2023-01-01","wishesPath":"wishes.txt","easterEggPath":"egg.txt","memories":[]}"#
        try Data(manifest.utf8).write(to: giftDir.appendingPathComponent("memories.json"))
        try Data("愿你的每一帧日常都温柔明亮，随时在拾光簿里重温。".utf8).write(to: giftDir.appendingPathComponent("wishes.txt"))
        try Data("第一条专属悄悄话。\n---\n第二条专属悄悄话。".utf8).write(to: giftDir.appendingPathComponent("egg.txt"))

        let suite = "org.iosps.b5.dark.\(UUID().uuidString)"
        let app = launch(
            localData: localData,
            giftDir: giftDir,
            defaultsSuite: suite,
            date: "2026-06-10",
            appearance: "dark",
            reduceMotion: true
        )
        defer { terminateIfRunning(app) }

        let window = mainWindow(in: app)
        setWidth(960, of: window)
        let wishes = app.staticTexts["birthday-wishes"]
        XCTAssertTrue(wishes.fastExists(timeout: 12))
        XCTAssertTrue(textContains("温柔明亮", in: wishes), wishes.debugDescription)

        // Blow out candle in dark mode and capture dark home.
        window.buttons["birthday-candle-toggle"].click()
        XCTAssertTrue(window.staticTexts["birthday-candle-wish-banner"].fastExists(timeout: 6))
        attach(window, as: "b5-home-dark-960x640")

        // Verify custom multi-slip Easter Egg switching.
        app.typeKey("e", modifierFlags: [.command, .shift])
        let customEgg = app.staticTexts["birthday-easter-egg-message"]
        XCTAssertTrue(customEgg.fastExists(timeout: 6))
        XCTAssertTrue(textContains("第一条专属悄悄话", in: customEgg))
        app.buttons["birthday-egg-next"].click()
        XCTAssertTrue(textContains("第二条专属悄悄话", in: customEgg))
        app.buttons["birthday-easter-egg-dismiss"].click()
        XCTAssertTrue(customEgg.fastGone(timeout: 6))

        // T-0705 AC2: Reduce Motion static fullscreen celebration in dark mode.
        window.buttons["birthday-fullscreen-entry"].click()
        let staticClose = app.buttons["birthday-celebration-static-close"]
        XCTAssertTrue(staticClose.fastExists(timeout: 8))
        XCTAssertTrue(app.staticTexts["birthday-celebration-static-badge"].exists)
        attach(app.windows["生日祝福"], as: "b5-fullscreen-dark-static-960x640")
        staticClose.click()
        XCTAssertTrue(staticClose.fastGone(timeout: 8))

        // Capture all dark-mode 960x640 surfaces (Memories, Photo, Movie, Video, About) + compact 760x640 Home.
        window.toolbars.buttons["memories-entry"].click()
        XCTAssertTrue(app.staticTexts["memories-title"].fastExists(timeout: 10))
        attach(window, as: "b5-memories-dark-960x640")

        window.toolbars.buttons["photo-editor-entry"].click()
        XCTAssertTrue(window.buttons["compositor-workspace-import"].fastExists(timeout: 12))
        attach(window, as: "b5-photo-dark-960x640")

        window.toolbars.buttons["photo-movie-entry"].click()
        XCTAssertTrue(app.staticTexts["photo-movie-title"].fastExists(timeout: 10))
        attach(window, as: "b5-movie-dark-960x640")

        window.toolbars.buttons["video-editor-entry"].click()
        XCTAssertTrue(app.buttons["novacut-import"].fastExists(timeout: 12))
        attach(window, as: "b5-video-dark-960x640")

        let appMenu = app.menuBars.menuBarItems["拾光簿"]
        appMenu.click()
        appMenu.menuItems["关于拾光簿"].click()
        let aboutWindow = app.windows["关于拾光簿"]
        XCTAssertTrue(aboutWindow.fastExists(timeout: 8))
        attach(aboutWindow, as: "b5-about-dark-960x640")
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(aboutWindow.fastGone(timeout: 6))

        window.toolbars.buttons["birthday-home-entry"].click()
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 10))
        setWidth(760, of: window)
        attach(window, as: "b5-home-dark-760x640")
        captureCompactNavigation(window, appearance: "dark")
    }

    @MainActor
    private func captureCompactNavigation(_ window: XCUIElement, appearance: String) {
        setWidth(760, of: window)
        XCTAssertEqual(window.frame.width, 760, accuracy: 5)
        let pages: [(tab: String, title: String, control: XCUIElement)] = [
            ("birthday-home-entry", "home", window.staticTexts["birthday-title"]),
            ("memories-entry", "memories", window.staticTexts["memories-title"]),
            ("photo-editor-entry", "photo", window.buttons["compositor-workspace-import"]),
            ("photo-movie-entry", "movie", window.buttons["photo-movie-export"]),
            ("video-editor-entry", "video", window.buttons["novacut-export"]),
        ]
        for page in pages {
            window.toolbars.buttons[page.tab].click()
            XCTAssertTrue(page.control.fastExists(timeout: 12), window.debugDescription)
            let bounds = window.frame.insetBy(dx: -1, dy: -1)
            XCTAssertTrue(bounds.contains(page.control.frame), "Clipped control on \(page.title)")
            attach(window, as: "polish-\(page.title)-\(appearance)-760x640")
        }
    }

    @MainActor
    private func launch(
        localData: URL,
        giftDir: URL,
        defaultsSuite: String,
        date: String,
        appearance: String,
        reduceMotion: Bool
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = [
            "IOSPS_TEST_VIDEO_DIRECTORY": localData.path,
            "IOSPS_TEST_GIFT_DIRECTORY": giftDir.path,
            "IOSPS_TEST_GIFT_DEFAULTS": defaultsSuite,
            "IOSPS_TEST_GIFT_DATE": date,
            "IOSPS_TEST_APPEARANCE": appearance,
            "IOSPS_TEST_GIFT_REDUCE_MOTION": reduceMotion ? "1" : "0",
        ]
        app.launch()
        return app
    }

    @MainActor
    private func mainWindow(in app: XCUIApplication) -> XCUIElement {
        let window = app.windows["拾光簿"]
        if !window.fastExists(timeout: 5) {
            app.typeKey("n", modifierFlags: .command)
        }
        XCTAssertTrue(window.fastExists(timeout: 15), app.debugDescription)
        return window
    }

    @MainActor
    private func setWidth(_ width: CGFloat, of window: XCUIElement) {
        let current = window.frame.width
        guard abs(current - width) > 2 else { return }
        let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            .withOffset(CGVector(dx: -2, dy: 0))
        edge.click(forDuration: 0.15, thenDragTo: edge.withOffset(CGVector(dx: width - current, dy: 0)))
    }

    @MainActor
    private func importPhoto(_ url: URL, app: XCUIApplication, importer: XCUIElement) {
        importer.click()
        let sheet = app.sheets.firstMatch
        XCTAssertTrue(sheet.fastExists(timeout: 15))
        UITestFastIO.goTo(url, in: app)
        UITestFastIO.confirmPanel(sheet, in: app)
        XCTAssertTrue(sheet.fastGone(timeout: 15))
    }

    @MainActor
    private func savePanelFile(_ url: URL, in app: XCUIApplication) {
        let sheet = app.sheets.firstMatch
        XCTAssertTrue(sheet.fastExists(timeout: 15))
        UITestFastIO.goTo(url.deletingLastPathComponent(), in: app)
        UITestFastIO.replaceText(in: sheet.textFields.firstMatch, with: url.lastPathComponent, app: app)
        UITestFastIO.confirmPanel(sheet, in: app)
        let written = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            FileManager.default.fileExists(atPath: url.path)
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [written], timeout: 30), .completed)
    }

    @MainActor
    private func expectCanvasSize(_ window: XCUIElement, width: Int, height: Int) {
        let expected = "\(width) × \(height) 像素"
        let label = window.staticTexts.matching(identifier: "canvasDimensions")
            .matching(NSPredicate(format: "label == %@ OR value == %@", expected, expected)).firstMatch
        XCTAssertTrue(label.fastExists(timeout: 15), "Missing canvas size \(expected):\n\(window.debugDescription)")
    }

    @MainActor
    private func waitForCleanTab(_ title: String, in window: XCUIElement) {
        let cleanTab = window.buttons.matching(identifier: "compositor-project-tab")
            .matching(NSPredicate(format: "label == %@ AND value == 'clean'", title)).firstMatch
        XCTAssertTrue(cleanTab.fastExists(timeout: 15), window.debugDescription)
    }

    @MainActor
    private func textContains(_ expected: String, in element: XCUIElement) -> Bool {
        element.label.contains(expected) || (element.value as? String)?.contains(expected) == true
    }

    @MainActor
    private func attach(_ element: XCUIElement, as name: String) {
        let attachment = XCTAttachment(screenshot: element.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func terminateIfRunning(_ app: XCUIApplication) {
        if app.state != .notRunning {
            app.terminate()
        }
    }

    private func writePNG(
        to url: URL,
        primary: (CGFloat, CGFloat, CGFloat),
        accent: (CGFloat, CGFloat, CGFloat)
    ) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 320, height: 240, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: primary.0, green: primary.1, blue: primary.2, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
        context.setFillColor(red: accent.0, green: accent.1, blue: accent.2, alpha: 1)
        context.fill(CGRect(x: 90, y: 60, width: 140, height: 120))
        let image = try XCTUnwrap(context.makeImage())
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
    }
}
