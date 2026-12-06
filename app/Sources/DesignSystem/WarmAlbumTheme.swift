import SwiftUI

/// V2 "拾光簿 · 光学典藏馆" architectural plaster, warm cotton-paper, and obsidian gallery palette.
/// All text/surface pairs exceed WCAG AA (>= 4.5:1) contrast while eliminating harsh dark-mode white blocks.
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
            return surface == .gallery ? hex(0xF2E9DB) : hex(0xF4EADB)
        case .nightEyeCare:
            return surface == .gallery ? hex(0x1B1714) : hex(0x1E1916)
        case .standard:
            return surface == .gallery ? themed(0xEFEAE2, 0x181C1F) : themed(0xF1EBE3, 0x1A1E21)
        }
    }

    public var backgroundBase: Color {
        switch eyeCareTone {
        case .dayEyeCare:
            return surface == .gallery ? hex(0xEAE0CF) : hex(0xE8DCC8)
        case .nightEyeCare:
            return surface == .gallery ? hex(0x14110F) : hex(0x161311)
        case .standard:
            return surface == .gallery ? themed(0xE8E2D9, 0x111416) : themed(0xEAE4DC, 0x121517)
        }
    }

    public var paper: Color {
        switch eyeCareTone {
        case .dayEyeCare:
            return surface == .gallery ? hex(0xF6EFE3) : hex(0xF8F0E2)
        case .nightEyeCare:
            return surface == .gallery ? hex(0x1F1B18) : hex(0x211C18)
        case .standard:
            return surface == .gallery ? themed(0xF8F4EE, 0x1A1F23) : themed(0xFAF6F0, 0x1C2125)
        }
    }

    public var paperElevated: Color {
        switch eyeCareTone {
        case .dayEyeCare:
            return surface == .gallery ? hex(0xFAF5EB) : hex(0xFCF6EB)
        case .nightEyeCare:
            return surface == .gallery ? hex(0x26211D) : hex(0x29231E)
        case .standard:
            return surface == .gallery ? themed(0xFCF9F5, 0x22282D) : themed(0xFDFBF7, 0x242A2F)
        }
    }

    public var surfaceTint: Color {
        switch eyeCareTone {
        case .dayEyeCare:
            return surface == .gallery ? hex(0xE9DFCE) : hex(0xECE1CF)
        case .nightEyeCare:
            return surface == .gallery ? hex(0x2A231E) : hex(0x2D251F)
        case .standard:
            return surface == .gallery ? themed(0xE6DFD5, 0x242B30) : themed(0xEAE2D7, 0x262D32)
        }
    }

    public var ink: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x231C16)
        case .nightEyeCare: return hex(0xEFE7DD)
        case .standard: return themed(0x141210, 0xECE8E1)
        }
    }

    public var secondaryInk: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x5A4B3E)
        case .nightEyeCare: return hex(0xC2B1A0)
        case .standard: return themed(0x5C534A, 0xB4ACA2)
        }
    }

    /// Signature warm amber-copper optical focus color.
    public var accent: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x8D5A2E)
        case .nightEyeCare: return hex(0xD7AA6C)
        case .standard: return themed(0x966334, 0xD7AA6C)
        }
    }

    /// Emotional vermilion highlight reserved for hearts, wax seals, and candle flames.
    public var vermilion: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x994236)
        case .nightEyeCare: return hex(0xD97B6C)
        case .standard: return themed(0x9E4438, 0xDF8272)
        }
    }

    public var buttonTint: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x7E4E27)
        case .nightEyeCare: return hex(0x9C6B3B)
        case .standard: return themed(0x86542B, 0xA87442)
        }
    }

    public var gold: Color { themed(0xB8843B, 0xE2BA72) }

    public var copperGlow: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0xA66C3B)
        case .nightEyeCare: return hex(0xD9A86C)
        case .standard: return themed(0xAD713D, 0xDDA96D)
        }
    }

    public var goldLeaf: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0xA47634)
        case .nightEyeCare: return hex(0xDFB670)
        case .standard: return themed(0xB07E3A, 0xE2B972)
        }
    }

    public var artGlow: Color { themed(0xF0DFC8, 0x453528) }
    public var border: Color { isDarkSurface ? Color.white.opacity(0.14) : hex(0xB8B0A3).opacity(0.65) }
    public var subtleBorder: Color { isDarkSurface ? Color.white.opacity(0.09) : hex(0xB8B0A3).opacity(0.42) }
    public var glassBorder: Color { Color.white.opacity(isDarkSurface ? 0.14 : 0.65) }
    public var shadow: Color { Color.black.opacity(isDarkSurface ? 0.34 : 0.08) }
    public var isDarkTheme: Bool { isDarkSurface }

    public var navigationRail: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0xE8DEC8)
        case .nightEyeCare: return hex(0x1E1A17)
        case .standard: return themed(0xE6E0D6, 0x1A1F23)
        }
    }

    /// Deep architectural ink in light mode; rich warm obsidian bronze in dark/night mode (zero blinding white flash!).
    public var navigationSelection: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0x241D18)
        case .nightEyeCare: return hex(0x3C2E22)
        case .standard: return themed(0x1E1A17, 0x352C24)
        }
    }

    public var navigationInk: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0xF8F2E8)
        case .nightEyeCare: return hex(0xF6EFE6)
        case .standard: return themed(0xF9F5EE, 0xF5EFE6)
        }
    }

    public var navigationAccent: Color {
        switch eyeCareTone {
        case .dayEyeCare: return hex(0xE6BA82)
        case .nightEyeCare: return hex(0xE5BA78)
        case .standard: return themed(0xE2B474, 0xE5BA78)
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

/// Absolute neutral darkroom surfaces for Photo Studio (Compositor) & Video Editor (NovaCut).
/// Canvas and monitor backdrops stay strictly achromatic neutral gray across ALL eye-care modes.
public enum StudioPalette {
    public static let canvas = Color(white: 0.067) // #111111
    public static let surface = Color(white: 0.095) // #171717
    public static let panel = Color(white: 0.13)
    public static let panelElevated = Color(white: 0.17)
    public static let hairline = Color.white.opacity(0.10)
    public static let border = Color(white: 0.28)
    public static let caption = Color(white: 0.78)
    public static let accent = Color(red: 0.788, green: 0.482, blue: 0.325) // #C97B53 warm copper hairline needle
    public static let action = Color(red: 0.54, green: 0.34, blue: 0.17) // WCAG AA >= 6.0:1 with white text
    public static let gold = Color(red: 0.843, green: 0.667, blue: 0.424)

    /// Slightly dimmed achromatic neutral chrome for night eye-care without introducing any color cast onto media.
    public static func surface(for tone: EyeCareResolvedTone) -> Color {
        tone == .nightEyeCare ? Color(white: 0.078) : surface
    }

    public static func panel(for tone: EyeCareResolvedTone) -> Color {
        tone == .nightEyeCare ? Color(white: 0.11) : panel
    }

    public static func elevatedPanel(for tone: EyeCareResolvedTone) -> Color {
        tone == .nightEyeCare ? Color(white: 0.145) : panelElevated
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
