import SwiftUI

/// Paper and ink for the keepsake card and quieter album surfaces.
public struct WarmAlbumPalette: Sendable {
    public enum Surface: Equatable, Sendable {
        case keepsake
        case gallery
    }

    public let colorScheme: ColorScheme
    private let surface: Surface

    public init(colorScheme: ColorScheme, surface: Surface = .keepsake) {
        self.colorScheme = colorScheme
        self.surface = surface
    }

    public var backgroundHighlight: Color {
        surface == .gallery ? themed(0xF7F4EF, 0x2B2726) : themed(0xFBF3E8, 0x322625)
    }

    public var backgroundBase: Color {
        surface == .gallery ? themed(0xECE6DF, 0x1B191A) : themed(0xEEDBD0, 0x20191B)
    }

    public var paper: Color {
        surface == .gallery ? themed(0xFFFCF8, 0x292625) : themed(0xFFF9EE, 0x2B2221)
    }

    public var paperElevated: Color {
        surface == .gallery ? themed(0xFFFEFC, 0x332F2E) : themed(0xFFFDF7, 0x342927)
    }

    public var surfaceTint: Color {
        surface == .gallery ? themed(0xEEE8E1, 0x3A3230) : themed(0xF7EBDC, 0x382B28)
    }
    public var ink: Color { themed(0x35241F, 0xFFF2E6) }
    public var secondaryInk: Color { themed(0x674D45, 0xDEC2B5) }
    public var accent: Color { themed(0xA5483F, 0xF0A391) }
    public var buttonTint: Color { themed(0x903730, 0xA3473C) }
    public var gold: Color { themed(0xC98A2E, 0xF2C26B) }
    public var artGlow: Color { themed(0xF6DFC9, 0x5B3831) }
    public var border: Color { accent.opacity(colorScheme == .dark ? 0.30 : 0.22) }
    public var subtleBorder: Color { secondaryInk.opacity(colorScheme == .dark ? 0.22 : 0.16) }
    public var shadow: Color { Color.black.opacity(colorScheme == .dark ? 0.24 : 0.08) }
    public var navigationRail: Color { themed(0xF0EBE5, 0x2D2928) }
    public var navigationSelection: Color { themed(0x322B28, 0xF0E6DC) }
    public var navigationInk: Color { themed(0xF8F1EA, 0x362723) }
    public var navigationAccent: Color { themed(0xF5B2A1, 0x893B30) }

    private func themed(_ light: UInt32, _ dark: UInt32) -> Color {
        let rgb = colorScheme == .dark ? dark : light
        return Color(
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0
        )
    }
}

/// Neutral gray work surfaces and shared interaction colors for both editors.
public enum StudioPalette {
    public static let canvas = Color(white: 0.09)
    public static let surface = Color(white: 0.14)
    public static let panel = Color(white: 0.18)
    public static let border = Color(white: 0.32)
    public static let caption = Color(white: 0.78)
    public static let accent = WarmAlbumPalette(colorScheme: .dark).accent
    public static let action = WarmAlbumPalette(colorScheme: .dark).buttonTint
}

/// Full-bleed paper gradient backdrop for keepsake and album modules.
public struct WarmAlbumBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    private let surface: WarmAlbumPalette.Surface

    public init(surface: WarmAlbumPalette.Surface = .keepsake) {
        self.surface = surface
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: surface)
        LinearGradient(
            colors: [palette.backgroundHighlight, palette.backgroundBase],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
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
