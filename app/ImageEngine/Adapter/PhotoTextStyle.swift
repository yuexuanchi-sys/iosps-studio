import AppKit
import CoreGraphics
import Foundation

/// Curated offline macOS Chinese fonts built into macOS 26+ (zero external font license risk).
/// Queries `CTFontManagerCopyAvailablePostScriptNames()` strictly against locally installed fonts
/// so uninstalled downloadable Apple font assets never trigger blocking `fontd` network requests.
nonisolated enum PhotoTextFont: String, CaseIterable, Identifiable, Codable, Equatable, Hashable, Sendable {
    case pingFangRegular = "pingfang-regular"
    case pingFangSemibold = "pingfang-semibold"
    case songti = "songti"
    case kaiti = "kaiti"
    case heiti = "heiti"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .pingFangRegular: "苹方常规"
        case .pingFangSemibold: "苹方中粗"
        case .songti: "宋体"
        case .kaiti: "楷体"
        case .heiti: "冬青黑体"
        }
    }

    var accessibilityID: String { "photo-editor-text-font-\(rawValue)" }

    /// Candidate PostScript names tried in order against locally installed system fonts only.
    var postScriptCandidates: [String] {
        switch self {
        case .pingFangRegular:
            InstalledPhotoFonts.chineseFallbackNames
        case .pingFangSemibold:
            ["PingFangSC-Semibold", "PingFangSC-Medium", "HiraginoSansGB-W6"]
        case .songti:
            ["STSongti-SC-Regular", "SongtiSC-Regular", "HiraMinProN-W3", "HiraMinProN-W6", "STSong", "PingFangSC-Regular"]
        case .kaiti:
            ["STKaitiSC-Regular", "KaitiSC-Regular", "HiraMaruProN-W4", "PingFangSC-Light", "PingFangSC-Regular"]
        case .heiti:
            ["HiraginoSansGB-W6", "HiraginoSansGB-W3", "STHeitiSC-Medium", "HeitiSC-Medium", "PingFangSC-Semibold"]
        }
    }

    /// Resolves instantaneously to a locally installed PostScript font name without triggering network font downloads.
    var resolvedPostScriptName: String {
        for name in postScriptCandidates where InstalledPhotoFonts.names.contains(name) {
            return name
        }
        return NSFont.systemFont(ofSize: 24).fontName
    }

    static func matching(fontName: String) -> PhotoTextFont {
        for preset in allCases {
            if preset.postScriptCandidates.contains(fontName) {
                return preset
            }
        }
        return .pingFangSemibold
    }
}

/// Curated sRGB color swatch used by text fill and stroke pickers.
nonisolated struct PhotoTextSwatch: Identifiable, Codable, Equatable, Hashable, Sendable {
    let id: String
    let displayName: String
    let red: Double
    let green: Double
    let blue: Double

    static let palette: [PhotoTextSwatch] = [
        PhotoTextSwatch(id: "white", displayName: "纯白", red: 1.0, green: 1.0, blue: 1.0),
        PhotoTextSwatch(id: "cream", displayName: "暖米", red: 0.99, green: 0.94, blue: 0.84),
        PhotoTextSwatch(id: "charcoal", displayName: "炭黑", red: 0.14, green: 0.13, blue: 0.12),
        PhotoTextSwatch(id: "rose", displayName: "蜜糖红", red: 0.86, green: 0.24, blue: 0.30),
        PhotoTextSwatch(id: "gold", displayName: "暖金", red: 0.95, green: 0.72, blue: 0.22),
        PhotoTextSwatch(id: "forest", displayName: "森绿", red: 0.20, green: 0.56, blue: 0.36),
        PhotoTextSwatch(id: "sky", displayName: "天空蓝", red: 0.24, green: 0.52, blue: 0.88),
        PhotoTextSwatch(id: "blush", displayName: "樱花粉", red: 0.94, green: 0.58, blue: 0.70),
    ]

    static let strokePalette: [PhotoTextSwatch] = [
        palette[2], // charcoal
        palette[0], // white
        palette[3], // rose
        palette[4], // gold
    ]

    func matches(red r: Double, green g: Double, blue b: Double) -> Bool {
        abs(red - r) < 0.03 && abs(green - g) < 0.03 && abs(blue - b) < 0.03
    }
}

/// Paragraph alignment options for photo text layers.
nonisolated enum PhotoTextAlignment: String, CaseIterable, Identifiable, Codable, Equatable, Hashable, Sendable {
    case left
    case center
    case right

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .left: "左"
        case .center: "中"
        case .right: "右"
        }
    }

    var accessibilityTitle: String {
        switch self {
        case .left: "左对齐"
        case .center: "居中对齐"
        case .right: "右对齐"
        }
    }

    var accessibilityID: String { "photo-editor-text-align-\(rawValue)" }

    var compositorAlignment: TextAlignment {
        switch self {
        case .left: .left
        case .center: .center
        case .right: .right
        }
    }

    static func from(_ alignment: TextAlignment) -> PhotoTextAlignment {
        switch alignment {
        case .left: .left
        case .center: .center
        case .right: .right
        }
    }
}

/// Quick vertical placement anchors inside the photo canvas.
nonisolated enum PhotoTextAnchor: String, CaseIterable, Identifiable, Equatable, Hashable, Sendable {
    case top
    case center
    case bottom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .top: "顶部"
        case .center: "居中"
        case .bottom: "底部"
        }
    }

    var accessibilityID: String { "photo-editor-text-anchor-\(rawValue)" }

    func origin(for layerSize: CGSize, in canvasSize: CGSize) -> CGPoint {
        let x = ((canvasSize.width - layerSize.width) / 2.0).rounded()
        let margin = max(12.0, min(canvasSize.height * 0.1, 48.0))
        let y: CGFloat
        switch self {
        case .top:
            y = margin.rounded()
        case .center:
            y = ((canvasSize.height - layerSize.height) / 2.0).rounded()
        case .bottom:
            y = max(0, (canvasSize.height - layerSize.height - margin).rounded())
        }
        return CGPoint(x: x, y: y)
    }
}

/// Read-only summary of an editable text layer in the active photo document.
nonisolated struct PhotoTextLayerSummary: Identifiable, Equatable, Hashable, Sendable {
    let id: UUID
    let content: String
}

/// Adapter-level configuration for a non-destructive photo text layer with optional stroke & drop shadow effects.
nonisolated struct PhotoTextConfiguration: Codable, Equatable, Hashable, Sendable {
    static let fontSizeRange: ClosedRange<Double> = 16...240
    static let strokeWidthRange: ClosedRange<Double> = 1...24
    static let shadowBlurRange: ClosedRange<Double> = 0...40
    static let shadowDistanceRange: ClosedRange<Double> = 0...40
    static let shadowOpacityRange: ClosedRange<Double> = 0.1...1.0

    var content: String = "生日快乐"
    var font: PhotoTextFont = .pingFangSemibold
    var fontSize: Double = 42
    var red: Double = 1.0
    var green: Double = 1.0
    var blue: Double = 1.0
    var alignment: PhotoTextAlignment = .center

    var strokeEnabled: Bool = false
    var strokeWidth: Double = 3
    var strokeRed: Double = 0.14
    var strokeGreen: Double = 0.13
    var strokeBlue: Double = 0.12

    var shadowEnabled: Bool = false
    var shadowBlur: Double = 8
    var shadowDistance: Double = 4
    var shadowOpacity: Double = 0.65

    var hasVisibleContent: Bool {
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var normalized: Self {
        func clamp(_ v: Double, _ range: ClosedRange<Double>, _ fallback: Double) -> Double {
            v.isFinite ? min(range.upperBound, max(range.lowerBound, v)) : fallback
        }
        var copy = self
        copy.fontSize = clamp(fontSize, Self.fontSizeRange, 42)
        copy.red = clamp(red, 0...1, 1)
        copy.green = clamp(green, 0...1, 1)
        copy.blue = clamp(blue, 0...1, 1)
        copy.strokeWidth = clamp(strokeWidth, Self.strokeWidthRange, 3)
        copy.strokeRed = clamp(strokeRed, 0...1, 0.14)
        copy.strokeGreen = clamp(strokeGreen, 0...1, 0.13)
        copy.strokeBlue = clamp(strokeBlue, 0...1, 0.12)
        copy.shadowBlur = clamp(shadowBlur, Self.shadowBlurRange, 8)
        copy.shadowDistance = clamp(shadowDistance, Self.shadowDistanceRange, 4)
        copy.shadowOpacity = clamp(shadowOpacity, Self.shadowOpacityRange, 0.65)
        return copy
    }

    /// Suggested readable initial font size scaled to canvas dimensions.
    static func defaultFontSize(for canvasSize: CGSize) -> Double {
        let shortSide = Double(min(canvasSize.width, canvasSize.height))
        let raw = (shortSide * 0.14).rounded()
        return min(72, max(24, raw))
    }

    func makeLayerTextStyle() -> LayerTextStyle {
        let s = normalized
        var style = LayerTextStyle()
        style.content = s.content
        style.fontName = s.font.resolvedPostScriptName
        style.fontSize = CGFloat(s.fontSize)
        style.red = CGFloat(s.red)
        style.green = CGFloat(s.green)
        style.blue = CGFloat(s.blue)
        style.alignment = s.alignment.compositorAlignment
        return style
    }

    func makeLayerEffects() -> LayerEffects {
        let s = normalized
        var effects = LayerEffects()
        if s.strokeEnabled {
            var stroke = StrokeEffect()
            stroke.enabled = true
            stroke.size = CGFloat(s.strokeWidth)
            stroke.red = CGFloat(s.strokeRed)
            stroke.green = CGFloat(s.strokeGreen)
            stroke.blue = CGFloat(s.strokeBlue)
            stroke.opacity = 1.0
            stroke.inside = false
            effects.stroke = stroke
        }
        if s.shadowEnabled {
            var shadow = ShadowEffect()
            shadow.enabled = true
            shadow.angle = 90
            shadow.distance = CGFloat(s.shadowDistance)
            shadow.blur = CGFloat(s.shadowBlur)
            shadow.red = 0
            shadow.green = 0
            shadow.blue = 0
            shadow.opacity = s.shadowOpacity
            effects.shadow = shadow
        }
        return effects
    }

    static func from(style: LayerTextStyle, effects: LayerEffects?) -> PhotoTextConfiguration {
        var config = PhotoTextConfiguration()
        config.content = style.content
        config.font = PhotoTextFont.matching(fontName: style.fontName)
        config.fontSize = Double(style.fontSize)
        config.red = Double(style.red)
        config.green = Double(style.green)
        config.blue = Double(style.blue)
        config.alignment = PhotoTextAlignment.from(style.alignment)
        if let stroke = effects?.stroke, stroke.isEnabled {
            config.strokeEnabled = true
            config.strokeWidth = Double(stroke.size)
            config.strokeRed = Double(stroke.red)
            config.strokeGreen = Double(stroke.green)
            config.strokeBlue = Double(stroke.blue)
        }
        if let shadow = effects?.shadow, shadow.isEnabled {
            config.shadowEnabled = true
            config.shadowBlur = Double(shadow.blur)
            config.shadowDistance = Double(shadow.distance)
            config.shadowOpacity = shadow.opacity
        }
        return config.normalized
    }
}

/// Six curated Chinese celebration/greeting flower-text presets backed by native
/// `LayerTextStyle` + `LayerEffects` (stroke & drop shadow) so every preset remains
/// 100% live-editable, non-destructive, and persists cleanly in `.comp`.
nonisolated enum PhotoTextStylePreset: String, CaseIterable, Identifiable, Codable, Equatable, Hashable, Sendable {
    case warmGold = "warm-gold"
    case pureWhiteShadow = "pure-white-shadow"
    case roseStroke = "rose-stroke"
    case calligraphyKaiti = "calligraphy-kaiti"
    case minimalCard = "minimal-card"
    case vintageSongti = "vintage-songti"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .warmGold: "暖金庆生"
        case .pureWhiteShadow: "纯白投影"
        case .roseStroke: "蜜糖描边"
        case .calligraphyKaiti: "手写楷书"
        case .minimalCard: "简约贺卡"
        case .vintageSongti: "复古宋体"
        }
    }

    var sampleText: String {
        switch self {
        case .warmGold: "生日快乐"
        case .pureWhiteShadow: "祝你生日快乐"
        case .roseStroke: "岁岁平安"
        case .calligraphyKaiti: "岁岁常欢愉"
        case .minimalCard: "生辰吉乐"
        case .vintageSongti: "所愿皆成真"
        }
    }

    var accessibilityID: String { "text-preset-\(rawValue)" }

    var configuration: PhotoTextConfiguration {
        switch self {
        case .warmGold:
            return PhotoTextConfiguration(
                content: sampleText, font: .pingFangSemibold, fontSize: 56,
                red: 0.98, green: 0.80, blue: 0.30, alignment: .center,
                strokeEnabled: true, strokeWidth: 4, strokeRed: 0.32, strokeGreen: 0.16, strokeBlue: 0.08,
                shadowEnabled: true, shadowBlur: 10, shadowDistance: 5, shadowOpacity: 0.65
            )
        case .pureWhiteShadow:
            return PhotoTextConfiguration(
                content: sampleText, font: .pingFangSemibold, fontSize: 52,
                red: 1.0, green: 1.0, blue: 1.0, alignment: .center,
                strokeEnabled: false,
                shadowEnabled: true, shadowBlur: 14, shadowDistance: 5, shadowOpacity: 0.78
            )
        case .roseStroke:
            return PhotoTextConfiguration(
                content: sampleText, font: .heiti, fontSize: 54,
                red: 0.88, green: 0.25, blue: 0.34, alignment: .center,
                strokeEnabled: true, strokeWidth: 5, strokeRed: 1.0, strokeGreen: 1.0, strokeBlue: 1.0,
                shadowEnabled: true, shadowBlur: 8, shadowDistance: 4, shadowOpacity: 0.45
            )
        case .calligraphyKaiti:
            return PhotoTextConfiguration(
                content: sampleText, font: .kaiti, fontSize: 56,
                red: 0.99, green: 0.95, blue: 0.86, alignment: .center,
                strokeEnabled: false,
                shadowEnabled: true, shadowBlur: 10, shadowDistance: 4, shadowOpacity: 0.62
            )
        case .minimalCard:
            return PhotoTextConfiguration(
                content: sampleText, font: .pingFangRegular, fontSize: 48,
                red: 0.15, green: 0.14, blue: 0.13, alignment: .center,
                strokeEnabled: true, strokeWidth: 3, strokeRed: 1.0, strokeGreen: 1.0, strokeBlue: 1.0,
                shadowEnabled: false
            )
        case .vintageSongti:
            return PhotoTextConfiguration(
                content: sampleText, font: .songti, fontSize: 52,
                red: 0.97, green: 0.91, blue: 0.78, alignment: .center,
                strokeEnabled: true, strokeWidth: 2, strokeRed: 0.24, strokeGreen: 0.18, strokeBlue: 0.14,
                shadowEnabled: true, shadowBlur: 12, shadowDistance: 6, shadowOpacity: 0.70
            )
        }
    }

    func makeStyle(content: String? = nil, fontSize: CGFloat? = nil) -> LayerTextStyle {
        var config = configuration
        if let content { config.content = content }
        if let fontSize { config.fontSize = Double(fontSize) }
        return config.makeLayerTextStyle()
    }

    func makeEffects() -> LayerEffects {
        configuration.makeLayerEffects()
    }
}
