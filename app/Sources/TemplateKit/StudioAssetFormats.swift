import BirthdayCore
import Foundation

/// Validation errors for versioned studio effect presets, cross-module templates, and shareable template packages.
public enum StudioAssetFormatError: Error, LocalizedError, Equatable, Sendable {
    case unsupportedVersion(Int)
    case invalidPayload(String)
    case unsafeFileName(String)
    case embeddedAssetTooLarge(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedVersion(let version):
            return "不支持的模板或预设格式版本（v\(version)）。"
        case .invalidPayload(let detail):
            return detail
        case .unsafeFileName(let name):
            return "模板包内的附件名称不安全：\(name)。"
        case .embeddedAssetTooLarge(let name):
            return "模板包内的附件超过大小限制：\(name)。"
        }
    }
}

/// Identifies where an asset, effect preset, or template originated.
public enum StudioAssetSourceID: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case builtin = "iosps-builtin"
    case fluentEmoji = "fluentui-emoji"
    case notoEmoji = "noto-emoji"
    case gtgColorGrading = "gtg-color-grading"
    case userImported = "user-imported"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .builtin: "拾光簿内置"
        case .fluentEmoji: "Fluent 3D 表情"
        case .notoEmoji: "Noto 彩色表情"
        case .gtgColorGrading: "GTG 电影 LUT"
        case .userImported: "本机导入"
        }
    }

    public var licenseLabel: String {
        switch self {
        case .builtin: "CC0-1.0 / MIT"
        case .fluentEmoji: "MIT"
        case .notoEmoji: "Apache-2.0 / OFL-1.1"
        case .gtgColorGrading: "CC0-1.0"
        case .userImported: "用户自备"
        }
    }

    public var upstreamURLString: String? {
        switch self {
        case .builtin:
            "https://github.com/yuexuanchi-sys/iosps-studio"
        case .fluentEmoji:
            "https://github.com/microsoft/fluentui-emoji/tree/1ffb34c752ecf5d402f04cfb4b392c77f57c54bc"
        case .notoEmoji:
            "https://github.com/googlefonts/noto-emoji/tree/99701e07d3d1fe1bdbcdb14964547f0fd592966f"
        case .gtgColorGrading:
            "https://github.com/darkyboys/gtg-color-grading/tree/62fe12d95099b6ce4b0e495e80a13b3f85e23017"
        case .userImported:
            nil
        }
    }
}

/// Supported reusable categories across Photo, Memory Movie, and Video Editor workflows.
public enum StudioAssetCategory: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case stickers
    case luts
    case effectPresets
    case photoTemplates
    case movieTemplates
    case videoTemplates

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .stickers: "贴纸"
        case .luts: "LUT 滤镜"
        case .effectPresets: "特效预设"
        case .photoTemplates: "修图模板"
        case .movieTemplates: "短片模板"
        case .videoTemplates: "剪辑模板"
        }
    }

    public var symbolName: String {
        switch self {
        case .stickers: "face.smiling"
        case .luts: "camera.filters"
        case .effectPresets: "wand.and.stars"
        case .photoTemplates: "rectangle.portrait.on.rectangle.portrait"
        case .movieTemplates: "film.stack"
        case .videoTemplates: "scissors"
        }
    }
}

/// Target workflow for an effect preset.
public enum StudioEffectTarget: String, Codable, Equatable, Hashable, Sendable {
    case photo
    case video
    case shared

    public var displayName: String {
        switch self {
        case .photo: "修图"
        case .video: "视频剪辑"
        case .shared: "修图与剪辑"
        }
    }
}

/// Versioned non-destructive photo grading/filter parameters supported by Compositor.
public struct StudioPhotoEffectParameters: Codable, Equatable, Hashable, Sendable {
    public var brightness: Double
    public var contrast: Double
    public var saturation: Double
    public var exposure: Double
    public var temperature: Double
    public var highlights: Double
    public var shadows: Double
    public var sharpen: Double
    public var vignette: Double
    public var lutID: String?
    public var lutIntensity: Double
    public var bloomAmount: Double
    public var bloomRadius: Double

    public init(
        brightness: Double = 0,
        contrast: Double = 0,
        saturation: Double = 0,
        exposure: Double = 0,
        temperature: Double = 0,
        highlights: Double = 0,
        shadows: Double = 0,
        sharpen: Double = 0,
        vignette: Double = 0,
        lutID: String? = nil,
        lutIntensity: Double = 1.0,
        bloomAmount: Double = 0,
        bloomRadius: Double = 24
    ) {
        self.brightness = brightness
        self.contrast = contrast
        self.saturation = saturation
        self.exposure = exposure
        self.temperature = temperature
        self.highlights = highlights
        self.shadows = shadows
        self.sharpen = sharpen
        self.vignette = vignette
        self.lutID = lutID
        self.lutIntensity = lutIntensity
        self.bloomAmount = bloomAmount
        self.bloomRadius = bloomRadius
    }

    public var hasBasicAdjustments: Bool {
        abs(brightness) > 0.001 || abs(contrast) > 0.001 || abs(saturation) > 0.001
            || abs(exposure) > 0.001 || abs(temperature) > 0.001 || abs(highlights) > 0.001
            || abs(shadows) > 0.001 || sharpen > 0.001 || vignette > 0.001
    }

    public var hasBloom: Bool {
        bloomAmount > 0.001
    }

    public var isValid: Bool {
        let values = [brightness, contrast, saturation, exposure, temperature, highlights, shadows, sharpen, vignette, lutIntensity, bloomAmount, bloomRadius]
        guard values.allSatisfy(\.isFinite) else { return false }
        return (-100...100).contains(brightness)
            && (-100...100).contains(contrast)
            && (-100...100).contains(saturation)
            && (-2...2).contains(exposure)
            && (-100...100).contains(temperature)
            && (-100...100).contains(highlights)
            && (-100...100).contains(shadows)
            && (0...100).contains(sharpen)
            && (0...100).contains(vignette)
            && (0...1).contains(lutIntensity)
            && (0...100).contains(bloomAmount)
            && (1...120).contains(bloomRadius)
    }
}

/// Versioned clip grading & transition parameters supported by NovaCut.
public struct StudioVideoEffectParameters: Codable, Equatable, Hashable, Sendable {
    public var exposure: Double
    public var contrast: Double
    public var saturation: Double
    public var vignette: Double
    public var blur: Double
    public var lutID: String?
    public var lutIntensity: Double
    public var transitionKind: String?
    public var transitionSeconds: Double?

    public init(
        exposure: Double = 0,
        contrast: Double = 0,
        saturation: Double = 0,
        vignette: Double = 0,
        blur: Double = 0,
        lutID: String? = nil,
        lutIntensity: Double = 1.0,
        transitionKind: String? = nil,
        transitionSeconds: Double? = nil
    ) {
        self.exposure = exposure
        self.contrast = contrast
        self.saturation = saturation
        self.vignette = vignette
        self.blur = blur
        self.lutID = lutID
        self.lutIntensity = lutIntensity
        self.transitionKind = transitionKind
        self.transitionSeconds = transitionSeconds
    }

    public var isValid: Bool {
        let values = [exposure, contrast, saturation, vignette, blur, lutIntensity]
        guard values.allSatisfy(\.isFinite) else { return false }
        if let transitionSeconds {
            guard transitionSeconds.isFinite, (0.05...5.0).contains(transitionSeconds) else { return false }
        }
        return (-100...100).contains(exposure)
            && (-100...100).contains(contrast)
            && (-100...100).contains(saturation)
            && (0...100).contains(vignette)
            && (0...100).contains(blur)
            && (0...1).contains(lutIntensity)
    }
}

/// Versioned effect preset (`.iosps-fx.json`, schemaVersion = 1).
public struct StudioEffectPreset: Codable, Equatable, Identifiable, Hashable, Sendable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let id: String
    public let name: String
    public let subtitle: String
    public let target: StudioEffectTarget
    public let sourceID: String
    public let license: String
    public let photo: StudioPhotoEffectParameters?
    public let video: StudioVideoEffectParameters?
    public let createdAt: Date?

    public init(
        id: String,
        name: String,
        subtitle: String,
        target: StudioEffectTarget,
        sourceID: String = StudioAssetSourceID.userImported.rawValue,
        license: String = "用户自备",
        photo: StudioPhotoEffectParameters? = nil,
        video: StudioVideoEffectParameters? = nil,
        createdAt: Date? = nil
    ) {
        self.schemaVersion = Self.currentSchemaVersion
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.target = target
        self.sourceID = sourceID
        self.license = license
        self.photo = photo
        self.video = video
        self.createdAt = createdAt
    }

    public func validated() throws -> StudioEffectPreset {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw StudioAssetFormatError.unsupportedVersion(schemaVersion)
        }
        guard !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw StudioAssetFormatError.invalidPayload("特效预设缺少有效标识或名称。")
        }
        if let photo, !photo.isValid {
            throw StudioAssetFormatError.invalidPayload("修图特效参数超出合法范围。")
        }
        if let video, !video.isValid {
            throw StudioAssetFormatError.invalidPayload("剪辑特效参数超出合法范围。")
        }
        switch target {
        case .photo:
            guard photo != nil else { throw StudioAssetFormatError.invalidPayload("修图特效预设缺少修图参数。") }
        case .video:
            guard video != nil else { throw StudioAssetFormatError.invalidPayload("剪辑特效预设缺少剪辑参数。") }
        case .shared:
            guard photo != nil || video != nil else { throw StudioAssetFormatError.invalidPayload("共享特效预设缺少参数内容。") }
        }
        return self
    }
}

/// Reusable photo layout & grading template (`schemaVersion = 1`). Uses a normalized placeholder frame by default.
public struct StudioPhotoTemplateDefinition: Codable, Equatable, Identifiable, Sendable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let id: String
    public let name: String
    public let subtitle: String
    public let sourceID: String
    public let license: String
    public let canvasWidth: Int
    public let canvasHeight: Int
    public let paperRGB: UInt32
    public let inkRGB: UInt32
    public let accentRGB: UInt32
    public let photoFrame: BirthdayPrintFrame
    public let headingFrame: BirthdayPrintFrame
    public let messageFrame: BirthdayPrintFrame
    public let defaultHeading: String
    public let defaultMessage: String
    public let stickerFrame: BirthdayPrintFrame?
    public let stickerAssetID: String?
    public let effect: StudioPhotoEffectParameters?
    public let usesPlaceholderMedia: Bool
    public let createdAt: Date?

    public init(
        id: String,
        name: String,
        subtitle: String,
        sourceID: String = StudioAssetSourceID.userImported.rawValue,
        license: String = "用户自备",
        canvasWidth: Int = 1200,
        canvasHeight: Int = 1500,
        paperRGB: UInt32 = 0xFFF3E2,
        inkRGB: UInt32 = 0x35241F,
        accentRGB: UInt32 = 0xD98B6C,
        photoFrame: BirthdayPrintFrame = BirthdayPrintFrame(x: 0.10, y: 0.22, width: 0.80, height: 0.56),
        headingFrame: BirthdayPrintFrame = BirthdayPrintFrame(x: 0.09, y: 0.06, width: 0.72, height: 0.12),
        messageFrame: BirthdayPrintFrame = BirthdayPrintFrame(x: 0.12, y: 0.82, width: 0.76, height: 0.12),
        defaultHeading: String = "拾光留念",
        defaultMessage: String = "把喜欢的瞬间留在这一页",
        stickerFrame: BirthdayPrintFrame? = BirthdayPrintFrame(x: 0.78, y: 0.06, width: 0.14, height: 0.14),
        stickerAssetID: String? = nil,
        effect: StudioPhotoEffectParameters? = nil,
        usesPlaceholderMedia: Bool = true,
        createdAt: Date? = nil
    ) {
        self.schemaVersion = Self.currentSchemaVersion
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.sourceID = sourceID
        self.license = license
        self.canvasWidth = canvasWidth
        self.canvasHeight = canvasHeight
        self.paperRGB = paperRGB
        self.inkRGB = inkRGB
        self.accentRGB = accentRGB
        self.photoFrame = photoFrame
        self.headingFrame = headingFrame
        self.messageFrame = messageFrame
        self.defaultHeading = defaultHeading
        self.defaultMessage = defaultMessage
        self.stickerFrame = stickerFrame
        self.stickerAssetID = stickerAssetID
        self.effect = effect
        self.usesPlaceholderMedia = usesPlaceholderMedia
        self.createdAt = createdAt
    }

    public func validated() throws -> StudioPhotoTemplateDefinition {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw StudioAssetFormatError.unsupportedVersion(schemaVersion)
        }
        guard !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw StudioAssetFormatError.invalidPayload("修图模板缺少标识或名称。")
        }
        guard (64...8192).contains(canvasWidth), (64...8192).contains(canvasHeight) else {
            throw StudioAssetFormatError.invalidPayload("修图模板画布尺寸超出允许范围（64–8192 像素）。")
        }
        guard [paperRGB, inkRGB, accentRGB].allSatisfy({ $0 <= 0xFF_FFFF }) else {
            throw StudioAssetFormatError.invalidPayload("修图模板配色数值无效。")
        }
        guard photoFrame.isValid, headingFrame.isValid, messageFrame.isValid else {
            throw StudioAssetFormatError.invalidPayload("修图模板布局区域越界。")
        }
        if let stickerFrame, !stickerFrame.isValid {
            throw StudioAssetFormatError.invalidPayload("修图模板贴纸区域越界。")
        }
        if let effect, !effect.isValid {
            throw StudioAssetFormatError.invalidPayload("修图模板内含无效特效参数。")
        }
        return self
    }
}

/// Reusable memory movie template definition wrapping v1 `MemoryTemplate`.
public struct StudioMovieTemplateDefinition: Codable, Equatable, Identifiable, Sendable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let id: String
    public let name: String
    public let subtitle: String
    public let sourceID: String
    public let license: String
    public let template: MemoryTemplate
    public let musicDisplayName: String
    public let usesPlaceholderMedia: Bool
    public let createdAt: Date?

    public init(
        id: String,
        name: String,
        subtitle: String,
        sourceID: String = StudioAssetSourceID.userImported.rawValue,
        license: String = "用户自备",
        template: MemoryTemplate,
        musicDisplayName: String,
        usesPlaceholderMedia: Bool = true,
        createdAt: Date? = nil
    ) {
        self.schemaVersion = Self.currentSchemaVersion
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.sourceID = sourceID
        self.license = license
        self.template = template
        self.musicDisplayName = musicDisplayName
        self.usesPlaceholderMedia = usesPlaceholderMedia
        self.createdAt = createdAt
    }

    public func validated() throws -> StudioMovieTemplateDefinition {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw StudioAssetFormatError.unsupportedVersion(schemaVersion)
        }
        guard !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !template.scenes.isEmpty else {
            throw StudioAssetFormatError.invalidPayload("短片模板缺少名称或镜头配置。")
        }
        return self
    }
}

/// One privacy-safe placeholder clip slot inside a reusable video editing template.
public struct StudioVideoTemplateSlot: Codable, Equatable, Hashable, Sendable {
    public let label: String
    public let durationSeconds: Double
    public let speed: Double
    public let lutID: String?
    public let lutIntensity: Double
    public let color: StudioVideoEffectParameters?
    public let captionText: String?

    public init(
        label: String,
        durationSeconds: Double,
        speed: Double = 1.0,
        lutID: String? = nil,
        lutIntensity: Double = 1.0,
        color: StudioVideoEffectParameters? = nil,
        captionText: String? = nil
    ) {
        self.label = label
        self.durationSeconds = durationSeconds
        self.speed = speed
        self.lutID = lutID
        self.lutIntensity = lutIntensity
        self.color = color
        self.captionText = captionText
    }

    public var isValid: Bool {
        !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && durationSeconds.isFinite && (0.2...600.0).contains(durationSeconds)
            && speed.isFinite && (0.25...4.0).contains(speed)
            && lutIntensity.isFinite && (0...1).contains(lutIntensity)
            && (color?.isValid ?? true)
    }
}

/// Reusable video editing workflow template (`schemaVersion = 1`). Stores structure/style slots instead of personal media.
public struct StudioVideoTemplateDefinition: Codable, Equatable, Identifiable, Sendable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let id: String
    public let name: String
    public let subtitle: String
    public let sourceID: String
    public let license: String
    /// Matches NovaCut `EncuadreDeProyecto.rawValue`: `horizontal`, `vertical`, `cuadrado`.
    public let framing: String
    /// Matches NovaCut `RellenoDeEncuadre.rawValue`: `desenfoque`, `cubrir`.
    public let fillMode: String
    public let fps: Int
    public let defaultTransitionKind: String?
    public let defaultTransitionSeconds: Double
    public let defaultLUTID: String?
    public let defaultLUTIntensity: Double
    public let defaultColor: StudioVideoEffectParameters?
    public let musicAssetID: String?
    public let subtitlePresetName: String?
    public let slots: [StudioVideoTemplateSlot]
    public let usesPlaceholderMedia: Bool
    public let createdAt: Date?

    public init(
        id: String,
        name: String,
        subtitle: String,
        sourceID: String = StudioAssetSourceID.userImported.rawValue,
        license: String = "用户自备",
        framing: String = "horizontal",
        fillMode: String = "desenfoque",
        fps: Int = 30,
        defaultTransitionKind: String? = "disolucion",
        defaultTransitionSeconds: Double = 0.5,
        defaultLUTID: String? = nil,
        defaultLUTIntensity: Double = 1.0,
        defaultColor: StudioVideoEffectParameters? = nil,
        musicAssetID: String? = nil,
        subtitlePresetName: String? = nil,
        slots: [StudioVideoTemplateSlot] = [],
        usesPlaceholderMedia: Bool = true,
        createdAt: Date? = nil
    ) {
        self.schemaVersion = Self.currentSchemaVersion
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.sourceID = sourceID
        self.license = license
        self.framing = framing
        self.fillMode = fillMode
        self.fps = fps
        self.defaultTransitionKind = defaultTransitionKind
        self.defaultTransitionSeconds = defaultTransitionSeconds
        self.defaultLUTID = defaultLUTID
        self.defaultLUTIntensity = defaultLUTIntensity
        self.defaultColor = defaultColor
        self.musicAssetID = musicAssetID
        self.subtitlePresetName = subtitlePresetName
        self.slots = slots
        self.usesPlaceholderMedia = usesPlaceholderMedia
        self.createdAt = createdAt
    }

    public func validated() throws -> StudioVideoTemplateDefinition {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw StudioAssetFormatError.unsupportedVersion(schemaVersion)
        }
        guard !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw StudioAssetFormatError.invalidPayload("剪辑模板缺少标识或名称。")
        }
        guard ["horizontal", "vertical", "cuadrado"].contains(framing) else {
            throw StudioAssetFormatError.invalidPayload("剪辑模板画幅不受支持：\(framing)。")
        }
        guard ["desenfoque", "cubrir"].contains(fillMode) else {
            throw StudioAssetFormatError.invalidPayload("剪辑模板填充模式不受支持：\(fillMode)。")
        }
        guard (1...120).contains(fps),
              defaultTransitionSeconds.isFinite, (0.0...5.0).contains(defaultTransitionSeconds),
              defaultLUTIntensity.isFinite, (0.0...1.0).contains(defaultLUTIntensity) else {
            throw StudioAssetFormatError.invalidPayload("剪辑模板帧率、转场或滤镜参数无效。")
        }
        if let defaultColor, !defaultColor.isValid {
            throw StudioAssetFormatError.invalidPayload("剪辑模板色彩参数超出合法范围。")
        }
        guard slots.allSatisfy(\.isValid) else {
            throw StudioAssetFormatError.invalidPayload("剪辑模板包含无效的占位片段。")
        }
        return self
    }
}

/// Shareable self-contained template package (`.iosps-pack`, JSON v1).
/// Defaults to `placeholdersOnly` so personal photos, videos, and local file paths are never exported.
public struct StudioTemplatePackage: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1
    public static let maxEmbeddedAssetBytes = 4 * 1024 * 1024

    public enum PrivacyMode: String, Codable, Equatable, Sendable {
        case placeholdersOnly
        case includeSelectedCustomAssets
    }

    public enum EmbeddedAssetKind: String, Codable, Equatable, Sendable {
        case stickerPNG
        case cubeLUT
    }

    public struct EmbeddedAsset: Codable, Equatable, Sendable {
        public let assetID: String
        public let displayName: String
        public let kind: EmbeddedAssetKind
        public let fileName: String
        public let sha256: String
        public let dataBase64: String

        public init(
            assetID: String,
            displayName: String,
            kind: EmbeddedAssetKind,
            fileName: String,
            sha256: String,
            dataBase64: String
        ) {
            self.assetID = assetID
            self.displayName = displayName
            self.kind = kind
            self.fileName = fileName
            self.sha256 = sha256
            self.dataBase64 = dataBase64
        }

        public func decodedData() throws -> Data {
            guard !fileName.isEmpty,
                  !fileName.contains("/"), !fileName.contains("\\"), !fileName.contains(".."), !fileName.contains(":") else {
                throw StudioAssetFormatError.unsafeFileName(fileName)
            }
            guard let data = Data(base64Encoded: dataBase64), !data.isEmpty else {
                throw StudioAssetFormatError.invalidPayload("模板包内嵌附件「\(displayName)」编码损坏。")
            }
            guard data.count <= StudioTemplatePackage.maxEmbeddedAssetBytes else {
                throw StudioAssetFormatError.embeddedAssetTooLarge(displayName)
            }
            return data
        }
    }

    public let schemaVersion: Int
    public let packageID: String
    public let appName: String
    public let exportedAt: Date
    public let category: StudioAssetCategory
    public let privacyMode: PrivacyMode
    public let containsPersonalMedia: Bool
    public let photoTemplate: StudioPhotoTemplateDefinition?
    public let movieTemplate: StudioMovieTemplateDefinition?
    public let videoTemplate: StudioVideoTemplateDefinition?
    public let effectPreset: StudioEffectPreset?
    public let embeddedAssets: [EmbeddedAsset]

    public init(
        packageID: String = UUID().uuidString,
        exportedAt: Date = Date(),
        category: StudioAssetCategory,
        privacyMode: PrivacyMode = .placeholdersOnly,
        photoTemplate: StudioPhotoTemplateDefinition? = nil,
        movieTemplate: StudioMovieTemplateDefinition? = nil,
        videoTemplate: StudioVideoTemplateDefinition? = nil,
        effectPreset: StudioEffectPreset? = nil,
        embeddedAssets: [EmbeddedAsset] = []
    ) {
        self.schemaVersion = Self.currentSchemaVersion
        self.packageID = packageID
        self.appName = "拾光簿"
        self.exportedAt = exportedAt
        self.category = category
        self.privacyMode = privacyMode
        self.containsPersonalMedia = false
        self.photoTemplate = photoTemplate
        self.movieTemplate = movieTemplate
        self.videoTemplate = videoTemplate
        self.effectPreset = effectPreset
        self.embeddedAssets = privacyMode == .placeholdersOnly ? [] : embeddedAssets
    }

    public func validated() throws -> StudioTemplatePackage {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw StudioAssetFormatError.unsupportedVersion(schemaVersion)
        }
        guard !packageID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw StudioAssetFormatError.invalidPayload("模板包缺少有效标识。")
        }
        switch category {
        case .photoTemplates:
            guard let photoTemplate else { throw StudioAssetFormatError.invalidPayload("修图模板包缺少修图模板数据。") }
            _ = try photoTemplate.validated()
        case .movieTemplates:
            guard let movieTemplate else { throw StudioAssetFormatError.invalidPayload("短片模板包缺少短片模板数据。") }
            _ = try movieTemplate.validated()
        case .videoTemplates:
            guard let videoTemplate else { throw StudioAssetFormatError.invalidPayload("剪辑模板包缺少剪辑模板数据。") }
            _ = try videoTemplate.validated()
        case .effectPresets:
            guard let effectPreset else { throw StudioAssetFormatError.invalidPayload("预设包缺少特效预设数据。") }
            _ = try effectPreset.validated()
        case .stickers, .luts:
            throw StudioAssetFormatError.invalidPayload("模板包不支持该素材类型。")
        }
        if privacyMode == .placeholdersOnly, !embeddedAssets.isEmpty {
            throw StudioAssetFormatError.invalidPayload("占位模式模板包不应包含内嵌附件。")
        }
        for asset in embeddedAssets {
            _ = try asset.decodedData()
        }
        return self
    }

    public static func encodeJSON(_ package: StudioTemplatePackage) throws -> Data {
        _ = try package.validated()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(package)
    }

    public static func decodeJSON(_ data: Data) throws -> StudioTemplatePackage {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(StudioTemplatePackage.self, from: data)
        return try decoded.validated()
    }
}

/// Curated offline extension catalog pairing bundled CC0/MIT/Apache-2.0 assets with directly usable
/// presets and templates across Photo, Memory Movie, and Video Editor modules.
public enum StudioBuiltInExtensions {
    public static let effectPresets: [StudioEffectPreset] = [
        StudioEffectPreset(
            id: "fx-cinema-teal-orange",
            name: "电影青橙质感",
            subtitle: "GTG 青橙 LUT + 柔和对比与轻暗角（修图/剪辑通用）",
            target: .shared,
            sourceID: StudioAssetSourceID.gtgColorGrading.rawValue,
            license: "CC0-1.0",
            photo: StudioPhotoEffectParameters(contrast: 8, saturation: 4, highlights: -8, shadows: 10, vignette: 18, lutID: "gtg-color-science", lutIntensity: 0.85),
            video: StudioVideoEffectParameters(exposure: 2, contrast: 8, saturation: 4, vignette: 16, lutID: "gtg-color-science", lutIntensity: 0.85)
        ),
        StudioEffectPreset(
            id: "fx-rainy-film-night",
            name: "雨夜冷调胶片",
            subtitle: "GTG v2 清冷高光 LUT + 柔光层次（修图/剪辑通用）",
            target: .shared,
            sourceID: StudioAssetSourceID.gtgColorGrading.rawValue,
            license: "CC0-1.0",
            photo: StudioPhotoEffectParameters(contrast: 10, saturation: -4, exposure: -0.05, shadows: 14, vignette: 22, lutID: "gtg-color-science-v2", lutIntensity: 0.90),
            video: StudioVideoEffectParameters(exposure: -4, contrast: 10, saturation: -4, vignette: 20, lutID: "gtg-color-science-v2", lutIntensity: 0.90)
        ),
        StudioEffectPreset(
            id: "fx-warm-spotlight",
            name: "烛光暖色留彩",
            subtitle: "GTG 留彩 LUT 压静环境色、保留温暖橙金（修图/剪辑通用）",
            target: .shared,
            sourceID: StudioAssetSourceID.gtgColorGrading.rawValue,
            license: "CC0-1.0",
            photo: StudioPhotoEffectParameters(contrast: 6, temperature: 10, highlights: -10, vignette: 20, lutID: "gtg-desaturator", lutIntensity: 0.88),
            video: StudioVideoEffectParameters(exposure: 0, contrast: 8, saturation: -2, vignette: 18, lutID: "gtg-desaturator", lutIntensity: 0.88)
        ),
        StudioEffectPreset(
            id: "fx-dreamy-birthday-glow",
            name: "微光柔焦高光",
            subtitle: "暖纸提亮 + 柔和星光辉光，适合蛋糕与人像特写",
            target: .photo,
            sourceID: StudioAssetSourceID.builtin.rawValue,
            license: "CC0-1.0 / MIT",
            photo: StudioPhotoEffectParameters(brightness: 6, contrast: -4, temperature: 12, shadows: 14, lutID: "warm-paper", lutIntensity: 0.55, bloomAmount: 32, bloomRadius: 22)
        ),
        StudioEffectPreset(
            id: "fx-clean-diary-video",
            name: "清晰日系旅拍",
            subtitle: "晴日暖调 + 轻微叠化，适合日常 vlog 剪辑",
            target: .video,
            sourceID: StudioAssetSourceID.builtin.rawValue,
            license: "CC0-1.0 / MIT",
            video: StudioVideoEffectParameters(exposure: 6, contrast: 6, saturation: 8, vignette: 8, lutID: "sunny-afternoon", lutIntensity: 0.72, transitionKind: "disolucion", transitionSeconds: 0.4)
        ),
    ]

    public static let photoTemplates: [StudioPhotoTemplateDefinition] = [
        StudioPhotoTemplateDefinition(
            id: "photo-tpl-fluent-party-poster",
            name: "3D 礼炮纪念海报",
            subtitle: "Fluent 3D 礼炮贴纸 + 电影青橙调色 + 竖版 1200×1500",
            sourceID: StudioAssetSourceID.fluentEmoji.rawValue,
            license: "MIT",
            canvasWidth: 1200,
            canvasHeight: 1500,
            paperRGB: 0xFAF2E7,
            inkRGB: 0x2F221E,
            accentRGB: 0xC46A4A,
            photoFrame: BirthdayPrintFrame(x: 0.09, y: 0.19, width: 0.82, height: 0.58),
            headingFrame: BirthdayPrintFrame(x: 0.09, y: 0.06, width: 0.68, height: 0.10),
            messageFrame: BirthdayPrintFrame(x: 0.10, y: 0.81, width: 0.80, height: 0.12),
            defaultHeading: "闪亮的一天",
            defaultMessage: "用一张海报记住此刻的欢笑与温度",
            stickerFrame: BirthdayPrintFrame(x: 0.78, y: 0.05, width: 0.15, height: 0.12),
            stickerAssetID: "fluent-party-popper",
            effect: StudioPhotoEffectParameters(contrast: 6, vignette: 12, lutID: "gtg-color-science", lutIntensity: 0.65)
        ),
        StudioPhotoTemplateDefinition(
            id: "photo-tpl-noto-bloom-card",
            name: "春日樱花明信片",
            subtitle: "Noto 高清花瓣贴纸 + 暖纸柔光 + 横版 1500×1000",
            sourceID: StudioAssetSourceID.notoEmoji.rawValue,
            license: "Apache-2.0",
            canvasWidth: 1500,
            canvasHeight: 1000,
            paperRGB: 0xFFF7F5,
            inkRGB: 0x3D262B,
            accentRGB: 0xD97D92,
            photoFrame: BirthdayPrintFrame(x: 0.06, y: 0.10, width: 0.50, height: 0.80),
            headingFrame: BirthdayPrintFrame(x: 0.60, y: 0.28, width: 0.34, height: 0.14),
            messageFrame: BirthdayPrintFrame(x: 0.60, y: 0.48, width: 0.34, height: 0.26),
            defaultHeading: "花开常在",
            defaultMessage: "愿往后的日子都像这帧风景一样轻盈明亮",
            stickerFrame: BirthdayPrintFrame(x: 0.78, y: 0.08, width: 0.14, height: 0.20),
            stickerAssetID: "noto-cherry-blossom",
            effect: StudioPhotoEffectParameters(brightness: 4, temperature: 6, lutID: "sakura-pastel", lutIntensity: 0.60)
        ),
    ]

    public static func movieTemplates() -> [StudioMovieTemplateDefinition] {
        let specs: [(id: String, name: String, subtitle: String, source: StudioAssetSourceID, lut: String, musicID: String, scenes: [TemplateScene])] = [
            (
                "gtg-cinema-journey",
                "电影青橙旅拍",
                "GTG 青橙 LUT · 慢推叠化 · 温暖钢琴",
                .gtgColorGrading,
                "gtg-color-science",
                "warm-piano",
                [
                    TemplateScene(frames: 54, transitionFrames: 12, motion: .zoomIn, caption: "光影旅记", filterID: "gtg-color-science"),
                    TemplateScene(frames: 48, transitionFrames: 12, motion: .panRight, caption: nil, filterID: "gtg-color-science"),
                    TemplateScene(frames: 54, transitionFrames: 12, motion: .zoomOut, caption: "一路生花", filterID: "gtg-color-science"),
                ]
            ),
            (
                "gtg-rainy-cinema",
                "雨夜胶片回忆",
                "GTG 雨夜 LUT · 悠长叠化 · 星夜独白",
                .gtgColorGrading,
                "gtg-color-science-v2",
                "starry-nocturne",
                [
                    TemplateScene(frames: 60, transitionFrames: 15, motion: .zoomOut, caption: "晚风与胶片", filterID: "gtg-color-science-v2"),
                    TemplateScene(frames: 54, transitionFrames: 15, motion: .panLeft, caption: nil, filterID: "gtg-color-science-v2"),
                    TemplateScene(frames: 60, transitionFrames: 15, motion: .still, caption: "慢慢回味", filterID: "gtg-color-science-v2"),
                ]
            ),
            (
                "gtg-warm-spotlight-movie",
                "暖色烛光聚焦",
                "GTG 留彩 LUT · 舒缓节拍 · 晶莹八音盒",
                .gtgColorGrading,
                "gtg-desaturator",
                "music-box",
                [
                    TemplateScene(frames: 50, transitionFrames: 12, motion: .zoomIn, caption: "温暖此刻", filterID: "gtg-desaturator"),
                    TemplateScene(frames: 46, transitionFrames: 12, motion: .zoomOut, caption: nil, filterID: "gtg-desaturator"),
                    TemplateScene(frames: 52, transitionFrames: 12, motion: .panRight, caption: "岁岁常欢愉", filterID: "gtg-desaturator"),
                ]
            ),
        ]
        return specs.compactMap { item in
            let music = TemplateMusic(assetID: item.musicID, startFrame: 0, frames: 420)
            guard let template = try? MemoryTemplate.validated(id: item.id, name: item.name, scenes: item.scenes, music: music) else {
                return nil
            }
            return StudioMovieTemplateDefinition(
                id: item.id,
                name: item.name,
                subtitle: item.subtitle,
                sourceID: item.source.rawValue,
                license: item.source.licenseLabel,
                template: template,
                musicDisplayName: BuiltInMemoryTemplateCatalog.musicDisplayTitle(for: item.musicID),
                usesPlaceholderMedia: true
            )
        }
    }

    public static let videoTemplates: [StudioVideoTemplateDefinition] = [
        StudioVideoTemplateDefinition(
            id: "video-tpl-cinema-highlight-16x9",
            name: "电影青橙高光 16:9",
            subtitle: "16:9 横屏 · GTG 青橙 LUT · 0.5 秒叠化 · 温暖钢琴",
            sourceID: StudioAssetSourceID.gtgColorGrading.rawValue,
            license: "CC0-1.0",
            framing: "horizontal",
            fillMode: "desenfoque",
            fps: 30,
            defaultTransitionKind: "disolucion",
            defaultTransitionSeconds: 0.5,
            defaultLUTID: "gtg-color-science",
            defaultLUTIntensity: 0.82,
            defaultColor: StudioVideoEffectParameters(exposure: 2, contrast: 8, saturation: 4, vignette: 14, lutID: "gtg-color-science", lutIntensity: 0.82),
            musicAssetID: "warm-piano",
            subtitlePresetName: "电影底边",
            slots: [
                StudioVideoTemplateSlot(label: "开场镜头（占位）", durationSeconds: 3.0, speed: 1.0, lutID: "gtg-color-science", lutIntensity: 0.82, captionText: "拾光记录"),
                StudioVideoTemplateSlot(label: "主线片段（占位）", durationSeconds: 4.0, speed: 1.0, lutID: "gtg-color-science", lutIntensity: 0.82),
                StudioVideoTemplateSlot(label: "温暖结尾（占位）", durationSeconds: 3.0, speed: 0.85, lutID: "gtg-color-science", lutIntensity: 0.82, captionText: "下次再见"),
            ]
        ),
        StudioVideoTemplateDefinition(
            id: "video-tpl-vertical-vlog-9x16",
            name: "手机竖屏卡点 9:16",
            subtitle: "9:16 竖屏柔化填充 · 晴日暖调 · 0.3 秒推移转场",
            sourceID: StudioAssetSourceID.builtin.rawValue,
            license: "CC0-1.0 / MIT",
            framing: "vertical",
            fillMode: "desenfoque",
            fps: 30,
            defaultTransitionKind: "empuje",
            defaultTransitionSeconds: 0.3,
            defaultLUTID: "sunny-afternoon",
            defaultLUTIntensity: 0.75,
            defaultColor: StudioVideoEffectParameters(exposure: 4, contrast: 6, saturation: 6, vignette: 8, lutID: "sunny-afternoon", lutIntensity: 0.75),
            musicAssetID: "sunny-acoustic",
            subtitlePresetName: "醒目气泡",
            slots: [
                StudioVideoTemplateSlot(label: "快切开场（占位）", durationSeconds: 2.0, speed: 1.25, lutID: "sunny-afternoon", lutIntensity: 0.75, captionText: "今日份开心"),
                StudioVideoTemplateSlot(label: "特写慢放（占位）", durationSeconds: 3.0, speed: 0.75, lutID: "sunny-afternoon", lutIntensity: 0.75),
                StudioVideoTemplateSlot(label: "收尾定格（占位）", durationSeconds: 2.5, speed: 1.0, lutID: "sunny-afternoon", lutIntensity: 0.75),
            ]
        ),
        StudioVideoTemplateDefinition(
            id: "video-tpl-rainy-film-montage",
            name: "雨夜胶片方画幅",
            subtitle: "方形 1:1 · GTG 雨夜 LUT · 0.7 秒叠化 · 星夜独白",
            sourceID: StudioAssetSourceID.gtgColorGrading.rawValue,
            license: "CC0-1.0",
            framing: "cuadrado",
            fillMode: "cubrir",
            fps: 24,
            defaultTransitionKind: "disolucion",
            defaultTransitionSeconds: 0.7,
            defaultLUTID: "gtg-color-science-v2",
            defaultLUTIntensity: 0.88,
            defaultColor: StudioVideoEffectParameters(exposure: -2, contrast: 10, saturation: -4, vignette: 20, lutID: "gtg-color-science-v2", lutIntensity: 0.88),
            musicAssetID: "starry-nocturne",
            subtitlePresetName: "电影底边",
            slots: [
                StudioVideoTemplateSlot(label: "氛围空镜（占位）", durationSeconds: 3.5, speed: 1.0, lutID: "gtg-color-science-v2", lutIntensity: 0.88, captionText: "夜色温柔"),
                StudioVideoTemplateSlot(label: "故事主镜头（占位）", durationSeconds: 4.5, speed: 1.0, lutID: "gtg-color-science-v2", lutIntensity: 0.88),
            ]
        ),
    ]
}
