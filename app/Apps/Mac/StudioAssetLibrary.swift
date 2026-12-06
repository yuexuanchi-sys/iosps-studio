import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import Observation
import TemplateKit
import UniformTypeIdentifiers
import VideoEngine

/// Unified item descriptor for stickers (built-in, MIT Fluent 3D, Apache-2.0 Noto, or user-imported).
nonisolated struct StudioStickerAsset: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    let name: String
    let sourceID: StudioAssetSourceID
    let license: String
    let fileURL: URL?
    let builtIn: PhotoSticker?
    let sha256: String?
    let isBrokenReference: Bool
}

/// Unified item descriptor for `.cube` 3D LUTs (built-in, CC0 GTG, or user-imported).
nonisolated struct StudioLUTAsset: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    let name: String
    let subtitle: String
    let sourceID: StudioAssetSourceID
    let license: String
    let fileURL: URL?
    let builtIn: PhotoFilterPreset?
    let swatchRGB: (red: Double, green: Double, blue: Double)
    let sha256: String?
    let isBrokenReference: Bool

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name && lhs.sourceID == rhs.sourceID
            && lhs.fileURL == rhs.fileURL && lhs.isBrokenReference == rhs.isBrokenReference
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(sourceID)
    }

    /// Reference passed to NovaCut's `Clip.lutDeColor` (`<id>.cube` for bundled, absolute path for user-imported).
    var videoLUTReference: String? {
        if let builtIn { return builtIn.rawValue + ".cube" }
        if sourceID == .gtgColorGrading { return id + ".cube" }
        return fileURL?.path
    }
}

/// Result of importing a local sticker, LUT, effect preset, or template package.
nonisolated enum StudioAssetImportOutcome: Equatable, Sendable {
    case imported(id: String, displayName: String)
    case duplicate(existingID: String, displayName: String)
}

nonisolated enum StudioAssetImportError: Error, LocalizedError, Equatable, Sendable {
    case unreadableFile(String)
    case unsupportedImage(String)
    case imageTooLarge(Int, Int)
    case invalidLUT(String)
    case invalidTemplateOrPreset(String)
    case storageFailed(String)

    var errorDescription: String? {
        switch self {
        case .unreadableFile(let name): "无法读取文件「\(name)」，请检查文件位置与权限。"
        case .unsupportedImage(let name): "「\(name)」不是受支持的贴纸图像（支持 PNG / JPEG / HEIC / TIFF / WebP）。"
        case .imageTooLarge(let w, let h): "贴纸尺寸过大（\(w)×\(h)），请选择 4096 像素以内的图片。"
        case .invalidLUT(let detail): "无法解析 .cube 滤镜文件：\(detail)"
        case .invalidTemplateOrPreset(let detail): "无法导入模板或特效预设：\(detail)"
        case .storageFailed(let detail): "保存素材到本地素材库失败：\(detail)"
        }
    }
}

/// Persistent cross-module asset library managing built-in, verified open-source bundled packs,
/// user-imported assets, custom saved templates, and shareable privacy-safe template packages.
@MainActor
@Observable
final class StudioAssetLibrary {
    private static let currentIndexVersion = 1

    private struct BundledPackManifest: Decodable {
        struct StickerEntry: Decodable {
            let id: String
            let name: String
            let sourceID: String
            let relativePath: String
            let license: String
            let sha256: String
        }
        struct LUTEntry: Decodable {
            let id: String
            let name: String
            let subtitle: String
            let sourceID: String
            let relativePath: String
            let license: String
            let swatchRGB: [Double]
            let sha256: String
        }
        let schemaVersion: Int
        let stickers: [StickerEntry]
        let luts: [LUTEntry]
    }

    private struct UserStickerRecord: Codable, Equatable {
        let id: String
        let name: String
        let relativeFileName: String
        let sha256: String
        let addedAt: Date
    }

    private struct UserLUTRecord: Codable, Equatable {
        let id: String
        let name: String
        let subtitle: String
        let relativeFileName: String
        let sha256: String
        let addedAt: Date
    }

    private struct UserLibraryIndex: Codable {
        var schemaVersion: Int = 1
        var stickers: [UserStickerRecord] = []
        var luts: [UserLUTRecord] = []
        var effectPresets: [StudioEffectPreset] = []
        var photoTemplates: [StudioPhotoTemplateDefinition] = []
        var movieTemplates: [StudioMovieTemplateDefinition] = []
        var videoTemplates: [StudioVideoTemplateDefinition] = []
    }

    let rootDirectory: URL
    private let bundle: Bundle
    private var userIndex = UserLibraryIndex()

    private(set) var bundledStickers: [StudioStickerAsset] = []
    private(set) var bundledLUTs: [StudioLUTAsset] = []
    private(set) var userStickers: [StudioStickerAsset] = []
    private(set) var userLUTs: [StudioLUTAsset] = []
    private(set) var userEffectPresets: [StudioEffectPreset] = []
    private(set) var userPhotoTemplates: [StudioPhotoTemplateDefinition] = []
    private(set) var userMovieTemplates: [StudioMovieTemplateDefinition] = []
    private(set) var userVideoTemplates: [StudioVideoTemplateDefinition] = []
    private(set) var statusMessage: String?
    private(set) var lastErrorMessage: String?
    private(set) var revision: Int = 0

    private var indexFileURL: URL { rootDirectory.appendingPathComponent("index.json") }
    private var stickersDirectory: URL { rootDirectory.appendingPathComponent("Stickers", isDirectory: true) }
    private var lutsDirectory: URL { rootDirectory.appendingPathComponent("LUTs", isDirectory: true) }

    init(directory: URL, bundle: Bundle = .main) {
        self.rootDirectory = directory
        self.bundle = bundle
        loadBundledAssetPacks()
        loadUserLibrary()
    }

    // MARK: - Aggregated Views

    var allStickers: [StudioStickerAsset] {
        let builtIn = PhotoSticker.allCases.map { sticker in
            StudioStickerAsset(
                id: sticker.rawValue,
                name: sticker.displayName,
                sourceID: .builtin,
                license: StudioAssetSourceID.builtin.licenseLabel,
                fileURL: sticker.bundledURL(in: bundle),
                builtIn: sticker,
                sha256: nil,
                isBrokenReference: sticker.bundledURL(in: bundle) == nil
            )
        }
        return builtIn + bundledStickers + userStickers
    }

    var allLUTs: [StudioLUTAsset] {
        let builtIn = PhotoFilterPreset.allCases.map { preset in
            StudioLUTAsset(
                id: preset.rawValue,
                name: preset.displayName,
                subtitle: "拾光簿原创 17³ 调色滤镜",
                sourceID: .builtin,
                license: StudioAssetSourceID.builtin.licenseLabel,
                fileURL: preset.bundledURL(in: bundle),
                builtIn: preset,
                swatchRGB: preset.swatchRGB,
                sha256: nil,
                isBrokenReference: preset.bundledURL(in: bundle) == nil
            )
        }
        return builtIn + bundledLUTs + userLUTs
    }

    var allEffectPresets: [StudioEffectPreset] {
        StudioBuiltInExtensions.effectPresets + userEffectPresets
    }

    var allPhotoTemplates: [StudioPhotoTemplateDefinition] {
        let legacyBuiltIn: [StudioPhotoTemplateDefinition] = ((try? PhotoPrintTemplate.load(bundle: bundle)) ?? []).map { tpl in
            StudioPhotoTemplateDefinition(
                id: tpl.id,
                name: tpl.title,
                subtitle: tpl.kind == .poster ? "内置竖版海报 1200×1500" : "内置横版贺卡 1500×1000",
                sourceID: StudioAssetSourceID.builtin.rawValue,
                license: StudioAssetSourceID.builtin.licenseLabel,
                canvasWidth: tpl.kind.pixelWidth,
                canvasHeight: tpl.kind.pixelHeight,
                paperRGB: tpl.paperRGB,
                inkRGB: tpl.inkRGB,
                accentRGB: tpl.accentRGB,
                photoFrame: tpl.photo,
                headingFrame: tpl.heading,
                messageFrame: tpl.message,
                defaultHeading: "生日快乐",
                defaultMessage: "愿你岁岁常欢愉，万事皆胜意",
                stickerFrame: tpl.sticker,
                stickerAssetID: tpl.stickerID,
                effect: nil,
                usesPlaceholderMedia: true
            )
        }
        return legacyBuiltIn + StudioBuiltInExtensions.photoTemplates + userPhotoTemplates
    }

    var allMovieTemplates: [StudioMovieTemplateDefinition] {
        let builtIn: [StudioMovieTemplateDefinition] = ((try? BuiltInMemoryTemplateCatalog.load()) ?? []).map { desc in
            StudioMovieTemplateDefinition(
                id: desc.template.id,
                name: desc.template.name,
                subtitle: desc.subtitle,
                sourceID: StudioAssetSourceID.builtin.rawValue,
                license: StudioAssetSourceID.builtin.licenseLabel,
                template: desc.template,
                musicDisplayName: desc.musicTitle,
                usesPlaceholderMedia: true
            )
        }
        return builtIn + StudioBuiltInExtensions.movieTemplates() + userMovieTemplates
    }

    var allVideoTemplates: [StudioVideoTemplateDefinition] {
        StudioBuiltInExtensions.videoTemplates + userVideoTemplates
    }

    /// Extra movie templates beyond the 8 core built-in templates for `PhotoMovieSession`.
    var extraMovieDescriptors: [BuiltInTemplateDescriptor] {
        (StudioBuiltInExtensions.movieTemplates() + userMovieTemplates).map { item in
            BuiltInTemplateDescriptor(
                template: item.template,
                subtitle: item.subtitle,
                musicTitle: item.musicDisplayName,
                isRecommended: false
            )
        }
    }

    /// All valid LUTs formatted for NovaCut's clip inspector filter picker.
    var videoFilterChoices: [NovaCutWorkspaceView.FilterChoice] {
        allLUTs.compactMap { lut in
            guard !lut.isBrokenReference, let ref = lut.videoLUTReference else { return nil }
            let prefix = lut.sourceID == .builtin ? "" : "[\(lut.sourceID.displayName)] "
            return NovaCutWorkspaceView.FilterChoice(id: lut.id, name: prefix + lut.name, reference: ref)
        }
    }

    func stickers(for source: StudioAssetSourceID?) -> [StudioStickerAsset] {
        guard let source else { return allStickers }
        return allStickers.filter { $0.sourceID == source }
    }

    func luts(for source: StudioAssetSourceID?) -> [StudioLUTAsset] {
        guard let source else { return allLUTs }
        return allLUTs.filter { $0.sourceID == source }
    }

    func effectPresets(for source: StudioAssetSourceID?, target: StudioEffectTarget? = nil) -> [StudioEffectPreset] {
        allEffectPresets.filter { preset in
            let sourceMatches = source == nil || preset.sourceID == source?.rawValue
            let targetMatches: Bool = switch target {
            case nil, .shared: true
            case .photo: preset.target == .photo || preset.target == .shared
            case .video: preset.target == .video || preset.target == .shared
            }
            return sourceMatches && targetMatches
        }
    }

    func photoTemplates(for source: StudioAssetSourceID?) -> [StudioPhotoTemplateDefinition] {
        guard let source else { return allPhotoTemplates }
        return allPhotoTemplates.filter { $0.sourceID == source.rawValue }
    }

    func movieTemplates(for source: StudioAssetSourceID?) -> [StudioMovieTemplateDefinition] {
        guard let source else { return allMovieTemplates }
        return allMovieTemplates.filter { $0.sourceID == source.rawValue }
    }

    func videoTemplates(for source: StudioAssetSourceID?) -> [StudioVideoTemplateDefinition] {
        guard let source else { return allVideoTemplates }
        return allVideoTemplates.filter { $0.sourceID == source.rawValue }
    }

    // MARK: - Resolution & Reference Health

    func resolveStickerURL(id: String) -> URL? {
        guard let item = allStickers.first(where: { $0.id == id }), !item.isBrokenReference else { return nil }
        return item.fileURL
    }

    func stickerID(forLayerName layerName: String) -> String? {
        if let builtIn = PhotoSticker.matching(layerName: layerName) {
            return builtIn.rawValue
        }
        guard layerName.hasPrefix(PhotoSticker.layerNamePrefix) else { return nil }
        let suffix = String(layerName.dropFirst(PhotoSticker.layerNamePrefix.count))
        return allStickers.first(where: { $0.name == suffix && !$0.isBrokenReference })?.id
    }

    func resolveLUT(id: String) -> (name: String, url: URL)? {
        guard let item = allLUTs.first(where: { $0.id == id }), !item.isBrokenReference, let url = item.fileURL else {
            return nil
        }
        return (item.name, url)
    }

    func resolveVideoLUTReference(id: String?) -> String? {
        guard let id, !id.isEmpty else { return nil }
        guard let item = allLUTs.first(where: { $0.id == id }), !item.isBrokenReference else { return nil }
        return item.videoLUTReference
    }

    func brokenReferenceNotice(for photoTemplate: StudioPhotoTemplateDefinition) -> String? {
        var missing: [String] = []
        if let stickerID = photoTemplate.stickerAssetID, !stickerID.isEmpty, resolveStickerURL(id: stickerID) == nil {
            missing.append("贴纸（\(stickerID)）")
        }
        if let lutID = photoTemplate.effect?.lutID, !lutID.isEmpty, resolveLUT(id: lutID) == nil {
            missing.append("LUT（\(lutID)）")
        }
        return missing.isEmpty ? nil : "部分引用素材已缺失（\(missing.joined(separator: "、"))），应用时将安全跳过缺失项。"
    }

    func brokenReferenceNotice(for movieTemplate: StudioMovieTemplateDefinition) -> String? {
        let missingLUTs = Set(movieTemplate.template.scenes.compactMap(\.filterID)).filter {
            !$0.isEmpty && resolveLUT(id: $0) == nil
        }
        return missingLUTs.isEmpty ? nil : "引用滤镜已缺失（\(missingLUTs.sorted().joined(separator: "、"))），渲染时将回退为原色。"
    }

    func brokenReferenceNotice(for videoTemplate: StudioVideoTemplateDefinition) -> String? {
        if let lutID = videoTemplate.defaultLUTID, !lutID.isEmpty, resolveLUT(id: lutID) == nil {
            return "引用滤镜（\(lutID)）已缺失，应用时将保留原画面色彩。"
        }
        return nil
    }

    // MARK: - User Imports (Validation + SHA-256 Deduplication)

    @discardableResult
    func importSticker(from url: URL, customName: String? = nil) throws -> StudioAssetImportOutcome {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            throw StudioAssetImportError.unreadableFile(url.lastPathComponent)
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil),
              cgImage.width > 0, cgImage.height > 0 else {
            throw StudioAssetImportError.unsupportedImage(url.lastPathComponent)
        }
        guard cgImage.width <= 4096, cgImage.height <= 4096 else {
            throw StudioAssetImportError.imageTooLarge(cgImage.width, cgImage.height)
        }
        let pngData = try Self.encodePNG(cgImage)
        let digest = Self.sha256Hex(pngData)
        if let existing = allStickers.first(where: { $0.sha256 == digest && !$0.isBrokenReference }) {
            statusMessage = "已存在相同贴纸「\(existing.name)」，已自动去重。"
            lastErrorMessage = nil
            return .duplicate(existingID: existing.id, displayName: existing.name)
        }

        let displayName = (customName ?? url.deletingPathExtension().lastPathComponent)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = displayName.isEmpty ? "自定贴纸" : displayName
        let id = "user-sticker-\(digest.prefix(12))"
        let fileName = "\(id).png"
        try FileManager.default.createDirectory(at: stickersDirectory, withIntermediateDirectories: true)
        let destination = stickersDirectory.appendingPathComponent(fileName)
        do {
            try pngData.write(to: destination, options: .atomic)
        } catch {
            throw StudioAssetImportError.storageFailed(error.localizedDescription)
        }

        let record = UserStickerRecord(id: id, name: finalName, relativeFileName: fileName, sha256: digest, addedAt: Date())
        userIndex.stickers.removeAll { $0.id == id }
        userIndex.stickers.insert(record, at: 0)
        try saveUserIndex()
        rebuildUserSnapshots()
        statusMessage = "已导入贴纸「\(finalName)」。"
        lastErrorMessage = nil
        return .imported(id: id, displayName: finalName)
    }

    @discardableResult
    func importLUT(from url: URL, customName: String? = nil) throws -> StudioAssetImportOutcome {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            throw StudioAssetImportError.unreadableFile(url.lastPathComponent)
        }
        let rawData: Data
        do {
            rawData = try Data(contentsOf: url)
        } catch {
            throw StudioAssetImportError.unreadableFile(url.lastPathComponent)
        }
        guard let text = String(data: rawData, encoding: .utf8) else {
            throw StudioAssetImportError.invalidLUT("文件不是有效的 UTF-8 文本。")
        }
        do {
            _ = try ParsedCubeLUT.parse(text)
        } catch {
            throw StudioAssetImportError.invalidLUT(error.localizedDescription)
        }

        let digest = Self.sha256Hex(rawData)
        if let existing = allLUTs.first(where: { $0.sha256 == digest && !$0.isBrokenReference }) {
            statusMessage = "已存在相同 LUT 滤镜「\(existing.name)」，已自动去重。"
            lastErrorMessage = nil
            return .duplicate(existingID: existing.id, displayName: existing.name)
        }

        let displayName = (customName ?? url.deletingPathExtension().lastPathComponent)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = displayName.isEmpty ? "自定滤镜" : displayName
        let id = "user-lut-\(digest.prefix(12))"
        let fileName = "\(id).cube"
        try FileManager.default.createDirectory(at: lutsDirectory, withIntermediateDirectories: true)
        let destination = lutsDirectory.appendingPathComponent(fileName)
        do {
            try rawData.write(to: destination, options: .atomic)
        } catch {
            throw StudioAssetImportError.storageFailed(error.localizedDescription)
        }
        StudioLUTRegistry.register(id: id, url: destination)

        let record = UserLUTRecord(
            id: id,
            name: finalName,
            subtitle: "本机导入 .cube LUT",
            relativeFileName: fileName,
            sha256: digest,
            addedAt: Date()
        )
        userIndex.luts.removeAll { $0.id == id }
        userIndex.luts.insert(record, at: 0)
        try saveUserIndex()
        rebuildUserSnapshots()
        statusMessage = "已导入 LUT 滤镜「\(finalName)」，可在修图、短片与剪辑中使用。"
        lastErrorMessage = nil
        return .imported(id: id, displayName: finalName)
    }

    @discardableResult
    func importTemplateOrPreset(from url: URL) throws -> StudioAssetImportOutcome {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            throw StudioAssetImportError.unreadableFile(url.lastPathComponent)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw StudioAssetImportError.unreadableFile(url.lastPathComponent)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        // 1. Shareable `.iosps-pack` / `StudioTemplatePackage`
        if let rawPkg = try? decoder.decode(StudioTemplatePackage.self, from: data) {
            let pkg: StudioTemplatePackage
            do {
                pkg = try rawPkg.validated()
            } catch {
                throw StudioAssetImportError.invalidTemplateOrPreset(error.localizedDescription)
            }
            var remappedIDs: [String: String] = [:]
            for embedded in pkg.embeddedAssets {
                let bytes = try embedded.decodedData()
                switch embedded.kind {
                case .stickerPNG:
                    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(embedded.fileName)")
                    defer { try? FileManager.default.removeItem(at: tmp) }
                    try bytes.write(to: tmp)
                    let outcome = try importSticker(from: tmp, customName: embedded.displayName)
                    switch outcome {
                    case .imported(let newID, _), .duplicate(let newID, _):
                        remappedIDs[embedded.assetID] = newID
                    }
                case .cubeLUT:
                    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(embedded.fileName)")
                    defer { try? FileManager.default.removeItem(at: tmp) }
                    try bytes.write(to: tmp)
                    let outcome = try importLUT(from: tmp, customName: embedded.displayName)
                    switch outcome {
                    case .imported(let newID, _), .duplicate(let newID, _):
                        remappedIDs[embedded.assetID] = newID
                    }
                }
            }
            switch pkg.category {
            case .photoTemplates:
                guard var tpl = pkg.photoTemplate else { throw StudioAssetImportError.invalidTemplateOrPreset("缺少修图模板。") }
                if let oldSticker = tpl.stickerAssetID, let mapped = remappedIDs[oldSticker] {
                    tpl = StudioPhotoTemplateDefinition(
                        id: tpl.id, name: tpl.name, subtitle: tpl.subtitle, sourceID: StudioAssetSourceID.userImported.rawValue,
                        license: tpl.license, canvasWidth: tpl.canvasWidth, canvasHeight: tpl.canvasHeight,
                        paperRGB: tpl.paperRGB, inkRGB: tpl.inkRGB, accentRGB: tpl.accentRGB,
                        photoFrame: tpl.photoFrame, headingFrame: tpl.headingFrame, messageFrame: tpl.messageFrame,
                        defaultHeading: tpl.defaultHeading, defaultMessage: tpl.defaultMessage,
                        stickerFrame: tpl.stickerFrame, stickerAssetID: mapped, effect: tpl.effect,
                        usesPlaceholderMedia: tpl.usesPlaceholderMedia, createdAt: tpl.createdAt ?? Date()
                    )
                }
                if let oldLUT = tpl.effect?.lutID, let mapped = remappedIDs[oldLUT], var fx = tpl.effect {
                    fx.lutID = mapped
                    tpl = StudioPhotoTemplateDefinition(
                        id: tpl.id, name: tpl.name, subtitle: tpl.subtitle, sourceID: StudioAssetSourceID.userImported.rawValue,
                        license: tpl.license, canvasWidth: tpl.canvasWidth, canvasHeight: tpl.canvasHeight,
                        paperRGB: tpl.paperRGB, inkRGB: tpl.inkRGB, accentRGB: tpl.accentRGB,
                        photoFrame: tpl.photoFrame, headingFrame: tpl.headingFrame, messageFrame: tpl.messageFrame,
                        defaultHeading: tpl.defaultHeading, defaultMessage: tpl.defaultMessage,
                        stickerFrame: tpl.stickerFrame, stickerAssetID: tpl.stickerAssetID, effect: fx,
                        usesPlaceholderMedia: tpl.usesPlaceholderMedia, createdAt: tpl.createdAt ?? Date()
                    )
                }
                return try storeUserPhotoTemplate(tpl)
            case .movieTemplates:
                guard var tpl = pkg.movieTemplate else { throw StudioAssetImportError.invalidTemplateOrPreset("缺少短片模板。") }
                if let oldLUT = tpl.template.scenes.first?.filterID, let mapped = remappedIDs[oldLUT] {
                    tpl = StudioMovieTemplateDefinition(
                        id: tpl.id, name: tpl.name, subtitle: tpl.subtitle,
                        sourceID: StudioAssetSourceID.userImported.rawValue, license: tpl.license,
                        template: tpl.template.withFilterID(mapped), musicDisplayName: tpl.musicDisplayName,
                        usesPlaceholderMedia: true, createdAt: tpl.createdAt ?? Date()
                    )
                }
                return try storeUserMovieTemplate(tpl)
            case .videoTemplates:
                guard var tpl = pkg.videoTemplate else { throw StudioAssetImportError.invalidTemplateOrPreset("缺少剪辑模板。") }
                if let oldLUT = tpl.defaultLUTID, let mapped = remappedIDs[oldLUT] {
                    tpl = StudioVideoTemplateDefinition(
                        id: tpl.id, name: tpl.name, subtitle: tpl.subtitle,
                        sourceID: StudioAssetSourceID.userImported.rawValue, license: tpl.license,
                        framing: tpl.framing, fillMode: tpl.fillMode, fps: tpl.fps,
                        defaultTransitionKind: tpl.defaultTransitionKind,
                        defaultTransitionSeconds: tpl.defaultTransitionSeconds,
                        defaultLUTID: mapped, defaultLUTIntensity: tpl.defaultLUTIntensity,
                        defaultColor: tpl.defaultColor, musicAssetID: tpl.musicAssetID,
                        subtitlePresetName: tpl.subtitlePresetName, slots: tpl.slots,
                        usesPlaceholderMedia: true, createdAt: tpl.createdAt ?? Date()
                    )
                }
                return try storeUserVideoTemplate(tpl)
            case .effectPresets:
                guard let fx = pkg.effectPreset else { throw StudioAssetImportError.invalidTemplateOrPreset("缺少特效预设。") }
                return try storeUserEffectPreset(fx)
            case .stickers, .luts:
                throw StudioAssetImportError.invalidTemplateOrPreset("不受支持的模板包类型。")
            }
        }

        // 2. Standalone JSON formats (Effect Preset / Photo Template / Movie Template / Video Template / raw v1 MemoryTemplate)
        if let rawEffect = try? decoder.decode(StudioEffectPreset.self, from: data) {
            return try storeUserEffectPreset(try rawEffect.validated())
        }
        if let rawPhoto = try? decoder.decode(StudioPhotoTemplateDefinition.self, from: data) {
            return try storeUserPhotoTemplate(try rawPhoto.validated())
        }
        if let rawMovie = try? decoder.decode(StudioMovieTemplateDefinition.self, from: data) {
            return try storeUserMovieTemplate(try rawMovie.validated())
        }
        if let rawVideo = try? decoder.decode(StudioVideoTemplateDefinition.self, from: data) {
            return try storeUserVideoTemplate(try rawVideo.validated())
        }
        if let rawV1Movie = try? decoder.decode(MemoryTemplate.self, from: data) {
            let musicTitle = rawV1Movie.music.map { BuiltInMemoryTemplateCatalog.musicDisplayTitle(for: $0.assetID) } ?? "静音"
            let wrapped = StudioMovieTemplateDefinition(
                id: rawV1Movie.id,
                name: rawV1Movie.name,
                subtitle: "导入的短片模板 v1",
                sourceID: StudioAssetSourceID.userImported.rawValue,
                license: "用户自备",
                template: rawV1Movie,
                musicDisplayName: musicTitle,
                usesPlaceholderMedia: true,
                createdAt: Date()
            )
            return try storeUserMovieTemplate(try wrapped.validated())
        }

        throw StudioAssetImportError.invalidTemplateOrPreset("文件内容无效或版本不受支持（仅支持 schemaVersion 1 的模板包、模板或特效预设 JSON）。")
    }

    // MARK: - Save Current Work as Reusable Template / Preset

    @discardableResult
    func savePhotoTemplate(_ template: StudioPhotoTemplateDefinition) throws -> StudioAssetImportOutcome {
        try storeUserPhotoTemplate(try template.validated())
    }

    @discardableResult
    func saveMovieTemplate(_ template: StudioMovieTemplateDefinition) throws -> StudioAssetImportOutcome {
        try storeUserMovieTemplate(try template.validated())
    }

    @discardableResult
    func saveVideoTemplate(_ template: StudioVideoTemplateDefinition) throws -> StudioAssetImportOutcome {
        try storeUserVideoTemplate(try template.validated())
    }

    @discardableResult
    func saveEffectPreset(_ preset: StudioEffectPreset) throws -> StudioAssetImportOutcome {
        try storeUserEffectPreset(try preset.validated())
    }

    // MARK: - Export Shareable Privacy-Safe Package

    func exportTemplatePackage(
        category: StudioAssetCategory,
        id: String,
        includeCustomAssets: Bool = false,
        to destinationURL: URL
    ) throws -> StudioTemplatePackage {
        let privacyMode: StudioTemplatePackage.PrivacyMode = includeCustomAssets ? .includeSelectedCustomAssets : .placeholdersOnly
        var embedded: [StudioTemplatePackage.EmbeddedAsset] = []

        func appendStickerIfCustom(_ stickerID: String?) {
            guard includeCustomAssets, let stickerID,
                  let item = userStickers.first(where: { $0.id == stickerID && !$0.isBrokenReference }),
                  let url = item.fileURL,
                  let data = try? Data(contentsOf: url),
                  data.count <= StudioTemplatePackage.maxEmbeddedAssetBytes else { return }
            embedded.append(StudioTemplatePackage.EmbeddedAsset(
                assetID: item.id,
                displayName: item.name,
                kind: .stickerPNG,
                fileName: "\(item.id).png",
                sha256: item.sha256 ?? Self.sha256Hex(data),
                dataBase64: data.base64EncodedString()
            ))
        }

        func appendLUTIfCustom(_ lutID: String?) {
            guard includeCustomAssets, let lutID,
                  let item = userLUTs.first(where: { $0.id == lutID && !$0.isBrokenReference }),
                  let url = item.fileURL,
                  let data = try? Data(contentsOf: url),
                  data.count <= StudioTemplatePackage.maxEmbeddedAssetBytes else { return }
            embedded.append(StudioTemplatePackage.EmbeddedAsset(
                assetID: item.id,
                displayName: item.name,
                kind: .cubeLUT,
                fileName: "\(item.id).cube",
                sha256: item.sha256 ?? Self.sha256Hex(data),
                dataBase64: data.base64EncodedString()
            ))
        }

        let pkg: StudioTemplatePackage
        switch category {
        case .photoTemplates:
            guard let tpl = allPhotoTemplates.first(where: { $0.id == id }) else {
                throw StudioAssetImportError.invalidTemplateOrPreset("找不到指定的修图模板。")
            }
            appendStickerIfCustom(tpl.stickerAssetID)
            appendLUTIfCustom(tpl.effect?.lutID)
            pkg = StudioTemplatePackage(category: .photoTemplates, privacyMode: privacyMode, photoTemplate: tpl, embeddedAssets: embedded)
        case .movieTemplates:
            guard let tpl = allMovieTemplates.first(where: { $0.id == id }) else {
                throw StudioAssetImportError.invalidTemplateOrPreset("找不到指定的短片模板。")
            }
            for filterID in Set(tpl.template.scenes.compactMap(\.filterID)) {
                appendLUTIfCustom(filterID)
            }
            pkg = StudioTemplatePackage(category: .movieTemplates, privacyMode: privacyMode, movieTemplate: tpl, embeddedAssets: embedded)
        case .videoTemplates:
            guard let tpl = allVideoTemplates.first(where: { $0.id == id }) else {
                throw StudioAssetImportError.invalidTemplateOrPreset("找不到指定的剪辑模板。")
            }
            appendLUTIfCustom(tpl.defaultLUTID)
            pkg = StudioTemplatePackage(category: .videoTemplates, privacyMode: privacyMode, videoTemplate: tpl, embeddedAssets: embedded)
        case .effectPresets:
            guard let fx = allEffectPresets.first(where: { $0.id == id }) else {
                throw StudioAssetImportError.invalidTemplateOrPreset("找不到指定的特效预设。")
            }
            appendLUTIfCustom(fx.photo?.lutID)
            appendLUTIfCustom(fx.video?.lutID)
            pkg = StudioTemplatePackage(category: .effectPresets, privacyMode: privacyMode, effectPreset: fx, embeddedAssets: embedded)
        case .stickers, .luts:
            throw StudioAssetImportError.invalidTemplateOrPreset("贴纸与 LUT 请直接导出文件。")
        }

        let json = try StudioTemplatePackage.encodeJSON(pkg)
        let scoped = destinationURL.startAccessingSecurityScopedResource()
        defer { if scoped { destinationURL.stopAccessingSecurityScopedResource() } }
        try FileManager.default.createDirectory(at: destinationURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try json.write(to: destinationURL, options: .atomic)
        statusMessage = includeCustomAssets
            ? "已导出可分享模板包（含所选自定贴纸/LUT，不含个人照片与视频）。"
            : "已导出隐私安全模板包（默认仅使用素材占位符，不含原工程和个人媒体）。"
        lastErrorMessage = nil
        return pkg
    }

    // MARK: - Deletion & Refresh

    func deleteUserItem(category: StudioAssetCategory, id: String) {
        switch category {
        case .stickers:
            if let record = userIndex.stickers.first(where: { $0.id == id }) {
                try? FileManager.default.removeItem(at: stickersDirectory.appendingPathComponent(record.relativeFileName))
                userIndex.stickers.removeAll { $0.id == id }
            }
        case .luts:
            if let record = userIndex.luts.first(where: { $0.id == id }) {
                try? FileManager.default.removeItem(at: lutsDirectory.appendingPathComponent(record.relativeFileName))
                userIndex.luts.removeAll { $0.id == id }
            }
        case .effectPresets:
            userIndex.effectPresets.removeAll { $0.id == id }
        case .photoTemplates:
            userIndex.photoTemplates.removeAll { $0.id == id }
        case .movieTemplates:
            userIndex.movieTemplates.removeAll { $0.id == id }
        case .videoTemplates:
            userIndex.videoTemplates.removeAll { $0.id == id }
        }
        try? saveUserIndex()
        rebuildUserSnapshots()
        statusMessage = "已移除本地素材项。"
    }

    func reload() {
        loadBundledAssetPacks()
        loadUserLibrary()
    }

    // MARK: - Internal Storage

    private func storeUserEffectPreset(_ preset: StudioEffectPreset) throws -> StudioAssetImportOutcome {
        if let existing = userIndex.effectPresets.first(where: { $0.id == preset.id || ($0.name == preset.name && $0.photo == preset.photo && $0.video == preset.video) }) {
            statusMessage = "已存在相同特效预设「\(existing.name)」，已自动去重。"
            return .duplicate(existingID: existing.id, displayName: existing.name)
        }
        userIndex.effectPresets.insert(preset, at: 0)
        try saveUserIndex()
        rebuildUserSnapshots()
        statusMessage = "已保存特效预设「\(preset.name)」。"
        lastErrorMessage = nil
        return .imported(id: preset.id, displayName: preset.name)
    }

    private func storeUserPhotoTemplate(_ template: StudioPhotoTemplateDefinition) throws -> StudioAssetImportOutcome {
        if let existing = userIndex.photoTemplates.first(where: { $0.id == template.id }) {
            statusMessage = "已存在相同修图模板「\(existing.name)」，已自动去重。"
            return .duplicate(existingID: existing.id, displayName: existing.name)
        }
        userIndex.photoTemplates.insert(template, at: 0)
        try saveUserIndex()
        rebuildUserSnapshots()
        statusMessage = "已保存修图模板「\(template.name)」。"
        lastErrorMessage = nil
        return .imported(id: template.id, displayName: template.name)
    }

    private func storeUserMovieTemplate(_ template: StudioMovieTemplateDefinition) throws -> StudioAssetImportOutcome {
        if let existing = userIndex.movieTemplates.first(where: { $0.id == template.id }) {
            statusMessage = "已存在相同短片模板「\(existing.name)」，已自动去重。"
            return .duplicate(existingID: existing.id, displayName: existing.name)
        }
        userIndex.movieTemplates.insert(template, at: 0)
        try saveUserIndex()
        rebuildUserSnapshots()
        statusMessage = "已保存回忆短片模板「\(template.name)」。"
        lastErrorMessage = nil
        return .imported(id: template.id, displayName: template.name)
    }

    private func storeUserVideoTemplate(_ template: StudioVideoTemplateDefinition) throws -> StudioAssetImportOutcome {
        if let existing = userIndex.videoTemplates.first(where: { $0.id == template.id }) {
            statusMessage = "已存在相同剪辑模板「\(existing.name)」，已自动去重。"
            return .duplicate(existingID: existing.id, displayName: existing.name)
        }
        userIndex.videoTemplates.insert(template, at: 0)
        try saveUserIndex()
        rebuildUserSnapshots()
        statusMessage = "已保存视频剪辑模板「\(template.name)」。"
        lastErrorMessage = nil
        return .imported(id: template.id, displayName: template.name)
    }

    private func loadBundledAssetPacks() {
        guard let manifestURL = bundle.url(forResource: "catalog", withExtension: "json", subdirectory: "AssetPacks"),
              let data = try? Data(contentsOf: manifestURL),
              let manifest = try? JSONDecoder().decode(BundledPackManifest.self, from: data),
              manifest.schemaVersion == 1,
              let assetPacksRoot = bundle.resourceURL?.appendingPathComponent("AssetPacks", isDirectory: true) else {
            bundledStickers = []
            bundledLUTs = []
            return
        }

        bundledStickers = manifest.stickers.compactMap { entry in
            guard let source = StudioAssetSourceID(rawValue: entry.sourceID) else { return nil }
            let url = assetPacksRoot.appendingPathComponent(entry.relativePath)
            let readable = FileManager.default.isReadableFile(atPath: url.path)
            return StudioStickerAsset(
                id: entry.id,
                name: entry.name,
                sourceID: source,
                license: entry.license,
                fileURL: readable ? url : nil,
                builtIn: nil,
                sha256: entry.sha256,
                isBrokenReference: !readable
            )
        }

        bundledLUTs = manifest.luts.compactMap { entry in
            guard let source = StudioAssetSourceID(rawValue: entry.sourceID) else { return nil }
            let url = assetPacksRoot.appendingPathComponent(entry.relativePath)
            let readable = FileManager.default.isReadableFile(atPath: url.path)
            if readable {
                StudioLUTRegistry.register(id: entry.id, url: url)
            }
            let r = entry.swatchRGB.count > 0 ? entry.swatchRGB[0] : 0.45
            let g = entry.swatchRGB.count > 1 ? entry.swatchRGB[1] : 0.50
            let b = entry.swatchRGB.count > 2 ? entry.swatchRGB[2] : 0.55
            return StudioLUTAsset(
                id: entry.id,
                name: entry.name,
                subtitle: entry.subtitle,
                sourceID: source,
                license: entry.license,
                fileURL: readable ? url : nil,
                builtIn: nil,
                swatchRGB: (r, g, b),
                sha256: entry.sha256,
                isBrokenReference: !readable
            )
        }
    }

    private func loadUserLibrary() {
        guard FileManager.default.fileExists(atPath: indexFileURL.path) else {
            userIndex = UserLibraryIndex()
            rebuildUserSnapshots()
            return
        }
        do {
            let data = try Data(contentsOf: indexFileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let decoded = try decoder.decode(UserLibraryIndex.self, from: data)
            guard decoded.schemaVersion == Self.currentIndexVersion else {
                lastErrorMessage = "本地素材库索引版本不兼容，已保留磁盘文件。"
                userIndex = UserLibraryIndex()
                rebuildUserSnapshots()
                return
            }
            userIndex = decoded
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "本地素材库索引读取失败，已保留原目录以防数据丢失。"
            userIndex = UserLibraryIndex()
        }
        rebuildUserSnapshots()
    }

    private func saveUserIndex() throws {
        try FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(userIndex)
        try data.write(to: indexFileURL, options: .atomic)
    }

    private func rebuildUserSnapshots() {
        userStickers = userIndex.stickers.map { rec in
            let url = stickersDirectory.appendingPathComponent(rec.relativeFileName)
            let readable = FileManager.default.isReadableFile(atPath: url.path)
            return StudioStickerAsset(
                id: rec.id,
                name: rec.name,
                sourceID: .userImported,
                license: StudioAssetSourceID.userImported.licenseLabel,
                fileURL: readable ? url : nil,
                builtIn: nil,
                sha256: rec.sha256,
                isBrokenReference: !readable
            )
        }
        userLUTs = userIndex.luts.map { rec in
            let url = lutsDirectory.appendingPathComponent(rec.relativeFileName)
            let readable = FileManager.default.isReadableFile(atPath: url.path)
            if readable {
                StudioLUTRegistry.register(id: rec.id, url: url)
            }
            return StudioLUTAsset(
                id: rec.id,
                name: rec.name,
                subtitle: rec.subtitle,
                sourceID: .userImported,
                license: StudioAssetSourceID.userImported.licenseLabel,
                fileURL: readable ? url : nil,
                builtIn: nil,
                swatchRGB: (0.58, 0.50, 0.44),
                sha256: rec.sha256,
                isBrokenReference: !readable
            )
        }
        userEffectPresets = userIndex.effectPresets
        userPhotoTemplates = userIndex.photoTemplates
        userMovieTemplates = userIndex.movieTemplates
        userVideoTemplates = userIndex.videoTemplates
        revision += 1
    }

    private nonisolated static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private nonisolated static func encodePNG(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            throw StudioAssetImportError.storageFailed("无法初始化 PNG 编码器。")
        }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw StudioAssetImportError.storageFailed("无法编码贴纸为 PNG。")
        }
        return data as Data
    }
}
