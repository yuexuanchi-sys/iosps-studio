import AppKit
import AVFoundation
import CoreAudioTypes
import CoreGraphics
import CoreMedia
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

final class StudioExtensionsUITests: XCTestCase {

    @MainActor
    func testAssetLibraryTemplatesEyeCareScalingPersistenceAndCompactLayouts() throws {
        continueAfterFailure = false
        let root = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let localData = root.appendingPathComponent("Local", isDirectory: true)
        let giftDir = root.appendingPathComponent("EmptyGift", isDirectory: true)
        let inputs = root.appendingPathComponent("In", isDirectory: true)
        for dir in [localData, giftDir, inputs] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let photoURL = inputs.appendingPathComponent("studio-sample.png")
        try writePNG(to: photoURL, primary: (0.86, 0.44, 0.30), accent: (0.28, 0.56, 0.78))

        let giftSuite = "org.iosps.b7.gift.\(UUID().uuidString)"
        let displaySuite = "org.iosps.b7.display.\(UUID().uuidString)"
        let app = launch(
            localData: localData,
            giftDir: giftDir,
            giftSuite: giftSuite,
            displaySuite: displaySuite,
            date: "2026-07-01"
        )
        defer { terminateIfRunning(app) }

        let window = mainWindow(in: app)
        setWidth(960, of: window)
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 12))
        XCTAssertTrue(window.toolbars.buttons["asset-library-entry"].fastExists(timeout: 6))
        XCTAssertTrue(window.toolbars.buttons["settings-entry"].fastExists(timeout: 6))

        // 1. Eye-Care Day & Night immediate switching + Global UI Scale 125%.
        window.toolbars.buttons["settings-entry"].click()
        XCTAssertTrue(app.staticTexts["settings-title"].fastExists(timeout: 8))

        let dayBtn = app.buttons["settings-eyecare-day"]
        XCTAssertTrue(dayBtn.fastExists(timeout: 6))
        dayBtn.click()
        let eyeStatus = app.staticTexts["settings-eyecare-status"]
        XCTAssertTrue(eyeStatus.fastExists(timeout: 6))
        XCTAssertTrue(textContains("日间", in: eyeStatus), eyeStatus.debugDescription)
        attach(window, as: "b7-settings-day-960x640")

        app.buttons["settings-eyecare-night"].click()
        XCTAssertTrue(textContains("夜间", in: eyeStatus), eyeStatus.debugDescription)
        attach(window, as: "b7-settings-night-960x640")

        app.buttons["settings-scale-125"].click()
        let scaleValue = app.staticTexts["settings-scale-value"]
        XCTAssertTrue(scaleValue.fastExists(timeout: 6))
        XCTAssertTrue(textContains("125%", in: scaleValue), scaleValue.debugDescription)

        // Verify Night Eye-Care + 125% scale across all 5 main pages + Settings at 960x640 and 760x640.
        app.buttons["settings-close"].click()
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 8))
        attach(window, as: "b7-home-night-scale125-960x640")

        setWidth(760, of: window)
        XCTAssertEqual(window.frame.width, 760, accuracy: 6)
        verifyCompactScaledPages(window, prefix: "b7-night-scale125")

        // Verify Settings page at 760x640 under 125% scale & switch to Day Eye-Care before restart.
        window.toolbars.buttons["settings-entry"].click()
        XCTAssertTrue(app.staticTexts["settings-title"].fastExists(timeout: 8))
        attach(window, as: "b7-settings-night-scale125-760x640")
        app.buttons["settings-eyecare-day"].click()
        XCTAssertTrue(textContains("日间", in: app.staticTexts["settings-eyecare-status"]))

        // 2. Restart persistence check for Eye-Care (Day) & Global UI Scale (125%) + Reset 100%.
        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 12))
        app.launch()
        let relaunched = mainWindow(in: app)
        setWidth(960, of: relaunched)
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 12))
        attach(relaunched, as: "b7-home-day-scale125-960x640")

        relaunched.toolbars.buttons["settings-entry"].click()
        XCTAssertTrue(app.staticTexts["settings-title"].fastExists(timeout: 8))
        XCTAssertTrue(textContains("日间", in: app.staticTexts["settings-eyecare-status"]))
        XCTAssertTrue(textContains("125%", in: app.staticTexts["settings-scale-value"]))

        // Reset scale back to 100%.
        app.buttons["settings-scale-reset"].click()
        XCTAssertTrue(textContains("100%", in: app.staticTexts["settings-scale-value"]))
        app.buttons["settings-close"].click()
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 8))
        attach(relaunched, as: "b7-home-day-960x640")

        setWidth(760, of: relaunched)
        XCTAssertEqual(relaunched.frame.width, 760, accuracy: 6)
        attach(relaunched, as: "b7-home-day-760x640")
        setWidth(960, of: relaunched)

        // 3. Asset Library workflow across Photo, Movie, and Video + Save-as-Template persistence across restart.
        relaunched.toolbars.buttons["photo-editor-entry"].click()
        let importer = relaunched.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.fastExists(timeout: 12))
        importPhoto(photoURL, app: app, importer: importer)
        expectCanvasSize(relaunched, width: 320, height: 240)

        // Open Asset Library from Photo Editor quick bar -> check Online CC0 source UI (zero auto network) -> switch to Fluent 3D source -> apply sticker.
        let photoAssetBtn = relaunched.buttons["quick-bar-asset-library"]
        XCTAssertTrue(photoAssetBtn.fastExists(timeout: 8))
        photoAssetBtn.click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastExists(timeout: 8))
        app.buttons["asset-source-online-openverse-cc0"].click()
        XCTAssertTrue(app.staticTexts["asset-online-privacy-notice"].fastExists(timeout: 6))
        XCTAssertTrue(app.textFields["asset-online-search-input"].fastExists(timeout: 6))
        XCTAssertTrue(app.buttons["asset-online-search-submit"].fastExists(timeout: 6))
        app.buttons["asset-source-fluentui-emoji"].click()
        let fluentStickerBtn = app.buttons["asset-apply-sticker-fluent-party-popper"]
        XCTAssertTrue(fluentStickerBtn.fastExists(timeout: 8))
        attach(relaunched, as: "b7-asset-library-fluent-960x640")
        fluentStickerBtn.click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastGone(timeout: 8))

        // Open Asset Library again -> LUT category -> GTG CC0 source -> apply GTG LUT to Photo.
        relaunched.toolbars.buttons["asset-library-entry"].click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastExists(timeout: 8))
        app.buttons["asset-category-luts"].click()
        app.buttons["asset-source-gtg-color-grading"].click()
        let gtgLUTBtn = app.buttons["asset-apply-lut-gtg-color-science"]
        XCTAssertTrue(gtgLUTBtn.fastExists(timeout: 8))
        attach(relaunched, as: "b7-asset-library-gtg-lut-960x640")
        gtgLUTBtn.click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastGone(timeout: 8))

        // Save current Photo work as custom template.
        relaunched.buttons["quick-bar-save-template"].click()
        let nameField = app.textFields["quick-save-template-name"]
        XCTAssertTrue(nameField.fastExists(timeout: 8))
        UITestFastIO.replaceText(in: nameField, with: "B7自定修图模板", app: app)
        app.buttons["quick-save-template-confirm"].click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastExists(timeout: 10))
        app.buttons["asset-library-close"].click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastGone(timeout: 8))

        // Save current Memory Movie template from Movie workflow.
        relaunched.toolbars.buttons["photo-movie-entry"].click()
        XCTAssertTrue(app.staticTexts["photo-movie-title"].fastExists(timeout: 10))
        relaunched.buttons["photo-movie-save-template"].click()
        XCTAssertTrue(app.textFields["quick-save-template-name"].fastExists(timeout: 8))
        UITestFastIO.replaceText(in: app.textFields["quick-save-template-name"], with: "B7自定短片模板", app: app)
        app.buttons["quick-save-template-confirm"].click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastExists(timeout: 10))
        app.buttons["asset-library-close"].click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastGone(timeout: 8))

        // Save current Video Editor template from NovaCut workflow.
        relaunched.toolbars.buttons["video-editor-entry"].click()
        XCTAssertTrue(relaunched.buttons["novacut-save-template"].fastExists(timeout: 12))
        relaunched.buttons["novacut-save-template"].click()
        XCTAssertTrue(app.textFields["quick-save-template-name"].fastExists(timeout: 8))
        UITestFastIO.replaceText(in: app.textFields["quick-save-template-name"], with: "B7自定剪辑模板", app: app)
        app.buttons["quick-save-template-confirm"].click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastExists(timeout: 10))
        app.buttons["asset-library-close"].click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastGone(timeout: 8))

        // Restart app -> verify all 3 saved templates persisted & apply saved Photo template to a fresh project.
        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 12))
        app.launch()
        let restartedForTemplates = mainWindow(in: app)
        XCTAssertTrue(restartedForTemplates.toolbars.buttons["asset-library-entry"].fastExists(timeout: 12))
        restartedForTemplates.toolbars.buttons["asset-library-entry"].click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastExists(timeout: 8))
        app.buttons["asset-source-user-imported"].click()

        app.buttons["asset-category-movieTemplates"].click()
        XCTAssertTrue(staticTextMatching("B7自定短片模板", in: app).fastExists(timeout: 8), app.debugDescription)

        app.buttons["asset-category-videoTemplates"].click()
        XCTAssertTrue(staticTextMatching("B7自定剪辑模板", in: app).fastExists(timeout: 8), app.debugDescription)

        app.buttons["asset-category-photoTemplates"].click()
        XCTAssertTrue(staticTextMatching("B7自定修图模板", in: app).fastExists(timeout: 8), app.debugDescription)
        let applyPhotoTpl = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "asset-apply-photo-tpl-user-photo-tpl-")).firstMatch
        XCTAssertTrue(applyPhotoTpl.fastExists(timeout: 8), app.debugDescription)
        applyPhotoTpl.click()
        XCTAssertTrue(app.staticTexts["asset-library-title"].fastGone(timeout: 8))
        XCTAssertTrue(restartedForTemplates.buttons["compositor-workspace-import"].fastExists(timeout: 12))
    }

    @MainActor
    func testSyntheticT0104ImportReloadRestartAndAudioFallback() async throws {
        continueAfterFailure = false
        let root = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let localData = root.appendingPathComponent("Local", isDirectory: true)
        let appGiftDir = root.appendingPathComponent("AppGift", isDirectory: true)
        let syntheticParent = root.appendingPathComponent("SyntheticBundle", isDirectory: true)
        let syntheticPrivate = syntheticParent.appendingPathComponent("content-private", isDirectory: true)
        let syntheticAudioDir = syntheticPrivate.appendingPathComponent("audio", isDirectory: true)
        let brokenAudioFolder = root.appendingPathComponent("BrokenAudioGift", isDirectory: true)
        let brokenAudioSubdir = brokenAudioFolder.appendingPathComponent("audio", isDirectory: true)

        for dir in [localData, appGiftDir, syntheticAudioDir, brokenAudioSubdir] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let syntheticVoiceURL = syntheticAudioDir.appendingPathComponent("synthetic-voice.m4a")
        try await Self.writeSyntheticM4A(to: syntheticVoiceURL)

        try Data("合成验收祝福：愿新的一岁平安喜乐，岁岁常明。".utf8)
            .write(to: syntheticPrivate.appendingPathComponent("wishes.txt"))
        try Data("合成彩蛋第一签：愿你每天都有好心情。\n---\n合成彩蛋第二签：一起拍下更多好照片。\n---\n合成彩蛋第三签：随时打开拾光簿重温。".utf8)
            .write(to: syntheticPrivate.appendingPathComponent("easter-egg.txt"))
        try Data(#"{"schemaVersion":1,"birthday":"2001-05-20","metOn":"2024-03-10","wishesPath":"wishes.txt","easterEggPath":"easter-egg.txt","audioPath":"audio/synthetic-voice.m4a","memories":[]}"#.utf8)
            .write(to: syntheticPrivate.appendingPathComponent("memories.json"))

        try Data("corrupt-audio-payload".utf8).write(to: brokenAudioSubdir.appendingPathComponent("broken.m4a"))
        try Data("合成回退祝福：音频损坏时仍正常显示专属文案。".utf8)
            .write(to: brokenAudioFolder.appendingPathComponent("wishes.txt"))
        try Data("回退彩蛋一\n---\n回退彩蛋二".utf8)
            .write(to: brokenAudioFolder.appendingPathComponent("easter-egg.txt"))
        try Data(#"{"schemaVersion":1,"birthday":"2001-05-20","wishesPath":"wishes.txt","easterEggPath":"easter-egg.txt","audioPath":"audio/broken.m4a","memories":[]}"#.utf8)
            .write(to: brokenAudioFolder.appendingPathComponent("memories.json"))

        let giftSuite = "org.iosps.b7.t0104.gift.\(UUID().uuidString)"
        let displaySuite = "org.iosps.b7.t0104.display.\(UUID().uuidString)"

        // 1. Launch with empty local gift dir -> verify default home -> import synthetic parent folder in Settings.
        let app = launch(
            localData: localData,
            giftDir: appGiftDir,
            giftSuite: giftSuite,
            displaySuite: displaySuite,
            date: "2026-05-20",
            extraEnv: [
                "IOSPS_TEST_APPEARANCE": "light",
                "IOSPS_TEST_GIFT_IMPORT_SOURCE": syntheticParent.path,
            ]
        )
        defer { terminateIfRunning(app) }

        let window = mainWindow(in: app)
        setWidth(960, of: window)
        XCTAssertTrue(app.staticTexts["birthday-title"].fastExists(timeout: 12))

        window.toolbars.buttons["settings-entry"].click()
        let giftStatus = app.staticTexts["settings-gift-status"]
        XCTAssertTrue(giftStatus.fastExists(timeout: 8))
        XCTAssertTrue(textContains("默认通用示例", in: giftStatus), giftStatus.debugDescription)

        app.buttons["settings-gift-import-folder"].click()
        let importNotice = app.staticTexts["settings-gift-import-notice"]
        XCTAssertTrue(importNotice.fastExists(timeout: 8))
        XCTAssertTrue(textContains("已导入并生效", in: importNotice), importNotice.debugDescription)
        XCTAssertTrue(textContains("本机专属素材", in: giftStatus), giftStatus.debugDescription)
        XCTAssertTrue(textContains("3 签悄悄话", in: giftStatus), giftStatus.debugDescription)
        XCTAssertTrue(textContains("专属语音", in: giftStatus), giftStatus.debugDescription)

        app.buttons["settings-close"].click()
        let wishes = app.staticTexts["birthday-wishes"]
        XCTAssertTrue(wishes.fastExists(timeout: 8))
        XCTAssertTrue(textContains("合成验收祝福", in: wishes), wishes.debugDescription)
        XCTAssertTrue(window.buttons["birthday-audio-play-pause"].fastExists(timeout: 8))
        let audioSource = window.staticTexts["birthday-audio-source"]
        XCTAssertTrue(audioSource.fastExists(timeout: 8))
        XCTAssertTrue(textContains("专属语音", in: audioSource), audioSource.debugDescription)
        attach(window, as: "b7-t0104-synthetic-home-960x640")

        // Verify 3-slip synthetic Easter Egg.
        app.typeKey("e", modifierFlags: [.command, .shift])
        let counter = app.staticTexts["birthday-egg-counter"]
        let eggMsg = app.staticTexts["birthday-easter-egg-message"]
        XCTAssertTrue(counter.fastExists(timeout: 6))
        XCTAssertTrue(textContains("1 / 3", in: counter), counter.debugDescription)
        XCTAssertTrue(textContains("合成彩蛋第一签", in: eggMsg), eggMsg.debugDescription)
        attach(window, as: "b7-t0104-synthetic-egg-960x640")
        app.buttons["birthday-egg-next"].click()
        XCTAssertTrue(textContains("2 / 3", in: counter))
        XCTAssertTrue(textContains("合成彩蛋第二签", in: eggMsg))
        app.buttons["birthday-egg-next"].click()
        XCTAssertTrue(textContains("3 / 3", in: counter))
        XCTAssertTrue(textContains("合成彩蛋第三签", in: eggMsg))
        app.buttons["birthday-easter-egg-dismiss"].click()
        XCTAssertTrue(counter.fastGone(timeout: 6))

        // 2. Restart persistence check (no import env var -> reads persisted local Application Support folder).
        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 12))

        let restartedApp = launch(
            localData: localData,
            giftDir: appGiftDir,
            giftSuite: giftSuite,
            displaySuite: displaySuite,
            date: "2026-05-15",
            extraEnv: [
                "IOSPS_TEST_APPEARANCE": "light",
                "IOSPS_TEST_GIFT_IMPORT_SOURCE": brokenAudioFolder.path,
            ]
        )
        defer { terminateIfRunning(restartedApp) }

        let restartedWindow = mainWindow(in: restartedApp)
        setWidth(960, of: restartedWindow)
        let persistedWishes = restartedApp.staticTexts["birthday-wishes"]
        XCTAssertTrue(persistedWishes.fastExists(timeout: 12))
        XCTAssertTrue(textContains("合成验收祝福", in: persistedWishes), persistedWishes.debugDescription)

        // 3. Import corrupt audio gift folder -> verify custom wishes update AND audio gracefully falls back to built-in music box.
        restartedWindow.toolbars.buttons["settings-entry"].click()
        XCTAssertTrue(restartedApp.buttons["settings-gift-import-folder"].fastExists(timeout: 8))
        restartedApp.buttons["settings-gift-import-folder"].click()
        XCTAssertTrue(restartedApp.staticTexts["settings-gift-import-notice"].fastExists(timeout: 8))
        restartedApp.buttons["settings-close"].click()

        let fallbackWishes = restartedApp.staticTexts["birthday-wishes"]
        XCTAssertTrue(fallbackWishes.fastExists(timeout: 8))
        XCTAssertTrue(textContains("合成回退祝福", in: fallbackWishes), fallbackWishes.debugDescription)
        XCTAssertTrue(restartedWindow.buttons["birthday-audio-play-pause"].fastExists(timeout: 8))
        let fallbackAudioSource = restartedWindow.staticTexts["birthday-audio-source"]
        XCTAssertTrue(fallbackAudioSource.fastExists(timeout: 8))
        XCTAssertTrue(textContains("八音盒", in: fallbackAudioSource), fallbackAudioSource.debugDescription)
    }

    // MARK: - Helpers

    @MainActor
    private func verifyCompactScaledPages(_ window: XCUIElement, prefix: String) {
        let pages: [(tab: String, name: String, control: XCUIElement)] = [
            ("birthday-home-entry", "home", window.staticTexts["birthday-title"]),
            ("memories-entry", "memories", window.staticTexts["memories-title"]),
            ("photo-editor-entry", "photo", window.buttons["compositor-workspace-import"]),
            ("photo-movie-entry", "movie", window.buttons["photo-movie-export"]),
            ("video-editor-entry", "video", window.buttons["novacut-export"]),
        ]
        for page in pages {
            let tabButton = window.toolbars.buttons[page.tab]
            XCTAssertTrue(tabButton.fastExists(timeout: 8), "Missing toolbar tab \(page.tab)")
            tabButton.click()
            XCTAssertTrue(page.control.fastExists(timeout: 12), "Missing control on \(page.name):\n\(window.debugDescription)")
            let bounds = window.frame.insetBy(dx: -2, dy: -2)
            XCTAssertTrue(bounds.contains(page.control.frame), "Control clipped on \(page.name) at 760x640 scaled")
            attach(window, as: "\(prefix)-\(page.name)-760x640")
        }
    }

    @MainActor
    private func launch(
        localData: URL,
        giftDir: URL,
        giftSuite: String,
        displaySuite: String,
        date: String,
        extraEnv: [String: String] = [:]
    ) -> XCUIApplication {
        let app = XCUIApplication()
        var env: [String: String] = [
            "IOSPS_TEST_VIDEO_DIRECTORY": localData.path,
            "IOSPS_TEST_GIFT_DIRECTORY": giftDir.path,
            "IOSPS_TEST_GIFT_DEFAULTS": giftSuite,
            "IOSPS_TEST_DISPLAY_DEFAULTS": displaySuite,
            "IOSPS_TEST_GIFT_DATE": date,
            "IOSPS_TEST_GIFT_REDUCE_MOTION": "1",
        ]
        for (k, v) in extraEnv { env[k] = v }
        app.launchEnvironment = env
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
    private func expectCanvasSize(_ window: XCUIElement, width: Int, height: Int) {
        let expected = "\(width) × \(height) 像素"
        let label = window.staticTexts.matching(identifier: "canvasDimensions")
            .matching(NSPredicate(format: "label == %@ OR value == %@", expected, expected)).firstMatch
        XCTAssertTrue(label.fastExists(timeout: 15), "Missing canvas size \(expected):\n\(window.debugDescription)")
    }

    @MainActor
    private func textContains(_ expected: String, in element: XCUIElement) -> Bool {
        element.label.contains(expected) || (element.value as? String)?.contains(expected) == true
    }

    @MainActor
    private func staticTextMatching(_ expected: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", expected, expected)).firstMatch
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

    private static func writeSyntheticM4A(to url: URL) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .m4a)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 64_000,
        ]
        let input = AVAssetWriterInput(mediaType: .audio, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        XCTAssertTrue(writer.canAdd(input))
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)

        let sampleCount = 22_050
        var pcm = [Int16](repeating: 0, count: sampleCount)
        for i in 0..<sampleCount {
            let t = Double(i) / 44_100.0
            pcm[i] = Int16(sin(2.0 * .pi * 523.25 * t) * 8000.0)
        }
        var asbd = AudioStreamBasicDescription(
            mSampleRate: 44_100,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
            mBytesPerPacket: 2,
            mFramesPerPacket: 1,
            mBytesPerFrame: 2,
            mChannelsPerFrame: 1,
            mBitsPerChannel: 16,
            mReserved: 0
        )
        var formatDesc: CMAudioFormatDescription?
        XCTAssertEqual(
            CMAudioFormatDescriptionCreate(
                allocator: kCFAllocatorDefault,
                asbd: &asbd,
                layoutSize: 0,
                layout: nil,
                magicCookieSize: 0,
                magicCookie: nil,
                extensions: nil,
                formatDescriptionOut: &formatDesc
            ),
            noErr
        )
        let byteLength = sampleCount * MemoryLayout<Int16>.size
        var blockBuffer: CMBlockBuffer?
        XCTAssertEqual(
            CMBlockBufferCreateWithMemoryBlock(
                allocator: kCFAllocatorDefault,
                memoryBlock: nil,
                blockLength: byteLength,
                blockAllocator: kCFAllocatorDefault,
                customBlockSource: nil,
                offsetToData: 0,
                dataLength: byteLength,
                flags: 0,
                blockBufferOut: &blockBuffer
            ),
            noErr
        )
        let unwrappedBlock = try XCTUnwrap(blockBuffer)
        try pcm.withUnsafeBytes { raw in
            let base = try XCTUnwrap(raw.baseAddress)
            let status = CMBlockBufferReplaceDataBytes(
                with: base,
                blockBuffer: unwrappedBlock,
                offsetIntoDestination: 0,
                dataLength: byteLength
            )
            XCTAssertEqual(status, noErr)
        }
        var sampleBuffer: CMSampleBuffer?
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 44_100),
            presentationTimeStamp: .zero,
            decodeTimeStamp: .invalid
        )
        XCTAssertEqual(
            CMSampleBufferCreateReady(
                allocator: kCFAllocatorDefault,
                dataBuffer: unwrappedBlock,
                formatDescription: formatDesc,
                sampleCount: sampleCount,
                sampleTimingEntryCount: 1,
                sampleTimingArray: &timing,
                sampleSizeEntryCount: 0,
                sampleSizeArray: nil,
                sampleBufferOut: &sampleBuffer
            ),
            noErr
        )
        let unwrappedSample = try XCTUnwrap(sampleBuffer)
        while !input.isReadyForMoreMediaData {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertTrue(input.append(unwrappedSample))
        input.markAsFinished()
        await writer.finishWriting()
        XCTAssertEqual(writer.status, .completed, writer.error?.localizedDescription ?? "")
    }
}
