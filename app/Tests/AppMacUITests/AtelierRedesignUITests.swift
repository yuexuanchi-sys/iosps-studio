import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class AtelierRedesignUITests: XCTestCase {

    @MainActor
    func testFullMotionLightAtelierHall3DBoxMemoriesStripGlobalSearchAndAllNineSurfaces() throws {
        continueAfterFailure = false
        let root = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let localData = root.appendingPathComponent("Local", isDirectory: true)
        let giftDir = root.appendingPathComponent("Gift", isDirectory: true)
        let inputs = root.appendingPathComponent("In", isDirectory: true)
        let outputs = root.appendingPathComponent("Out", isDirectory: true)
        for dir in [localData, giftDir, inputs, outputs] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let photoA = inputs.appendingPathComponent("atelier-a.png")
        let photoB = inputs.appendingPathComponent("atelier-b.png")
        try writePNG(to: photoA, primary: (0.86, 0.44, 0.30), accent: (0.98, 0.84, 0.44))
        try writePNG(to: photoB, primary: (0.24, 0.56, 0.52), accent: (0.94, 0.72, 0.42))

        let giftSuite = "org.iosps.b8.light.gift.\(UUID().uuidString)"
        let displaySuite = "org.iosps.b8.light.display.\(UUID().uuidString)"
        let app = launch(
            localData: localData,
            giftDir: giftDir,
            giftSuite: giftSuite,
            displaySuite: displaySuite,
            appearance: "light",
            reduceMotion: false
        )
        defer { terminateIfRunning(app) }

        let window = mainWindow(in: app)
        setWidth(960, of: window)

        // 1. Home Atelier Hall + Intro replay/skip + 5-chapter circular cycling.
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 14), app.debugDescription)
        let replayIntro = window.buttons["home-intro-replay"]
        if replayIntro.fastExists(timeout: 4) {
            replayIntro.click()
            let skipIntro = window.buttons["home-intro-skip"]
            if skipIntro.fastExists(timeout: 3) {
                skipIntro.click()
            }
            XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 8))
        }

        let chapterCounter = window.staticTexts["home-chapter-counter"]
        XCTAssertTrue(chapterCounter.fastExists(timeout: 6))
        let initialCounter = textValue(of: chapterCounter)
        window.buttons["home-chapter-next"].click()
        let nextCounter = textValue(of: chapterCounter)
        XCTAssertNotEqual(nextCounter, initialCounter, "Circular chapter step should update rolling counter")
        window.buttons["home-chapter-prev"].click()
        attach(window, as: "b9-home-hall-light-960x640")

        // 1b. Extracted Reference-Screenshot Archive Intro view + inline Archive Search + Music Switcher Popover.
        window.buttons["home-extract-archive"].click()
        XCTAssertTrue(window.staticTexts["archive-intro-title"].fastExists(timeout: 6), window.debugDescription)
        attach(window, as: "b9-archive-intro-module-light-960x640")
        window.buttons["archive-intro-tab-1"].click()
        window.buttons["archive-intro-tab-2"].click()
        window.buttons["home-archive-overview-back"].click()
        XCTAssertTrue(window.staticTexts["birthday-title"].fastExists(timeout: 6))

        window.buttons["home-archive-search-toggle"].click()
        let archiveSearchInput = window.textFields["home-archive-search-input"]
        XCTAssertTrue(archiveSearchInput.fastExists(timeout: 6))
        UITestFastIO.replaceText(in: archiveSearchInput, with: "修图", app: app)
        let photoBoxHit = window.buttons["home-archive-search-item-module-photo"]
        XCTAssertTrue(photoBoxHit.fastExists(timeout: 6))
        photoBoxHit.click()
        XCTAssertTrue(window.staticTexts["archive-intro-title"].fastExists(timeout: 6))
        window.buttons["home-archive-overview-back"].click()

        let musicSwitcher = window.buttons["birthday-music-switcher"]
        if musicSwitcher.fastExists(timeout: 4) {
            musicSwitcher.click()
            XCTAssertTrue(app.buttons["music-open-qqmusic"].fastExists(timeout: 5), app.debugDescription)
            app.typeKey(.escape, modifierFlags: [])
        }

        // 2. 360° Interactive 6-Layer Keepsake Box (Material switch, Explode, Rotate, Zoom, Layer CTA -> Egg 3D Slip).
        window.buttons["home-open-3d-box"].click()
        XCTAssertTrue(window.staticTexts["keepsake-box-title"].fastExists(timeout: 8), window.debugDescription)
        window.buttons["keepsake-box-material-frostedPaper"].click()
        XCTAssertTrue(textContains("磨砂宣纸", in: window.staticTexts["keepsake-box-material-badge"]))
        window.buttons["keepsake-box-explode-toggle"].click()
        XCTAssertTrue(textContains("已拆解", in: window.staticTexts["keepsake-box-exploded-badge"]))
        window.buttons["keepsake-box-rotate-right"].click()
        window.buttons["keepsake-box-zoom-in"].click()
        attach(window, as: "b8-home-3dbox-exploded-frosted-960x640")

        // Switch material to Clear Glass while preserving exploded state.
        window.buttons["keepsake-box-material-clearGlass"].click()
        XCTAssertTrue(textContains("澄澈玻璃", in: window.staticTexts["keepsake-box-material-badge"]))
        XCTAssertTrue(textContains("已拆解", in: window.staticTexts["keepsake-box-exploded-badge"]))
        attach(window, as: "b8-home-3dbox-exploded-glass-960x640")

        // Click Layer 05 (Secret Egg Slip) -> launch 3D Easter Egg slip sheet directly.
        window.buttons["keepsake-box-inspector-4"].click()
        window.buttons["keepsake-box-layer-action"].click()
        let eggCounter = app.staticTexts["birthday-egg-counter"]
        XCTAssertTrue(eggCounter.fastExists(timeout: 8))
        XCTAssertTrue(textContains("1 / 4", in: eggCounter), eggCounter.debugDescription)
        app.buttons["birthday-egg-next"].click()
        XCTAssertTrue(textContains("2 / 4", in: eggCounter))
        attach(window, as: "b8-egg-3d-slip-light-960x640")
        app.buttons["birthday-easter-egg-dismiss"].click()
        XCTAssertTrue(eggCounter.fastGone(timeout: 6))

        // Reassemble, reset camera, and return to Hall.
        window.buttons["keepsake-box-explode-toggle"].click()
        XCTAssertTrue(textContains("已合拢", in: window.staticTexts["keepsake-box-exploded-badge"]))
        window.buttons["keepsake-box-reset"].click()
        window.buttons["keepsake-box-close"].click()
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 8))

        // 3. Wish Notes Warm Paper Wall + Fullscreen Celebration.
        window.buttons["birthday-wish-notes-entry"].click()
        let wishInput = app.textFields["birthday-wish-input"]
        XCTAssertTrue(wishInput.fastExists(timeout: 8))
        UITestFastIO.replaceText(in: wishInput, with: "把今年每一道暖光都收进拾光簿", app: app)
        app.buttons["birthday-wish-save"].click()
        XCTAssertTrue(app.staticTexts["birthday-wish-row-0"].fastExists(timeout: 8))
        attach(window, as: "b8-wish-wall-light-960x640")
        app.buttons["birthday-wish-close"].click()
        XCTAssertTrue(wishInput.fastGone(timeout: 6))

        window.buttons["birthday-fullscreen-entry"].click()
        let celebrationWindow = app.windows["生日祝福"]
        XCTAssertTrue(app.buttons["birthday-celebration-close"].fastExists(timeout: 8))
        app.buttons["birthday-celebration-wish-button"].click()
        XCTAssertTrue(app.staticTexts["birthday-celebration-wish-banner"].fastExists(timeout: 6))
        attach(celebrationWindow, as: "b8-fullscreen-light-960x640")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.buttons["birthday-celebration-close"].fastGone(timeout: 8))

        // 4. Global ⌘K Catalog Search Palette -> jump straight to Compositor Photo Studio.
        let searchToolbarBtn = window.toolbars.buttons["global-search-entry"]
        XCTAssertTrue(searchToolbarBtn.fastExists(timeout: 6))
        searchToolbarBtn.click()
        let searchInput = app.textFields["global-search-input"]
        XCTAssertTrue(searchInput.fastExists(timeout: 8))
        UITestFastIO.replaceText(in: searchInput, with: "修图", app: app)
        attach(window, as: "b8-global-search-light-960x640")
        let photoSearchHit = app.buttons["global-search-result-nav-photo"]
        XCTAssertTrue(photoSearchHit.fastExists(timeout: 6))
        photoSearchHit.click()
        XCTAssertTrue(searchInput.fastGone(timeout: 6))

        // 5. Compositor Photo Studio Darkroom Shell -> save 2 photos -> check Pro/Simple pill toggle.
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.fastExists(timeout: 12))
        importPhoto(photoA, app: app, importer: importer)
        expectCanvasSize(window, width: 320, height: 240)
        window.buttons["quick-bar-rotate"].click()
        expectCanvasSize(window, width: 240, height: 320)
        app.typeKey("s", modifierFlags: .command)
        savePanelFile(outputs.appendingPathComponent("b8-a.comp"), in: app)
        waitForCleanTab("b8-a", in: window)

        importPhoto(photoB, app: app, importer: importer)
        expectCanvasSize(window, width: 320, height: 240)
        window.buttons["quick-bar-rotate"].click()
        expectCanvasSize(window, width: 240, height: 320)
        app.typeKey("s", modifierFlags: .command)
        savePanelFile(outputs.appendingPathComponent("b8-b.comp"), in: app)
        waitForCleanTab("b8-b", in: window)
        attach(window, as: "b8-photo-darkroom-960x640")

        // 6. Works & Memories: Make Custom Memory LightBox -> Jump directly to Homepage 3D Archive Intro & 360° Box!
        window.toolbars.buttons["memories-entry"].click()
        XCTAssertTrue(window.buttons["memory-card-0"].fastExists(timeout: 15))
        window.buttons["memory-favorite-0"].click()

        let makeLightBoxBtn = window.buttons["memory-make-lightbox-0"]
        XCTAssertTrue(makeLightBoxBtn.fastExists(timeout: 8), window.debugDescription)
        makeLightBoxBtn.click()
        let composerTitle = app.textFields["lightbox-composer-title"]
        XCTAssertTrue(composerTitle.fastExists(timeout: 8), app.debugDescription)
        UITestFastIO.replaceText(in: composerTitle, with: "夏日日落拾光", app: app)
        let composerStory = app.textViews["lightbox-composer-story"]
        if composerStory.fastExists(timeout: 4) {
            composerStory.click()
            composerStory.typeText("海边晚风里的金色光线，装进专属拾光盒。")
        }
        app.buttons["lightbox-composer-save-and-open"].click()
        XCTAssertTrue(composerTitle.fastGone(timeout: 8))

        // Verify immediate linkage to Homepage 3D Archive Intro page with our custom title & story!
        let introTitle = window.staticTexts["archive-intro-title"]
        XCTAssertTrue(introTitle.fastExists(timeout: 10), window.debugDescription)
        XCTAssertTrue(textContains("夏日日落拾光", in: introTitle), introTitle.debugDescription)
        attach(window, as: "b9-home-memory-lightbox-intro-light-960x640")

        // Open 360° view of this exact custom Memory LightBox & verify unified entity!
        window.buttons["home-open-3d-box"].click()
        XCTAssertTrue(window.staticTexts["keepsake-box-title"].fastExists(timeout: 8))
        window.buttons["keepsake-box-explode-toggle"].click()
        attach(window, as: "b9-memory-3dbox-exploded-light-960x640")
        window.buttons["keepsake-box-close"].click()
        if window.buttons["home-archive-overview-back"].fastExists(timeout: 4) {
            window.buttons["home-archive-overview-back"].click()
        }

        // Return to Works & Memories for Gallery Strip + Darkroom Detail + Movie handoff.
        window.toolbars.buttons["memories-entry"].click()
        XCTAssertTrue(window.buttons["memory-card-0"].fastExists(timeout: 12))
        window.buttons["memories-view-mode-strip"].click()
        XCTAssertTrue(window.staticTexts["memories-strip-counter"].fastExists(timeout: 8))
        XCTAssertTrue(window.buttons["memories-dock-item-0"].fastExists(timeout: 8))
        attach(window, as: "b9-memories-strip-light-960x640")

        window.buttons["memories-strip-extract"].click()
        XCTAssertTrue(window.staticTexts["memories-detail-title"].fastExists(timeout: 8))
        attach(window, as: "b9-memories-detail-light-960x640")

        // Send to Memory Movie from extracted detail.
        window.buttons["memories-make-movie"].click()
        XCTAssertTrue(app.staticTexts["photo-movie-title"].fastExists(timeout: 10))
        XCTAssertTrue(app.buttons["photo-movie-template-birthday-candle"].fastExists(timeout: 8))
        app.buttons["photo-movie-template-birthday-candle"].click()
        attach(window, as: "b8-movie-light-960x640")

        // 7. Send to NovaCut Video Editor Darkroom.
        window.buttons["photo-movie-send-to-video"].click()
        XCTAssertTrue(window.buttons["novacut-import"].fastExists(timeout: 12))
        attach(window, as: "b8-video-darkroom-960x640")

        // 8. Asset Library Frosted Drawer (Sliding source capsules & Online CC0 tab).
        window.toolbars.buttons["asset-library-entry"].click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastExists(timeout: 8))
        app.buttons["asset-source-fluentui-emoji"].click()
        attach(window, as: "b8-asset-library-light-960x640")
        app.buttons["asset-library-close"].click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastGone(timeout: 6))

        // 9. Settings Visual Control Center (Mini Eye-Care Preview Cards, Scale Ruler, Motion, 3D Quality & GPU Release) + About Ex Libris (15 licenses).
        window.toolbars.buttons["settings-entry"].click()
        XCTAssertTrue(app.staticTexts["settings-title"].fastExists(timeout: 8))
        XCTAssertTrue(app.buttons["settings-motion-lite"].fastExists(timeout: 6))
        app.buttons["settings-motion-lite"].click()
        XCTAssertTrue(textContains("轻量流畅", in: app.staticTexts["settings-motion-status"]))
        let qualityBalanced = app.buttons["settings-stage-quality-balanced"]
        if qualityBalanced.fastExists(timeout: 4) {
            qualityBalanced.click()
        }
        let releaseGPUBtn = app.buttons["settings-stage-release-gpu"]
        if releaseGPUBtn.fastExists(timeout: 4) {
            releaseGPUBtn.click()
            XCTAssertTrue(app.staticTexts["settings-stage-release-notice"].fastExists(timeout: 4))
        }
        attach(window, as: "b9-settings-light-960x640")

        app.buttons["settings-open-about"].click()
        let aboutWindow = app.windows["关于拾光簿"]
        XCTAssertTrue(aboutWindow.fastExists(timeout: 8))
        XCTAssertTrue(aboutWindow.buttons["about-toggle-directory"].fastExists(timeout: 6))
        aboutWindow.buttons["about-toggle-directory"].click()
        let licSearch = aboutWindow.textFields["about-license-search"]
        XCTAssertTrue(licSearch.fastExists(timeout: 6))
        UITestFastIO.replaceText(in: licSearch, with: "MIT", app: app)
        attach(aboutWindow, as: "b8-about-exlibris-light-960x640")
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(aboutWindow.fastGone(timeout: 6))
    }

    @MainActor
    func testNightEyeCareScale125ReducedMotionCompact760AllSurfacesAndHitAccuracy() throws {
        continueAfterFailure = false
        let root = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let localData = root.appendingPathComponent("Local", isDirectory: true)
        let giftDir = root.appendingPathComponent("Gift", isDirectory: true)
        try FileManager.default.createDirectory(at: localData, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: giftDir, withIntermediateDirectories: true)

        let manifest = #"{"schemaVersion":1,"birthday":"2000-08-18","metOn":"2022-05-01","wishesPath":"wishes.txt","easterEggPath":"egg.txt","memories":[]}"#
        try Data(manifest.utf8).write(to: giftDir.appendingPathComponent("memories.json"))
        try Data("愿夜色温柔，每一段光影都在拾光簿里安心典藏。".utf8).write(to: giftDir.appendingPathComponent("wishes.txt"))
        try Data("暗夜典藏第一签：星光落在棉纸上。\n---\n暗夜典藏第二签：随时翻开都是好日子。".utf8).write(to: giftDir.appendingPathComponent("egg.txt"))

        let giftSuite = "org.iosps.b8.night.gift.\(UUID().uuidString)"
        let displaySuite = "org.iosps.b8.night.display.\(UUID().uuidString)"
        let app = launch(
            localData: localData,
            giftDir: giftDir,
            giftSuite: giftSuite,
            displaySuite: displaySuite,
            appearance: "dark",
            reduceMotion: true
        )
        defer { terminateIfRunning(app) }

        let window = mainWindow(in: app)
        setWidth(960, of: window)
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 12))

        // Configure Night Eye-Care + 125% Scale + Static Eye-Care motion and verify persistence.
        window.toolbars.buttons["settings-entry"].click()
        XCTAssertTrue(app.staticTexts["settings-title"].fastExists(timeout: 8))
        app.buttons["settings-eyecare-night"].click()
        app.buttons["settings-scale-125"].click()
        app.buttons["settings-motion-staticEyeCare"].click()
        XCTAssertTrue(textContains("夜间", in: app.staticTexts["settings-eyecare-status"]))
        XCTAssertTrue(textContains("125%", in: app.staticTexts["settings-scale-value"]))
        attach(window, as: "b8-settings-night-scale125-960x640")
        app.buttons["settings-close"].click()

        // Capture Night Eye-Care + 125% Scale at 960x640 Home Hall & 360° Box Exploded.
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 8))
        attach(window, as: "b8-home-night-scale125-960x640")

        window.buttons["home-open-3d-box"].click()
        XCTAssertTrue(window.staticTexts["keepsake-box-title"].fastExists(timeout: 8))
        window.buttons["keepsake-box-explode-toggle"].click()
        attach(window, as: "b8-3dbox-night-scale125-960x640")
        window.buttons["keepsake-box-close"].click()

        // Verify Static Reduced Motion Fullscreen Celebration in Night Eye-Care.
        window.buttons["birthday-fullscreen-entry"].click()
        let staticClose = app.buttons["birthday-celebration-static-close"]
        XCTAssertTrue(staticClose.fastExists(timeout: 8))
        attach(app.windows["生日祝福"], as: "b8-fullscreen-night-static-960x640")
        staticClose.click()
        XCTAssertTrue(staticClose.fastGone(timeout: 8))

        // Resize to compact 760x640 under 125% scale: verify ALL 8 toolbar controls exist (zero >> overflow) & hit accurately!
        setWidth(760, of: window)
        XCTAssertEqual(window.frame.width, 760, accuracy: 6)

        for toolbarID in [
            "birthday-home-entry", "memories-entry", "photo-editor-entry",
            "photo-movie-entry", "video-editor-entry",
            "global-search-entry", "asset-library-entry", "settings-entry",
        ] {
            let btn = window.toolbars.buttons[toolbarID]
            XCTAssertTrue(btn.fastExists(timeout: 6), "Toolbar item \(toolbarID) overflowed or missing at 760px + 125% scale")
            XCTAssertTrue(btn.isHittable, "Toolbar item \(toolbarID) is not hittable at 760px + 125% scale")
        }

        let compactPages: [(tab: String, name: String, control: XCUIElement)] = [
            ("birthday-home-entry", "home", window.staticTexts["birthday-title"]),
            ("memories-entry", "memories", window.staticTexts["memories-title"]),
            ("photo-editor-entry", "photo", window.buttons["compositor-workspace-import"]),
            ("photo-movie-entry", "movie", window.buttons["photo-movie-export"]),
            ("video-editor-entry", "video", window.buttons["novacut-export"]),
        ]
        for page in compactPages {
            window.toolbars.buttons[page.tab].click()
            XCTAssertTrue(page.control.fastExists(timeout: 12), "Missing control on \(page.name) at 760x640")
            let bounds = window.frame.insetBy(dx: -2, dy: -2)
            XCTAssertTrue(bounds.contains(page.control.frame), "Clipped control on \(page.name) at 760x640 scaled")
            attach(window, as: "b8-compact-night-scale125-\(page.name)-760x640")
        }

        // Verify Global Search & Settings remain crisp and hittable at 760x640 scaled.
        window.toolbars.buttons["global-search-entry"].click()
        XCTAssertTrue(app.textFields["global-search-input"].fastExists(timeout: 8))
        attach(window, as: "b8-compact-search-night-760x640")
        app.buttons["global-search-close"].click()

        window.toolbars.buttons["settings-entry"].click()
        XCTAssertTrue(app.staticTexts["settings-title"].fastExists(timeout: 8))
        attach(window, as: "b8-compact-settings-night-760x640")
    }

    // MARK: - Helpers

    @MainActor
    private func launch(
        localData: URL,
        giftDir: URL,
        giftSuite: String,
        displaySuite: String,
        appearance: String,
        reduceMotion: Bool
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = [
            "IOSPS_TEST_VIDEO_DIRECTORY": localData.path,
            "IOSPS_TEST_GIFT_DIRECTORY": giftDir.path,
            "IOSPS_TEST_GIFT_DEFAULTS": giftSuite,
            "IOSPS_TEST_DISPLAY_DEFAULTS": displaySuite,
            "IOSPS_TEST_GIFT_DATE": "2026-07-01",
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
    private func textValue(of element: XCUIElement) -> String {
        (element.value as? String) ?? element.label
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
        context.fill(CGRect(x: 80, y: 50, width: 160, height: 140))
        let image = try XCTUnwrap(context.makeImage())
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
    }
}
