import DesignSystem
import Foundation
import GiftKit
import Observation

/// Persisted metadata for a user-imported local homepage song stored inside Application Support `HomeMusic/`.
struct ImportedHomeTrack: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let title: String
    let fileName: String
    let addedAt: Date
}

@MainActor
@Observable
final class BirthdayHomeSession {
    enum ContentSource: Equatable, Sendable {
        case localApplicationSupport
        case bundledInApp
        case defaultBuiltIn

        var displayName: String {
            switch self {
            case .localApplicationSupport: "本机专属素材"
            case .bundledInApp: "随包专属素材"
            case .defaultBuiltIn: "默认通用示例"
            }
        }
    }

    static let defaultBirthdayTrackID = "builtin:music-box"
    static let customVoiceTrackID = "private:custom-voice"

    private static let celebrationDayKey = "lastAutomaticBirthdayCelebration"
    private static let homeMusicAutoplayKey = "birthdayHomeMusicAutoplay"
    private static let selectedTrackIDKey = "birthdayHomeSelectedTrackID"

    private static let bundledSongCatalog: [(id: String, resource: String, title: String, subtitle: String, isBirthdayDefault: Bool)] = [
        ("builtin:music-box", "music-box", "内置八音盒 · 生日旋律", "默认预设生日歌 · 纯离线 CC0 原创", true),
        ("builtin:warm-piano", "warm-piano", "暖调钢琴 · 拾光序曲", "温柔书册钢琴 · 纯离线 CC0 原创", false),
        ("builtin:starry-nocturne", "starry-nocturne", "星空夜曲 · 晚风灯火", "静谧夜间旋律 · 纯离线 CC0 原创", false),
        ("builtin:sunny-acoustic", "sunny-acoustic", "晴日木吉他 · 暖阳散步", "轻快午后拨弦 · 纯离线 CC0 原创", false),
    ]

    let directory: URL
    private let bundledDirectory: URL?
    private let siblingImportDirectory: URL?
    private let defaults: UserDefaults
    private let fixedDay: LocalDay?
    private let wishArchive: WishNoteArchive
    private let homeMusicDirectory: URL
    private let fallbackAudioURL: URL?
    let audioPlayer = BirthdayAudioPlayer()
    private var manifest: GiftManifest?
    private var resolvedCustomVoiceURL: URL?
    private var customVoiceValidationError = false
    private(set) var importedTracks: [ImportedHomeTrack] = []
    private(set) var selectedTrackID: String
    private(set) var isQQMusicConnected = false
    private(set) var musicImportNotice: String?

    private(set) var wishes: String?
    private(set) var easterEgg: String?
    private(set) var contentSource: ContentSource = .defaultBuiltIn
    private(set) var lastImportNotice: String?
    private(set) var reloadFailed = false
    private(set) var homeMusicAutoplay: Bool
    private(set) var wishNotes: [WishNote] = []
    private(set) var wishNoteError: String?

    var birthday: LocalDay? { manifest?.birthday }
    var metOn: LocalDay? { manifest?.metOn }
    var audioStatus: BirthdayAudioStatus { audioPlayer.status }
    var hasCustomWishes: Bool { wishes != nil }
    var hasCustomEasterEgg: Bool { easterEgg != nil }
    var customEasterEggSlipCount: Int { easterEggSlips.filter(\.isCustom).count }

    var availableMusicTracks: [HomeMusicTrackOption] {
        var tracks: [HomeMusicTrackOption] = []
        if resolvedCustomVoiceURL != nil {
            tracks.append(HomeMusicTrackOption(
                id: Self.customVoiceTrackID,
                title: BirthdayAudioPlayer.customTitle,
                subtitle: "本机专属语音祝福（手动播放）",
                isCustomVoice: true
            ))
        }
        for builtIn in Self.bundledSongCatalog {
            let url = builtInURL(for: builtIn.id)
            guard url != nil else { continue }
            tracks.append(HomeMusicTrackOption(
                id: builtIn.id,
                title: builtIn.title,
                subtitle: builtIn.subtitle,
                isDefaultBirthdaySong: builtIn.isBirthdayDefault
            ))
        }
        for imported in importedTracks {
            tracks.append(HomeMusicTrackOption(
                id: imported.id,
                title: imported.title,
                subtitle: "本机导入音频 · 离线保存",
                isImported: true
            ))
        }
        return tracks
    }

    var statusSummary: String {
        var parts: [String] = [contentSource.displayName]
        if hasCustomWishes { parts.append("专属祝福") }
        if customEasterEggSlipCount > 0 { parts.append("\(customEasterEggSlipCount) 签悄悄话") }
        if birthday != nil { parts.append("生日日期") }
        if metOn != nil { parts.append("相识纪念日") }
        if audioStatus.isCustomAudio { parts.append("专属语音") }
        return parts.joined(separator: " · ")
    }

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
        siblingImportDirectory: URL? = nil,
        homeMusicDirectory: URL? = nil
    ) {
        self.directory = directory
        self.bundledDirectory = bundledDirectory
        self.siblingImportDirectory = siblingImportDirectory
        self.defaults = defaults
        self.homeMusicAutoplay = defaults.object(forKey: Self.homeMusicAutoplayKey) as? Bool ?? true
        self.selectedTrackID = defaults.string(forKey: Self.selectedTrackIDKey) ?? Self.defaultBirthdayTrackID
        self.fixedDay = fixedDay
        self.fallbackAudioURL = fallbackAudioURL
        let baseParent = directory.deletingLastPathComponent()
        let defaultWishFile = baseParent.appending(path: "WishNotes/wish-notes.json", directoryHint: .notDirectory)
        self.wishArchive = WishNoteArchive(fileURL: wishNotesURL ?? defaultWishFile)
        self.homeMusicDirectory = homeMusicDirectory ?? baseParent.appending(path: "HomeMusic", directoryHint: .isDirectory)
        loadImportedTracks()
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
        guard !isQQMusicConnected, homeMusicAutoplay, !audioPlayer.isCustomAudio, !audioPlayer.isPlaying else { return }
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
        if isQQMusicConnected {
            deactivateQQMusic()
        }
        audioPlayer.togglePlayback()
    }

    func replayAudio() {
        if isQQMusicConnected {
            deactivateQQMusic()
        }
        audioPlayer.replay()
    }

    func stopAudio() {
        audioPlayer.stop()
    }

    /// Switches homepage song (bundled birthday song, other bundled tracks, imported local tracks, or custom voice)
    /// and persists selection across restarts. Automatically pauses QQ Music mode if active.
    @discardableResult
    func selectMusicTrack(id: String, autoPlayNow: Bool = true) -> Bool {
        isQQMusicConnected = false
        let wasPlaying = audioPlayer.isPlaying
        let shouldPlay = autoPlayNow || wasPlaying

        if id == Self.customVoiceTrackID, let customURL = resolvedCustomVoiceURL {
            if audioPlayer.configureTrack(url: customURL, title: BirthdayAudioPlayer.customTitle, isCustomVoice: true, loops: false) {
                selectedTrackID = id
                defaults.set(id, forKey: Self.selectedTrackIDKey)
                if autoPlayNow { audioPlayer.play() }
                return true
            }
            return false
        }

        if let builtIn = Self.bundledSongCatalog.first(where: { $0.id == id }),
           let url = builtInURL(for: builtIn.id) {
            if audioPlayer.configureTrack(url: url, title: builtIn.title, isCustomVoice: false, loops: true) {
                selectedTrackID = id
                defaults.set(id, forKey: Self.selectedTrackIDKey)
                if shouldPlay { audioPlayer.play() }
                return true
            }
        }

        if let imported = importedTracks.first(where: { $0.id == id }) {
            let fileURL = homeMusicDirectory.appending(path: imported.fileName, directoryHint: .notDirectory)
            if audioPlayer.configureTrack(url: fileURL, title: imported.title, isCustomVoice: false, loops: true) {
                selectedTrackID = id
                defaults.set(id, forKey: Self.selectedTrackIDKey)
                if shouldPlay { audioPlayer.play() }
                return true
            }
        }

        return false
    }

    /// Imports a user-selected local audio file (`.m4a`/`.mp3`/`.wav`/`.aac`/`.aiff`/`.flac`) into offline `HomeMusic/`
    /// and selects it immediately for homepage playback.
    @discardableResult
    func importLocalMusicTrack(from sourceURL: URL, autoPlayNow: Bool = true) -> ImportedHomeTrack? {
        let scoped = sourceURL.startAccessingSecurityScopedResource()
        defer { if scoped { sourceURL.stopAccessingSecurityScopedResource() } }

        guard BirthdayAudioPlayer.validatedDuration(for: sourceURL) != nil else {
            musicImportNotice = String(localized: "无法解码所选音频文件，请选择有效的 M4A / MP3 / WAV / AAC 音频。")
            return nil
        }

        do {
            try FileManager.default.createDirectory(at: homeMusicDirectory, withIntermediateDirectories: true)
            let ext = sourceURL.pathExtension.isEmpty ? "m4a" : sourceURL.pathExtension.lowercased()
            let id = "imported:\(UUID().uuidString)"
            let fileName = "track-\(UUID().uuidString).\(ext)"
            let destURL = homeMusicDirectory.appending(path: fileName, directoryHint: .notDirectory)
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
            let rawTitle = sourceURL.deletingPathExtension().lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
            let title = rawTitle.isEmpty ? String(localized: "本机导入歌曲") : rawTitle
            let record = ImportedHomeTrack(id: id, title: title, fileName: fileName, addedAt: .now)
            importedTracks.insert(record, at: 0)
            try saveImportedTracks()
            musicImportNotice = String(localized: "已添加本机歌曲「\(title)」。")
            _ = selectMusicTrack(id: record.id, autoPlayNow: autoPlayNow)
            return record
        } catch {
            musicImportNotice = String(localized: "导入本机歌曲失败，请检查存储权限。")
            return nil
        }
    }

    func removeImportedMusicTrack(id: String) {
        guard let index = importedTracks.firstIndex(where: { $0.id == id }) else { return }
        let removed = importedTracks.remove(at: index)
        let fileURL = homeMusicDirectory.appending(path: removed.fileName, directoryHint: .notDirectory)
        try? FileManager.default.removeItem(at: fileURL)
        try? saveImportedTracks()
        if selectedTrackID == id {
            _ = selectMusicTrack(id: Self.defaultBirthdayTrackID, autoPlayNow: false)
        }
    }

    /// Activates on-demand official QQ Music web playback mode and immediately pauses local AVFoundation audio
    /// to guarantee mutual exclusion (ADR-0009).
    func activateQQMusic() {
        isQQMusicConnected = true
        audioPlayer.pause()
    }

    func deactivateQQMusic(resumeLocalIfAutoplay: Bool = false) {
        isQQMusicConnected = false
        if resumeLocalIfAutoplay {
            playHomeMusicIfEnabled()
        }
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
            resolvedCustomVoiceURL = resolvedAudioURL
            customVoiceValidationError = audioFileInvalid
            if let loaded {
                contentSource = loaded.root.standardizedFileURL == directory.standardizedFileURL
                    ? .localApplicationSupport
                    : .bundledInApp
            } else {
                contentSource = .defaultBuiltIn
            }
            reloadFailed = false
            configureActiveAudioSource()
        } catch {
            reloadFailed = true
            resolvedCustomVoiceURL = nil
            customVoiceValidationError = false
            if !audioPlayer.isAvailable {
                audioPlayer.configure(
                    customURL: nil,
                    customValidationError: false,
                    fallbackURL: fallbackAudioURL
                )
            }
        }
    }

    private func configureActiveAudioSource() {
        // Priority 1: Private custom voice greeting (or broken voice fallback notice) preserves T-0304/T-0806 contract.
        if resolvedCustomVoiceURL != nil || customVoiceValidationError {
            audioPlayer.configure(
                customURL: resolvedCustomVoiceURL,
                customValidationError: customVoiceValidationError,
                fallbackURL: fallbackAudioURL
            )
            return
        }

        // Priority 2: User's previously selected homepage song (defaults to ONLY our birthday song `builtin:music-box`).
        if selectedTrackID != Self.defaultBirthdayTrackID,
           selectMusicTrack(id: selectedTrackID, autoPlayNow: false) {
            return
        }

        // Default: Built-in Birthday Song (`music-box.m4a`)
        selectedTrackID = Self.defaultBirthdayTrackID
        audioPlayer.configure(
            customURL: nil,
            customValidationError: false,
            fallbackURL: fallbackAudioURL
        )
    }

    private func builtInURL(for trackID: String) -> URL? {
        if trackID == Self.defaultBirthdayTrackID {
            return fallbackAudioURL
        }
        guard let item = Self.bundledSongCatalog.first(where: { $0.id == trackID }) else { return nil }
        return Bundle.main.url(forResource: item.resource, withExtension: "m4a", subdirectory: "Music")
    }

    private var importedTracksIndexURL: URL {
        homeMusicDirectory.appending(path: "tracks.json", directoryHint: .notDirectory)
    }

    private func loadImportedTracks() {
        guard let data = try? Data(contentsOf: importedTracksIndexURL) else {
            importedTracks = []
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = (try? decoder.decode([ImportedHomeTrack].self, from: data)) ?? []
        importedTracks = decoded.filter { track in
            let url = homeMusicDirectory.appending(path: track.fileName, directoryHint: .notDirectory)
            return FileManager.default.fileExists(atPath: url.path)
        }
    }

    private func saveImportedTracks() throws {
        try FileManager.default.createDirectory(at: homeMusicDirectory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(importedTracks)
        try data.write(to: importedTracksIndexURL, options: .atomic)
    }

    @discardableResult
    func importGiftFolder(from selectedFolder: URL) -> Bool {
        let scoped = selectedFolder.startAccessingSecurityScopedResource()
        defer { if scoped { selectedFolder.stopAccessingSecurityScopedResource() } }

        let resolvedRoot = Self.resolveGiftFolderCandidate(from: selectedFolder)
        guard let sourceRoot = resolvedRoot else {
            lastImportNotice = String(localized: "所选文件夹中未找到有效的 memories.json 清单，请直接选择 content-private 文件夹。")
            return false
        }

        do {
            let sourceManifestURL = try checkedFile("memories.json", in: sourceRoot)
            let manifestData = try Data(contentsOf: sourceManifestURL)
            let parsed = try JSONDecoder().decode(GiftManifest.self, from: manifestData)

            if let wishesPath = parsed.wishesPath {
                _ = try readText(wishesPath, in: sourceRoot)
            }
            if let eggPath = parsed.easterEggPath {
                _ = try readText(eggPath, in: sourceRoot)
            }

            if sourceRoot.standardizedFileURL != directory.standardizedFileURL {
                let staging = directory
                    .deletingLastPathComponent()
                    .appendingPathComponent("private-staging-\(UUID().uuidString)", isDirectory: true)
                defer { try? FileManager.default.removeItem(at: staging) }
                try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)

                let memoryPhotos = parsed.memories.flatMap { $0.photos.map(\.value) }
                let relativePaths = Array(Set([
                    parsed.wishesPath?.value,
                    parsed.easterEggPath?.value,
                    parsed.audioPath?.value,
                    parsed.featuredPhoto?.value,
                ].compactMap { $0 } + memoryPhotos))

                for rel in relativePaths {
                    if let sourceFile = try? checkedFile(rel, in: sourceRoot) {
                        let destFile = staging.appending(path: rel, directoryHint: .notDirectory)
                        try FileManager.default.createDirectory(
                            at: destFile.deletingLastPathComponent(),
                            withIntermediateDirectories: true
                        )
                        try FileManager.default.copyItem(at: sourceFile, to: destFile)
                    }
                }
                try manifestData.write(to: staging.appending(path: "memories.json", directoryHint: .notDirectory), options: .atomic)

                try FileManager.default.createDirectory(at: directory.deletingLastPathComponent(), withIntermediateDirectories: true)
                if FileManager.default.fileExists(atPath: directory.path) {
                    _ = try FileManager.default.replaceItemAt(directory, withItemAt: staging)
                } else {
                    try FileManager.default.moveItem(at: staging, to: directory)
                }
            }

            reload()
            guard !reloadFailed else {
                lastImportNotice = String(localized: "导入后的生日素材未能通过校验，已保留之前内容。")
                return false
            }
            lastImportNotice = String(localized: "已导入并生效：\(statusSummary)。")
            return true
        } catch {
            lastImportNotice = String(localized: "无法导入生日素材：请确认 memories.json 格式正确、相对路径有效且不包含符号链接。")
            return false
        }
    }

    private static func resolveGiftFolderCandidate(from folder: URL) -> URL? {
        let directManifest = folder.appending(path: "memories.json", directoryHint: .notDirectory)
        if FileManager.default.fileExists(atPath: directManifest.path) {
            return folder
        }
        for child in ["content-private", "拾光簿祝福", "private"] {
            let candidate = folder.appending(path: child, directoryHint: .isDirectory)
            let manifest = candidate.appending(path: "memories.json", directoryHint: .notDirectory)
            if FileManager.default.fileExists(atPath: manifest.path) {
                return candidate
            }
        }
        return nil
    }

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
