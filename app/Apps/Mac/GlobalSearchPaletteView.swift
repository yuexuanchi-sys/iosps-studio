import BirthdayCore
import DesignSystem
import Foundation
import MediaIO
import SwiftUI
import TemplateKit

/// Categorized item returned by the global `⌘K` "拾光目录检索" search engine.
struct GlobalSearchResult: Identifiable, Equatable, Sendable {
    enum Category: String, CaseIterable, Identifiable, Sendable {
        case navigation
        case memories
        case assets
        case settings

        var id: String { rawValue }

        var title: String {
            switch self {
            case .navigation: "功能入口"
            case .memories: "作品回忆"
            case .assets: "素材与模板"
            case .settings: "视觉与设置"
            }
        }

        var symbolName: String {
            switch self {
            case .navigation: "compass.drawing"
            case .memories: "photo.on.rectangle.angled"
            case .assets: "square.grid.2x2"
            case .settings: "slider.horizontal.3"
            }
        }
    }

    enum Action: Equatable, Sendable {
        case openPage(MainNavigationPage)
        case open3DKeepsakeBox
        case openArchiveLightBox(UUID)
        case openFullscreenCelebration
        case openEasterEgg
        case openWishNotes
        case openMemory(ProjectID)
        case openAssetCategory(StudioAssetCategory)
        case openSettings
        case setEyeCare(EyeCareMode)
        case setMotionLevel(MotionLevel)
        case setScale(Double)
        case openAbout
    }

    let id: String
    let category: Category
    let title: String
    let subtitle: String
    let symbolName: String
    let badge: String?
    let keywords: String
    let action: Action
}

/// Pure, unit-testable search index powering the `⌘K` global catalog overlay across
/// navigation entries, saved memories, asset library items, and visual/motion settings.
@MainActor
enum GlobalSearchEngine {
    static func buildCatalog(
        memories: [ResolvedPhotoMemory],
        favoriteMemoryIDs: Set<ProjectID>,
        assetLibrary: StudioAssetLibrary,
        lightBoxes: [MemoryLightBox] = []
    ) -> [GlobalSearchResult] {
        var results: [GlobalSearchResult] = [
            GlobalSearchResult(
                id: "nav-birthday",
                category: .navigation,
                title: "拾光扉页 · 生日主页",
                subtitle: "光影典藏大厅、专属祝福与 5 章节空间带",
                symbolName: "house",
                badge: "01",
                keywords: "首页 主页 生日 祝福 典藏 home birthday",
                action: .openPage(.birthday)
            ),
            GlobalSearchResult(
                id: "nav-3d-box",
                category: .navigation,
                title: "360° 端详与拆解拾光盒",
                subtitle: "360° 旋转、澄澈玻璃/磨砂宣纸材质切换与 6 层结构拆解",
                symbolName: "cube.transparent",
                badge: "3D",
                keywords: "360 3d 拾光盒 拆解 立体 玻璃 宣纸 礼盒 box",
                action: .open3DKeepsakeBox
            ),
            GlobalSearchResult(
                id: "nav-memories",
                category: .navigation,
                title: "作品回忆 · 暗房展册",
                subtitle: "按日分组、光影横卷、收藏星标与抽出详情",
                symbolName: "photo.on.rectangle.angled",
                badge: "02",
                keywords: "回忆 作品 相册 横卷 收藏 gallery memories",
                action: .openPage(.memories)
            ),
            GlobalSearchResult(
                id: "nav-photo",
                category: .navigation,
                title: "修图工坊 · 光影精修",
                subtitle: "完整图层、调色、滤镜、抠图、美颜与拼图",
                symbolName: "slider.horizontal.3",
                badge: "03",
                keywords: "修图 照片 编辑 图层 调色 滤镜 photo compositor",
                action: .openPage(.photo)
            ),
            GlobalSearchResult(
                id: "nav-movie",
                category: .navigation,
                title: "回忆短片 · 暗房放映室",
                subtitle: "胶片模板匣架、配乐与一键 1080p 成片",
                symbolName: "film.stack",
                badge: "04",
                keywords: "短片 回忆短片 模板 放映 movie",
                action: .openPage(.movie)
            ),
            GlobalSearchResult(
                id: "nav-video",
                category: .navigation,
                title: "视频剪辑 · 多轨光影台",
                subtitle: "可视化多轨时间轴、转场、混音与字幕",
                symbolName: "scissors",
                badge: "05",
                keywords: "剪辑 视频 时间轴 字幕 混音 video novacut",
                action: .openPage(.video)
            ),
            GlobalSearchResult(
                id: "nav-fullscreen",
                category: .navigation,
                title: "进入全屏生日模式",
                subtitle: "沉浸式星尘光晕与吹蜡烛许愿仪式",
                symbolName: "sparkles",
                badge: "⌘⇧B",
                keywords: "全屏 庆生 生日模式 蜡烛 许愿 fullscreen celebration",
                action: .openFullscreenCelebration
            ),
            GlobalSearchResult(
                id: "nav-egg",
                category: .navigation,
                title: "悄悄话彩蛋签",
                subtitle: "3D 纸签翻阅专属悄悄话",
                symbolName: "heart.text.square",
                badge: "⌘⇧E",
                keywords: "彩蛋 悄悄话 爱心 egg secret",
                action: .openEasterEgg
            ),
            GlobalSearchResult(
                id: "nav-wish-notes",
                category: .navigation,
                title: "我的心愿便签墙",
                subtitle: "离线记录今年的小心愿与珍藏句子",
                symbolName: "note.text",
                badge: nil,
                keywords: "心愿 便签 愿望 笔记 wish notes",
                action: .openWishNotes
            ),
        ]

        // Custom Memory LightBoxes (linked to Homepage 3D Archive Wave)
        for box in lightBoxes {
            let preview = box.story.isEmpty ? "主页典藏拾光盒 · \(box.category)" : box.story
            results.append(GlobalSearchResult(
                id: "lightbox-\(box.id.uuidString)",
                category: .memories,
                title: box.title,
                subtitle: "主页典藏拾光盒 · \(preview)",
                symbolName: box.isFavorite ? "cube.fill" : "cube.transparent",
                badge: "拾光盒",
                keywords: "\(box.title) \(box.subtitle) \(box.category) \(box.story) 拾光盒 典藏 主页 lightbox",
                action: .openArchiveLightBox(box.id)
            ))
        }

        // Memories
        for item in memories {
            let isFav = favoriteMemoryIDs.contains(item.id)
            results.append(GlobalSearchResult(
                id: "memory-\(item.id.rawValue.uuidString)",
                category: .memories,
                title: item.entry.title,
                subtitle: "\(item.entry.pixelWidth) × \(item.entry.pixelHeight) 像素 · 作品回忆",
                symbolName: isFav ? "star.fill" : "photo",
                badge: isFav ? "已收藏" : nil,
                keywords: "\(item.entry.title) 回忆 照片 \(isFav ? "收藏 星标 favorite" : "")",
                action: .openMemory(item.id)
            ))
        }

        // Asset Library Categories & Featured Items
        for category in StudioAssetCategory.allCases {
            results.append(GlobalSearchResult(
                id: "asset-cat-\(category.rawValue)",
                category: .assets,
                title: "素材库 · \(category.displayName)",
                subtitle: "浏览并应用\(category.displayName)或本机导入",
                symbolName: category.symbolName,
                badge: "⌘⇧L",
                keywords: "素材 模板 \(category.displayName) asset library",
                action: .openAssetCategory(category)
            ))
        }

        for sticker in assetLibrary.allStickers.prefix(16) {
            results.append(GlobalSearchResult(
                id: "asset-sticker-\(sticker.id)",
                category: .assets,
                title: sticker.name,
                subtitle: "贴纸 · \(sticker.sourceID.displayName)（\(sticker.license)）",
                symbolName: "face.smiling",
                badge: "贴纸",
                keywords: "\(sticker.name) 贴纸 \(sticker.sourceID.displayName) sticker",
                action: .openAssetCategory(.stickers)
            ))
        }

        for lut in assetLibrary.allLUTs.prefix(16) {
            results.append(GlobalSearchResult(
                id: "asset-lut-\(lut.id)",
                category: .assets,
                title: lut.name,
                subtitle: "LUT 滤镜 · \(lut.subtitle)",
                symbolName: "camera.filters",
                badge: ".cube",
                keywords: "\(lut.name) \(lut.subtitle) 滤镜 lut",
                action: .openAssetCategory(.luts)
            ))
        }

        for tpl in assetLibrary.allPhotoTemplates.prefix(8) {
            results.append(GlobalSearchResult(
                id: "asset-ptpl-\(tpl.id)",
                category: .assets,
                title: tpl.name,
                subtitle: "修图模板 · \(tpl.subtitle)",
                symbolName: "rectangle.portrait.on.rectangle.portrait",
                badge: "修图模板",
                keywords: "\(tpl.name) \(tpl.subtitle) 模板 修图",
                action: .openAssetCategory(.photoTemplates)
            ))
        }

        for tpl in assetLibrary.allMovieTemplates.prefix(8) {
            results.append(GlobalSearchResult(
                id: "asset-mtpl-\(tpl.id)",
                category: .assets,
                title: tpl.name,
                subtitle: "短片模板 · \(tpl.subtitle)",
                symbolName: "film",
                badge: "短片模板",
                keywords: "\(tpl.name) \(tpl.subtitle) 短片 模板",
                action: .openAssetCategory(.movieTemplates)
            ))
        }

        // Settings & Visual Preferences
        results.append(contentsOf: [
            GlobalSearchResult(
                id: "set-open",
                category: .settings,
                title: "打开拾光簿设置",
                subtitle: "护眼模式、全局缩放、动效与声音反馈、生日素材导入",
                symbolName: "gearshape",
                badge: "⌘,",
                keywords: "设置 护眼 缩放 动效 声音 生日素材 settings",
                action: .openSettings
            ),
            GlobalSearchResult(
                id: "set-eyecare-day",
                category: .settings,
                title: "切换至「日间护眼」模式",
                subtitle: "柔和暖纸底色，画布与导出像素 100% 隔离",
                symbolName: "sun.max",
                badge: "护眼",
                keywords: "日间 护眼 浅色 暖纸 day eyecare",
                action: .setEyeCare(.day)
            ),
            GlobalSearchResult(
                id: "set-eyecare-night",
                category: .settings,
                title: "切换至「夜间护眼」模式",
                subtitle: "低眩光深暖炭灰界面，画布与导出像素 100% 隔离",
                symbolName: "moon.stars",
                badge: "护眼",
                keywords: "夜间 护眼 深色 暗色 night eyecare",
                action: .setEyeCare(.night)
            ),
            GlobalSearchResult(
                id: "set-eyecare-system",
                category: .settings,
                title: "护眼模式：跟随系统外观",
                subtitle: "自动同步 macOS 浅色与深色模式",
                symbolName: "circle.lefthalf.filled",
                badge: nil,
                keywords: "跟随系统 外观 自动 system",
                action: .setEyeCare(.system)
            ),
            GlobalSearchResult(
                id: "set-motion-full",
                category: .settings,
                title: "动效等级：完整光影",
                subtitle: "开启 3D 悬停倾角、弹簧物理过渡与序幕光影",
                symbolName: "sparkles",
                badge: "动效",
                keywords: "动效 动画 完整光影 motion full",
                action: .setMotionLevel(.full)
            ),
            GlobalSearchResult(
                id: "set-motion-lite",
                category: .settings,
                title: "动效等级：轻量流畅",
                subtitle: "保留柔和过渡，减少 3D 视差与粒子消耗",
                symbolName: "wind",
                badge: "动效",
                keywords: "动效 轻量 流畅 motion lite",
                action: .setMotionLevel(.lite)
            ),
            GlobalSearchResult(
                id: "set-motion-static",
                category: .settings,
                title: "动效等级：静态护眼",
                subtitle: "关闭动态过渡与粒子，呈现静态典藏版式",
                symbolName: "eye",
                badge: "动效",
                keywords: "动效 静态 减弱动态 护眼 reduce motion static",
                action: .setMotionLevel(.staticEyeCare)
            ),
            GlobalSearchResult(
                id: "set-scale-100",
                category: .settings,
                title: "恢复全局界面缩放 100%",
                subtitle: "标准默认界面比例",
                symbolName: "textformat.size",
                badge: "100%",
                keywords: "缩放 默认 100 恢复 scale reset",
                action: .setScale(1.0)
            ),
            GlobalSearchResult(
                id: "set-scale-125",
                category: .settings,
                title: "全局界面缩放设为 125%",
                subtitle: "更大字号与控件，轻松阅读",
                symbolName: "textformat.size.larger",
                badge: "125%",
                keywords: "缩放 放大 125 大字 scale",
                action: .setScale(1.25)
            ),
            GlobalSearchResult(
                id: "set-about",
                category: .settings,
                title: "关于拾光簿与 15 项开源许可",
                subtitle: "查看藏书票扉页与完整开源致谢清单",
                symbolName: "book.closed",
                badge: nil,
                keywords: "关于 许可 开源 致谢 藏书票 about license",
                action: .openAbout
            ),
        ])

        return results
    }

    static func search(
        query: String,
        category: GlobalSearchResult.Category? = nil,
        in catalog: [GlobalSearchResult]
    ) -> [GlobalSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let scoped = category.map { cat in catalog.filter { $0.category == cat } } ?? catalog
        guard !trimmed.isEmpty else {
            return Array(scoped.prefix(18))
        }
        let tokens = trimmed.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        return scoped.filter { item in
            let haystack = "\(item.title) \(item.subtitle) \(item.keywords)".lowercased()
            return tokens.allSatisfy { haystack.contains($0) }
        }
    }
}

/// Global `⌘K` "拾光目录检索" modal overlay allowing instant search & jump across the entire studio.
struct GlobalSearchPaletteView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @Environment(\.shiguangbuSoundFeedbackEnabled) private var soundEnabled

    let catalog: [GlobalSearchResult]
    let onSelect: (GlobalSearchResult.Action) -> Void
    let onDismiss: () -> Void

    @State private var query = ""
    @State private var selectedCategory: GlobalSearchResult.Category?
    @State private var highlightedIndex = 0
    @FocusState private var searchFocused: Bool

    private var filtered: [GlobalSearchResult] {
        GlobalSearchEngine.search(query: query, category: selectedCategory, in: catalog)
    }

    var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                TextField("搜索功能入口、主页拾光盒、作品回忆、贴纸/LUT 或设置项…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .regular, design: .serif))
                    .foregroundStyle(palette.ink)
                    .focused($searchFocused)
                    .accessibilityIdentifier("global-search-input")
                    .onSubmit { executeHighlighted() }
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(palette.secondaryInk)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清空检索词")
                }
                Text("⌘K")
                    .font(.caption2.monospaced().weight(.semibold))
                    .foregroundStyle(palette.secondaryInk)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 5))
                Button("关闭", action: onDismiss)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("global-search-close")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(palette.paperElevated, in: RoundedRectangle(cornerRadius: 6))
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(palette.ink.opacity(0.65))
                    .frame(height: 1.2)
                    .allowsHitTesting(false)
            }

            HStack(spacing: 6) {
                categoryChip(title: "全部目录", category: nil, palette: palette)
                ForEach(GlobalSearchResult.Category.allCases) { cat in
                    categoryChip(title: cat.title, category: cat, palette: palette)
                }
                Spacer()
                KineticNumberText("\(filtered.count) 项", font: .caption2.weight(.semibold), color: palette.secondaryInk)
                    .accessibilityIdentifier("global-search-count")
            }

            Divider()

            if filtered.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(.title2)
                        .foregroundStyle(palette.accent)
                    Text("没有找到与「\(query)」匹配的拾光目录项")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(palette.ink)
                    Text("试试搜索「拾光盒」「护眼」「动效」「回忆」「LUT」或已保存的作品名。")
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 5) {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { index, item in
                                let active = index == min(highlightedIndex, max(0, filtered.count - 1))
                                Button {
                                    trigger(item.action)
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: item.symbolName)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(active ? palette.navigationAccent : palette.accent)
                                            .frame(width: 28, height: 28)
                                            .background(
                                                active ? palette.navigationSelection : palette.surfaceTint,
                                                in: RoundedRectangle(cornerRadius: 8)
                                            )
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(verbatim: item.title)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(palette.ink)
                                                .lineLimit(1)
                                            Text(verbatim: item.subtitle)
                                                .font(.caption2)
                                                .foregroundStyle(palette.secondaryInk)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 6)
                                        if let badge = item.badge {
                                            Text(verbatim: badge)
                                                .font(.caption2.monospaced().weight(.medium))
                                                .foregroundStyle(palette.accent)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(palette.surfaceTint, in: Capsule())
                                        }
                                        Text(verbatim: item.category.title)
                                            .font(.caption2)
                                            .foregroundStyle(palette.secondaryInk)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        active ? palette.surfaceTint : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 6)
                                    )
                                    .overlay(alignment: .leading) {
                                        if active {
                                            Rectangle()
                                                .fill(palette.accent)
                                                .frame(width: 2.5)
                                                .padding(.vertical, 4)
                                        }
                                    }
                                    .overlay(alignment: .bottom) {
                                        Rectangle()
                                            .fill(palette.subtleBorder.opacity(0.65))
                                            .frame(height: 0.6)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .id(item.id)
                                .accessibilityIdentifier("global-search-result-\(item.id)")
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .frame(minHeight: 220, maxHeight: 320)
                    .onChange(of: highlightedIndex) { _, newIndex in
                        if filtered.indices.contains(newIndex) {
                            proxy.scrollTo(filtered[newIndex].id, anchor: .center)
                        }
                    }
                }
            }

            HStack {
                Text("↑ ↓ 选择 · 回车直达 · Esc 关闭")
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryInk)
                Spacer()
                Text("拾光簿 · 全局目录检索")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(palette.accent)
            }
        }
        .padding(18)
        .frame(width: 560)
        .background { ArchivalPaperBackdrop(surface: .gallery) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("global-search-palette")
        .onAppear {
            highlightedIndex = 0
            searchFocused = true
        }
        .onChange(of: query) { _, _ in highlightedIndex = 0 }
        .onChange(of: selectedCategory) { _, _ in highlightedIndex = 0 }
        .onKeyPress(.downArrow) {
            if !filtered.isEmpty {
                highlightedIndex = (highlightedIndex + 1) % filtered.count
            }
            return .handled
        }
        .onKeyPress(.upArrow) {
            if !filtered.isEmpty {
                highlightedIndex = (highlightedIndex - 1 + filtered.count) % filtered.count
            }
            return .handled
        }
    }

    private func categoryChip(
        title: String,
        category: GlobalSearchResult.Category?,
        palette: WarmAlbumPalette
    ) -> some View {
        let selected = selectedCategory == category
        return Button {
            AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
            if let animation = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                withAnimation(animation) { selectedCategory = category }
            } else {
                selectedCategory = category
            }
        } label: {
            Text(verbatim: title)
                .font(.caption.weight(selected ? .semibold : .medium))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .foregroundStyle(selected ? palette.navigationInk : palette.ink)
                .background(selected ? palette.navigationSelection : palette.paper, in: Capsule())
                .overlay {
                    Capsule().strokeBorder(selected ? palette.accent : palette.subtleBorder, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("global-search-cat-\(category?.rawValue ?? "all")")
    }

    private func executeHighlighted() {
        guard !filtered.isEmpty else { return }
        let idx = min(max(0, highlightedIndex), filtered.count - 1)
        trigger(filtered[idx].action)
    }

    private func trigger(_ action: GlobalSearchResult.Action) {
        AtelierSoundFeedback.play(.confirm, enabled: soundEnabled)
        onDismiss()
        onSelect(action)
    }
}
