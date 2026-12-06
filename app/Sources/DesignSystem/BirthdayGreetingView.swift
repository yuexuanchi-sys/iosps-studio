import AppKit
import Foundation
import GiftKit
import SwiftUI

/// V2 "拾光簿 · 光学典藏馆" Home Screen.
/// Hosts the full-bleed offline 3D Optical Archive Wave (`stageBackdrop` slot) beneath a frameless
/// Swiss editorial HUD, Reference-Screenshot-style Archive Introduction view for both core modules
/// and user-created Memory LightBoxes, inline Archive LightBox Search, unified 360° 6-Layer Linked
/// Disassembly, Homepage Music Switcher + on-demand QQ Music entry, and refined Candle Wish Ritual.
@MainActor
public struct BirthdayGreetingView: View {
    public enum HallMode: String, Equatable, Sendable {
        case hall
        case box3D
    }

    private enum ArchiveDetailTab: Int, CaseIterable, Identifiable {
        case story = 0
        case media = 1
        case log = 2

        var id: Int { rawValue }
        var code: String { String(format: "0%d", rawValue + 1) }
        var title: String {
            switch self {
            case .story: "拾光说明"
            case .media: "影像档案"
            case .log: "典藏记录"
            }
        }
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.iospsInterfaceScale) private var interfaceScale
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.shiguangbuMotionLevel) private var envMotionLevel
    @Environment(\.shiguangbuSoundFeedbackEnabled) private var soundEnabled
    @FocusState private var eggFocused: Bool
    @AccessibilityFocusState private var accessibleEggFocused: Bool
    @AccessibilityFocusState private var accessibleTitleFocused: Bool

    private let enlargedText: Bool
    private let wishes: String?
    private let birthday: LocalDay?
    private let metrics: GiftMetrics?
    private let configurationFailed: Bool
    private let onEasterEgg: (() -> Void)?
    private let openAccessibleEgg: (() -> Void)?
    private let replayCelebration: (() -> Void)?
    private let onEnterFullscreenCelebration: (() -> Void)?
    private let onOpenWishNotes: (() -> Void)?
    private let wishNoteCount: Int
    private let enableCandleInteraction: Bool
    private let reduceMotionOverride: Bool?
    private let audio: BirthdayAudioStatus?
    private let onToggleAudio: (() -> Void)?
    private let onReplayAudio: (() -> Void)?
    private let homeMusicAutoplay: Binding<Bool>?
    private let onSelectDestination: ((HomeDestination) -> Void)?
    private let eggFocusRequest: Int
    private let titleFocusRequest: Int
    private let enableIntroCurtain: Bool
    private let open3DBoxRequest: Int

    // V2 Optical Archive & Memory LightBox extensions
    private let archiveCatalog: [ArchiveLightBoxItem]
    private let activeArchiveItemID: Binding<String>?
    private let isArchiveExtracted: Binding<Bool>?
    private let stageBackdrop: AnyView?
    private let stageUsesLive3D: Bool
    private let musicTracks: [HomeMusicTrackOption]
    private let activeMusicTrackID: String
    private let isQQMusicConnected: Bool
    private let onSelectMusicTrack: ((String) -> Void)?
    private let onImportLocalMusic: (() -> Void)?
    private let onRemoveImportedMusic: ((String) -> Void)?
    private let onOpenQQMusic: (() -> Void)?
    private let onSwitchBackToLocalMusic: (() -> Void)?
    private let onQuickSaveCandleWish: ((String) -> Void)?
    private let onOpenMemoryInEditor: ((String) -> Void)?
    private let onSendMemoryToMovie: ((String) -> Void)?
    private let onSendMemoryToVideo: ((String) -> Void)?
    private let onEditMemoryLightBox: ((String, String, String, String) -> Void)?
    private let onToggleFavoriteLightBox: ((String) -> Void)?
    private let onDeleteMemoryLightBox: ((String) -> Void)?
    private let onStageSelectItem: ((String) -> Void)?
    private let onStageNavigate: ((String, Int) -> Void)?
    private let onStageModeChange: ((String) -> Void)?
    private let onStageBoxCommand: ((BoxStageCommand) -> Void)?
    private let boxTelemetry: (yaw: Int, zoom: Int)?
    private let boxPickedLayerRequest: (layer: KeepsakeBox3DState.LayerKind, token: Int)?

    @State private var candlesLit = true
    @State private var candleWishCount = 0
    @State private var candleSmokePhase: CGFloat = 0
    @State private var candleWishDraft = ""
    @State private var candleWishSaved = false
    @State private var hallMode: HallMode = .hall
    @State private var box3DState = KeepsakeBox3DState()
    @State private var localActiveItemID: String = "module-birthday"
    @State private var localExtracted: Bool = false
    @State private var showsIntroCurtain = false
    @State private var introCompletedOnce = false
    @State private var introProgress: Double = 0
    @State private var showsArchiveSearch = false
    @State private var archiveSearchQuery = ""
    @State private var showsMusicPopover = false
    @State private var activeDetailTab: ArchiveDetailTab = .story
    @State private var isEditingStory = false
    @State private var editTitleDraft = ""
    @State private var editCategoryDraft = ""
    @State private var editStoryDraft = ""

    public init(
        enlargedText: Bool = false,
        wishes: String? = nil,
        birthday: LocalDay? = nil,
        metrics: GiftMetrics? = nil,
        configurationFailed: Bool = false,
        onEasterEgg: (() -> Void)? = nil,
        openAccessibleEgg: (() -> Void)? = nil,
        replayCelebration: (() -> Void)? = nil,
        onEnterFullscreenCelebration: (() -> Void)? = nil,
        onOpenWishNotes: (() -> Void)? = nil,
        wishNoteCount: Int = 0,
        enableCandleInteraction: Bool = false,
        reduceMotionOverride: Bool? = nil,
        audio: BirthdayAudioStatus? = nil,
        onToggleAudio: (() -> Void)? = nil,
        onReplayAudio: (() -> Void)? = nil,
        homeMusicAutoplay: Binding<Bool>? = nil,
        onSelectDestination: ((HomeDestination) -> Void)? = nil,
        eggFocusRequest: Int = 0,
        titleFocusRequest: Int = 0,
        enableIntroCurtain: Bool = false,
        open3DBoxRequest: Int = 0,
        archiveCatalog: [ArchiveLightBoxItem] = [],
        activeArchiveItemID: Binding<String>? = nil,
        isArchiveExtracted: Binding<Bool>? = nil,
        stageBackdrop: AnyView? = nil,
        stageUsesLive3D: Bool = false,
        musicTracks: [HomeMusicTrackOption] = [],
        activeMusicTrackID: String = "",
        isQQMusicConnected: Bool = false,
        onSelectMusicTrack: ((String) -> Void)? = nil,
        onImportLocalMusic: (() -> Void)? = nil,
        onRemoveImportedMusic: ((String) -> Void)? = nil,
        onOpenQQMusic: (() -> Void)? = nil,
        onSwitchBackToLocalMusic: (() -> Void)? = nil,
        onQuickSaveCandleWish: ((String) -> Void)? = nil,
        onOpenMemoryInEditor: ((String) -> Void)? = nil,
        onSendMemoryToMovie: ((String) -> Void)? = nil,
        onSendMemoryToVideo: ((String) -> Void)? = nil,
        onEditMemoryLightBox: ((String, String, String, String) -> Void)? = nil,
        onToggleFavoriteLightBox: ((String) -> Void)? = nil,
        onDeleteMemoryLightBox: ((String) -> Void)? = nil,
        onStageSelectItem: ((String) -> Void)? = nil,
        onStageNavigate: ((String, Int) -> Void)? = nil,
        onStageModeChange: ((String) -> Void)? = nil,
        onStageBoxCommand: ((BoxStageCommand) -> Void)? = nil,
        boxTelemetry: (yaw: Int, zoom: Int)? = nil,
        boxPickedLayerRequest: (layer: KeepsakeBox3DState.LayerKind, token: Int)? = nil
    ) {
        self.enlargedText = enlargedText
        self.wishes = wishes
        self.birthday = birthday
        self.metrics = metrics
        self.configurationFailed = configurationFailed
        self.onEasterEgg = onEasterEgg
        self.openAccessibleEgg = openAccessibleEgg
        self.replayCelebration = replayCelebration
        self.onEnterFullscreenCelebration = onEnterFullscreenCelebration
        self.onOpenWishNotes = onOpenWishNotes
        self.wishNoteCount = wishNoteCount
        self.enableCandleInteraction = enableCandleInteraction
        self.reduceMotionOverride = reduceMotionOverride
        self.audio = audio
        self.onToggleAudio = onToggleAudio
        self.onReplayAudio = onReplayAudio
        self.homeMusicAutoplay = homeMusicAutoplay
        self.onSelectDestination = onSelectDestination
        self.eggFocusRequest = eggFocusRequest
        self.titleFocusRequest = titleFocusRequest
        self.enableIntroCurtain = enableIntroCurtain
        self.open3DBoxRequest = open3DBoxRequest
        self.archiveCatalog = archiveCatalog
        self.activeArchiveItemID = activeArchiveItemID
        self.isArchiveExtracted = isArchiveExtracted
        self.stageBackdrop = stageBackdrop
        self.stageUsesLive3D = stageUsesLive3D
        self.musicTracks = musicTracks
        self.activeMusicTrackID = activeMusicTrackID
        self.isQQMusicConnected = isQQMusicConnected
        self.onSelectMusicTrack = onSelectMusicTrack
        self.onImportLocalMusic = onImportLocalMusic
        self.onRemoveImportedMusic = onRemoveImportedMusic
        self.onOpenQQMusic = onOpenQQMusic
        self.onSwitchBackToLocalMusic = onSwitchBackToLocalMusic
        self.onQuickSaveCandleWish = onQuickSaveCandleWish
        self.onOpenMemoryInEditor = onOpenMemoryInEditor
        self.onSendMemoryToMovie = onSendMemoryToMovie
        self.onSendMemoryToVideo = onSendMemoryToVideo
        self.onEditMemoryLightBox = onEditMemoryLightBox
        self.onToggleFavoriteLightBox = onToggleFavoriteLightBox
        self.onDeleteMemoryLightBox = onDeleteMemoryLightBox
        self.onStageSelectItem = onStageSelectItem
        self.onStageNavigate = onStageNavigate
        self.onStageModeChange = onStageModeChange
        self.onStageBoxCommand = onStageBoxCommand
        self.boxTelemetry = boxTelemetry
        self.boxPickedLayerRequest = boxPickedLayerRequest
    }

    private var prefersReducedMotion: Bool {
        if let override = reduceMotionOverride, override { return true }
        if systemReduceMotion { return true }
        return envMotionLevel == .staticEyeCare
    }

    private var effectiveMotion: MotionLevel {
        ShiguangbuMotion.effectiveLevel(preference: envMotionLevel, reduceMotion: prefersReducedMotion)
    }

    private var isInteractiveAppHall: Bool {
        onSelectDestination != nil && !enlargedText
    }

    private var effectiveCatalog: [ArchiveLightBoxItem] {
        archiveCatalog.isEmpty ? ArchiveLightBoxItem.defaultCoreModules(wishes: wishes) : archiveCatalog
    }

    private var currentItemID: String {
        get { activeArchiveItemID?.wrappedValue ?? localActiveItemID }
    }

    private func setCurrentItemID(_ id: String) {
        localActiveItemID = id
        activeArchiveItemID?.wrappedValue = id
        onStageSelectItem?(id)
    }

    private var extracted: Bool {
        isArchiveExtracted?.wrappedValue ?? localExtracted
    }

    private func setExtracted(_ next: Bool) {
        isEditingStory = false
        localExtracted = next
        isArchiveExtracted?.wrappedValue = next
    }

    private var activeIndex: Int {
        effectiveCatalog.firstIndex(where: { $0.id == currentItemID }) ?? 0
    }

    private var activeItem: ArchiveLightBoxItem {
        effectiveCatalog[min(activeIndex, max(0, effectiveCatalog.count - 1))]
    }

    private var customMemoryBoxCount: Int {
        effectiveCatalog.filter { $0.kind == .memory }.count
    }

    private var counterLabel: String {
        let cur = String(format: "%02d", activeIndex + 1)
        let tot = String(format: "%02d", effectiveCatalog.count)
        return "\(cur) / \(tot)"
    }

    private var resolvedWishesString: String {
        if let wishes, !wishes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return wishes
        }
        return "愿新的一岁，有好天气，也有值得珍藏的小日子。"
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        GeometryReader { geo in
            let isCompact = geo.size.width < 820 || interfaceScale >= 1.2
            ZStack {
                // Full-bleed Stage Backdrop (live WebGL2 OpticalStageWebView OR crisp pure-SwiftUI architectural static frame)
                if let stageBackdrop, isInteractiveAppHall, stageUsesLive3D, !prefersReducedMotion {
                    stageBackdrop
                        .ignoresSafeArea()
                } else {
                    ArchitecturalStaticStageBackdrop(
                        activeItem: activeItem,
                        isExtracted: isInteractiveAppHall && hallMode == .hall && extracted
                    )
                    .ignoresSafeArea()
                }

                if !isInteractiveAppHall {
                    // Snapshot & enlarged-text commemorative print layout (BirthdaySmokeSnapshot)
                    snapshotCommemorativeView(palette: palette, size: geo.size)
                } else if showsIntroCurtain {
                    introCurtainView(palette: palette)
                        .transition(.opacity)
                } else if hallMode == .box3D {
                    KeepsakeBox3DView(
                        state: $box3DState,
                        activeItem: activeItem,
                        wishes: resolvedWishesString,
                        birthday: birthday,
                        metrics: metrics,
                        audio: audio,
                        usesLiveWebGLStage: stageUsesLive3D && !prefersReducedMotion,
                        liveYawDegrees: boxTelemetry?.yaw,
                        liveZoomPercent: boxTelemetry?.zoom,
                        onStageCommand: onStageBoxCommand,
                        onLayerAction: handle3DLayerAction,
                        onClose: { setHallMode(.hall) }
                    )
                    .transition(prefersReducedMotion ? .identity : .opacity)
                } else if extracted {
                    archiveIntroOverlay(palette: palette, isCompact: isCompact)
                        .transition(prefersReducedMotion ? .identity : .opacity.combined(with: .move(edge: .trailing)))
                } else {
                    archiveHallOverviewHUD(palette: palette, isCompact: isCompact)
                        .transition(.opacity)
                }

                // Inline Archive LightBox Search Overlay (triggered from top-right "检索拾光盒")
                if showsArchiveSearch && isInteractiveAppHall {
                    archiveSearchOverlay(palette: palette)
                        .transition(prefersReducedMotion ? .identity : .opacity)
                        .zIndex(20)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .animation(ShiguangbuMotion.ceremonialUnfold(for: effectiveMotion), value: hallMode)
            .animation(ShiguangbuMotion.cardExtract(for: effectiveMotion), value: extracted)
            .animation(ShiguangbuMotion.tactileSnap(for: effectiveMotion), value: showsArchiveSearch)
        }
        .frame(minWidth: 360, minHeight: 240)
        .onAppear {
            if isInteractiveAppHall && enableIntroCurtain && !introCompletedOnce && !prefersReducedMotion {
                playIntroCurtain()
            } else {
                introCompletedOnce = true
                showsIntroCurtain = false
            }
        }
        .onChange(of: eggFocusRequest) {
            eggFocused = true
            accessibleEggFocused = true
        }
        .onChange(of: titleFocusRequest) { accessibleTitleFocused = true }
        .onChange(of: open3DBoxRequest) { _, newValue in
            guard newValue > 0 else { return }
            skipIntroImmediately()
            setHallMode(.box3D)
        }
        .onChange(of: boxPickedLayerRequest?.token) { _, _ in
            guard let picked = boxPickedLayerRequest?.layer else { return }
            if !box3DState.isExploded { box3DState.setExploded(true) }
            box3DState.selectedLayer = picked
        }
        .onKeyPress(.leftArrow) {
            guard isInteractiveAppHall, hallMode == .hall, !extracted, !showsIntroCurtain, !showsArchiveSearch else { return .ignored }
            stepActiveItem(by: -1)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            guard isInteractiveAppHall, hallMode == .hall, !extracted, !showsIntroCurtain, !showsArchiveSearch else { return .ignored }
            stepActiveItem(by: 1)
            return .handled
        }
        .onKeyPress(.escape) {
            if showsArchiveSearch {
                showsArchiveSearch = false
                return .handled
            }
            if hallMode == .box3D {
                setHallMode(.hall)
                return .handled
            }
            if extracted {
                setExtracted(false)
                return .handled
            }
            return .ignored
        }
    }

    // MARK: - 1. Archive Hall Overview HUD (Frameless Swiss Editorial Layer over 3D Wave)

    private func archiveHallOverviewHUD(palette: WarmAlbumPalette, isCompact: Bool) -> some View {
        VStack(spacing: 0) {
            // TOP ROW: Left Editorial Lockup + Secret Heart | Right Archive Search & Count
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(palette.accent)
                            .frame(width: 20, height: 1)
                            .accessibilityHidden(true)
                        Text("SHIGUANGBU · 光学典藏")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .tracking(1.6)
                            .foregroundStyle(palette.secondaryInk)
                        secretHeartControl(palette: palette)
                    }

                    Text("生日快乐")
                        .font(.system(size: isCompact ? 26 : 34, weight: .regular, design: .serif))
                        .foregroundStyle(palette.ink)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($accessibleTitleFocused)
                        .accessibilityIdentifier("birthday-title")

                    if !milestoneCoordinateLine.isEmpty {
                        Text(verbatim: milestoneCoordinateLine)
                            .font(.system(size: isCompact ? 10 : 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.secondaryInk)
                            .lineLimit(1)
                            .accessibilityIdentifier("birthday-milestones")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(palette.backgroundBase.opacity(0.62), in: RoundedRectangle(cornerRadius: 8))

                Spacer(minLength: 8)

                // Top-right hairline archive tools (matching RhineLabUI top-right ARCHIVE INDEX / SAVED)
                HStack(spacing: 10) {
                    Button {
                        AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                        showsArchiveSearch = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 11, weight: .medium))
                            Text("检索拾光盒")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(palette.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(palette.paper.opacity(0.76), in: RoundedRectangle(cornerRadius: 5))
                        .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(palette.subtleBorder, lineWidth: 0.75) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home-archive-search-toggle")

                    if !isCompact {
                        Text("+ 典藏 \(String(format: "%02d", effectiveCatalog.count))")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.secondaryInk)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(palette.paper.opacity(0.62), in: RoundedRectangle(cornerRadius: 5))
                            .accessibilityIdentifier("home-archive-total-badge")
                    }

                    if !prefersReducedMotion {
                        Button {
                            playIntroCurtain()
                        } label: {
                            Image(systemName: "sun.horizon")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(palette.secondaryInk)
                                .frame(width: 26, height: 24)
                                .background(palette.paper.opacity(0.72), in: RoundedRectangle(cornerRadius: 5))
                                .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(palette.subtleBorder, lineWidth: 0.75) }
                        }
                        .buttonStyle(.plain)
                        .help("重播「启封光影」序幕")
                        .accessibilityLabel("重播启封序幕")
                        .accessibilityIdentifier("home-intro-replay")
                    }
                }
            }
            .padding(.horizontal, isCompact ? 14 : 24)
            .padding(.top, isCompact ? 8 : 12)

            Spacer(minLength: 6)

            // MIDDLE ROW: Left transparent over 3D Wave (mouse drags pass straight to WebGL!) | Right Frameless Editorial Focus
            HStack(alignment: .center, spacing: 12) {
                Spacer(minLength: isCompact ? 220 : 380)

                VStack(alignment: .leading, spacing: isCompact ? 7 : 10) {
                    HStack(spacing: 7) {
                        Text(verbatim: "\(activeItem.code)  ·  \(activeItem.category)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .tracking(1.3)
                            .foregroundStyle(palette.accent)
                        if activeItem.kind == .memory {
                            Text("回忆拾光盒")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(palette.navigationInk)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(palette.accent, in: Capsule())
                        }
                    }

                    Text(verbatim: activeItem.title)
                        .font(.system(size: isCompact ? 20 : 25, weight: .regular, design: .serif))
                        .foregroundStyle(palette.ink)
                        .lineLimit(1)
                        .accessibilityIdentifier("home-active-item-title")

                    Text(verbatim: activeItem.kind == .memory ? activeItem.story : resolvedWishesString)
                        .font(.system(size: isCompact ? 12 : 13, weight: .regular, design: .serif))
                        .foregroundStyle(palette.ink.opacity(0.84))
                        .lineSpacing(4)
                        .lineLimit(isCompact ? 2 : 3)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("birthday-wishes")

                    if configurationFailed {
                        Text("未能读取本地专属清单，已自动展示默认祝福。")
                            .font(.caption2)
                            .foregroundStyle(palette.vermilion)
                    }

                    // Hairline primary actions
                    HStack(spacing: 12) {
                        Button {
                            AtelierSoundFeedback.play(.cardExtract, enabled: soundEnabled)
                            activeDetailTab = .story
                            setExtracted(true)
                        } label: {
                            HStack(spacing: 4) {
                                Text("抽出端详")
                                    .font(.system(size: 12.5, weight: .semibold))
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 10.5, weight: .semibold))
                            }
                            .foregroundStyle(palette.accent)
                            .padding(.bottom, 3)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(palette.accent).frame(height: 1.2)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("home-extract-archive")

                        Button {
                            AtelierSoundFeedback.play(.boxUnfold, enabled: soundEnabled)
                            setHallMode(.box3D)
                        } label: {
                            HStack(spacing: 4) {
                                Text("360° 拆解拾光盒")
                                    .font(.system(size: 12.5, weight: .medium))
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 10.5, weight: .medium))
                            }
                            .foregroundStyle(palette.ink)
                            .padding(.bottom, 3)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(palette.ink.opacity(0.5)).frame(height: 0.9)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("home-open-3d-box")
                    }
                    .padding(.top, 2)

                    // Elevated Candle Wish Ritual Banner (appears gracefully when user clicks "吹烛许愿")
                    if !candlesLit {
                        candleRitualInlineBanner(palette: palette)
                            .transition(prefersReducedMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
                    }

                    Text("拖动阵列可按列/按行自由切换 · 滚轮翻阅 · 轻点卡片抽出")
                        .font(.system(size: 10))
                        .foregroundStyle(palette.secondaryInk)
                }
                .padding(isCompact ? 12 : 16)
                .frame(maxWidth: isCompact ? 310 : 350, alignment: .leading)
                .background(palette.backgroundBase.opacity(0.76), in: RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(palette.subtleBorder, lineWidth: 0.7)
                }
            }
            .padding(.horizontal, isCompact ? 14 : 24)

            Spacer(minLength: 6)

            // BOTTOM ARCHITECTURAL ORDER BAR
            bottomArchitecturalFooter(palette: palette, isCompact: isCompact)
        }
    }

    // MARK: - 2. Extracted Archive Intro Page (Faithfully Echoing Reference Screenshot!)

    private func archiveIntroOverlay(palette: WarmAlbumPalette, isCompact: Bool) -> some View {
        HStack(spacing: 0) {
            // LEFT 52%: Transparent over the angled extracted 3D LightBox + bokeh blurred background!
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                    setExtracted(false)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.left")
                            .font(.caption.weight(.semibold))
                        Text("返回典藏总览")
                            .font(.subheadline.weight(.medium))
                        Text("ESC")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1.5)
                            .overlay {
                                RoundedRectangle(cornerRadius: 3)
                                    .strokeBorder(palette.border, lineWidth: 0.7)
                            }
                    }
                    .foregroundStyle(palette.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(palette.backgroundBase.opacity(0.72), in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home-archive-overview-back")

                Spacer()

                // Bottom-left architectural specimen callout (matching screenshot NO.003 / DRAG TO INSPECT / 360°)
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: activeItem.code)
                        .font(.system(size: isCompact ? 24 : 30, weight: .regular, design: .monospaced))
                        .foregroundStyle(palette.ink)
                    Text("SHIGUANGBU ARCHIVE")
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .tracking(1.6)
                        .foregroundStyle(palette.secondaryInk)

                    HStack(spacing: 6) {
                        Text("拖拽旋转端详")
                            .font(.system(size: 10.5, weight: .medium))
                        Image(systemName: "arrow.left.and.right")
                            .font(.system(size: 9.5))
                    }
                    .foregroundStyle(palette.secondaryInk)
                    .padding(.top, 6)

                    Button {
                        AtelierSoundFeedback.play(.boxUnfold, enabled: soundEnabled)
                        setHallMode(.box3D)
                    } label: {
                        HStack(spacing: 6) {
                            Text("360° 检视拾光盒")
                                .font(.system(size: 12.5, weight: .semibold))
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(palette.ink)
                        .padding(.bottom, 3)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(palette.ink).frame(height: 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                    .accessibilityIdentifier("home-open-3d-box")
                }
                .padding(12)
                .background(palette.backgroundBase.opacity(0.68), in: RoundedRectangle(cornerRadius: 6))
            }
            .padding(isCompact ? 16 : 26)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            // RIGHT 48%: Swiss Editorial Archive Introduction Sheet (matching reference screenshot!)
            VStack(alignment: .leading, spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        // Top eyebrow pair
                        HStack {
                            Text("BOX \(activeItem.code)")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .tracking(1.4)
                                .foregroundStyle(palette.accent)
                            Spacer()
                            Text("光影典藏档案")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .tracking(1.2)
                                .foregroundStyle(palette.secondaryInk)
                        }

                        // Headline & subtitle
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: activeItem.title)
                                .font(.system(size: isCompact ? 24 : 30, weight: .semibold, design: .serif))
                                .foregroundStyle(palette.ink)
                                .accessibilityIdentifier("archive-intro-title")
                            Text(verbatim: activeItem.subtitle)
                                .font(.subheadline)
                                .foregroundStyle(palette.secondaryInk)
                        }

                        // Crisp 1px architectural divider rule
                        Rectangle()
                            .fill(palette.ink.opacity(0.75))
                            .frame(height: 1.2)

                        // 2x2 Structured Metadata Grid (matching screenshot DEPARTMENT / COLLECTION / RELATED / STATUS)
                        VStack(spacing: 12) {
                            HStack(alignment: .top, spacing: 16) {
                                metadataCell(label: "CATEGORY / 分类", value: activeItem.category, palette: palette)
                                metadataCell(label: "COLLECTION / 典藏合集", value: activeItem.collectionName, palette: palette)
                            }
                            HStack(alignment: .top, spacing: 16) {
                                metadataCell(
                                    label: activeItem.resolutionLabel != nil ? "SPEC / 影像规格" : "ARCHIVE / 档案标识",
                                    value: activeItem.resolutionLabel ?? activeItem.dateLabel,
                                    palette: palette
                                )
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("STATUS / 状态")
                                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                        .foregroundStyle(palette.secondaryInk)
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(palette.accent)
                                            .frame(width: 6, height: 6)
                                        Text(activeItem.kind == .memory ? "已封存 · 可端详编辑" : "已归档 · 可直达")
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(palette.ink)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }

                        // 3 Underlined Editorial Sub-Tabs (matching 01 概述 / 02 研究记录 / 03 访问日志)
                        HStack(spacing: 18) {
                            ForEach(ArchiveDetailTab.allCases) { tab in
                                let selected = activeDetailTab == tab
                                Button {
                                    AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                                    activeDetailTab = tab
                                    isEditingStory = false
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(verbatim: tab.code)
                                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(selected ? palette.accent : palette.secondaryInk)
                                        Text(verbatim: tab.title)
                                            .font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                                            .foregroundStyle(selected ? palette.ink : palette.secondaryInk)
                                    }
                                    .padding(.bottom, 6)
                                    .overlay(alignment: .bottom) {
                                        if selected {
                                            Rectangle().fill(palette.ink).frame(height: 1.5)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("archive-intro-tab-\(tab.rawValue)")
                            }
                            Spacer()
                        }
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(palette.subtleBorder).frame(height: 0.75)
                        }

                        // Sub-Tab Content
                        archiveDetailTabBody(palette: palette)
                    }
                    .padding(isCompact ? 18 : 26)
                }

                // Bottom Action Bar (matching reference screenshot's bold dark CTA bar + secondary action)
                VStack(spacing: 10) {
                    Rectangle().fill(palette.subtleBorder).frame(height: 0.75)
                    HStack(spacing: 10) {
                        if activeItem.kind == .memory {
                            Button {
                                AtelierSoundFeedback.play(.bookmark, enabled: soundEnabled)
                                onToggleFavoriteLightBox?(activeItem.id)
                            } label: {
                                HStack {
                                    Text(activeItem.isFavorite ? "★  SAVED LIGHTBOX" : "+  SAVE LIGHTBOX")
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    Spacer()
                                    Text(activeItem.isFavorite ? "已藏典藏" : "收藏典藏")
                                        .font(.caption.weight(.semibold))
                                }
                                .foregroundStyle(palette.navigationInk)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(palette.navigationSelection, in: RoundedRectangle(cornerRadius: 4))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("archive-intro-favorite")

                            if let memoryID = activeItem.memoryIDString {
                                Button("去修图 ↗") {
                                    onOpenMemoryInEditor?(memoryID)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.regular)
                                .accessibilityIdentifier("archive-intro-edit-photo")
                            }
                        } else {
                            Button {
                                AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                                if let dest = activeItem.destination {
                                    setExtracted(false)
                                    onSelectDestination?(dest)
                                } else {
                                    setHallMode(.box3D)
                                }
                            } label: {
                                HStack {
                                    Text("OPEN MODULE")
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    Spacer()
                                    Text(activeItem.destination != nil ? "进入\(activeItem.title) →" : "360° 拆解拾光盒 →")
                                        .font(.caption.weight(.semibold))
                                }
                                .foregroundStyle(palette.navigationInk)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(palette.navigationSelection, in: RoundedRectangle(cornerRadius: 4))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("archive-intro-primary-cta")
                        }
                    }
                    .padding(.horizontal, isCompact ? 18 : 26)
                    .padding(.bottom, 16)
                }
            }
            .frame(width: isCompact ? 350 : 440)
            .background(palette.paper.opacity(0.92))
            .overlay(alignment: .leading) {
                Rectangle().fill(palette.subtleBorder).frame(width: 0.75)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("archive-intro-overlay")
    }

    @ViewBuilder
    private func archiveDetailTabBody(palette: WarmAlbumPalette) -> some View {
        switch activeDetailTab {
        case .story:
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("STORY / 拾光说明")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.secondaryInk)
                    Spacer()
                    if activeItem.kind == .memory && onEditMemoryLightBox != nil {
                        Button(isEditingStory ? "取消编辑" : "编辑文字说明") {
                            if isEditingStory {
                                isEditingStory = false
                            } else {
                                editTitleDraft = activeItem.title
                                editCategoryDraft = activeItem.category
                                editStoryDraft = activeItem.story
                                isEditingStory = true
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.accent)
                        .accessibilityIdentifier("archive-intro-edit-story-toggle")
                    }
                }

                if isEditingStory {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("拾光盒标题", text: $editTitleDraft)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("archive-intro-edit-title")
                        TextField("分类标签（如：旅途拾光、生日瞬间）", text: $editCategoryDraft)
                            .textFieldStyle(.roundedBorder)
                        TextEditor(text: $editStoryDraft)
                            .font(.subheadline)
                            .frame(height: 92)
                            .padding(4)
                            .background(palette.paperElevated, in: RoundedRectangle(cornerRadius: 6))
                            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(palette.border, lineWidth: 0.8) }
                            .accessibilityIdentifier("archive-intro-edit-story-input")
                        HStack {
                            Spacer()
                            Button("保存说明并同步 3D 拾光盒") {
                                onEditMemoryLightBox?(activeItem.id, editTitleDraft, editCategoryDraft, editStoryDraft)
                                isEditingStory = false
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(palette.buttonTint)
                            .controlSize(.small)
                            .accessibilityIdentifier("archive-intro-edit-story-save")
                        }
                    }
                } else {
                    Text(verbatim: activeItem.story)
                        .font(.system(size: 14, weight: .regular, design: .serif))
                        .foregroundStyle(palette.ink.opacity(0.9))
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("archive-intro-story-text")
                }
            }

        case .media:
            VStack(alignment: .leading, spacing: 10) {
                Text("MEDIA ARCHIVE / 影像与联动")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.secondaryInk)
                if activeItem.kind == .memory, let memID = activeItem.memoryIDString {
                    Text("关联作品日期：\(activeItem.dateLabel)  \(activeItem.resolutionLabel.map { "· \($0)" } ?? "")")
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                    HStack(spacing: 8) {
                        Button("继续修图") { onOpenMemoryInEditor?(memID) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        Button("生成短片") { onSendMemoryToMovie?(memID) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        Button("送去剪辑") { onSendMemoryToVideo?(memID) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                } else {
                    Text("该典藏项对应核心工作模块，已与首页 3D 光学阵列与 360° 检视室完全联动。")
                        .font(.subheadline)
                        .foregroundStyle(palette.ink.opacity(0.86))
                        .lineSpacing(5)
                }
            }

        case .log:
            VStack(alignment: .leading, spacing: 10) {
                Text("ARCHIVE LOG / 典藏记录")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.secondaryInk)
                HStack {
                    Text(verbatim: activeItem.dateLabel)
                        .font(.caption.monospaced())
                        .foregroundStyle(palette.ink)
                    Spacer()
                    Text("OFFLINE VERIFIED")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.accent)
                }
                Text("本典藏条目 100% 离线保存于本机应用目录，随时可 360° 拆解检视六层结构，零云端上传。")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(4)

                if activeItem.kind == .memory && onDeleteMemoryLightBox != nil {
                    Button("从主页典藏移出此拾光盒", role: .destructive) {
                        let idToDelete = activeItem.id
                        setExtracted(false)
                        onDeleteMemoryLightBox?(idToDelete)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .padding(.top, 4)
                    .accessibilityIdentifier("archive-intro-delete-lightbox")
                }
            }
        }
    }

    private func metadataCell(label: String, value: String, palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: label)
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundStyle(palette.secondaryInk)
            Text(verbatim: value)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.ink)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 3. Bottom Architectural Order Bar (Counter + Ruler/Modules + Music/QQ Music + 3 Rituals)

    private func bottomArchitecturalFooter(palette: WarmAlbumPalette, isCompact: Bool) -> some View {
        VStack(spacing: 6) {
            Rectangle()
                .fill(palette.subtleBorder)
                .frame(height: 0.75)

            HStack(alignment: .center, spacing: isCompact ? 8 : 14) {
                // LEFT: Large mono rolling counter + prev/next arrows
                HStack(spacing: 6) {
                    Button {
                        stepActiveItem(by: -1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.ink)
                            .frame(width: 22, height: 22)
                            .background(palette.paper.opacity(0.75), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help("上一件拾光盒")
                    .accessibilityIdentifier("home-chapter-prev")

                    KineticNumberText(
                        counterLabel,
                        font: .system(size: isCompact ? 18 : 24, weight: .light, design: .monospaced),
                        color: palette.ink
                    )
                    .accessibilityIdentifier("home-chapter-counter")

                    Button {
                        stepActiveItem(by: 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.ink)
                            .frame(width: 22, height: 22)
                            .background(palette.paper.opacity(0.75), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help("下一件拾光盒")
                    .accessibilityIdentifier("home-chapter-next")
                }

                // CENTER: Optical graduation ruler + 4 hairline module entries (preserves all home-entry-* IDs cleanly!)
                VStack(spacing: 4) {
                    if !isCompact {
                        HStack(spacing: 4) {
                            ForEach(Array(effectiveCatalog.enumerated()), id: \.element.id) { idx, item in
                                let isCurrent = idx == activeIndex
                                Button {
                                    AtelierSoundFeedback.play(.chapterTick, enabled: soundEnabled)
                                    setCurrentItemID(item.id)
                                } label: {
                                    VStack(spacing: 2) {
                                        Rectangle()
                                            .fill(isCurrent ? palette.accent : palette.secondaryInk.opacity(0.45))
                                            .frame(width: isCurrent ? 2 : 1, height: isCurrent ? 14 : (item.kind == .memory ? 10 : 7))
                                        if effectiveCatalog.count <= 12 {
                                            Text(String(format: "%02d", idx + 1))
                                                .font(.system(size: 8.5, weight: isCurrent ? .bold : .regular, design: .monospaced))
                                                .foregroundStyle(isCurrent ? palette.accent : palette.secondaryInk.opacity(0.75))
                                        }
                                    }
                                    .frame(minWidth: 14)
                                }
                                .buttonStyle(.plain)
                                .help("\(item.code) · \(item.title)")
                            }
                        }
                    }

                    if let onSelectDestination {
                        HStack(spacing: isCompact ? 6 : 12) {
                            ForEach(HomeDestination.allCases) { destination in
                                Button {
                                    AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                                    onSelectDestination(destination)
                                } label: {
                                    Text(verbatim: destination.title)
                                        .font(.system(size: isCompact ? 10.5 : 11, weight: .medium))
                                        .foregroundStyle(palette.ink.opacity(0.84))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier(destination.accessibilityIdentifier)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)

                // RIGHT: Frameless Audio Strip + Music/QQ Music Switcher + 3 Ceremonial Ritual Triggers
                VStack(alignment: .trailing, spacing: 5) {
                    if let audio, let onToggleAudio, let onReplayAudio {
                        compactFramelessAudioStrip(
                            audio: audio,
                            onToggleAudio: onToggleAudio,
                            onReplayAudio: onReplayAudio,
                            palette: palette,
                            isCompact: isCompact
                        )
                    }

                    HStack(spacing: isCompact ? 8 : 12) {
                        if enableCandleInteraction {
                            Button {
                                triggerCandleWish()
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: candlesLit ? "flame.fill" : "sparkles")
                                        .font(.system(size: 10))
                                        .foregroundStyle(candlesLit ? palette.vermilion : palette.goldLeaf)
                                    Text(candlesLit ? "吹烛许愿" : "重燃烛火")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(palette.ink)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("birthday-candle-toggle")
                        }

                        if let onOpenWishNotes {
                            Button {
                                AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                                onOpenWishNotes()
                            } label: {
                                Text(wishNoteCount > 0 ? "心愿手札(\(wishNoteCount))" : "心愿手札")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(palette.ink)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("birthday-wish-notes-entry")
                        }

                        if let onEnterFullscreenCelebration {
                            Button {
                                AtelierSoundFeedback.play(.ceremony, enabled: soundEnabled)
                                onEnterFullscreenCelebration()
                            } label: {
                                Text("全屏庆生")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(palette.accent)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("birthday-fullscreen-entry")
                        }

                        if let replayCelebration, metrics?.isBirthday == true {
                            Button("重播祝福", action: replayCelebration)
                                .buttonStyle(.plain)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(palette.secondaryInk)
                                .accessibilityIdentifier("birthday-celebration-replay")
                        }
                    }
                }
            }
            .padding(.horizontal, isCompact ? 12 : 22)
            .padding(.vertical, 8)
            .background(palette.backgroundBase.opacity(0.84))
        }
    }

    private func compactFramelessAudioStrip(
        audio: BirthdayAudioStatus,
        onToggleAudio: @escaping () -> Void,
        onReplayAudio: @escaping () -> Void,
        palette: WarmAlbumPalette,
        isCompact: Bool
    ) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 6) {
                Button(action: onToggleAudio) {
                    Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.navigationInk)
                        .frame(width: 22, height: 22)
                        .background(palette.navigationSelection, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(!audio.isAvailable)
                .accessibilityLabel(Text(audio.isPlaying ? "暂停祝福" : "播放祝福"))
                .accessibilityIdentifier("birthday-audio-play-pause")

                Button(action: onReplayAudio) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.secondaryInk)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .disabled(!audio.isAvailable)
                .accessibilityLabel(Text("重头播放"))
                .accessibilityIdentifier("birthday-audio-replay")

                Text(verbatim: isQQMusicConnected ? "QQ 音乐已连接 · 网页播放中" : audio.sourceTitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isQQMusicConnected ? palette.accent : palette.ink)
                    .lineLimit(1)
                    .frame(maxWidth: isCompact ? 110 : 168, alignment: .leading)
                    .accessibilityIdentifier("birthday-audio-source")

                if let homeMusicAutoplay {
                    Toggle("自动播放", isOn: homeMusicAutoplay)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .labelsHidden()
                        .help("启动进入首页时自动播放音乐")
                        .accessibilityLabel(Text("首页音乐自动播放"))
                        .accessibilityIdentifier("birthday-audio-autoplay")
                }

                // Music Switcher & QQ Music Popover Trigger
                if onSelectMusicTrack != nil || onOpenQQMusic != nil {
                    Button {
                        showsMusicPopover.toggle()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "music.note.list")
                                .font(.system(size: 10, weight: .semibold))
                            if !isCompact {
                                Text("曲库/QQ音乐")
                                    .font(.system(size: 10, weight: .medium))
                            }
                        }
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(palette.paper.opacity(0.75), in: RoundedRectangle(cornerRadius: 4))
                        .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(palette.subtleBorder, lineWidth: 0.7) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("birthday-music-switcher")
                    .popover(isPresented: $showsMusicPopover, arrowEdge: .top) {
                        musicSwitcherPopover(palette: palette)
                    }
                }
            }

            if let notice = audio.notice {
                Text(verbatim: notice)
                    .font(.system(size: 9.5))
                    .foregroundStyle(palette.secondaryInk)
                    .lineLimit(1)
                    .accessibilityIdentifier("birthday-audio-notice")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("birthday-audio-bar")
    }

    private func musicSwitcherPopover(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("主页音乐与曲库")
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                Spacer()
                if let homeMusicAutoplay {
                    Toggle("启动自动播放", isOn: homeMusicAutoplay)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .font(.caption)
                        .accessibilityIdentifier("music-popover-autoplay")
                }
            }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(musicTracks) { track in
                        let selected = !isQQMusicConnected && activeMusicTrackID == track.id
                        HStack(spacing: 8) {
                            Button {
                                onSelectMusicTrack?(track.id)
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: selected ? "speaker.wave.2.fill" : (track.isDefaultBirthdaySong ? "gift" : "music.note"))
                                        .font(.caption)
                                        .foregroundStyle(selected ? palette.accent : palette.secondaryInk)
                                        .frame(width: 16)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(verbatim: track.title)
                                            .font(.caption.weight(selected ? .semibold : .regular))
                                            .foregroundStyle(palette.ink)
                                            .lineLimit(1)
                                        Text(verbatim: track.subtitle)
                                            .font(.caption2)
                                            .foregroundStyle(palette.secondaryInk)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    if selected {
                                        Image(systemName: "checkmark")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(palette.accent)
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(selected ? palette.surfaceTint : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("music-track-\(track.id)")

                            if track.isImported, let onRemoveImportedMusic {
                                Button {
                                    onRemoveImportedMusic(track.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption2)
                                        .foregroundStyle(palette.secondaryInk)
                                }
                                .buttonStyle(.plain)
                                .help("移除本机歌曲")
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: 170)

            Divider()

            HStack(spacing: 8) {
                if let onImportLocalMusic {
                    Button {
                        showsMusicPopover = false
                        onImportLocalMusic()
                    } label: {
                        Label("导入本机歌曲…", systemImage: "plus.circle")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityIdentifier("music-import-local")
                }

                Spacer()

                if let onOpenQQMusic {
                    Button {
                        showsMusicPopover = false
                        onOpenQQMusic()
                    } label: {
                        Label(isQQMusicConnected ? "打开 QQ 音乐" : "连上 QQ 音乐", systemImage: "music.quarternote.3")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.buttonTint)
                    .controlSize(.small)
                    .accessibilityIdentifier("music-open-qqmusic")
                }
            }

            if isQQMusicConnected, let onSwitchBackToLocalMusic {
                Button("暂停 QQ 音乐并切回本地生日歌") {
                    onSwitchBackToLocalMusic()
                }
                .buttonStyle(.plain)
                .font(.caption2.weight(.medium))
                .foregroundStyle(palette.accent)
            }
        }
        .padding(14)
        .frame(width: 320)
        .background(palette.paper)
    }

    // MARK: - 4. Inline Archive LightBox Search Overlay

    private func archiveSearchOverlay(palette: WarmAlbumPalette) -> some View {
        let filtered = effectiveCatalog.filter { $0.matches(query: archiveSearchQuery) }
        return ZStack {
            Color.black.opacity(palette.isDarkTheme ? 0.55 : 0.24)
                .ignoresSafeArea()
                .onTapGesture { showsArchiveSearch = false }

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.subheadline)
                        .foregroundStyle(palette.accent)
                    TextField("搜索首页拾光盒（标题、说明文字、分类、编号）…", text: $archiveSearchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15, weight: .regular, design: .serif))
                        .foregroundStyle(palette.ink)
                        .accessibilityIdentifier("home-archive-search-input")
                    if !archiveSearchQuery.isEmpty {
                        Button("清除") { archiveSearchQuery = "" }
                            .buttonStyle(.plain)
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                    }
                    Button("ESC") { showsArchiveSearch = false }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(palette.border, lineWidth: 0.8) }
                        .accessibilityIdentifier("home-archive-search-close")
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)

                Rectangle().fill(palette.ink.opacity(0.65)).frame(height: 1)

                HStack {
                    Text("共 \(filtered.count) 件拾光盒（其中 \(customMemoryBoxCount) 件来自作品回忆）")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.secondaryInk)
                    Spacer()
                    Text("点击立即定位并抽出档案")
                        .font(.caption2)
                        .foregroundStyle(palette.secondaryInk)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(palette.surfaceTint.opacity(0.5))

                ScrollView {
                    if filtered.isEmpty {
                        VStack(spacing: 8) {
                            Text("未找到匹配的拾光盒")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(palette.ink)
                            Text("你可以先在「作品回忆」中选择一张修图照片并点击「制成拾光盒」，为它写下专属说明。")
                                .font(.caption)
                                .foregroundStyle(palette.secondaryInk)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(32)
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(filtered) { item in
                                Button {
                                    AtelierSoundFeedback.play(.cardExtract, enabled: soundEnabled)
                                    setCurrentItemID(item.id)
                                    showsArchiveSearch = false
                                    activeDetailTab = .story
                                    setExtracted(true)
                                } label: {
                                    HStack(spacing: 12) {
                                        Text(verbatim: item.code)
                                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                                            .foregroundStyle(palette.accent)
                                            .frame(width: 54, alignment: .leading)

                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 6) {
                                                Text(verbatim: item.title)
                                                    .font(.system(size: 13.5, weight: .semibold, design: .serif))
                                                    .foregroundStyle(palette.ink)
                                                if item.kind == .memory {
                                                    Text("回忆拾光盒")
                                                        .font(.system(size: 9.5, weight: .medium))
                                                        .foregroundStyle(palette.accent)
                                                        .padding(.horizontal, 5)
                                                        .padding(.vertical, 1)
                                                        .overlay { Capsule().strokeBorder(palette.accent.opacity(0.5), lineWidth: 0.7) }
                                                }
                                            }
                                            Text(verbatim: item.story)
                                                .font(.caption)
                                                .foregroundStyle(palette.secondaryInk)
                                                .lineLimit(1)
                                        }

                                        Spacer()

                                        Text(verbatim: item.category)
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(palette.secondaryInk)
                                        Image(systemName: "arrow.up.right")
                                            .font(.caption2)
                                            .foregroundStyle(palette.accent)
                                    }
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 10)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("home-archive-search-item-\(item.id)")
                                Divider().padding(.horizontal, 18)
                            }
                        }
                    }
                }
                .frame(maxHeight: 300)
            }
            .frame(width: 580)
            .background(palette.paperElevated.opacity(0.98), in: RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(palette.border, lineWidth: 1) }
            .shadow(color: palette.shadow, radius: 28, x: 0, y: 12)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home-archive-search-overlay")
    }

    // MARK: - 5. Elevated Inline Candle Wish Ritual Banner

    private func candleRitualInlineBanner(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                SculptedCandleAltarCanvas(
                    lit: false,
                    reduceMotion: prefersReducedMotion,
                    smokePhase: candleSmokePhase,
                    palette: palette
                )
                .frame(width: 48, height: 48)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: GiftCandleBlessing.message(forWishIndex: max(0, candleWishCount - 1)))
                        .font(.system(size: 12.5, weight: .medium, design: .serif))
                        .foregroundStyle(palette.accent)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("birthday-candle-wish-banner")
                    Text("烛火已轻吹成微光，写下一句心愿即可收入手札墙")
                        .font(.system(size: 10))
                        .foregroundStyle(palette.secondaryInk)
                }
            }

            if let onQuickSaveCandleWish {
                HStack(spacing: 6) {
                    TextField("写一句此刻的小心愿…", text: $candleWishDraft)
                        .textFieldStyle(.plain)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(palette.paper, in: RoundedRectangle(cornerRadius: 4))
                        .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(palette.subtleBorder, lineWidth: 0.7) }
                    Button(candleWishSaved ? "已收进手札 ✓" : "贴上心愿墙") {
                        let clean = candleWishDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !clean.isEmpty else { return }
                        onQuickSaveCandleWish(clean)
                        candleWishDraft = ""
                        candleWishSaved = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(candleWishDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(10)
        .background(palette.paper.opacity(0.88), in: RoundedRectangle(cornerRadius: 6))
        .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(palette.goldLeaf.opacity(0.45), lineWidth: 0.8) }
    }

    // MARK: - 6. Skippable Optical Aperture Intro Prologue

    private func introCurtainView(palette: WarmAlbumPalette) -> some View {
        let targetDays = metrics?.daysKnown ?? 365
        let shownDays = Int(Double(targetDays) * introProgress)
        return ZStack {
            ArchivalPaperBackdrop(surface: .gallery)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .strokeBorder(palette.subtleBorder, lineWidth: 0.8)
                        .frame(width: 168, height: 168)
                    Circle()
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [14, 6]))
                        .foregroundStyle(palette.accent)
                        .frame(width: 140, height: 140)
                        .rotationEffect(.degrees(introProgress * 120))
                    VStack(spacing: 3) {
                        KineticNumberText(
                            String(format: "%04d", shownDays),
                            font: .system(size: 30, weight: .light, design: .monospaced),
                            color: palette.ink
                        )
                        Text("DAYS · SHIGUANGBU")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .tracking(1.6)
                            .foregroundStyle(palette.accent)
                    }
                }

                Text("拾光簿 · 光学典藏")
                    .font(.system(size: 22, weight: .regular, design: .serif))
                    .tracking(2.0)
                    .foregroundStyle(palette.ink)

                Button("跳过序幕 · ESC") {
                    skipIntroImmediately()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("home-intro-skip")
            }
        }
    }

    // MARK: - 7. Commemorative Snapshot Layout (BirthdaySmokeSnapshot & Enlarged Text)

    private func snapshotCommemorativeView(palette: WarmAlbumPalette, size: CGSize) -> some View {
        let isNarrow = size.width < 520
        return ScrollView {
            VStack(alignment: .leading, spacing: isNarrow ? 14 : 18) {
                HStack(spacing: 8) {
                    Rectangle().fill(palette.accent).frame(width: 24, height: 1.5)
                    Text("SHIGUANGBU · 光学典藏")
                        .font(.system(size: enlargedText ? 13 : 10.5, weight: .semibold, design: .monospaced))
                        .tracking(1.6)
                        .foregroundStyle(palette.accent)
                    Spacer()
                    secretHeartControl(palette: palette)
                }

                Text("生日快乐")
                    .font(.system(size: enlargedText ? 40 : (isNarrow ? 30 : 38), weight: .regular, design: .serif))
                    .foregroundStyle(palette.ink)
                    .accessibilityIdentifier("birthday-title")

                if !milestoneCoordinateLine.isEmpty {
                    Text(verbatim: milestoneCoordinateLine)
                        .font(.system(size: enlargedText ? 14 : 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.secondaryInk)
                }

                Rectangle().fill(palette.ink.opacity(0.65)).frame(height: 1)

                Text(verbatim: resolvedWishesString)
                    .font(.system(size: enlargedText ? 20 : 15, weight: .regular, design: .serif))
                    .foregroundStyle(palette.ink.opacity(0.9))
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("birthday-wishes")

                if !isNarrow {
                    HStack(spacing: 16) {
                        SculptedCandleAltarCanvas(lit: true, reduceMotion: true, palette: palette)
                            .frame(width: 124, height: 124)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("拾光典藏 · 离线手工装帧")
                                .font(.system(size: enlargedText ? 15 : 13, weight: .semibold, design: .serif))
                                .foregroundStyle(palette.ink)
                            Text("收录修图暗房、作品回忆拾光盒、35mm 回忆短片与多轨视频剪辑。")
                                .font(.system(size: enlargedText ? 14 : 12))
                                .foregroundStyle(palette.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .padding(isNarrow ? 20 : 28)
            .frame(maxWidth: 680, alignment: .leading)
            .background(palette.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(palette.subtleBorder, lineWidth: 1) }
            .padding(isNarrow ? 16 : 28)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func secretHeartControl(palette: WarmAlbumPalette) -> some View {
        let control = Button {
            onEasterEgg?()
        } label: {
            Image(systemName: "heart")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.vermilion.opacity(0.82))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .accessibilityLabel(Text("爱心", bundle: .module))
        .accessibilityIdentifier("birthday-easter-egg")

        if let openAccessibleEgg {
            control
                .focusable()
                .focused($eggFocused)
                .accessibilityFocused($accessibleEggFocused)
                .accessibilityAction(.default, openAccessibleEgg)
                .onKeyPress(.space) {
                    openAccessibleEgg()
                    return .handled
                }
        } else {
            control
        }
    }

    private var milestoneCoordinateLine: String {
        var parts: [String] = []
        if let birthday {
            parts.append(String(format: "%02d·%02d", birthday.month, birthday.day))
        }
        if let metrics {
            if metrics.isBirthday {
                parts.append("就是今天")
            } else if let daysUntil = metrics.daysUntilNextBirthday {
                parts.append("还有 \(daysUntil) 天")
            }
            if let age = metrics.age {
                parts.append("\(age) 岁")
            }
            if let known = metrics.daysKnown {
                parts.append("相识 \(known.formatted()) 天")
            }
        }
        return parts.joined(separator: "  ·  ")
    }

    private func stepActiveItem(by delta: Int) {
        let count = effectiveCatalog.count
        guard count > 0 else { return }
        AtelierSoundFeedback.play(.chapterTick, enabled: soundEnabled)
        let nextIdx = ((activeIndex + delta) % count + count) % count
        let nextItem = effectiveCatalog[nextIdx]
        localActiveItemID = nextItem.id
        activeArchiveItemID?.wrappedValue = nextItem.id
        onStageNavigate?("row", delta)
    }

    private func setHallMode(_ next: HallMode) {
        guard hallMode != next else { return }
        hallMode = next
        onStageModeChange?(next == .box3D ? "box" : "hall")
    }

    private func triggerCandleWish() {
        AtelierSoundFeedback.play(.ceremony, enabled: soundEnabled)
        let nextLit = !candlesLit
        if prefersReducedMotion {
            candlesLit = nextLit
            if !nextLit {
                candleWishCount += 1
                candleWishSaved = false
            }
        } else {
            withAnimation(ShiguangbuMotion.tactileSnap(for: effectiveMotion)) {
                candlesLit = nextLit
                if !nextLit {
                    candleWishCount += 1
                    candleWishSaved = false
                }
            }
            if !nextLit {
                candleSmokePhase = 0
                withAnimation(.easeOut(duration: 1.7)) {
                    candleSmokePhase = 1.0
                }
            }
        }
    }

    private func handle3DLayerAction(_ layer: KeepsakeBox3DState.LayerKind) {
        switch layer {
        case .outerHaloGlass:
            box3DState.toggleMaterial()
            onStageBoxCommand?(.setMaterial(box3DState.material))
        case .goldSpinePlate:
            setHallMode(.hall)
            setExtracted(true)
        case .blessingLetter:
            onEnterFullscreenCelebration?()
        case .candleWishArt:
            if activeItem.kind == .memory, let memID = activeItem.memoryIDString {
                setHallMode(.hall)
                onOpenMemoryInEditor?(memID)
            } else {
                onOpenWishNotes?()
            }
        case .secretEggSlip:
            openAccessibleEgg?()
        case .musicBoxBase:
            onToggleAudio?()
        }
    }

    private func playIntroCurtain() {
        introCompletedOnce = true
        introProgress = 0
        showsIntroCurtain = true
        withAnimation(.easeOut(duration: 1.0)) {
            introProgress = 1.0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1150))
            if showsIntroCurtain {
                withAnimation(.easeOut(duration: 0.35)) {
                    showsIntroCurtain = false
                }
            }
        }
    }

    private func skipIntroImmediately() {
        introCompletedOnce = true
        introProgress = 1.0
        showsIntroCurtain = false
    }
}
