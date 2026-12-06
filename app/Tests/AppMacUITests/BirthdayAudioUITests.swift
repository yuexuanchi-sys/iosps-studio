import AudioToolbox
import AVFoundation
import Foundation
import XCTest

final class BirthdayAudioUITests: XCTestCase {
    @MainActor
    func testBuiltInCustomAudioPlaybackAutoStopAndCorruptFallback() throws {
        continueAfterFailure = false
        let root = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let localData = root.appendingPathComponent("Local", isDirectory: true)
        let emptyGift = root.appendingPathComponent("EmptyGift", isDirectory: true)
        let customGift = root.appendingPathComponent("CustomGift", isDirectory: true)
        let customAudioDir = customGift.appendingPathComponent("audio", isDirectory: true)
        let corruptGift = root.appendingPathComponent("CorruptGift", isDirectory: true)
        let corruptAudioDir = corruptGift.appendingPathComponent("audio", isDirectory: true)
        for dir in [localData, emptyGift, customAudioDir, corruptAudioDir] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        // 1. Default built-in music-box scenario (light mode): play, replay, auto-stop on page switch.
        do {
            let app = launch(
                localData: localData,
                giftDir: emptyGift,
                suite: "org.iosps.b6.audio.default.\(UUID().uuidString)",
                date: "2026-07-01",
                appearance: "light"
            )
            defer { terminateIfRunning(app) }
            let window = mainWindow(in: app)
            setWidth(960, of: window)

            let source = window.staticTexts["birthday-audio-source"]
            XCTAssertTrue(source.fastExists(timeout: 12), window.debugDescription)
            XCTAssertTrue(textContains("八音盒", in: source), source.debugDescription)

            let playPause = window.buttons["birthday-audio-play-pause"]
            XCTAssertTrue(playPause.fastExists(timeout: 6))
            XCTAssertTrue(waitForLabel("暂停祝福", on: playPause, timeout: 6), playPause.debugDescription)
            attach(window, as: "b6-audio-default-light-960x640")

            playPause.click()
            XCTAssertTrue(waitForLabel("播放祝福", on: playPause, timeout: 6), playPause.debugDescription)

            window.buttons["birthday-audio-replay"].click()
            XCTAssertTrue(waitForLabel("暂停祝福", on: playPause, timeout: 6), playPause.debugDescription)

            let autoplay = window.descendants(matching: .any)["birthday-audio-autoplay"].firstMatch
            XCTAssertTrue(autoplay.fastExists(timeout: 6))
            autoplay.click()
            XCTAssertTrue(waitForLabel("播放祝福", on: playPause, timeout: 6), playPause.debugDescription)

            // A manually started track still stops when leaving while autoplay is disabled.
            playPause.click()
            XCTAssertTrue(waitForLabel("暂停祝福", on: playPause, timeout: 6), playPause.debugDescription)
            window.toolbars.buttons["video-editor-entry"].click()
            XCTAssertTrue(app.buttons["novacut-import"].fastExists(timeout: 12))
            window.toolbars.buttons["birthday-home-entry"].click()
            XCTAssertTrue(playPause.fastExists(timeout: 10))
            XCTAssertTrue(waitForLabel("播放祝福", on: playPause, timeout: 6), playPause.debugDescription)
            autoplay.click()
            XCTAssertTrue(waitForLabel("暂停祝福", on: playPause, timeout: 6), playPause.debugDescription)
        }

        // 2. Custom synthetic local M4A audio (dark mode): loads custom voice, plays in Home & Fullscreen, auto-stops on leave.
        do {
            let customAudio = customAudioDir.appendingPathComponent("wish.m4a")
            try writeSyntheticM4A(to: customAudio, durationSeconds: 18.0, frequency: 523.25)
            try Data("录了一段专属生日语音，愿你听见时嘴角上扬。".utf8)
                .write(to: customGift.appendingPathComponent("wishes.txt"))
            try Data(#"{"schemaVersion":1,"birthday":"2000-06-15","metOn":"2023-01-01","wishesPath":"wishes.txt","audioPath":"audio/wish.m4a","memories":[]}"#.utf8)
                .write(to: customGift.appendingPathComponent("memories.json"))

            let app = launch(
                localData: localData,
                giftDir: customGift,
                suite: "org.iosps.b6.audio.custom.\(UUID().uuidString)",
                date: "2026-06-10",
                appearance: "dark"
            )
            defer { terminateIfRunning(app) }
            let window = mainWindow(in: app)
            setWidth(960, of: window)

            let source = window.staticTexts["birthday-audio-source"]
            XCTAssertTrue(source.fastExists(timeout: 12), window.debugDescription)
            XCTAssertTrue(textContains("专属语音祝福", in: source), source.debugDescription)

            let playPause = window.buttons["birthday-audio-play-pause"]
            XCTAssertTrue(waitForLabel("播放祝福", on: playPause, timeout: 6))
            playPause.click()
            XCTAssertTrue(waitForLabel("暂停祝福", on: playPause, timeout: 6))
            attach(window, as: "b6-audio-custom-dark-960x640")

            // Fullscreen celebration shares live audio state.
            window.buttons["birthday-fullscreen-entry"].click()
            let celebration = app.windows["生日祝福"]
            XCTAssertTrue(celebration.fastExists(timeout: 8))
            let fullscreenPlayPause = celebration.buttons["birthday-audio-play-pause"]
            XCTAssertTrue(fullscreenPlayPause.fastExists(timeout: 6))
            XCTAssertTrue(waitForLabel("暂停祝福", on: fullscreenPlayPause, timeout: 6))
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(celebration.fastGone(timeout: 8))

            // Leaving to Photo Editor must auto-stop custom voice playback.
            window.toolbars.buttons["photo-editor-entry"].click()
            XCTAssertTrue(window.buttons["compositor-workspace-import"].fastExists(timeout: 12))
            window.toolbars.buttons["birthday-home-entry"].click()
            XCTAssertTrue(playPause.fastExists(timeout: 10))
            XCTAssertTrue(waitForLabel("播放祝福", on: playPause, timeout: 6))
        }

        // 3. Corrupt local audio file (light mode): preserves full wish text, shows gentle notice, falls back to built-in music box.
        do {
            try Data("哪怕语音文件损坏，这段生日祝福也完整留在这里。".utf8)
                .write(to: corruptGift.appendingPathComponent("wishes.txt"))
            try Data("corrupt-audio-payload".utf8)
                .write(to: corruptAudioDir.appendingPathComponent("broken.m4a"))
            try Data(#"{"schemaVersion":1,"wishesPath":"wishes.txt","audioPath":"audio/broken.m4a","memories":[]}"#.utf8)
                .write(to: corruptGift.appendingPathComponent("memories.json"))

            let app = launch(
                localData: localData,
                giftDir: corruptGift,
                suite: "org.iosps.b6.audio.corrupt.\(UUID().uuidString)",
                date: "2026-07-01",
                appearance: "light"
            )
            defer { terminateIfRunning(app) }
            let window = mainWindow(in: app)
            setWidth(960, of: window)

            let wishes = window.staticTexts["birthday-wishes"]
            XCTAssertTrue(wishes.fastExists(timeout: 12))
            XCTAssertTrue(textContains("这段生日祝福也完整留在这里", in: wishes), wishes.debugDescription)

            let notice = window.staticTexts["birthday-audio-notice"]
            XCTAssertTrue(notice.fastExists(timeout: 6), window.debugDescription)
            XCTAssertTrue(textContains("内置八音盒", in: notice), notice.debugDescription)

            let source = window.staticTexts["birthday-audio-source"]
            XCTAssertTrue(textContains("八音盒", in: source), source.debugDescription)
            attach(window, as: "b6-audio-fallback-light-960x640")
        }
    }

    @MainActor
    private func launch(
        localData: URL,
        giftDir: URL,
        suite: String,
        date: String,
        appearance: String
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = [
            "IOSPS_TEST_VIDEO_DIRECTORY": localData.path,
            "IOSPS_TEST_GIFT_DIRECTORY": giftDir.path,
            "IOSPS_TEST_GIFT_DEFAULTS": suite,
            "IOSPS_TEST_GIFT_DATE": date,
            "IOSPS_TEST_APPEARANCE": appearance,
            "IOSPS_TEST_GIFT_REDUCE_MOTION": "0",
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
    private func textContains(_ expected: String, in element: XCUIElement) -> Bool {
        element.label.contains(expected) || (element.value as? String)?.contains(expected) == true
    }

    @MainActor
    private func waitForLabel(_ expected: String, on element: XCUIElement, timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "label CONTAINS %@ OR title CONTAINS %@ OR value CONTAINS %@", expected, expected, expected)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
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

    private func writeSyntheticM4A(to url: URL, durationSeconds: Double, frequency: Double) throws {
        let sampleRate = 44_100.0
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 64_000,
        ]
        let file = try AVAudioFile(forWriting: url, settings: settings)
        let frameCount = AVAudioFrameCount(sampleRate * durationSeconds)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount))
        buffer.frameLength = frameCount
        let channel = try XCTUnwrap(buffer.floatChannelData?[0])
        for index in 0..<Int(frameCount) {
            channel[index] = Float(sin(2.0 * Double.pi * frequency * Double(index) / sampleRate) * 0.22)
        }
        try file.write(from: buffer)
    }
}
