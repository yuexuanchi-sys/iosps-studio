import DesignSystem
import Foundation
import GiftKit
import Observation

@MainActor
@Observable
final class BirthdayHomeSession {
    private static let celebrationDayKey = "lastAutomaticBirthdayCelebration"
    private static let homeMusicAutoplayKey = "birthdayHomeMusicAutoplay"
    private let directory: URL
    private let bundledDirectory: URL?
    private let siblingImportDirectory: URL?
    private let defaults: UserDefaults
    private let fixedDay: LocalDay?
    private let wishArchive: WishNoteArchive
    private let fallbackAudioURL: URL?
    let audioPlayer = BirthdayAudioPlayer()
    private var manifest: GiftManifest?
    private(set) var wishes: String?
    private(set) var easterEgg: String?
    private(set) var reloadFailed = false
    private(set) var homeMusicAutoplay: Bool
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
        fallbackAudioURL: URL? = Bundle.main.url(forResource: "music-box", withExtension: "m4a", subdirectory: "Music"),
        bundledDirectory: URL? = nil,
        siblingImportDirectory: URL? = nil
    ) {
        self.directory = directory
        self.bundledDirectory = bundledDirectory
        self.siblingImportDirectory = siblingImportDirectory
        self.defaults = defaults
        self.homeMusicAutoplay = defaults.object(forKey: Self.homeMusicAutoplayKey) as? Bool ?? true
        self.fixedDay = fixedDay
        self.fallbackAudioURL = fallbackAudioURL
        let defaultWishFile = directory
            .deletingLastPathComponent()
            .appending(path: "WishNotes/wish-notes.json", directoryHint: .notDirectory)
        self.wishArchive = WishNoteArchive(fileURL: wishNotesURL ?? defaultWishFile)
        reload()
        loadWishNotes()
    }

    static func defaultBundledGiftDirectory(bundle: Bundle = .main) -> URL? {
        bundle.resourceURL?.appending(path: "GiftContent", directoryHint: .isDirectory)
    }

    static func defaultSiblingGiftDirectory(bundle: Bundle = .main) -> URL? {
        let parent = bundle.bundleURL.deletingLastPathComponent()
        for folderName in ["content-private", "拾光簿祝福"] {
            let candidate = parent.appending(path: folderName, directoryHint: .isDirectory)
            let manifestURL = candidate.appending(path: "memories.json", directoryHint: .notDirectory)
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: candidate.path, isDirectory: &isDir),
               isDir.boolValue,
               FileManager.default.fileExists(atPath: manifestURL.path) {
                return candidate
            }
        }
        return nil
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

    func playHomeMusicIfEnabled() {
        guard homeMusicAutoplay, !audioPlayer.isCustomAudio, !audioPlayer.isPlaying else { return }
        audioPlayer.play()
    }

    func setHomeMusicAutoplay(_ enabled: Bool) {
        homeMusicAutoplay = enabled
        defaults.set(enabled, forKey: Self.homeMusicAutoplayKey)
        if enabled {
            playHomeMusicIfEnabled()
        } else if !audioPlayer.isCustomAudio {
            stopAudio()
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
        importSiblingContentIfNeeded()
        do {
            let loaded = try loadManifest()
            let configuration = loaded?.manifest
            let root = loaded?.root ?? directory
            let message = try configuration?.wishesPath.flatMap { try readText($0, in: root) }
            let egg = configuration?.easterEggPath.flatMap { try? readText($0, in: root) }
            var resolvedAudioURL: URL?
            var audioFileInvalid = false
            if let audioPath = configuration?.audioPath {
                if let checked = try? checkedFile(audioPath.value, in: root) {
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

    /// Automatically copies a validated sibling `content-private/` gift folder next to the app
    /// into local Application Support on first launch so testing requires zero terminal commands.
    private func importSiblingContentIfNeeded() {
        let localManifest = directory.appending(path: "memories.json", directoryHint: .notDirectory)
        guard !FileManager.default.fileExists(atPath: localManifest.path),
              let sourceRoot = siblingImportDirectory,
              sourceRoot.standardizedFileURL != directory.standardizedFileURL,
              let sourceManifestURL = try? checkedFile("memories.json", in: sourceRoot),
              let manifestData = try? Data(contentsOf: sourceManifestURL),
              let parsed = try? JSONDecoder().decode(GiftManifest.self, from: manifestData) else {
            return
        }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let relativePaths = [
                parsed.wishesPath?.value,
                parsed.easterEggPath?.value,
                parsed.audioPath?.value,
                parsed.featuredPhoto?.value,
            ].compactMap { $0 }
            for rel in relativePaths {
                guard let sourceFile = try? checkedFile(rel, in: sourceRoot) else { continue }
                let destFile = directory.appending(path: rel, directoryHint: .notDirectory)
                try FileManager.default.createDirectory(
                    at: destFile.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                if FileManager.default.fileExists(atPath: destFile.path) {
                    try FileManager.default.removeItem(at: destFile)
                }
                try FileManager.default.copyItem(at: sourceFile, to: destFile)
            }
            try manifestData.write(to: localManifest, options: .atomic)
        } catch {
            // Leave local directory untouched on copy failure; fallback lookup remains available.
        }
    }

    private func readText(_ path: GiftFilePath, in root: URL) throws -> String? {
        let text = try String(contentsOf: checkedFile(path.value, in: root), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private func loadManifest() throws -> (manifest: GiftManifest, root: URL)? {
        if let local = try decodeManifestIfPresent(in: directory) {
            return (local, directory)
        }
        if let bundledDirectory,
           let bundled = try? decodeManifestIfPresent(in: bundledDirectory) {
            return (bundled, bundledDirectory)
        }
        return nil
    }

    private func decodeManifestIfPresent(in root: URL) throws -> GiftManifest? {
        let url: URL
        do {
            url = try checkedFile("memories.json", in: root)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        }
        return try JSONDecoder().decode(GiftManifest.self, from: Data(contentsOf: url))
    }

    private func checkedFile(_ relativePath: String, in root: URL) throws -> URL {
        var url = root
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
