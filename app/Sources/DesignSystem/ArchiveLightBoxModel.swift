import AppKit
import Foundation
import SwiftUI

/// Unified display item representing either one of the 5 core app chapters or a user-created
/// Memory LightBox ("作品回忆制成拾光盒") displayed in the homepage 3D archive wave,
/// extracted Archive Intro sheet, Archive Search, and 360° Unified LightBox Studio.
public struct ArchiveLightBoxItem: Identifiable, Equatable, Hashable, Sendable {
    public enum Kind: String, Equatable, Hashable, Sendable {
        case module
        case memory
    }

    public let id: String
    public let code: String
    public let kind: Kind
    public let title: String
    public let subtitle: String
    public let category: String
    public let collectionName: String
    public let story: String
    public let dateLabel: String
    public let resolutionLabel: String?
    public let photoURL: URL?
    public let stagePhotoURLString: String?
    public let memoryIDString: String?
    public let isFavorite: Bool
    public let destination: HomeDestination?
    public let accentHex: String

    public init(
        id: String,
        code: String,
        kind: Kind,
        title: String,
        subtitle: String,
        category: String,
        collectionName: String,
        story: String,
        dateLabel: String,
        resolutionLabel: String? = nil,
        photoURL: URL? = nil,
        stagePhotoURLString: String? = nil,
        memoryIDString: String? = nil,
        isFavorite: Bool = false,
        destination: HomeDestination? = nil,
        accentHex: String = "#966334"
    ) {
        self.id = id
        self.code = code
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.category = category
        self.collectionName = collectionName
        self.story = story
        self.dateLabel = dateLabel
        self.resolutionLabel = resolutionLabel
        self.photoURL = photoURL
        self.stagePhotoURLString = stagePhotoURLString
        self.memoryIDString = memoryIDString
        self.isFavorite = isFavorite
        self.destination = destination
        self.accentHex = accentHex
    }

    public func matches(query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        let tokens = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        let haystack = "\(title) \(subtitle) \(category) \(collectionName) \(story) \(code) \(dateLabel)"
        return tokens.allSatisfy { haystack.localizedStandardContains($0) }
    }

    public static func defaultCoreModules(wishes: String?) -> [ArchiveLightBoxItem] {
        let blessing = wishes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let folioStory = (blessing?.isEmpty == false)
            ? blessing!
            : "把这一年里走过的光影与细碎欢喜，逐一收进这只离线手工装帧的「拾光簿」。愿新的一岁，有好天气，也有值得珍藏的小日子。"
        return [
            ArchiveLightBoxItem(
                id: "module-birthday",
                code: "NO.001",
                kind: .module,
                title: "拾光扉页",
                subtitle: "专属祝福 · 立体拾光盒 · 仪式彩蛋",
                category: "典藏扉页",
                collectionName: "拾光簿 · 核心馆藏",
                story: folioStory,
                dateLabel: "BIRTHDAY FOLIO",
                destination: nil,
                accentHex: "#C38E52"
            ),
            ArchiveLightBoxItem(
                id: "module-memories",
                code: "NO.002",
                kind: .module,
                title: "作品回忆",
                subtitle: "暗房接触印样 · 制成拾光盒入藏",
                category: "光影展册",
                collectionName: "拾光簿 · 核心馆藏",
                story: "在修图工坊保存的每一张作品都会按日期自动归档；挑一张心仪的照片写下说明，即可制成专属拾光盒摆上首页 3D 波浪。",
                dateLabel: "ARCHIVE GALLERY",
                destination: .memories,
                accentHex: "#A67C58"
            ),
            ArchiveLightBoxItem(
                id: "module-photo",
                code: "NO.003",
                kind: .module,
                title: "修图工坊",
                subtitle: "全中文非破坏暗房 · 图层 · 调色与贴纸",
                category: "精密暗房",
                collectionName: "拾光簿 · 核心馆藏",
                story: "中性零色偏暗房画布，涵盖图层蒙版、12 套原创胶片 LUT、一键抠图美颜、画布排字、生日贴纸与海报模板。",
                dateLabel: "PHOTO DARKROOM",
                destination: .photo,
                accentHex: "#7A868E"
            ),
            ArchiveLightBoxItem(
                id: "module-movie",
                code: "NO.004",
                kind: .module,
                title: "回忆短片",
                subtitle: "35mm 胶片放映室 · 8 套一键模板",
                category: "银幕放映",
                collectionName: "拾光簿 · 核心馆藏",
                story: "把精选照片排入 35mm 齿孔胶片带，搭配温柔转场、片头祝福与原创八音盒配乐，一键渲染 1080p 高清短片。",
                dateLabel: "35MM CINEMA",
                destination: .movie,
                accentHex: "#B6854E"
            ),
            ArchiveLightBoxItem(
                id: "module-video",
                code: "NO.005",
                kind: .module,
                title: "视频剪辑",
                subtitle: "可视化多轨时间轴 · 转场配乐与字幕",
                category: "多轨剪辑",
                collectionName: "拾光簿 · 核心馆藏",
                story: "帧精度多轨时间轴、原生手机 VFR 兼容、自动人声闪避与中文花字字幕，将散落片段剪成温暖影片。",
                dateLabel: "MULTITRACK CUT",
                destination: .video,
                accentHex: "#637C8A"
            ),
        ]
    }
}

/// Selectable track option for the Homepage Music Drawer.
public struct HomeMusicTrackOption: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let isCustomVoice: Bool
    public let isImported: Bool
    public let isDefaultBirthdaySong: Bool

    public init(
        id: String,
        title: String,
        subtitle: String,
        isCustomVoice: Bool = false,
        isImported: Bool = false,
        isDefaultBirthdaySong: Bool = false
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.isCustomVoice = isCustomVoice
        self.isImported = isImported
        self.isDefaultBirthdaySong = isDefaultBirthdaySong
    }
}

/// Pure SwiftUI sculptural vector architectural gallery backdrop used for:
/// 1. `BirthdaySmokeSnapshot` (`ImageRenderer` offline snapshots)
/// 2. `.staticEyeCare` / Reduce Motion mode (zero WebGL overhead)
/// 3. Instant zero-flash underlay while `OpticalStageWebView` warms up
@MainActor
public struct ArchitecturalStaticStageBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    private let activeItem: ArchiveLightBoxItem?
    private let isExtracted: Bool

    public init(activeItem: ArchiveLightBoxItem? = nil, isExtracted: Bool = false) {
        self.activeItem = activeItem
        self.isExtracted = isExtracted
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        ZStack {
            ArchivalPaperBackdrop(surface: .gallery)

            Canvas { context, size in
                let isDark = palette.isDarkTheme
                let baseStroke = isDark ? Color.white.opacity(0.08) : Color(red: 0.45, green: 0.38, blue: 0.31).opacity(0.14)
                let plateFill = isDark ? Color(red: 0.14, green: 0.17, blue: 0.20).opacity(0.75) : Color(red: 0.97, green: 0.95, blue: 0.91).opacity(0.84)
                let copper = palette.goldLeaf.opacity(isDark ? 0.55 : 0.48)

                // Architectural oblique wave rows echoing the 3D optical archive silhouette
                let cols = 5
                let rows = 6
                let cardW = min(size.width * 0.28, 220)
                let cardH = cardW * 0.62

                for col in 0..<cols {
                    for row in 0..<rows {
                        let waveY = sin(Double(row) * 0.65 + Double(col) * 0.9) * 14.0
                        let x = CGFloat(col) * (cardW * 0.78) - CGFloat(row) * 26 + size.width * 0.04
                        let y = size.height * 0.22 + CGFloat(row) * 44 - CGFloat(col) * 18 + CGFloat(waveY)
                        let rect = CGRect(x: x, y: y, width: cardW, height: cardH)
                        let path = Path(roundedRect: rect, cornerRadius: 8)
                        context.fill(path, with: .color(plateFill.opacity(isExtracted ? 0.35 : 0.72)))
                        context.stroke(path, with: .color(baseStroke), lineWidth: 0.8)

                        // Top brass index bar
                        let bar = CGRect(x: rect.maxX - 42, y: rect.minY + 1, width: 26, height: 3)
                        context.fill(Path(bar), with: .color(copper.opacity(isExtracted ? 0.25 : 0.65)))
                    }
                }

                // Subtle radial optical aperture watermark
                let center = CGPoint(x: isExtracted ? size.width * 0.28 : size.width * 0.36, y: size.height * 0.48)
                let maxR = min(size.width, size.height) * 0.24
                for factor in [1.0, 0.74, 0.48] {
                    let r = maxR * factor
                    let ring = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                    context.stroke(
                        Path(ellipseIn: ring),
                        with: .color(copper.opacity(factor == 0.74 ? 0.42 : 0.20)),
                        lineWidth: factor == 0.74 ? 1.5 : 0.8
                    )
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            // When extracted in static mode, show a clean framed museum specimen card on the left half
            if isExtracted, let item = activeItem {
                HStack {
                    staticSpecimenCard(item: item, palette: palette)
                        .frame(maxWidth: 410)
                        .padding(.leading, 36)
                    Spacer()
                }
            }
        }
    }

    private func staticSpecimenCard(item: ArchiveLightBoxItem, palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(verbatim: item.code)
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 4))
                Spacer()
                Text(verbatim: "\(item.category) · \(item.dateLabel)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(palette.secondaryInk)
            }

            if let url = item.photoURL, let nsImage = NSImage(contentsOf: url) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 196)
                    .clipped()
                    .overlay {
                        Rectangle().strokeBorder(palette.goldLeaf.opacity(0.65), lineWidth: 1.2)
                    }
            } else {
                ZStack {
                    Rectangle()
                        .fill(palette.surfaceTint.opacity(0.7))
                        .frame(height: 180)
                    VStack(spacing: 6) {
                        Image(systemName: item.destination?.symbolName ?? "sparkles")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(palette.goldLeaf)
                        Text(verbatim: item.title)
                            .font(.system(size: 18, weight: .semibold, design: .serif))
                            .foregroundStyle(palette.ink)
                    }
                }
            }

            Text(verbatim: item.title)
                .font(.system(size: 16, weight: .semibold, design: .serif))
                .foregroundStyle(palette.ink)
            Text(verbatim: item.story)
                .font(.caption)
                .foregroundStyle(palette.secondaryInk)
                .lineLimit(2)
        }
        .padding(18)
        .background(palette.paperElevated.opacity(0.95), in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(palette.subtleBorder, lineWidth: 1)
        }
        .shadow(color: palette.shadow, radius: 22, x: 0, y: 12)
    }
}
