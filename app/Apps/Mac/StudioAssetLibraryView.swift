import AppKit
import DesignSystem
import Foundation
import SwiftUI
import TemplateKit
import UniformTypeIdentifiers

/// Reusable cross-module Asset Library view usable from Photo Editor, Memory Movie, Video Editor,
/// and the main toolbar/menu bar. Supports explicit source switching, local import, template saving,
/// and privacy-safe shareable template package export.
struct StudioAssetLibraryView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.iospsInterfaceScale) private var interfaceScale
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @Environment(\.shiguangbuSoundFeedbackEnabled) private var soundEnabled
    @Namespace private var sourceCapsuleNamespace
    @Namespace private var categoryCapsuleNamespace

    let library: StudioAssetLibrary
    let activeModuleName: String
    let canSaveCurrentWork: Bool
    let onApplySticker: (StudioStickerAsset) -> String?
    let onApplyLUT: (StudioLUTAsset) -> String?
    let onApplyEffect: (StudioEffectPreset) -> String?
    let onApplyPhotoTemplate: (StudioPhotoTemplateDefinition) -> String?
    let onApplyMovieTemplate: (StudioMovieTemplateDefinition) -> String?
    let onApplyVideoTemplate: (StudioVideoTemplateDefinition) -> String?
    let onSaveCurrentTemplate: ((String) -> String?)?
    let onClose: () -> Void

    @State private var selectedCategory: StudioAssetCategory
    @State private var selectedSource: StudioAssetSourceID?
    @State private var selectedOnlineSource: OnlineCC0Source?
    @State private var onlineCatalog = OnlineCC0AssetCatalog()
    @State private var onlineQuery = ""
    @State private var feedbackMessage: String?
    @State private var feedbackIsError = false
    @State private var showsSaveTemplateSheet = false
    @State private var templateNameDraft = ""
    @State private var exportRequest: ExportPackageRequest?
    @State private var includeCustomAssetsOnExport = false

    private struct ExportPackageRequest: Identifiable {
        let id = UUID()
        let category: StudioAssetCategory
        let itemID: String
        let title: String
    }

    init(
        library: StudioAssetLibrary,
        initialCategory: StudioAssetCategory = .stickers,
        activeModuleName: String,
        canSaveCurrentWork: Bool,
        onApplySticker: @escaping (StudioStickerAsset) -> String?,
        onApplyLUT: @escaping (StudioLUTAsset) -> String?,
        onApplyEffect: @escaping (StudioEffectPreset) -> String?,
        onApplyPhotoTemplate: @escaping (StudioPhotoTemplateDefinition) -> String?,
        onApplyMovieTemplate: @escaping (StudioMovieTemplateDefinition) -> String?,
        onApplyVideoTemplate: @escaping (StudioVideoTemplateDefinition) -> String?,
        onSaveCurrentTemplate: ((String) -> String?)?,
        onClose: @escaping () -> Void
    ) {
        self.library = library
        self.activeModuleName = activeModuleName
        self.canSaveCurrentWork = canSaveCurrentWork
        self.onApplySticker = onApplySticker
        self.onApplyLUT = onApplyLUT
        self.onApplyEffect = onApplyEffect
        self.onApplyPhotoTemplate = onApplyPhotoTemplate
        self.onApplyMovieTemplate = onApplyMovieTemplate
        self.onApplyVideoTemplate = onApplyVideoTemplate
        self.onSaveCurrentTemplate = onSaveCurrentTemplate
        self.onClose = onClose
        _selectedCategory = State(initialValue: initialCategory)
    }

    var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        GeometryReader { geo in
            let useSidebar = geo.size.width >= 700
            VStack(alignment: .leading, spacing: 0) {
                headerBar(palette: palette)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                Rectangle().fill(palette.subtleBorder).frame(height: 0.75)

                HStack(spacing: 0) {
                    if useSidebar {
                        assetSidebar(palette: palette)
                            .frame(width: 172)
                            .background(palette.paper.opacity(0.62))
                        Rectangle().fill(palette.subtleBorder).frame(width: 0.75)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        if !useSidebar {
                            sourceStrip(palette: palette)
                            if selectedOnlineSource == nil {
                                categoryAndActionStrip(palette: palette)
                            }
                        } else if selectedOnlineSource == nil {
                            compactSourceFilterRow(palette: palette)
                        }

                        if let feedback = feedbackMessage ?? onlineCatalog.errorMessage ?? onlineCatalog.statusMessage ?? library.lastErrorMessage ?? library.statusMessage {
                            let isErr = feedbackIsError || onlineCatalog.errorMessage != nil || library.lastErrorMessage != nil
                            HStack(spacing: 8) {
                                Image(systemName: isErr ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                    .foregroundStyle(isErr ? Color.orange : palette.accent)
                                    .accessibilityHidden(true)
                                Text(verbatim: feedback)
                                    .font(.caption)
                                    .foregroundStyle(palette.ink)
                                    .lineLimit(2)
                                    .accessibilityIdentifier("asset-library-feedback")
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 6))
                        }

                        ScrollView {
                            if let onlineSource = selectedOnlineSource {
                                onlineDiscoveryView(source: onlineSource, palette: palette)
                                    .padding(.vertical, 4)
                            } else {
                                contentGrid(palette: palette)
                                    .padding(.vertical, 4)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .frame(minWidth: 640, idealWidth: 790, minHeight: 460, idealHeight: 560)
        .background { ArchivalPaperBackdrop(surface: .gallery) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("studio-asset-library-view")
        .sheet(isPresented: $showsSaveTemplateSheet) {
            saveTemplateSheet(palette: palette)
        }
        .sheet(item: $exportRequest) { request in
            exportPackageSheet(request: request, palette: palette)
        }
    }

    private func assetSidebar(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("COLLECTION")
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .tracking(1.4)
                .foregroundStyle(palette.secondaryInk)
                .padding(.horizontal, 8)
                .padding(.top, 4)

            ForEach(StudioAssetCategory.allCases) { category in
                let selected = selectedOnlineSource == nil && selectedCategory == category
                Button {
                    AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                    if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                        withAnimation(anim) {
                            selectedOnlineSource = nil
                            selectedCategory = category
                        }
                    } else {
                        selectedOnlineSource = nil
                        selectedCategory = category
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: category.symbolName)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(selected ? palette.accent : palette.secondaryInk)
                            .frame(width: 15)
                        Text(verbatim: category.displayName)
                            .font(.subheadline.weight(selected ? .semibold : .regular))
                            .foregroundStyle(selected ? palette.ink : palette.secondaryInk)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6.5)
                    .background(selected ? palette.surfaceTint : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                    .overlay(alignment: .leading) {
                        if selected {
                            Rectangle().fill(palette.accent).frame(width: 2.5).padding(.vertical, 4)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("asset-category-\(category.rawValue)")
            }

            Rectangle().fill(palette.subtleBorder).frame(height: 0.75).padding(.vertical, 4)

            Text("ONLINE CC0")
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .tracking(1.4)
                .foregroundStyle(palette.secondaryInk)
                .padding(.horizontal, 8)

            ForEach(OnlineCC0Source.allCases) { online in
                let selected = selectedOnlineSource == online
                Button {
                    AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                    selectedOnlineSource = online
                    onlineCatalog.clearResults()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "globe")
                            .font(.caption2)
                            .foregroundStyle(selected ? palette.accent : palette.secondaryInk)
                        Text(verbatim: online.displayName)
                            .font(.caption.weight(selected ? .semibold : .regular))
                            .foregroundStyle(selected ? palette.ink : palette.secondaryInk)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(selected ? palette.surfaceTint : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("asset-source-online-\(online.rawValue)")
            }

            Spacer()

            Menu("本机导入…") {
                Button("导入贴纸图片（PNG/JPEG/HEIC）…") {
                    Task { await pickAndImportSticker() }
                }
                .accessibilityIdentifier("asset-import-sticker")
                Button("导入 LUT 滤镜（.cube）…") {
                    Task { await pickAndImportLUT() }
                }
                .accessibilityIdentifier("asset-import-lut")
                Button("导入特效预设 / 模板包（JSON / .iosps-pack）…") {
                    Task { await pickAndImportTemplateOrPreset() }
                }
                .accessibilityIdentifier("asset-import-template")
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("asset-import-menu")
        }
        .padding(12)
    }

    private func compactSourceFilterRow(palette: WarmAlbumPalette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                sourceChip(title: "全部来源", license: nil, selected: selectedSource == nil, id: "asset-source-all", palette: palette) {
                    selectedSource = nil
                }
                ForEach(StudioAssetSourceID.allCases) { source in
                    sourceChip(
                        title: compactSourceTitle(for: source),
                        license: compactSourceBadge(for: source),
                        selected: selectedSource == source,
                        id: "asset-source-\(source.rawValue)",
                        palette: palette
                    ) {
                        selectedSource = source
                    }
                }
            }
            .padding(.vertical, 1)
        }
    }

    private func headerBar(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("素材与模板库")
                    .font(.system(size: AppInterfaceScale.scaledFont(20, by: interfaceScale, minSize: 16, maxSize: 28), weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("asset-library-title")
                Text("当前工作流：\(activeModuleName) · 全部已收录与本机导入素材均可离线使用")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .lineLimit(2)
            }
            Spacer()
            if canSaveCurrentWork, onSaveCurrentTemplate != nil {
                Button("将当前存为模板…", systemImage: "square.and.arrow.down.on.square") {
                    templateNameDraft = "\(activeModuleName)自定模板"
                    showsSaveTemplateSheet = true
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .accessibilityIdentifier("asset-library-save-current")
            }
            Button("完成", action: onClose)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("asset-library-close")
        }
    }

    private func sourceStrip(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    sourceChip(title: "全部来源", license: nil, selected: selectedOnlineSource == nil && selectedSource == nil, id: "asset-source-all", palette: palette) {
                        selectedOnlineSource = nil
                        selectedSource = nil
                    }
                    ForEach(StudioAssetSourceID.allCases) { source in
                        sourceChip(
                            title: compactSourceTitle(for: source),
                            license: compactSourceBadge(for: source),
                            selected: selectedOnlineSource == nil && selectedSource == source,
                            id: "asset-source-\(source.rawValue)",
                            palette: palette
                        ) {
                            selectedOnlineSource = nil
                            selectedSource = source
                        }
                    }
                }
                .padding(.vertical, 1)
            }

            HStack(spacing: 6) {
                Text("在线发现（主动触发）：")
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryInk)
                ForEach(OnlineCC0Source.allCases) { online in
                    sourceChip(
                        title: online.displayName,
                        license: online.licenseBadge,
                        selected: selectedOnlineSource == online,
                        id: "asset-source-online-\(online.rawValue)",
                        palette: palette
                    ) {
                        selectedOnlineSource = online
                        onlineCatalog.clearResults()
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func onlineDiscoveryView(source: OnlineCC0Source, palette: WarmAlbumPalette) -> some View {
        let minCardWidth: CGFloat = interfaceScale >= 1.25 ? 210 : 184
        let columns = [GridItem(.adaptive(minimum: minCardWidth), spacing: 10)]
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: source.descriptionText)
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                Text("仅在你主动点击「搜索」或「下载」时发起只读 HTTPS 请求；下载后会经图像验证并保存至本机素材库离线使用，绝不上传个人资料。")
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryInk)
                    .accessibilityIdentifier("asset-online-privacy-notice")

                HStack(spacing: 8) {
                    TextField("输入关键词（推荐英文，如 birthday cake / flower / star）…", text: $onlineQuery)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("asset-online-search-input")
                        .onSubmit {
                            Task { await onlineCatalog.search(query: onlineQuery, source: source) }
                        }
                    Button(onlineCatalog.isSearching ? "搜索中…" : "搜索 CC0 素材") {
                        Task { await onlineCatalog.search(query: onlineQuery, source: source) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.buttonTint)
                    .disabled(onlineCatalog.isSearching || onlineQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("asset-online-search-submit")
                }

                HStack(spacing: 6) {
                    Text("快捷词：")
                        .font(.caption2)
                        .foregroundStyle(palette.secondaryInk)
                    ForEach(["birthday cake", "flower", "star", "balloon"], id: \.self) { keyword in
                        Button(keyword) {
                            onlineQuery = keyword
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
            }
            .padding(12)
            .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1)
            }

            if onlineCatalog.isSearching {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("正在检索 \(source.displayName) CC0 公共领域素材…")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.accent)
                    }
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(0..<6, id: \.self) { _ in
                            CopperShimmerPlaceholder()
                        }
                    }
                    .accessibilityIdentifier("asset-online-skeleton")
                }
                .padding(.vertical, 6)
            } else if onlineCatalog.results.isEmpty {
                emptySourceNotice("尚未发起在线检索，或暂无结果。输入关键词后点击「搜索 CC0 素材」即可按需浏览。", palette: palette)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(onlineCatalog.results) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(palette.surfaceTint)
                                if let thumb = item.thumbnailURL {
                                    AsyncImage(url: thumb) { phase in
                                        switch phase {
                                        case .success(let image):
                                            image.resizable().scaledToFit().padding(6)
                                        case .failure:
                                            Image(systemName: "photo").foregroundStyle(palette.secondaryInk)
                                        case .empty:
                                            ProgressView().controlSize(.small)
                                        @unknown default:
                                            EmptyView()
                                        }
                                    }
                                } else {
                                    Image(systemName: "photo").foregroundStyle(palette.secondaryInk)
                                }
                            }
                            .frame(height: 82)

                            Text(verbatim: item.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(palette.ink)
                                .lineLimit(1)
                            sourceBadgeRow(source: item.source.displayName, license: item.licenseDisplay, palette: palette)
                            if let w = item.width, let h = item.height {
                                Text("\(w) × \(h)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(palette.secondaryInk)
                            }
                            Button {
                                Task {
                                    if await onlineCatalog.downloadAndImport(item, into: library) != nil {
                                        selectedOnlineSource = nil
                                        selectedCategory = .stickers
                                        selectedSource = .userImported
                                        feedbackIsError = false
                                        feedbackMessage = onlineCatalog.statusMessage
                                    }
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    if onlineCatalog.downloadingID == item.id {
                                        ProgressView().controlSize(.mini)
                                        Text("下载校验中…")
                                    } else {
                                        Image(systemName: "arrow.down.circle")
                                        Text("下载到本地素材库")
                                    }
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(palette.buttonTint)
                            .controlSize(.small)
                            .disabled(onlineCatalog.downloadingID != nil)
                            .accessibilityIdentifier("asset-online-download-\(item.id)")
                        }
                        .padding(10)
                        .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1)
                        }
                        .hoverTilt3D(cornerRadius: 12, maxDegrees: 2.2, liftOffset: -2.0)
                    }
                }
            }
        }
    }

    private func compactSourceTitle(for source: StudioAssetSourceID) -> String {
        switch source {
        case .builtin: "内置"
        case .fluentEmoji: "Fluent 3D"
        case .notoEmoji: "Noto 表情"
        case .gtgColorGrading: "GTG LUT"
        case .userImported: "本机导入"
        }
    }

    private func compactSourceBadge(for source: StudioAssetSourceID) -> String? {
        switch source {
        case .builtin: nil
        case .fluentEmoji: "MIT"
        case .notoEmoji: "Apache/OFL"
        case .gtgColorGrading: "CC0"
        case .userImported: nil
        }
    }

    private func sourceChip(
        title: String,
        license: String?,
        selected: Bool,
        id: String,
        palette: WarmAlbumPalette,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
            if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                withAnimation(anim) { action() }
            } else {
                action()
            }
        } label: {
            HStack(spacing: 5) {
                Text(verbatim: title)
                    .font(.caption.weight(selected ? .semibold : .medium))
                if let license {
                    Text(verbatim: license)
                        .font(.caption2)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            (selected ? palette.navigationInk : palette.secondaryInk).opacity(0.14),
                            in: Capsule()
                        )
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(selected ? palette.navigationInk : palette.ink)
            .background {
                if selected {
                    Capsule()
                        .fill(palette.navigationSelection)
                        .matchedGeometryEffect(id: "asset-active-source", in: sourceCapsuleNamespace)
                } else {
                    Capsule().fill(palette.paper)
                }
            }
            .overlay {
                Capsule()
                    .strokeBorder(selected ? palette.accent : palette.border, lineWidth: 1)
            }
        }
        .buttonStyle(TactilePressButtonStyle(motionLevel: motionLevel))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func categoryAndActionStrip(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(StudioAssetCategory.allCases) { category in
                        let selected = selectedCategory == category
                        Button {
                            AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                            if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                                withAnimation(anim) { selectedCategory = category }
                            } else {
                                selectedCategory = category
                            }
                        } label: {
                            Label(category.displayName, systemImage: category.symbolName)
                                .font(.caption.weight(selected ? .semibold : .medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .foregroundStyle(selected ? Color.white : palette.ink)
                                .background {
                                    if selected {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(palette.buttonTint)
                                            .matchedGeometryEffect(id: "asset-active-category", in: categoryCapsuleNamespace)
                                    } else {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(palette.paper)
                                    }
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(selected ? palette.buttonTint : palette.border, lineWidth: 1)
                                }
                        }
                        .buttonStyle(TactilePressButtonStyle(motionLevel: motionLevel))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("asset-category-\(category.rawValue)")
                    }
                }
                .padding(.vertical, 2)
            }

            Menu("本机导入…") {
                Button("导入贴纸图片（PNG/JPEG/HEIC）…") {
                    Task { await pickAndImportSticker() }
                }
                .accessibilityIdentifier("asset-import-sticker")
                Button("导入 LUT 滤镜（.cube）…") {
                    Task { await pickAndImportLUT() }
                }
                .accessibilityIdentifier("asset-import-lut")
                Button("导入特效预设 / 模板包（JSON / .iosps-pack）…") {
                    Task { await pickAndImportTemplateOrPreset() }
                }
                .accessibilityIdentifier("asset-import-template")
            }
            .fixedSize()
            .accessibilityIdentifier("asset-import-menu")
        }
    }

    @ViewBuilder
    private func contentGrid(palette: WarmAlbumPalette) -> some View {
        let minCardWidth: CGFloat = interfaceScale >= 1.25 ? 210 : 178
        let columns = [GridItem(.adaptive(minimum: minCardWidth), spacing: 10)]

        switch selectedCategory {
        case .stickers:
            let items = library.stickers(for: selectedSource)
            if items.isEmpty {
                emptySourceNotice("该来源下暂无贴纸，可切换其他来源或点击「本机导入…」。", palette: palette)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(items) { sticker in
                        stickerCard(sticker, palette: palette)
                    }
                }
            }
        case .luts:
            let items = library.luts(for: selectedSource)
            if items.isEmpty {
                emptySourceNotice("该来源下暂无 LUT 滤镜，可切换来源或导入本地 .cube 文件。", palette: palette)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(items) { lut in
                        lutCard(lut, palette: palette)
                    }
                }
            }
        case .effectPresets:
            let items = library.effectPresets(for: selectedSource)
            if items.isEmpty {
                emptySourceNotice("该来源下暂无特效预设。", palette: palette)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(items) { fx in
                        effectCard(fx, palette: palette)
                    }
                }
            }
        case .photoTemplates:
            let items = library.photoTemplates(for: selectedSource)
            if items.isEmpty {
                emptySourceNotice("该来源下暂无修图模板，可在修图页完成作品后存为自己的模板。", palette: palette)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(items) { tpl in
                        photoTemplateCard(tpl, palette: palette)
                    }
                }
            }
        case .movieTemplates:
            let items = library.movieTemplates(for: selectedSource)
            if items.isEmpty {
                emptySourceNotice("该来源下暂无短片模板。", palette: palette)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(items) { tpl in
                        movieTemplateCard(tpl, palette: palette)
                    }
                }
            }
        case .videoTemplates:
            let items = library.videoTemplates(for: selectedSource)
            if items.isEmpty {
                emptySourceNotice("该来源下暂无剪辑模板。", palette: palette)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(items) { tpl in
                        videoTemplateCard(tpl, palette: palette)
                    }
                }
            }
        }
    }

    private func stickerCard(_ item: StudioStickerAsset, palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(palette.surfaceTint)
                if let url = item.fileURL, let img = NSImage(contentsOf: url) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFit()
                        .padding(8)
                } else {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            }
            .frame(height: 76)

            Text(verbatim: item.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.ink)
                .lineLimit(1)
            sourceBadgeRow(source: item.sourceID.displayName, license: item.license, palette: palette)

            if item.isBrokenReference {
                Text("贴纸文件缺失")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }

            HStack(spacing: 6) {
                Button("添加到修图") {
                    applyWithFeedback(onApplySticker(item))
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .controlSize(.small)
                .disabled(item.isBrokenReference)
                .accessibilityIdentifier("asset-apply-sticker-\(item.id)")

                Spacer(minLength: 0)
                if item.sourceID == .userImported {
                    Button(role: .destructive) {
                        library.deleteUserItem(category: .stickers, id: item.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                    .help("从本地素材库移除")
                }
            }
        }
        .padding(10)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1)
        }
        .shadow(color: palette.shadow, radius: 5, x: 0, y: 2)
        .hoverTilt3D(cornerRadius: 12, maxDegrees: 2.2, liftOffset: -2.0)
    }

    private func lutCard(_ item: StudioLUTAsset, palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(.sRGB, red: item.swatchRGB.red, green: item.swatchRGB.green, blue: item.swatchRGB.blue),
                            Color(.sRGB, red: item.swatchRGB.red * 0.62, green: item.swatchRGB.green * 0.66, blue: item.swatchRGB.blue * 0.72),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(height: 44)
                .overlay(alignment: .bottomTrailing) {
                    Text(".cube")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.35), in: Capsule())
                        .padding(5)
                }

            Text(verbatim: item.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.ink)
                .lineLimit(1)
            Text(verbatim: item.subtitle)
                .font(.caption2)
                .foregroundStyle(palette.secondaryInk)
                .lineLimit(2)
            sourceBadgeRow(source: item.sourceID.displayName, license: item.license, palette: palette)

            if item.isBrokenReference {
                Text("LUT 文件缺失，已隔离")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }

            HStack(spacing: 6) {
                Button("应用滤镜") {
                    applyWithFeedback(onApplyLUT(item))
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .controlSize(.small)
                .disabled(item.isBrokenReference)
                .accessibilityIdentifier("asset-apply-lut-\(item.id)")

                Spacer(minLength: 0)
                if item.sourceID == .userImported {
                    Button(role: .destructive) {
                        library.deleteUserItem(category: .luts, id: item.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                }
            }
        }
        .padding(10)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1)
        }
        .shadow(color: palette.shadow, radius: 5, x: 0, y: 2)
        .hoverTilt3D(cornerRadius: 12, maxDegrees: 2.2, liftOffset: -2.0)
    }

    private func effectCard(_ item: StudioEffectPreset, palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(verbatim: item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                Spacer()
                Text(verbatim: item.target.displayName)
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(palette.surfaceTint, in: Capsule())
                    .foregroundStyle(palette.accent)
            }
            Text(verbatim: item.subtitle)
                .font(.caption2)
                .foregroundStyle(palette.secondaryInk)
                .lineLimit(2)
            sourceBadgeRow(
                source: StudioAssetSourceID(rawValue: item.sourceID)?.displayName ?? item.sourceID,
                license: item.license,
                palette: palette
            )
            HStack(spacing: 6) {
                Button("应用预设") {
                    applyWithFeedback(onApplyEffect(item))
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .controlSize(.small)
                .accessibilityIdentifier("asset-apply-effect-\(item.id)")

                Button("分享包…") {
                    includeCustomAssetsOnExport = false
                    exportRequest = ExportPackageRequest(category: .effectPresets, itemID: item.id, title: item.name)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer(minLength: 0)
                if item.sourceID == StudioAssetSourceID.userImported.rawValue {
                    Button(role: .destructive) {
                        library.deleteUserItem(category: .effectPresets, id: item.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                }
            }
        }
        .padding(10)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1)
        }
        .shadow(color: palette.shadow, radius: 5, x: 0, y: 2)
        .hoverTilt3D(cornerRadius: 12, maxDegrees: 2.2, liftOffset: -2.0)
    }

    private func photoTemplateCard(_ item: StudioPhotoTemplateDefinition, palette: WarmAlbumPalette) -> some View {
        let broken = library.brokenReferenceNotice(for: item)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(verbatim: item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                Spacer()
                Text("\(item.canvasWidth)×\(item.canvasHeight)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(palette.secondaryInk)
            }
            Text(verbatim: item.subtitle)
                .font(.caption2)
                .foregroundStyle(palette.secondaryInk)
                .lineLimit(2)
            sourceBadgeRow(
                source: StudioAssetSourceID(rawValue: item.sourceID)?.displayName ?? item.sourceID,
                license: item.license,
                palette: palette
            )
            if let broken {
                Text(verbatim: broken)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }
            HStack(spacing: 6) {
                Button("新建套用") {
                    applyWithFeedback(onApplyPhotoTemplate(item))
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .controlSize(.small)
                .accessibilityIdentifier("asset-apply-photo-tpl-\(item.id)")

                Button("分享包…") {
                    includeCustomAssetsOnExport = false
                    exportRequest = ExportPackageRequest(category: .photoTemplates, itemID: item.id, title: item.name)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer(minLength: 0)
                if item.sourceID == StudioAssetSourceID.userImported.rawValue {
                    Button(role: .destructive) {
                        library.deleteUserItem(category: .photoTemplates, id: item.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                }
            }
        }
        .padding(10)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1)
        }
        .shadow(color: palette.shadow, radius: 5, x: 0, y: 2)
        .hoverTilt3D(cornerRadius: 12, maxDegrees: 2.2, liftOffset: -2.0)
    }

    private func movieTemplateCard(_ item: StudioMovieTemplateDefinition, palette: WarmAlbumPalette) -> some View {
        let broken = library.brokenReferenceNotice(for: item)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(verbatim: item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                Spacer()
                Text("\(item.template.scenes.count) 幕")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(palette.secondaryInk)
            }
            Text(verbatim: item.subtitle)
                .font(.caption2)
                .foregroundStyle(palette.secondaryInk)
                .lineLimit(2)
            sourceBadgeRow(
                source: StudioAssetSourceID(rawValue: item.sourceID)?.displayName ?? item.sourceID,
                license: item.license,
                palette: palette
            )
            if let broken {
                Text(verbatim: broken)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }
            HStack(spacing: 6) {
                Button("应用到短片") {
                    applyWithFeedback(onApplyMovieTemplate(item))
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .controlSize(.small)
                .accessibilityIdentifier("asset-apply-movie-tpl-\(item.id)")

                Button("分享包…") {
                    includeCustomAssetsOnExport = false
                    exportRequest = ExportPackageRequest(category: .movieTemplates, itemID: item.id, title: item.name)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer(minLength: 0)
                if item.sourceID == StudioAssetSourceID.userImported.rawValue {
                    Button(role: .destructive) {
                        library.deleteUserItem(category: .movieTemplates, id: item.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                }
            }
        }
        .padding(10)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1)
        }
    }

    private func videoTemplateCard(_ item: StudioVideoTemplateDefinition, palette: WarmAlbumPalette) -> some View {
        let broken = library.brokenReferenceNotice(for: item)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(verbatim: item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                Spacer()
                Text("\(item.slots.count) 槽位")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(palette.secondaryInk)
            }
            Text(verbatim: item.subtitle)
                .font(.caption2)
                .foregroundStyle(palette.secondaryInk)
                .lineLimit(2)
            sourceBadgeRow(
                source: StudioAssetSourceID(rawValue: item.sourceID)?.displayName ?? item.sourceID,
                license: item.license,
                palette: palette
            )
            if let broken {
                Text(verbatim: broken)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }
            HStack(spacing: 6) {
                Button("应用到剪辑") {
                    applyWithFeedback(onApplyVideoTemplate(item))
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .controlSize(.small)
                .accessibilityIdentifier("asset-apply-video-tpl-\(item.id)")

                Button("分享包…") {
                    includeCustomAssetsOnExport = false
                    exportRequest = ExportPackageRequest(category: .videoTemplates, itemID: item.id, title: item.name)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer(minLength: 0)
                if item.sourceID == StudioAssetSourceID.userImported.rawValue {
                    Button(role: .destructive) {
                        library.deleteUserItem(category: .videoTemplates, id: item.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                }
            }
        }
        .padding(10)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1)
        }
    }

    private func sourceBadgeRow(source: String, license: String, palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 6) {
            Text(verbatim: source)
                .font(.caption2)
                .foregroundStyle(palette.secondaryInk)
            Text("·")
                .font(.caption2)
                .foregroundStyle(palette.secondaryInk)
            Text(verbatim: license)
                .font(.caption2)
                .foregroundStyle(palette.accent)
        }
    }

    private func emptySourceNotice(_ text: String, palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.title2)
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)
            Text(verbatim: text)
                .font(.subheadline)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 14))
    }

    private func saveTemplateSheet(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("保存当前\(activeModuleName)为我的模板")
                .font(.title3.weight(.semibold))
                .foregroundStyle(palette.ink)
            Text("模板仅保存版式、滤镜、转场与节奏参数，自动使用占位符保护原工程和个人照片/视频，重启 App 后仍可复用。")
                .font(.caption)
                .foregroundStyle(palette.secondaryInk)
            TextField("输入模板名称", text: $templateNameDraft)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("save-template-name-field")
            HStack {
                Spacer()
                Button("取消") { showsSaveTemplateSheet = false }
                    .keyboardShortcut(.cancelAction)
                Button("保存模板") {
                    let result = onSaveCurrentTemplate?(templateNameDraft)
                    applyWithFeedback(result)
                    showsSaveTemplateSheet = false
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .disabled(templateNameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("save-template-confirm")
            }
        }
        .padding(20)
        .frame(width: 420)
        .background { WarmAlbumBackdrop(surface: .gallery) }
    }

    private func exportPackageSheet(request: ExportPackageRequest, palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("导出可分享模板包")
                .font(.title3.weight(.semibold))
                .foregroundStyle(palette.ink)
            Text("模板：\(request.title)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.accent)
            Text("默认仅导出参数与素材占位符，绝不包含原工程路径、个人照片或视频。")
                .font(.caption)
                .foregroundStyle(palette.secondaryInk)
            Toggle("同时打包本模板引用的自定贴纸 / .cube LUT（仍不包含个人照片与视频）", isOn: $includeCustomAssetsOnExport)
                .accessibilityIdentifier("export-pack-include-custom")
            HStack {
                Spacer()
                Button("取消") { exportRequest = nil }
                    .keyboardShortcut(.cancelAction)
                Button("选择保存位置…") {
                    let includeCustom = includeCustomAssetsOnExport
                    exportRequest = nil
                    Task { await saveExportedPackage(request: request, includeCustom: includeCustom) }
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .accessibilityIdentifier("export-pack-confirm")
            }
        }
        .padding(20)
        .frame(width: 440)
        .background { WarmAlbumBackdrop(surface: .gallery) }
    }

    private func applyWithFeedback(_ message: String?) {
        if let message, !message.isEmpty {
            feedbackMessage = message
            feedbackIsError = message.contains("失败") || message.contains("无法") || message.contains("请先")
        }
    }

    private func pickAndImportSticker() async {
        let panel = NSOpenPanel()
        panel.title = "导入本地贴纸图片"
        panel.prompt = "导入"
        panel.allowedContentTypes = [.png, .jpeg, .heic, .tiff, .webP]
        panel.allowsMultipleSelection = true
        let response = await beginPanel(panel)
        guard response == .OK else { return }
        var imported = 0
        var duplicated = 0
        var errors: [String] = []
        for url in panel.urls {
            do {
                switch try library.importSticker(from: url) {
                case .imported: imported += 1
                case .duplicate: duplicated += 1
                }
            } catch {
                errors.append(error.localizedDescription)
            }
        }
        selectedCategory = .stickers
        selectedSource = .userImported
        if errors.isEmpty {
            feedbackIsError = false
            feedbackMessage = "贴纸导入完成：新增 \(imported) 枚，去重 \(duplicated) 枚。"
        } else {
            feedbackIsError = true
            feedbackMessage = errors.joined(separator: " ")
        }
    }

    private func pickAndImportLUT() async {
        let panel = NSOpenPanel()
        panel.title = "导入本地 .cube LUT 滤镜"
        panel.prompt = "导入"
        panel.allowedContentTypes = [UTType(filenameExtension: "cube") ?? .plainText, .plainText, .data]
        panel.allowsMultipleSelection = true
        let response = await beginPanel(panel)
        guard response == .OK else { return }
        var imported = 0
        var duplicated = 0
        var errors: [String] = []
        for url in panel.urls {
            do {
                switch try library.importLUT(from: url) {
                case .imported: imported += 1
                case .duplicate: duplicated += 1
                }
            } catch {
                errors.append(error.localizedDescription)
            }
        }
        selectedCategory = .luts
        selectedSource = .userImported
        if errors.isEmpty {
            feedbackIsError = false
            feedbackMessage = "LUT 导入完成：新增 \(imported) 套，去重 \(duplicated) 套。"
        } else {
            feedbackIsError = true
            feedbackMessage = errors.joined(separator: " ")
        }
    }

    private func pickAndImportTemplateOrPreset() async {
        let panel = NSOpenPanel()
        panel.title = "导入特效预设或模板包"
        panel.prompt = "导入"
        let packType = UTType(filenameExtension: "iosps-pack") ?? .json
        panel.allowedContentTypes = [packType, .json, .plainText]
        panel.allowsMultipleSelection = false
        let response = await beginPanel(panel)
        guard response == .OK, let url = panel.url else { return }
        do {
            let outcome = try library.importTemplateOrPreset(from: url)
            feedbackIsError = false
            switch outcome {
            case .imported(_, let name):
                feedbackMessage = "已成功导入「\(name)」。"
            case .duplicate(_, let name):
                feedbackMessage = "本地已存在相同内容「\(name)」，已自动去重。"
            }
            selectedSource = .userImported
        } catch {
            feedbackIsError = true
            feedbackMessage = error.localizedDescription
        }
    }

    private func saveExportedPackage(request: ExportPackageRequest, includeCustom: Bool) async {
        let panel = NSSavePanel()
        panel.title = "导出可分享模板包"
        panel.nameFieldStringValue = "\(request.title).iosps-pack"
        panel.allowedContentTypes = [UTType(filenameExtension: "iosps-pack") ?? .json]
        let response: NSApplication.ModalResponse = if let window = NSApp.keyWindow {
            await panel.beginSheetModal(for: window)
        } else {
            await panel.begin()
        }
        guard response == .OK, let url = panel.url else { return }
        do {
            _ = try library.exportTemplatePackage(
                category: request.category,
                id: request.itemID,
                includeCustomAssets: includeCustom,
                to: url
            )
            feedbackIsError = false
            feedbackMessage = library.statusMessage
        } catch {
            feedbackIsError = true
            feedbackMessage = error.localizedDescription
        }
    }

    private func beginPanel(_ panel: NSOpenPanel) async -> NSApplication.ModalResponse {
        if let window = NSApp.keyWindow {
            return await panel.beginSheetModal(for: window)
        }
        return await panel.begin()
    }
}
