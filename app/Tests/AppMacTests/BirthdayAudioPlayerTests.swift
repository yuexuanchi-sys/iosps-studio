import AVFoundation
import DesignSystem
import Foundation
import GiftKit
import XCTest
@testable import IOSPS

final class BirthdayAudioPlayerTests: XCTestCase {
    @MainActor
    func testBuiltInMusicBoxFallbackPlaybackPauseReplayAndStop() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let giftDir = root.appendingPathComponent("PrivateGift", isDirectory: true)
        try FileManager.default.createDirectory(at: giftDir, withIntermediateDirectories: true)
        let domain = "org.iosps.audio.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }

        let session = BirthdayHomeSession(
            directory: giftDir,
            defaults: defaults,
            fixedDay: try LocalDay(isoDate: "2026-07-01"),
            wishNotesURL: root.appendingPathComponent("WishNotes/wish-notes.json")
        )

        XCTAssertTrue(session.audioStatus.isAvailable)
        XCTAssertFalse(session.audioStatus.isCustomAudio)
        XCTAssertFalse(session.audioStatus.isPlaying)
        XCTAssertNil(session.audioStatus.notice)
        XCTAssertGreaterThan(session.audioStatus.durationSeconds, 1.0)
        XCTAssertTrue(session.audioStatus.sourceTitle.contains("八音盒"))

        session.toggleAudio()
        XCTAssertTrue(session.audioStatus.isPlaying)

        session.toggleAudio()
        XCTAssertFalse(session.audioStatus.isPlaying)

        session.replayAudio()
        XCTAssertTrue(session.audioStatus.isPlaying)
        XCTAssertEqual(session.audioStatus.currentTimeSeconds, 0, accuracy: 0.2)

        session.stopAudio()
        XCTAssertFalse(session.audioStatus.isPlaying)
        XCTAssertEqual(session.audioStatus.currentTimeSeconds, 0, accuracy: 0.01)
    }

    @MainActor
    func testHomeMusicAutoplayStartsByDefaultAndRemembersOptOut() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let gift = root.appendingPathComponent("Gift", isDirectory: true)
        let notes = root.appendingPathComponent("wish-notes.json")
        let domain = "org.iosps.audio.autoplay.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }

        let session = BirthdayHomeSession(directory: gift, defaults: defaults, wishNotesURL: notes)
        XCTAssertTrue(session.homeMusicAutoplay)
        XCTAssertFalse(session.audioStatus.isPlaying)
        session.playHomeMusicIfEnabled()
        XCTAssertTrue(session.audioStatus.isPlaying)

        session.stopAudio()
        XCTAssertFalse(session.audioStatus.isPlaying)
        session.playHomeMusicIfEnabled()
        XCTAssertTrue(session.audioStatus.isPlaying)

        session.setHomeMusicAutoplay(false)
        XCTAssertFalse(session.audioStatus.isPlaying)
        session.playHomeMusicIfEnabled()
        XCTAssertFalse(session.audioStatus.isPlaying)

        let reopened = BirthdayHomeSession(directory: gift, defaults: defaults, wishNotesURL: notes)
        XCTAssertFalse(reopened.homeMusicAutoplay)
        reopened.playHomeMusicIfEnabled()
        XCTAssertFalse(reopened.audioStatus.isPlaying)
        reopened.setHomeMusicAutoplay(true)
        XCTAssertTrue(reopened.audioStatus.isPlaying)
    }

    @MainActor
    func testCustomLocalAudioOverridesBuiltInAndStopsOnReload() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let giftDir = root.appendingPathComponent("PrivateGift", isDirectory: true)
        let audioDir = giftDir.appendingPathComponent("audio", isDirectory: true)
        try FileManager.default.createDirectory(at: audioDir, withIntermediateDirectories: true)
        let bundledPiano = try XCTUnwrap(Bundle.main.url(forResource: "warm-piano", withExtension: "m4a", subdirectory: "Music"))
        let customAudio = audioDir.appendingPathComponent("wish.m4a")
        try FileManager.default.copyItem(at: bundledPiano, to: customAudio)
        try Data("愿你岁岁平安喜乐。".utf8).write(to: giftDir.appendingPathComponent("wishes.txt"))
        try Data(#"{"schemaVersion":1,"birthday":"2000-06-15","wishesPath":"wishes.txt","audioPath":"audio/wish.m4a","memories":[]}"#.utf8)
            .write(to: giftDir.appendingPathComponent("memories.json"))

        let domain = "org.iosps.audio.custom.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }

        let session = BirthdayHomeSession(
            directory: giftDir,
            defaults: defaults,
            fixedDay: try LocalDay(isoDate: "2026-06-15"),
            wishNotesURL: root.appendingPathComponent("WishNotes/wish-notes.json")
        )

        XCTAssertFalse(session.reloadFailed)
        XCTAssertEqual(session.wishes, "愿你岁岁平安喜乐。")
        XCTAssertTrue(session.audioStatus.isAvailable)
        XCTAssertTrue(session.audioStatus.isCustomAudio)
        XCTAssertEqual(session.audioStatus.sourceTitle, "专属语音祝福")
        XCTAssertNil(session.audioStatus.notice)
        XCTAssertGreaterThan(session.audioStatus.durationSeconds, 1.0)
        XCTAssertEqual(session.audioPlayer.activeURL?.standardizedFileURL, customAudio.standardizedFileURL)

        session.playHomeMusicIfEnabled()
        XCTAssertFalse(session.audioStatus.isPlaying)
        session.toggleAudio()
        XCTAssertTrue(session.audioStatus.isPlaying)
        session.reload()
        XCTAssertFalse(session.audioStatus.isPlaying)
        XCTAssertTrue(session.audioStatus.isCustomAudio)
    }

    @MainActor
    func testMissingCorruptSymlinkAndNoFallbackAudioPreserveWishesGracefully() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let giftDir = root.appendingPathComponent("PrivateGift", isDirectory: true)
        let audioDir = giftDir.appendingPathComponent("audio", isDirectory: true)
        try FileManager.default.createDirectory(at: audioDir, withIntermediateDirectories: true)
        try Data("保留完整文字祝福，不受损坏音频影响。".utf8).write(to: giftDir.appendingPathComponent("wishes.txt"))
        try Data("not-valid-m4a-bytes".utf8).write(to: audioDir.appendingPathComponent("broken.m4a"))
        try Data(#"{"schemaVersion":1,"wishesPath":"wishes.txt","audioPath":"audio/broken.m4a","memories":[]}"#.utf8)
            .write(to: giftDir.appendingPathComponent("memories.json"))

        let domain = "org.iosps.audio.fallback.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }

        // 1. Corrupt custom audio falls back to built-in music box with gentle Chinese notice.
        let corruptSession = BirthdayHomeSession(
            directory: giftDir,
            defaults: defaults,
            wishNotesURL: root.appendingPathComponent("WishNotes/corrupt.json")
        )
        XCTAssertFalse(corruptSession.reloadFailed)
        XCTAssertEqual(corruptSession.wishes, "保留完整文字祝福，不受损坏音频影响。")
        XCTAssertTrue(corruptSession.audioStatus.isAvailable)
        XCTAssertFalse(corruptSession.audioStatus.isCustomAudio)
        XCTAssertTrue(corruptSession.audioStatus.notice?.contains("内置八音盒") == true)

        // 2. Missing custom audio file + nil built-in fallback still preserves wishes without crashing.
        try Data(#"{"schemaVersion":1,"wishesPath":"wishes.txt","audioPath":"audio/missing.m4a","memories":[]}"#.utf8)
            .write(to: giftDir.appendingPathComponent("memories.json"))
        let noFallback = BirthdayHomeSession(
            directory: giftDir,
            defaults: defaults,
            wishNotesURL: root.appendingPathComponent("WishNotes/missing.json"),
            fallbackAudioURL: nil
        )
        XCTAssertFalse(noFallback.reloadFailed)
        XCTAssertEqual(noFallback.wishes, "保留完整文字祝福，不受损坏音频影响。")
        XCTAssertFalse(noFallback.audioStatus.isAvailable)
        XCTAssertTrue(noFallback.audioStatus.notice?.contains("文字祝福已完整保留") == true)
        noFallback.toggleAudio()
        noFallback.replayAudio()
        noFallback.stopAudio()
        XCTAssertFalse(noFallback.audioStatus.isPlaying)

        // 3. Symlink audioPath escaping private directory is rejected safely.
        let bundledPiano = try XCTUnwrap(Bundle.main.url(forResource: "warm-piano", withExtension: "m4a", subdirectory: "Music"))
        let outside = root.appendingPathComponent("outside.m4a")
        try FileManager.default.copyItem(at: bundledPiano, to: outside)
        let link = audioDir.appendingPathComponent("escape.m4a")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
        try Data(#"{"schemaVersion":1,"wishesPath":"wishes.txt","audioPath":"audio/escape.m4a","memories":[]}"#.utf8)
            .write(to: giftDir.appendingPathComponent("memories.json"))

        let symlinkSession = BirthdayHomeSession(
            directory: giftDir,
            defaults: defaults,
            wishNotesURL: root.appendingPathComponent("WishNotes/symlink.json")
        )
        XCTAssertFalse(symlinkSession.reloadFailed)
        XCTAssertEqual(symlinkSession.wishes, "保留完整文字祝福，不受损坏音频影响。")
        XCTAssertFalse(symlinkSession.audioStatus.isCustomAudio)
        XCTAssertTrue(symlinkSession.audioStatus.isAvailable)
        XCTAssertNotNil(symlinkSession.audioStatus.notice)
    }

    private func makeDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        return dir
    }
}
