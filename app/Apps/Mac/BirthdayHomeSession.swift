import DesignSystem
import Foundation
import GiftKit
import Observation

@MainActor
@Observable
final class BirthdayHomeSession {
    private static let celebrationDayKey = "lastAutomaticBirthdayCelebration"
    private let directory: URL
    private let defaults: UserDefaults
    private let fixedDay: LocalDay?
    private let wishArchive: WishNoteArchive
    private let fallbackAudioURL: URL?
    let audioPlayer = BirthdayAudioPlayer()
    private var manifest: GiftManifest?
    private(set) var wishes: String?
    private(set) var easterEgg: String?
    private(set) var reloadFailed = false
    private(set) var wishNotes: [WishNote] = []
    private(set) var wishNoteError: String?

    var birthday: LocalDay? { manifest?.birthday }
    var metOn: LocalDay? { manifest?.metOn }
    var audioStatus: BirthdayAudioStatus { audioPlayer.status }

    var easterEggSlips: [GiftEasterEggSlip] {
        GiftEasterEggSlip.parseSlips(from: easterEgg)
    }

    init(
        directory: URL,
        defaults: UserDefaults = .standard,
        fixedDay: LocalDay? = nil,
        wishNotesURL: URL? = nil,
        fallbackAudioURL: URL? = Bundle.main.url(forResource: "music-box", withExtension: "m4a", subdirectory: "Music")
    ) {
        self.directory = directory
        self.defaults = defaults
        self.fixedDay = fixedDay
        self.fallbackAudioURL = fallbackAudioURL
        let defaultWishFile = directory
            .deletingLastPathComponent()
            .appending(path: "WishNotes/wish-notes.json", directoryHint: .notDirectory)
        self.wishArchive = WishNoteArchive(fileURL: wishNotesURL ?? defaultWishFile)
        reload()
        loadWishNotes()
    }

    func day(at date: Date = .now) -> LocalDay? {
        fixedDay ?? (try? LocalDay(containing: date, timeZone: .autoupdatingCurrent))
    }

    func metrics(on today: LocalDay) -> GiftMetrics {
        GiftCalendar.metrics(on: today, birthday: birthday, metOn: manifest?.metOn)
    }

    func shouldPresentAutomatically(on day: LocalDay) -> Bool {
        guard metrics(on: day).isBirthday else { return false }
        let previous = defaults.data(forKey: Self.celebrationDayKey)
            .flatMap { try? JSONDecoder().decode(LocalDay.self, from: $0) }
        return previous != day
    }

    /// Manual fullscreen birthday mode is intentionally open on any date.
    func canPresentManually() -> Bool {
        true
    }

    func recordAutomaticPresentation(on day: LocalDay) {
        if let value = try? JSONEncoder().encode(day) {
            defaults.set(value, forKey: Self.celebrationDayKey)
        }
    }

    func loadWishNotes() {
        do {
            wishNotes = try wishArchive.load()
            wishNoteError = nil
        } catch {
            wishNoteError = String(localized: "无法读取本机心愿便签，已保留当前列表。")
        }
    }

    @discardableResult
    func addWishNote(_ text: String, at date: Date = .now) -> Bool {
        guard WishNote(text: text, createdAt: date) != nil else { return false }
        do {
            if let created = try wishArchive.append(text: text, at: date) {
                wishNotes.insert(created, at: 0)
                wishNoteError = nil
                return true
            }
            return false
        } catch {
            wishNoteError = String(localized: "无法保存心愿便签，请检查本机写入权限。")
            return false
        }
    }

    func deleteWishNote(id: UUID) {
        do {
            wishNotes = try wishArchive.delete(id: id)
            wishNoteError = nil
        } catch {
            wishNoteError = String(localized: "无法删除心愿便签，请重试。")
        }
    }

    func toggleAudio() {
        audioPlayer.togglePlayback()
    }

    func replayAudio() {
        audioPlayer.replay()
    }

    func stopAudio() {
        audioPlayer.stop()
    }

    func reload() {
        audioPlayer.stop()
        do {
            let configuration = try loadManifest()
            let message = try configuration?.wishesPath.flatMap(readText)
            let egg = configuration?.easterEggPath.flatMap { try? readText($0) }
            var resolvedAudioURL: URL?
            var audioFileInvalid = false
            if let audioPath = configuration?.audioPath {
                if let checked = try? checkedFile(audioPath.value) {
                    resolvedAudioURL = checked
                } else {
                    audioFileInvalid = true
                }
            }
            manifest = configuration
            wishes = message
            easterEgg = egg
            reloadFailed = false
            audioPlayer.configure(
                customURL: resolvedAudioURL,
                customValidationError: audioFileInvalid,
                fallbackURL: fallbackAudioURL
            )
        } catch {
            reloadFailed = true
            if !audioPlayer.isAvailable {
                audioPlayer.configure(
                    customURL: nil,
                    customValidationError: false,
                    fallbackURL: fallbackAudioURL
                )
            }
        }
    }

    private func readText(_ path: GiftFilePath) throws -> String? {
        let text = try String(contentsOf: checkedFile(path.value), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private func loadManifest() throws -> GiftManifest? {
        let url: URL
        do {
            url = try checkedFile("memories.json")
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        }
        return try JSONDecoder().decode(GiftManifest.self, from: Data(contentsOf: url))
    }

    private func checkedFile(_ relativePath: String) throws -> URL {
        var url = directory
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]
        let components = relativePath.split(separator: "/")
        for (index, name) in components.enumerated() {
            let parent = try url.resourceValues(forKeys: keys)
            guard parent.isDirectory == true, parent.isSymbolicLink != true else {
                throw CocoaError(.fileReadCorruptFile)
            }
            url.append(path: String(name), directoryHint: index == components.count - 1 ? .notDirectory : .isDirectory)
        }
        let properties = try url.resourceValues(forKeys: keys)
        guard properties.isRegularFile == true, properties.isSymbolicLink != true else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return url
    }
}
