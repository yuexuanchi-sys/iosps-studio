import SwiftUI

/// Unified warm-paper keepsake album palette (D-09 Plan A) shared across gift surfaces.
/// Professional editing canvases (Compositor and NovaCut) keep neutral studio grays.
public struct WarmAlbumPalette: Sendable {
    public let colorScheme: ColorScheme

    public init(colorScheme: ColorScheme) {
        self.colorScheme = colorScheme
    }

    public var backgroundHighlight: Color { themed(0xFCF2E3, 0x352725) }
    public var backgroundBase: Color { themed(0xEDD2C5, 0x1B1618) }
    public var paper: Color { themed(0xFFF9EE, 0x2B2221) }
    public var paperElevated: Color { themed(0xFFFDF7, 0x342927) }
    public var surfaceTint: Color { themed(0xF7EBDC, 0x382B28) }
    public var ink: Color { themed(0x35241F, 0xFFF2E6) }
    public var secondaryInk: Color { themed(0x674D45, 0xDEC2B5) }
    public var accent: Color { themed(0xA5483F, 0xF0A391) }
    public var buttonTint: Color { themed(0x903730, 0xA3473C) }
    public var gold: Color { themed(0xC98A2E, 0xF2C26B) }
    public var artGlow: Color { themed(0xF6DFC9, 0x5B3831) }
    public var border: Color { accent.opacity(colorScheme == .dark ? 0.30 : 0.22) }
    public var subtleBorder: Color { secondaryInk.opacity(colorScheme == .dark ? 0.22 : 0.16) }
    public var shadow: Color { Color.black.opacity(colorScheme == .dark ? 0.24 : 0.08) }

    private func themed(_ light: UInt32, _ dark: UInt32) -> Color {
        let rgb = colorScheme == .dark ? dark : light
        return Color(
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0
        )
    }
}

/// Full-bleed warm paper gradient backdrop for gift and album modules.
public struct WarmAlbumBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme)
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
