import AppKit
import BirthdayCore
import DesignSystem
import Foundation
import MediaIO
import SwiftUI

struct PhotoMemoryTimelineView: View {
    enum ViewMode: String, CaseIterable, Identifiable {
        case list
        case strip

        var id: String { rawValue }

        var title: String {
            switch self {
            case .list: "按日展册"
            case .strip: "光影横卷"
            }
        }

        var symbolName: String {
            switch self {
            case .list: "rectangle.grid.1x2"
            case .strip: "photo.stack"
            }
        }
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.iospsInterfaceScale) private var interfaceScale
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @Environment(\.shiguangbuSoundFeedbackEnabled) private var soundEnabled
    let session: PhotoMemorySession
    let lightBoxes: MemoryLightBoxSession?
    let largeText: Bool
    let onGoToEditor: () -> Void
    let onContinueEditing: (PhotoProjectReference) -> Void
    let onMakeMovie: (ImportedMedia, String) -> Void
    let onSendToEditor: (ImportedMedia, String) -> Void
    let onMakeMovieBatch: ([(media: ImportedMedia, title: String)]) -> Void
    let onSendToEditorBatch: ([(media: ImportedMedia, title: String)]) -> Void
    let onOpenLightBoxInHome: ((UUID) -> Void)?

    @FocusState private var focusedMemoryID: ProjectID?
    @State private var viewMode: ViewMode = .list
    @State private var stripIndex: Int = 0
    @State private var hoveredDockIndex: Int?
    @State private var stripRibbonCompacted = false
    @State private var stripSettleTask: Task<Void, Never>?
    @State private var composerMemory: ResolvedPhotoMemory?
    @State private var draftTitle = ""
    @State private var draftCategory = "旅途拾光"
    @State private var draftStory = ""
    @Namespace private var viewModeNamespace

    private static let presetCategories = ["旅途拾光", "生日瞬间", "日常微光", "自然光影", "好友合影"]

    init(
        session: PhotoMemorySession,
        lightBoxes: MemoryLightBoxSession? = nil,
        largeText: Bool,
        onGoToEditor: @escaping () -> Void,
        onContinueEditing: @escaping (PhotoProjectReference) -> Void,
        onMakeMovie: @escaping (ImportedMedia, String) -> Void,
        onSendToEditor: @escaping (ImportedMedia, String) -> Void,
        onMakeMovieBatch: @escaping ([(media: ImportedMedia, title: String)]) -> Void,
        onSendToEditorBatch: @escaping ([(media: ImportedMedia, title: String)]) -> Void,
        onOpenLightBoxInHome: ((UUID) -> Void)? = nil
    ) {
        self.session = session
        self.lightBoxes = lightBoxes
        self.largeText = largeText
        self.onGoToEditor = onGoToEditor
        self.onContinueEditing = onContinueEditing
        self.onMakeMovie = onMakeMovie
        self.onSendToEditor = onSendToEditor
        self.onMakeMovieBatch = onMakeMovieBatch
        self.onSendToEditorBatch = onSendToEditorBatch
        self.onOpenLightBoxInHome = onOpenLightBoxInHome
    }

    private var flatIndexByID: [ProjectID: Int] {
        Dictionary(uniqueKeysWithValues: session.visibleItems.enumerated().map { ($0.element.id, $0.offset) })
    }

    var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        ZStack {
            listOrStripContainer(palette: palette)
                .opacity(session.selectedMemory == nil ? 1 : 0.14)
                .scaleEffect(session.selectedMemory == nil || motionLevel == .staticEyeCare ? 1.0 : 0.985)
                .allowsHitTesting(session.selectedMemory == nil)

            if let detail = session.selectedMemory {
                extractedDetailStage(for: detail, palette: palette)
                    .transition(
                        motionLevel == .staticEyeCare
                            ? .identity
                            : .opacity.combined(with: .scale(scale: 0.94))
                    )
                    .zIndex(2)
            }
        }
        .animation(ShiguangbuMotion.cardExtract(for: motionLevel), value: session.selectedMemoryID)
        .font(.system(size: largeText ? 18 : AppInterfaceScale.scaledFont(14, by: interfaceScale, minSize: 12, maxSize: 21)))
        .controlSize(largeText || interfaceScale >= 1.25 ? .large : .regular)
        .frame(minWidth: 700, minHeight: 460)
        .background { ArchivalPaperBackdrop(surface: .gallery) }
        .task {
            await session.reload()
            clampStripIndex()
            restoreListFocus()
        }
        .onChange(of: session.visibleItems.count) { _, _ in
            clampStripIndex()
        }
        .onChange(of: session.selectedMemoryID) { oldValue, newValue in
            if oldValue != nil, newValue == nil {
                restoreListFocus()
            }
        }
        .sheet(item: $composerMemory) { target in
            makeLightBoxSheet(for: target, palette: palette)
        }
    }

    private func listOrStripContainer(palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 0) {
            listHeader(palette: palette)
            Divider()
            if !session.selectedMemoryIDs.isEmpty {
                batchSelectionBar(palette: palette)
                Divider()
            }
            if session.hasPendingRetries || session.errorMessage != nil {
                errorBanner
                Divider()
            }
            if session.items.isEmpty {
                emptyState(palette: palette)
            } else if session.visibleItems.isEmpty && session.showFavoritesOnly {
                emptyFavoritesState(palette: palette)
            } else if viewMode == .strip {
                galleryStripView(palette: palette)
            } else {
                dailyAlbumListView(palette: palette)
            }
        }
    }

    private func listHeader(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 8) {
            Text("作品回忆")
                .font(.system(size: largeText ? 28 : 22, weight: .semibold, design: .serif))
                .foregroundStyle(palette.ink)
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("memories-title")

            if !session.items.isEmpty {
                KineticNumberText(
                    "共 \(session.items.count) 件作品",
                    font: .subheadline,
                    color: palette.secondaryInk
                )
                .accessibilityIdentifier("memories-count")
            }

            Spacer(minLength: 4)

            if !session.items.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        // View Mode Switch: Daily Album vs Gallery Strip
                        HStack(spacing: 2) {
                            ForEach(ViewMode.allCases) { mode in
                                let active = viewMode == mode
                                Button {
                                    AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                                    if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                                        withAnimation(anim) { viewMode = mode }
                                    } else {
                                        viewMode = mode
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: mode.symbolName)
                                            .font(.system(size: 11, weight: .semibold))
                                        Text(verbatim: mode.title)
                                            .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                                            .lineLimit(1)
                                            .fixedSize(horizontal: true, vertical: false)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .foregroundStyle(active ? palette.navigationInk : palette.ink)
                                    .background {
                                        if active {
                                            Capsule()
                                                .fill(palette.navigationSelection)
                                                .matchedGeometryEffect(id: "memories-view-mode", in: viewModeNamespace)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(active ? .isSelected : [])
                                .accessibilityIdentifier("memories-view-mode-\(mode.rawValue)")
                            }
                        }
                        .padding(2)
                        .background(palette.surfaceTint, in: Capsule())
                        .overlay { Capsule().strokeBorder(palette.subtleBorder, lineWidth: 1) }

                        // Local Favorites Filter Pill
                        Button {
                            AtelierSoundFeedback.play(.bookmark, enabled: soundEnabled)
                            if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                                withAnimation(anim) { session.showFavoritesOnly.toggle() }
                            } else {
                                session.showFavoritesOnly.toggle()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: session.showFavoritesOnly ? "star.fill" : "star")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(session.showFavoritesOnly ? palette.goldLeaf : palette.accent)
                                Text(session.favoritesCount > 0 ? "收藏 \(session.favoritesCount)" : "收藏")
                                    .font(.system(size: 11.5, weight: session.showFavoritesOnly ? .semibold : .medium).monospacedDigit())
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .foregroundStyle(session.showFavoritesOnly ? palette.navigationInk : palette.ink)
                            .background(session.showFavoritesOnly ? palette.navigationSelection : palette.paper, in: Capsule())
                            .overlay {
                                Capsule().strokeBorder(session.showFavoritesOnly ? palette.goldLeaf : palette.border, lineWidth: 1)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(session.showFavoritesOnly ? .isSelected : [])
                        .accessibilityIdentifier("memories-filter-favorites")
                    }
                    .padding(.vertical, 1)
                }
            }

            Button("去修图", action: onGoToEditor)
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityIdentifier("memories-header-edit")
            Button("刷新") { Task { await session.reload() } }
                .disabled(session.isBusy)
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityIdentifier("memories-refresh")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .background(palette.paper.opacity(0.86))
    }

    private func dailyAlbumListView(palette: WarmAlbumPalette) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(session.visibleDaySections) { section in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Capsule()
                                    .fill(LinearGradient(colors: [palette.copperGlow, palette.goldLeaf], startPoint: .leading, endPoint: .trailing))
                                    .frame(width: 18, height: 2.5)
                                    .accessibilityHidden(true)
                                Text(verbatim: section.title)
                                    .font(.system(size: largeText ? 21 : 15, weight: .semibold, design: .serif))
                                    .foregroundStyle(palette.secondaryInk)
                                    .accessibilityAddTraits(.isHeader)
                                Text("· \(section.items.count) 件")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(palette.secondaryInk.opacity(0.8))
                            }
                            ForEach(section.items) { item in
                                let index = flatIndexByID[item.id] ?? 0
                                memoryRow(item, index: index, palette: palette)
                                    .id(item.id)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .onAppear {
                if let anchor = session.lastOpenedMemoryID {
                    proxy.scrollTo(anchor, anchor: .center)
                }
            }
            .onChange(of: session.selectedMemoryID) { oldValue, newValue in
                if oldValue != nil, newValue == nil, let anchor = session.lastOpenedMemoryID {
                    proxy.scrollTo(anchor, anchor: .center)
                }
            }
        }
    }

    // MARK: - Gallery Strip View ("光影横卷") with Dock-Style Magnified Thumbnail Index

    private func galleryStripView(palette: WarmAlbumPalette) -> some View {
        let visible = session.visibleItems
        let safeIdx = min(max(0, stripIndex), max(0, visible.count - 1))
        let current = visible[safeIdx]
        let isFav = session.isFavorite(current.id)

        return VStack(spacing: 10) {
            // Top copper spine bookmark & rolling index
            HStack(spacing: 10) {
                SpineRibbonHeader(
                    indexLabel: String(format: "%02d / %02d", safeIdx + 1, visible.count),
                    title: current.entry.title,
                    subtitle: formattedDateTime(current.entry.savedAt),
                    isCompacted: stripRibbonCompacted,
                    counterIdentifier: "memories-strip-counter"
                )
                Spacer()
                Button {
                    AtelierSoundFeedback.play(.bookmark, enabled: soundEnabled)
                    _ = session.toggleFavorite(current.id)
                } label: {
                    Label(isFav ? "已收藏" : "收藏", systemImage: isFav ? "star.fill" : "star")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .tint(isFav ? palette.goldLeaf : palette.accent)
                .controlSize(.small)
                .accessibilityIdentifier("memories-strip-favorite")

                if lightBoxes != nil {
                    let existingBox = lightBoxes?.lightBox(for: current.id)
                    Button {
                        openLightBoxComposer(for: current)
                    } label: {
                        Label(existingBox != nil ? "已成拾光盒" : "制成拾光盒", systemImage: existingBox != nil ? "cube.fill" : "cube.transparent")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .tint(existingBox != nil ? palette.accent : palette.secondaryInk)
                    .controlSize(.small)
                    .accessibilityIdentifier("memories-strip-make-lightbox")
                }

                Button("抽出端详", systemImage: "arrow.up.left.and.arrow.down.right") {
                    AtelierSoundFeedback.play(.unfold, enabled: soundEnabled)
                    session.openDetail(id: current.id)
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .controlSize(.small)
                .accessibilityIdentifier("memories-strip-extract")
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            // Center darkroom-matted hero exhibition stage
            HStack(spacing: 12) {
                Button {
                    stepStrip(by: -1, total: visible.count)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 34, height: 54)
                        .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
                        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1) }
                }
                .buttonStyle(TactilePressButtonStyle(motionLevel: motionLevel))
                .disabled(visible.count <= 1)
                .accessibilityLabel("上一件作品")
                .accessibilityIdentifier("memories-strip-prev")

                Button {
                    AtelierSoundFeedback.play(.unfold, enabled: soundEnabled)
                    session.openDetail(id: current.id)
                } label: {
                    VStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(StudioPalette.canvas)
                            if let url = current.previewImageURL, let image = NSImage(contentsOf: url) {
                                Image(nsImage: image)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .padding(14)
                            } else {
                                thumbnailView(for: current)
                                    .padding(14)
                            }
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 16)
                                .strokeBorder(palette.goldLeaf.opacity(0.32), lineWidth: 1)
                                .allowsHitTesting(false)
                        }
                        .shadow(color: palette.shadow, radius: 16, x: 0, y: 8)
                        .hoverTilt3D(cornerRadius: 16, maxDegrees: 2.2, liftOffset: -2.0)

                        HStack(spacing: 10) {
                            Text(verbatim: current.entry.title)
                                .font(.headline)
                                .foregroundStyle(palette.ink)
                                .lineLimit(1)
                            Text("\(current.entry.pixelWidth) × \(current.entry.pixelHeight) 像素")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(palette.secondaryInk)
                            Spacer()
                            Text("点击相纸抽出至暗房展台")
                                .font(.caption2)
                                .foregroundStyle(palette.accent)
                        }
                        .padding(.horizontal, 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("memories-strip-hero")

                Button {
                    stepStrip(by: 1, total: visible.count)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 34, height: 54)
                        .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
                        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1) }
                }
                .buttonStyle(TactilePressButtonStyle(motionLevel: motionLevel))
                .disabled(visible.count <= 1)
                .accessibilityLabel("下一件作品")
                .accessibilityIdentifier("memories-strip-next")
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Bottom macOS Dock-style magnified thumbnail index strip
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(Array(visible.enumerated()), id: \.element.id) { idx, item in
                            let active = idx == safeIdx
                            let scale = dockScale(for: idx, activeIndex: safeIdx)
                            Button {
                                jumpStrip(to: idx)
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    thumbnailView(for: item)
                                        .frame(width: 64 * scale, height: 46 * scale)
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 7)
                                                .strokeBorder(active ? palette.goldLeaf : palette.subtleBorder, lineWidth: active ? 2 : 1)
                                        }
                                        .shadow(color: palette.shadow, radius: active ? 8 : 3, x: 0, y: 2)
                                    if session.isFavorite(item.id) {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 8))
                                            .foregroundStyle(palette.goldLeaf)
                                            .padding(3)
                                            .background(Color.black.opacity(0.55), in: Circle())
                                            .padding(3)
                                    }
                                }
                                .padding(.bottom, active ? 4 : 0)
                            }
                            .buttonStyle(.plain)
                            .id(item.id)
                            .onHover { hovering in
                                hoveredDockIndex = hovering ? idx : (hoveredDockIndex == idx ? nil : hoveredDockIndex)
                            }
                            .accessibilityLabel("\(item.entry.title)，第 \(idx + 1) 件")
                            .accessibilityIdentifier("memories-dock-item-\(idx)")
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                }
                .background(palette.paper.opacity(0.84), in: RoundedRectangle(cornerRadius: 14))
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(palette.border, lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
                .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: hoveredDockIndex)
                .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: stripIndex)
                .onChange(of: stripIndex) { _, newValue in
                    if visible.indices.contains(newValue) {
                        proxy.scrollTo(visible[newValue].id, anchor: .center)
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("memories-dock-strip")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("memories-gallery-strip-view")
    }

    private func dockScale(for index: Int, activeIndex: Int) -> CGFloat {
        guard motionLevel != .staticEyeCare else {
            return index == activeIndex ? 1.12 : 1.0
        }
        if let hovered = hoveredDockIndex {
            let dist = abs(index - hovered)
            if dist == 0 { return 1.24 }
            if dist == 1 { return 1.10 }
        }
        return index == activeIndex ? 1.14 : 0.96
    }

    private func stepStrip(by delta: Int, total: Int) {
        guard total > 0 else { return }
        let next = ((stripIndex + delta) % total + total) % total
        jumpStrip(to: next)
    }

    private func jumpStrip(to index: Int) {
        AtelierSoundFeedback.play(.chapterTick, enabled: soundEnabled)
        if motionLevel != .staticEyeCare {
            stripRibbonCompacted = true
            stripSettleTask?.cancel()
            stripSettleTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(240))
                guard !Task.isCancelled else { return }
                withAnimation(ShiguangbuMotion.tactileSnap(for: motionLevel)) {
                    stripRibbonCompacted = false
                }
            }
        }
        if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
            withAnimation(anim) { stripIndex = index }
        } else {
            stripIndex = index
        }
    }

    private func clampStripIndex() {
        stripIndex = min(stripIndex, max(0, session.visibleItems.count - 1))
    }

    private func batchSelectionBar(palette: WarmAlbumPalette) -> some View {
        let readyInputs = session.selectedMovieInputs
        return HStack(spacing: 10) {
            Text("已选 \(session.selectedMemories.count) 件作品")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.ink)
                .accessibilityIdentifier("memories-selection-count")
            Spacer()
            Button("生成回忆短片", systemImage: "film.stack") {
                onMakeMovieBatch(readyInputs)
                session.clearSelection()
            }
            .buttonStyle(.borderedProminent)
            .tint(palette.buttonTint)
            .disabled(readyInputs.isEmpty)
            .accessibilityIdentifier("memories-batch-make-movie")

            Button("送去剪辑", systemImage: "scissors") {
                onSendToEditorBatch(readyInputs)
                session.clearSelection()
            }
            .buttonStyle(.bordered)
            .disabled(readyInputs.isEmpty)
            .accessibilityIdentifier("memories-batch-send-to-video")

            Button("取消选择") {
                session.clearSelection()
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("memories-batch-clear")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 9)
        .background(palette.surfaceTint)
    }

    private var errorBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text(verbatim: session.errorMessage ?? String(localized: "有待重试的回忆更新。"))
                .lineLimit(2)
                .accessibilityIdentifier("memories-error-banner")
            Spacer()
            if session.hasPendingRetries {
                Button("重试更新索引") {
                    Task { _ = await session.retryPendingPublications() }
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("memories-retry-index")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.12))
    }

    // Layered 3D archival picture-frame empty state
    private func emptyState(palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [palette.artGlow.opacity(0.7), .clear], center: .center, startRadius: 6, endRadius: 72))
                    .frame(width: 140, height: 140)
                RoundedRectangle(cornerRadius: 12)
                    .fill(palette.surfaceTint)
                    .frame(width: 78, height: 60)
                    .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(palette.border, lineWidth: 1) }
                    .rotationEffect(.degrees(-10))
                    .offset(x: -18, y: 6)
                RoundedRectangle(cornerRadius: 12)
                    .fill(palette.paperElevated)
                    .frame(width: 82, height: 64)
                    .overlay {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 26))
                            .foregroundStyle(palette.accent)
                    }
                    .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(palette.goldLeaf.opacity(0.65), lineWidth: 1.2) }
                    .rotationEffect(.degrees(5))
                    .offset(x: 10, y: -4)
                    .shadow(color: palette.shadow, radius: 10, x: 0, y: 4)
            }
            .frame(height: 92)
            .accessibilityHidden(true)

            Text("还没有已保存的修图作品")
                .font(.title3.weight(.semibold))
                .foregroundStyle(palette.ink)
            Text("去修图开启第一页拾光。保存修图工程后，作品会按日归档、支持光影横卷与收藏星标，也可多选生成回忆短片或送去剪辑。")
                .font(.subheadline)
                .foregroundStyle(palette.secondaryInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            Button("去修图", action: onGoToEditor)
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .accessibilityIdentifier("memories-go-edit")
        }
        .padding(32)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(palette.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .shadow(color: palette.shadow, radius: 14, x: 0, y: 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func emptyFavoritesState(palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "star.circle")
                .font(.system(size: 36))
                .foregroundStyle(palette.goldLeaf)
            Text("还没有收藏的作品")
                .font(.headline)
                .foregroundStyle(palette.ink)
            Text("点击任意作品旁的星标即可加入本地典藏收藏夹。")
                .font(.caption)
                .foregroundStyle(palette.secondaryInk)
            Button("查看全部作品") {
                session.showFavoritesOnly = false
            }
            .buttonStyle(.borderedProminent)
            .tint(palette.buttonTint)
            .accessibilityIdentifier("memories-show-all-from-empty-fav")
        }
        .padding(28)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(palette.border, lineWidth: 1) }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func memoryRow(_ item: ResolvedPhotoMemory, index: Int, palette: WarmAlbumPalette) -> some View {
        let selected = session.isSelected(item.id)
        let favorite = session.isFavorite(item.id)
        return HStack(spacing: 12) {
            Button {
                session.toggleSelection(item.id)
            } label: {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(selected ? palette.accent : palette.secondaryInk.opacity(0.6))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(selected ? "取消选择 \(item.entry.title)" : "选择 \(item.entry.title)"))
            .accessibilityIdentifier("memory-select-\(index)")

            Button {
                AtelierSoundFeedback.play(.unfold, enabled: soundEnabled)
                session.openDetail(id: item.id)
            } label: {
                HStack(spacing: 14) {
                    thumbnailView(for: item)
                        .frame(width: largeText ? 112 : 92, height: largeText ? 84 : 68)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(palette.subtleBorder, lineWidth: 0.75)
                        }
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(verbatim: item.entry.title)
                                .font(.system(size: largeText ? 20 : 15, weight: .semibold))
                                .foregroundStyle(palette.ink)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if favorite {
                                Image(systemName: "star.fill")
                                    .font(.caption2)
                                    .foregroundStyle(palette.goldLeaf)
                                    .accessibilityHidden(true)
                            }
                            if lightBoxes?.contains(memoryID: item.id) == true {
                                Text("拾光盒")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(palette.accent)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .overlay {
                                        Capsule().strokeBorder(palette.accent.opacity(0.55), lineWidth: 0.75)
                                    }
                            }
                        }
                        Text("\(item.entry.pixelWidth) × \(item.entry.pixelHeight) 像素 · \(formattedTime(item.entry.savedAt))")
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .monospacedDigit()
                        if let notice = healthNotice(for: item.health) {
                            Label(notice, systemImage: "exclamationmark.circle")
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focused($focusedMemoryID, equals: item.id)
            .accessibilityLabel(Text("\(item.entry.title)，\(item.entry.pixelWidth) × \(item.entry.pixelHeight) 像素"))
            .accessibilityIdentifier("memory-card-\(index)")

            HStack(spacing: 8) {
                Button {
                    AtelierSoundFeedback.play(.bookmark, enabled: soundEnabled)
                    _ = session.toggleFavorite(item.id)
                } label: {
                    Image(systemName: favorite ? "star.fill" : "star")
                        .font(.system(size: 14))
                        .foregroundStyle(favorite ? palette.goldLeaf : palette.secondaryInk)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .help(favorite ? "取消收藏" : "收藏此作品")
                .accessibilityLabel(Text(favorite ? "取消收藏 \(item.entry.title)" : "收藏 \(item.entry.title)"))
                .accessibilityIdentifier("memory-favorite-\(index)")

                if lightBoxes != nil {
                    let linkedBox = lightBoxes?.lightBox(for: item.id)
                    Button {
                        openLightBoxComposer(for: item)
                    } label: {
                        Label(linkedBox != nil ? "编辑拾光盒" : "制成拾光盒", systemImage: linkedBox != nil ? "cube.fill" : "cube.transparent")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .tint(linkedBox != nil ? palette.accent : nil)
                    .controlSize(.small)
                    .accessibilityIdentifier("memory-make-lightbox-\(index)")
                }

                if item.canReopenProject {
                    Button("继续编辑") {
                        onContinueEditing(PhotoProjectReference(projectID: item.id, fileURL: item.projectURL))
                    }
                    .accessibilityIdentifier("memory-row-edit-\(index)")
                } else {
                    Button("重新检查") {
                        Task { await session.reload() }
                    }
                    .accessibilityIdentifier("memory-row-recheck-\(index)")
                }
            }
        }
        .padding(12)
        .background(
            selected ? palette.surfaceTint : (focusedMemoryID == item.id ? palette.paperElevated : palette.paper),
            in: RoundedRectangle(cornerRadius: 14)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(
                    selected || focusedMemoryID == item.id ? palette.accent : palette.border,
                    lineWidth: selected ? 1.5 : 1
                )
        }
        .shadow(color: palette.shadow, radius: 6, x: 0, y: 2)
    }

    // Physical-extraction Darkroom Exhibition Detail Stage
    private func extractedDetailStage(for item: ResolvedPhotoMemory, palette: WarmAlbumPalette) -> some View {
        let isFav = session.isFavorite(item.id)
        let activeList = session.activeDetailItems
        let position = (activeList.firstIndex(where: { $0.id == item.id }) ?? 0) + 1
        let linkedBox = lightBoxes?.lightBox(for: item.id)

        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button("返回回忆", systemImage: "chevron.left") {
                    AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                    session.closeDetail()
                }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("memories-back")

                Button("上一张") {
                    AtelierSoundFeedback.play(.chapterTick, enabled: soundEnabled)
                    session.selectAdjacentDetail(offset: -1)
                }
                .disabled(!session.canSelectAdjacentDetail(offset: -1))
                .accessibilityIdentifier("memories-prev")

                Button("下一张") {
                    AtelierSoundFeedback.play(.chapterTick, enabled: soundEnabled)
                    session.selectAdjacentDetail(offset: 1)
                }
                .disabled(!session.canSelectAdjacentDetail(offset: 1))
                .accessibilityIdentifier("memories-next")

                KineticNumberText(
                    String(format: "%02d / %02d", position, max(1, activeList.count)),
                    font: .caption.weight(.semibold),
                    color: palette.accent
                )
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(palette.surfaceTint, in: Capsule())
                .accessibilityIdentifier("memories-detail-counter")

                Spacer()

                if lightBoxes != nil {
                    Button {
                        openLightBoxComposer(for: item)
                    } label: {
                        Label(linkedBox != nil ? "编辑拾光盒" : "制成拾光盒", systemImage: linkedBox != nil ? "cube.fill" : "cube.transparent")
                    }
                    .tint(palette.accent)
                    .accessibilityIdentifier("memories-detail-make-lightbox")
                }

                Button {
                    AtelierSoundFeedback.play(.bookmark, enabled: soundEnabled)
                    _ = session.toggleFavorite(item.id)
                } label: {
                    Label(isFav ? "已收藏" : "收藏", systemImage: isFav ? "star.fill" : "star")
                }
                .tint(isFav ? palette.goldLeaf : palette.accent)
                .accessibilityIdentifier("memories-detail-favorite")

                Button("做短片", systemImage: "film.stack") {
                    if let media = item.movieMedia {
                        onMakeMovie(media, item.entry.title)
                    }
                }
                .disabled(item.movieMedia == nil)
                .accessibilityIdentifier("memories-make-movie")

                Button("送去剪辑", systemImage: "scissors") {
                    if let media = item.movieMedia { onSendToEditor(media, item.entry.title) }
                }
                .disabled(item.movieMedia == nil)
                .accessibilityIdentifier("memories-send-to-video")

                Button("继续编辑", systemImage: "slider.horizontal.3") {
                    onContinueEditing(PhotoProjectReference(projectID: item.id, fileURL: item.projectURL))
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .disabled(!item.canReopenProject)
                .accessibilityIdentifier("memories-continue-edit")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(palette.paper.opacity(0.92))

            Divider()

            VStack(spacing: 12) {
                // Darkroom neutral viewing mat framing the pure un-tinted photo preview
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(StudioPalette.canvas)
                    if let url = item.previewImageURL, let image = NSImage(contentsOf: url) {
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .padding(16)
                            .accessibilityLabel(Text("\(item.entry.title) 预览"))
                            .accessibilityIdentifier("memories-detail-image")
                    } else {
                        ContentUnavailableView {
                            Label("预览缩略图暂时不可读", systemImage: "exclamationmark.triangle")
                        } description: {
                            Text(healthNotice(for: item.health) ?? String(localized: "可重新打开原工程并再次保存以修复预览。"))
                        }
                        .foregroundStyle(.white)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(palette.goldLeaf.opacity(0.28), lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .shadow(color: Color.black.opacity(0.28), radius: 20, x: 0, y: 10)

                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(verbatim: item.entry.title)
                                .font(.headline)
                                .foregroundStyle(palette.ink)
                                .accessibilityIdentifier("memories-detail-title")
                            if let linkedBox {
                                Text("已制成主页拾光盒 · \(linkedBox.category)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(palette.accent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(palette.surfaceTint, in: Capsule())
                            }
                        }
                        Text("\(item.entry.pixelWidth) × \(item.entry.pixelHeight) 像素 · 保存于 \(formattedDateTime(item.entry.savedAt))")
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .monospacedDigit()
                            .accessibilityIdentifier("memories-detail-meta")
                        if let linkedBox, !linkedBox.story.isEmpty {
                            Text("“\(linkedBox.story)”")
                                .font(.caption)
                                .foregroundStyle(palette.ink.opacity(0.82))
                                .lineLimit(2)
                        }
                    }
                    Spacer()
                    if let linkedBox, let onOpenLightBoxInHome {
                        Button("去主页典藏端详 ↗") {
                            onOpenLightBoxInHome(linkedBox.id)
                        }
                        .buttonStyle(.bordered)
                        .tint(palette.accent)
                        .controlSize(.small)
                        .accessibilityIdentifier("memories-detail-open-in-home")
                    }
                    if let notice = healthNotice(for: item.health) {
                        Text(verbatim: notice)
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .accessibilityIdentifier("memories-detail-notice")
                    }
                }
                .padding(12)
                .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(palette.border, lineWidth: 1)
                }
            }
            .padding(18)
        }
        .background { ArchivalPaperBackdrop(surface: .gallery) }
    }

    @ViewBuilder
    private func thumbnailView(for item: ResolvedPhotoMemory) -> some View {
        if let url = item.previewThumbnailURL, let image = NSImage(contentsOf: url) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color.secondary.opacity(0.15)
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
        }
    }

    private func healthNotice(for health: PhotoMemoryEntryHealth) -> String? {
        switch health {
        case .ready:
            nil
        case .missingProject:
            String(localized: "原照片工程文件已丢失，其余回忆已保留；恢复文件后可点击「重新检查」。")
        case .unreadableProject:
            String(localized: "原照片工程暂无法读取（可能权限已撤回），请恢复权限后重试。")
        case .damagedPreview:
            String(localized: "预览缩略图已损坏，点击「继续编辑」重开工程并重新保存即可修复。")
        }
    }

    private func restoreListFocus() {
        guard session.selectedMemoryID == nil else { return }
        if let last = session.lastOpenedMemoryID, session.items.contains(where: { $0.id == last }) {
            focusedMemoryID = last
        } else {
            focusedMemoryID = session.items.first?.id
        }
    }

    // MARK: - Make LightBox Composer Sheet ("制成拾光盒")

    private func openLightBoxComposer(for item: ResolvedPhotoMemory) {
        AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
        if let existing = lightBoxes?.lightBox(for: item.id) {
            draftTitle = existing.title
            draftCategory = existing.category
            draftStory = existing.story
        } else {
            draftTitle = item.entry.title
            draftCategory = Self.presetCategories.first ?? "旅途拾光"
            draftStory = ""
        }
        composerMemory = item
    }

    private func makeLightBoxSheet(for item: ResolvedPhotoMemory, palette: WarmAlbumPalette) -> some View {
        let existing = lightBoxes?.lightBox(for: item.id)
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("SHIGUANGBU · ARCHIVE LIGHTBOX")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(palette.accent)
                    Text(existing != nil ? "编辑典藏拾光盒" : "将这帧作品回忆制成拾光盒")
                        .font(.system(size: 20, weight: .semibold, design: .serif))
                        .foregroundStyle(palette.ink)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("lightbox-composer-heading")
                }
                Spacer()
                Button("取消") { composerMemory = nil }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("lightbox-composer-cancel")
            }

            Rectangle().fill(palette.ink.opacity(0.65)).frame(height: 1)

            HStack(alignment: .top, spacing: 18) {
                // Neutral darkroom preview showing how the photo frames inside the LightBox cover
                VStack(alignment: .leading, spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(StudioPalette.canvas)
                        if let url = item.previewImageURL ?? item.previewThumbnailURL,
                           let image = NSImage(contentsOf: url) {
                            Image(nsImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .padding(10)
                        } else {
                            Image(systemName: "photo")
                                .font(.title)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 210, height: 158)
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(palette.goldLeaf.opacity(0.55), lineWidth: 1)
                    }

                    Text("将同步呈现在主页 3D 典藏波浪封面、抽出档案介绍页与 360° 六层结构中。")
                        .font(.caption2)
                        .foregroundStyle(palette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: 210, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("拾光盒标题")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.secondaryInk)
                        TextField("给这件拾光盒起一个温柔的名字…", text: $draftTitle)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("lightbox-composer-title")
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text("典藏分类")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.secondaryInk)
                        HStack(spacing: 5) {
                            ForEach(Self.presetCategories, id: \.self) { preset in
                                let active = draftCategory == preset
                                Button(preset) { draftCategory = preset }
                                    .buttonStyle(.plain)
                                    .font(.caption2.weight(active ? .semibold : .regular))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .foregroundStyle(active ? palette.navigationInk : palette.ink)
                                    .background(active ? palette.navigationSelection : palette.surfaceTint, in: Capsule())
                            }
                        }
                        TextField("或输入自定义分类标签", text: $draftCategory)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("lightbox-composer-category")
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("图片文字说明（印刻在档案介绍页与背板手记）")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.secondaryInk)
                        TextEditor(text: $draftStory)
                            .font(.subheadline)
                            .frame(height: 92)
                            .padding(5)
                            .background(palette.paperElevated, in: RoundedRectangle(cornerRadius: 6))
                            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(palette.border, lineWidth: 0.8) }
                            .accessibilityIdentifier("lightbox-composer-story")
                    }
                }
                .frame(maxWidth: .infinity)
            }

            HStack(spacing: 10) {
                if let existing, let onOpenLightBoxInHome {
                    Button("直接去主页端详 ↗") {
                        composerMemory = nil
                        onOpenLightBoxInHome(existing.id)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("lightbox-composer-open-existing")
                }

                Spacer()

                Button("保存至主页典藏") {
                    saveComposedLightBox(for: item, openInHomeAfter: false)
                }
                .buttonStyle(.bordered)
                .disabled(draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("lightbox-composer-save")

                if onOpenLightBoxInHome != nil {
                    Button("保存并去主页典藏端详 ↗") {
                        saveComposedLightBox(for: item, openInHomeAfter: true)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.buttonTint)
                    .disabled(draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("lightbox-composer-save-and-open")
                }
            }
        }
        .padding(22)
        .frame(width: 590)
        .background { ArchivalPaperBackdrop(surface: .gallery) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lightbox-composer-sheet")
    }

    private func saveComposedLightBox(for item: ResolvedPhotoMemory, openInHomeAfter: Bool) {
        guard let lightBoxes else { return }
        let title = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let category = draftCategory.trimmingCharacters(in: .whitespacesAndNewlines)
        let story = draftStory.trimmingCharacters(in: .whitespacesAndNewlines)
        let subtitle = "\(item.entry.pixelWidth) × \(item.entry.pixelHeight) px · \(formattedDateTime(item.entry.savedAt))"
        AtelierSoundFeedback.play(.confirm, enabled: soundEnabled)
        Task {
            if let saved = await lightBoxes.saveLightBox(
                for: item,
                title: title.isEmpty ? item.entry.title : title,
                subtitle: subtitle,
                category: category.isEmpty ? "回忆拾光" : category,
                story: story
            ) {
                composerMemory = nil
                if openInHomeAfter {
                    onOpenLightBoxInHome?(saved.id)
                }
            }
        }
    }

    private func formattedTime(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .standard)
    }

    private func formattedDateTime(_ date: Date) -> String {
        date.formatted(date: .numeric, time: .standard)
    }
}
