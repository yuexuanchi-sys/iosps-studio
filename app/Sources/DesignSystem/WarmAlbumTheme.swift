import SwiftUI

/// Paper and ink for the keepsake card and quieter album surfaces.
public struct WarmAlbumPalette: Sendable {
    public enum Surface: Equatable, Sendable {
        case keepsake
        case gallery
    }

    public let colorScheme: ColorScheme
    private let surface: Surface
    public let eyeCareTone: EyeCareResolvedTone

    public init(
        colorScheme: ColorScheme,
        surface: Surface = .keepsake,
        eyeCareTone: EyeCareResolvedTone = .standard
    ) {
        self.colorScheme = colorScheme
        self.surface = surface
        self.eyeCareTone = eyeCareTone
    }

    public var backgroundHighlight: Color {
        switch eyeCareTone {
        case .dayEyeCare:
            return surface == .gallery ? hex(0xF3EEE4) : hex(0xF6ECD9)
        case .nightEyeCare:
            return surface == .gallery ? hex(0x231F1D) : hex(0x28201E)
        case .standard:
            return surface == .gallery ? themed(0xF7F4EF, 0x2B2726) : themed(0xFBF3E8, 0x322625)
        }
    }

    public var backgroundBase: Color {
        switch eyeCareTone {
        case .dayEyeCare:
            return surface == .gallery ? hex(0xE6DED2) : hex(0xE8D7C4)
        case .nightEyeCare:
            return surface == .gallery ? hex(0x161414) : hex(0x191414)
        case .standard:
            return surface == .gallery ? themed(0xECE6DF, 0x1B191A) : themed(0xEEDBD0, 0x20191B)
        }
    }

    public var paper: Color {
        switch eyeCareTone {
        case .dayEyeCare:
            return surface == .gallery ? hex(0xFAF4E8) : hex(0xF9F0E1)
        case .nightEyeCare:
            return surface == .gallery ? hex(0x221E1C) : hex(0x241C1A)
        case .standard:
            return surface == .gallery ? themed(0xFFFCF8, 0x292625) : themed(0xFFF9EE, 0x2B2221)
        }
    }

    public var paperElevated: Color {
        switch eyeCareTone {
        case .dayEyeCare:
            return surface == .gallery ? hex(0xFCF8EE) : hex(0xFCF5E8)
        case .nightEyeCare:
            return surface == .gallery ? hex(0x2B2624) : hex(0x2D2321)
        case .standard:
            return surface == .gallery ? themed(0xFFFEFC, 0x332F2E) : themed(0xFFFDF7, 0x342927)
        }
    }

    public var surfaceTint: Color {
        switch eyeCareTone {
        case .dayEyeCare:
            return surface == .gallery ? hex(0xEAE0D1) : hex(0xF0E2CC)
        case .nightEyeCare:
            return surface == .gallery ? hex(0x312A27) : hex(0x322622)
        case .standard:
            return surface == .gallery ? themed(0xEEE8E1, 0x3A3230) : themed(0xF7EBDC, 0x382B28)
        }
    }

    public var ink: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x32221C)
        case .nightEyeCare: return hex(0xEFE1D2)
        case .standard: return themed(0x35241F, 0xFFF2E6)
        }
    }

    public var secondaryInk: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x5E463D)
        case .nightEyeCare: return hex(0xCEB4A4)
        case .standard: return themed(0x674D45, 0xDEC2B5)
        }
    }

    public var accent: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x9A4238)
        case .nightEyeCare: return hex(0xE59B88)
        case .standard: return themed(0xA5483F, 0xF0A391)
        }
    }

    public var buttonTint: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x88352E)
        case .nightEyeCare: return hex(0x9A443A)
        case .standard: return themed(0x903730, 0xA3473C)
        }
    }

    public var gold: Color { themed(0xC98A2E, 0xF2C26B) }
    public var copperGlow: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0xB86245)
        case .nightEyeCare: return hex(0xE39B7B)
        case .standard: return themed(0xC46B4B, 0xEEA385)
        }
    }
    public var goldLeaf: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0xB88232)
        case .nightEyeCare: return hex(0xE2BA6C)
        case .standard: return themed(0xC68B30, 0xF0C36D)
        }
    }
    public var artGlow: Color { themed(0xF6DFC9, 0x5B3831) }
    public var border: Color { accent.opacity(isDarkSurface ? 0.30 : 0.22) }
    public var subtleBorder: Color { secondaryInk.opacity(isDarkSurface ? 0.22 : 0.16) }
    public var glassBorder: Color { Color.white.opacity(isDarkSurface ? 0.14 : 0.62) }
    public var shadow: Color { Color.black.opacity(isDarkSurface ? 0.26 : 0.09) }
    public var isDarkTheme: Bool { isDarkSurface }

    public var navigationRail: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0xEAE1D5)
        case .nightEyeCare: return hex(0x25211F)
        case .standard: return themed(0xF0EBE5, 0x2D2928)
        }
    }

    public var navigationSelection: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x332924)
        case .nightEyeCare: return hex(0xE8DCCD)
        case .standard: return themed(0x322B28, 0xF0E6DC)
        }
    }

    public var navigationInk: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0xF6EEE3)
        case .nightEyeCare: return hex(0x2F221E)
        case .standard: return themed(0xF8F1EA, 0x362723)
        }
    }

    public var navigationAccent: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0xF2B19E)
        case .nightEyeCare: return hex(0x883A2F)
        case .standard: return themed(0xF5B2A1, 0x893B30)
        }
    }

    private var isDarkSurface: Bool {
        switch eyeCareTone {
        case .dayEyeCare: false
        case .nightEyeCare: true
        case .standard: colorScheme == .dark
        }
    }

    private func themed(_ light: UInt32, _ dark: UInt32) -> Color {
        hex(colorScheme == .dark ? dark : light)
    }

    private func hex(_ rgb: UInt32) -> Color {
        Color(
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0
        )
    }
}

/// Neutral gray work surfaces and shared interaction colors for both editors.
/// Canvas & monitor backdrops remain neutral gray across all eye-care modes so color grading stays accurate.
public enum StudioPalette {
    public static let canvas = Color(white: 0.09)
    public static let surface = Color(white: 0.14)
    public static let panel = Color(white: 0.18)
    public static let panelElevated = Color(white: 0.22)
    public static let hairline = Color.white.opacity(0.11)
    public static let border = Color(white: 0.32)
    public static let caption = Color(white: 0.78)
    public static let accent = WarmAlbumPalette(colorScheme: .dark).accent
    public static let action = WarmAlbumPalette(colorScheme: .dark).buttonTint
    public static let gold = WarmAlbumPalette(colorScheme: .dark).goldLeaf

    /// Slightly dimmed neutral chrome for night eye-care without introducing any color cast onto media.
    public static func surface(for tone: EyeCareResolvedTone) -> Color {
        tone == .nightEyeCare ? Color(white: 0.11) : surface
    }

    public static func panel(for tone: EyeCareResolvedTone) -> Color {
        tone == .nightEyeCare ? Color(white: 0.15) : panel
    }

    public static func elevatedPanel(for tone: EyeCareResolvedTone) -> Color {
        tone == .nightEyeCare ? Color(white: 0.19) : panelElevated
    }
}

/// Full-bleed paper gradient backdrop with subtle procedural archival cotton-paper grain.
@MainActor
public struct WarmAlbumBackdrop: View {
    private let surface: WarmAlbumPalette.Surface

    public init(surface: WarmAlbumPalette.Surface = .keepsake) {
        self.surface = surface
    }

    public var body: some View {
        ArchivalPaperBackdrop(surface: surface)
    }
}

/// Primary creative destinations reachable directly from the birthday home screen.
public enum HomeDestination: String, CaseIterable, Identifiable, Sendable {
    case photo
    case video
    case movie
    case memories

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .photo: "修图工坊"
        case .video: "视频剪辑"
        case .movie: "回忆短片"
        case .memories: "作品回忆"
        }
    }

    public var subtitle: String {
        switch self {
        case .photo: "调色、图层、贴纸与拼图"
        case .video: "多轨拼接、转场配乐与字幕"
        case .movie: "照片套用模板一键生成短片"
        case .memories: "按时间重温保存的修图作品"
        }
    }

    public var symbolName: String {
        switch self {
        case .photo: "slider.horizontal.3"
        case .video: "scissors"
        case .movie: "film.stack"
        case .memories: "photo.on.rectangle.angled"
        }
    }

    public var accessibilityIdentifier: String {
        "home-entry-\(rawValue)"
    }
}
