import AppKit
import Foundation
import GiftKit
import SwiftUI

/// Rebuilt "拾光簿 · 光影典藏大厅" home screen combining the warm birthday keepsake card,
/// skippable intro curtain, 5-chapter circular spatial collection band with resting memory,
/// and interactive 360° 6-layer deconstructable Keepsake Box while preserving every existing
/// snapshot and UI test accessibility contract.
@MainActor
public struct BirthdayGreetingView: View {
    public enum HallMode: String, Equatable, Sendable {
        case hall
        case box3D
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

    private static let artwork = Bundle.module.url(forResource: "birthday-card-art", withExtension: "png")
        .flatMap { NSImage(contentsOf: $0) }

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

    @State private var candlesLit = true
    @State private var candleWishCount = 0
    @State private var hallMode: HallMode = .hall
    @State private var box3DState = KeepsakeBox3DState()
    @State private var chapterState: AtelierChapterStripState
    @State private var showsIntroCurtain = false
    @State private var introCompletedOnce = false
    @State private var introProgress: Double = 0
    @State private var ribbonCompacted = false
    @State private var ribbonSettleTask: Task<Void, Never>?
    @Namespace private var hallModeNamespace

    /// Renders the atelier hall, optional civil-day metrics, interactive cake candles, offline audio player,
    /// 5-chapter circular collection band, and interactive 360° Keepsake Box.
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
        open3DBoxRequest: Int = 0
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
        _chapterState = State(initialValue: AtelierChapterStripState(defaults: .standard))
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

    private var resolvedWishesString: String {
        if let wishes, !wishes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return wishes
        }
        return "愿新的一岁，有好天气，也有值得珍藏的小日子。"
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, eyeCareTone: eyeCareTone)
        ZStack {
            if showsIntroCurtain && isInteractiveAppHall {
                introCurtainView(palette: palette)
                    .allowsHitTesting(showsIntroCurtain)
                    .transition(.opacity)
            } else {
                ViewThatFits(in: .vertical) {
                    homeStack(palette: palette)
                    ScrollView {
                        homeStack(palette: palette)
                    }
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(minWidth: 360, minHeight: 240)
        .background { ArchivalPaperBackdrop() }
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
        .onKeyPress(.leftArrow) {
            guard isInteractiveAppHall, hallMode == .hall, !showsIntroCurtain else { return .ignored }
            stepChapter(by: -1)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            guard isInteractiveAppHall, hallMode == .hall, !showsIntroCurtain else { return .ignored }
            stepChapter(by: 1)
            return .handled
        }
    }

    private func homeStack(palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 10) {
            if isInteractiveAppHall {
                hallTopRibbon(palette: palette)
                    .frame(maxWidth: 868)
            }

            if isInteractiveAppHall && hallMode == .box3D {
                KeepsakeBox3DView(
                    state: $box3DState,
                    wishes: resolvedWishesString,
                    birthday: birthday,
                    metrics: metrics,
                    audio: audio,
                    onLayerAction: handle3DLayerAction,
                    onClose: { setHallMode(.hall) }
                )
                .frame(maxWidth: 868, minHeight: 430)
                .transition(prefersReducedMotion ? .identity : .opacity.combined(with: .scale(scale: 0.96)))
            } else {
                card(palette: palette)
                if let onSelectDestination, !enlargedText {
                    chapterCollectionBand(palette: palette, action: onSelectDestination)
                        .frame(maxWidth: 868)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .animation(ShiguangbuMotion.ceremonialUnfold(for: effectiveMotion), value: hallMode)
    }

    private func hallTopRibbon(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 8) {
            SpineRibbonHeader(
                indexLabel: chapterState.counterLabel,
                title: chapterState.activeChapter.title,
                subtitle: chapterState.activeChapter.subtitle,
                isCompacted: ribbonCompacted,
                counterIdentifier: "home-chapter-counter"
            )

            Spacer(minLength: 4)

            if !prefersReducedMotion {
                Button {
                    playIntroCurtain()
                } label: {
                    Image(systemName: "sun.horizon")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.secondaryInk)
                        .frame(width: 24, height: 22)
                        .background(palette.paper.opacity(0.75), in: Capsule())
                        .overlay { Capsule().strokeBorder(palette.subtleBorder, lineWidth: 0.8) }
                }
                .buttonStyle(.plain)
                .help("重播「启封光影」序幕")
                .accessibilityLabel("重播启封序幕")
                .accessibilityIdentifier("home-intro-replay")
            }

            // Hall vs 360° Keepsake Box sliding mode switch
            HStack(spacing: 2) {
                hallModeButton(title: "典藏扉页", symbol: "book.pages", mode: .hall, id: "home-mode-hall", palette: palette)
                hallModeButton(title: "360° 拾光盒", symbol: "cube.transparent", mode: .box3D, id: "home-mode-box3d", palette: palette)
            }
            .padding(2)
            .background(palette.paper.opacity(0.82), in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(palette.border, lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    private func hallModeButton(
        title: String,
        symbol: String,
        mode: HallMode,
        id: String,
        palette: WarmAlbumPalette
    ) -> some View {
        let active = hallMode == mode
        return Button {
            setHallMode(mode)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(verbatim: title)
                    .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .foregroundStyle(active ? palette.navigationInk : palette.ink)
            .background {
                if active {
                    Capsule()
                        .fill(palette.navigationSelection)
                        .matchedGeometryEffect(id: "home-hall-mode-pill", in: hallModeNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func card(palette: WarmAlbumPalette) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 22) {
                greetingContent(palette: palette)
                    .frame(idealWidth: 340, maxWidth: .infinity, alignment: .leading)
                cakeArea(size: enableCandleInteraction ? 172 : 220, palette: palette)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(minWidth: 600, maxWidth: 868)

            VStack(alignment: .leading, spacing: 12) {
                cakeArea(size: 138, palette: palette)
                    .frame(maxWidth: .infinity)
                greetingContent(palette: palette)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 20))
        .overlay(alignment: .leading) {
            // Archival book-spine gold-copper foil binding stripe
            RoundedRectangle(cornerRadius: 2)
                .fill(
                    LinearGradient(
                        colors: [palette.goldLeaf, palette.copperGlow, palette.goldLeaf.opacity(0.6)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 4)
                .padding(.vertical, 16)
                .padding(.leading, 7)
                .allowsHitTesting(false)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(palette.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .shadow(color: palette.shadow, radius: 18, x: 0, y: 8)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func greetingContent(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Capsule()
                    .fill(palette.accent)
                    .frame(width: 24, height: 3)
                    .accessibilityHidden(true)
                if onSelectDestination != nil {
                    Text("拾光簿")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.accent)
                }
                if let onEasterEgg {
                    eggButton(onEasterEgg, palette: palette)
                }
                Spacer(minLength: 4)
                if isInteractiveAppHall {
                    Button {
                        setHallMode(.box3D)
                    } label: {
                        Label("360° 端详拆解", systemImage: "cube.transparent")
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityIdentifier("home-open-3d-box")
                }
            }
            Text("生日快乐", bundle: .module)
                .font(.system(size: enlargedText ? 50 : AppInterfaceScale.scaledFont(36, by: interfaceScale, minSize: 26, maxSize: 50), weight: .semibold, design: .serif))
                .foregroundStyle(palette.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("birthday-title")
                .accessibilityFocused($accessibleTitleFocused)
            greetingWish
                .font(.system(size: enlargedText ? 19 : AppInterfaceScale.scaledFont(15, by: interfaceScale, minSize: 13, maxSize: 22)))
                .foregroundStyle(palette.secondaryInk)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("birthday-wishes")
            dateMetrics(palette: palette)
            actionButtons(palette: palette)
            if let audio, let onToggleAudio, let onReplayAudio {
                BirthdayAudioBar(
                    status: audio,
                    onTogglePlayback: onToggleAudio,
                    onReplay: onReplayAudio,
                    homeMusicAutoplay: homeMusicAutoplay
                )
            }
            if configurationFailed {
                Text("生日素材读取失败，可从「生日」菜单重试。", bundle: .module)
                    .font(.footnote)
                    .foregroundStyle(palette.secondaryInk)
            }
        }
        .padding(.leading, 6)
    }

    @ViewBuilder
    private func actionButtons(palette: WarmAlbumPalette) -> some View {
        if onEnterFullscreenCelebration != nil || onOpenWishNotes != nil || (replayCelebration != nil && metrics?.isBirthday == true) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    if let onEnterFullscreenCelebration {
                        Button(action: onEnterFullscreenCelebration) {
                            Label("进入全屏生日模式", systemImage: "sparkles")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.buttonTint)
                        .controlSize(.regular)
                        .accessibilityIdentifier("birthday-fullscreen-entry")
                    }
                    if let onOpenWishNotes {
                        Button(action: onOpenWishNotes) {
                            Label(
                                wishNoteCount > 0 ? "心愿便签（\(wishNoteCount)）" : "心愿便签",
                                systemImage: "note.text"
                            )
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                        .accessibilityIdentifier("birthday-wish-notes-entry")
                    }
                }
                if let replayCelebration, metrics?.isBirthday == true {
                    Button(action: replayCelebration) {
                        Text("重播生日祝福", bundle: .module)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .accessibilityIdentifier("birthday-celebration-replay")
                }
            }
            .padding(.top, 2)
        }
    }

    @ViewBuilder
    private func eggButton(_ action: @escaping () -> Void, palette: WarmAlbumPalette) -> some View {
        let control = Button(action: action) {
            Image(systemName: "heart")
                .font(.system(size: 13, weight: .medium))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(palette.accent)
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

    private var greetingWish: Text {
        if let wishes, !wishes.isEmpty {
            return Text(verbatim: wishes)
        }
        return Text("愿新的一岁，有好天气，也有值得珍藏的小日子。", bundle: .module)
    }

    private func cakeArea(size: CGFloat, palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                (candlesLit ? palette.artGlow : palette.surfaceTint),
                                palette.paper.opacity(0),
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: size * 0.56
                        )
                    )
                    .frame(width: size, height: size)
                if let artwork = Self.artwork {
                    Image(nsImage: artwork)
                        .resizable()
                        .scaledToFit()
                        .saturation(candlesLit ? 1.0 : 0.88)
                }
                if enableCandleInteraction {
                    CandleGlowOverlay(lit: candlesLit, reduceMotion: prefersReducedMotion, palette: palette)
                }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
            .allowsHitTesting(false)

            if enableCandleInteraction {
                Button {
                    toggleCandles()
                } label: {
                    Label(
                        candlesLit ? "吹灭蜡烛许愿" : "重新点亮蜡烛",
                        systemImage: candlesLit ? "wind" : "flame.fill"
                    )
                    .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("birthday-candle-toggle")

                if !candlesLit {
                    Text(verbatim: GiftCandleBlessing.message(forWishIndex: max(0, candleWishCount - 1)))
                        .font(.caption)
                        .foregroundStyle(palette.accent)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .frame(maxWidth: 210)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityIdentifier("birthday-candle-wish-banner")
                }
            }
        }
    }

    private func toggleCandles() {
        AtelierSoundFeedback.play(.confirm, enabled: soundEnabled, mutedByActivePlayback: audio?.isPlaying == true)
        let update = {
            if candlesLit {
                candlesLit = false
                candleWishCount += 1
            } else {
                candlesLit = true
            }
        }
        if let anim = ShiguangbuMotion.tactileSnap(for: effectiveMotion) {
            withAnimation(anim) { update() }
        } else {
            update()
        }
    }

    @ViewBuilder
    private func dateMetrics(palette: WarmAlbumPalette) -> some View {
        if let metrics, birthday != nil || metrics.daysSinceMeeting != nil {
            VStack(alignment: .leading, spacing: 3) {
                if let birthday {
                    Text("生日 \(birthday.month) 月 \(birthday.day) 日", bundle: .module)
                }
                if let days = metrics.daysUntilBirthday {
                    if metrics.isBirthday {
                        Text("今天是生日", bundle: .module)
                    } else {
                        Text("距离生日还有 \(days) 天", bundle: .module)
                    }
                }
                if let age = metrics.age {
                    Text("年龄 \(age) 岁", bundle: .module)
                }
                if let days = metrics.daysSinceMeeting {
                    Text("已相识 \(days) 天", bundle: .module)
                }
            }
            .font(.system(size: enlargedText ? 15 : AppInterfaceScale.scaledFont(13, by: interfaceScale, minSize: 11, maxSize: 19)).monospacedDigit())
            .foregroundStyle(palette.secondaryInk)
        } else if onSelectDestination != nil {
            let milestones = GiftMilestone.milestones(birthday: birthday, metrics: metrics)
            HStack(spacing: 8) {
                ForEach(milestones.prefix(2)) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.label)
                            .font(.caption2)
                            .foregroundStyle(palette.secondaryInk)
                        Text(verbatim: item.value)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.ink)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityIdentifier("birthday-milestone-\(item.id)")
                }
            }
        }
    }

    // MARK: - 5-Chapter Circular Spatial Collection Band

    private func chapterCollectionBand(
        palette: WarmAlbumPalette,
        action: @escaping (HomeDestination) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("光影典藏章节带")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.secondaryInk)

                // Quick copper bookmark index dots for rapid 5-chapter browsing
                HStack(spacing: 4) {
                    ForEach(AtelierChapter.allCases) { chapter in
                        let focused = chapterState.activeChapter == chapter
                        Button {
                            selectChapter(chapter)
                        } label: {
                            Capsule()
                                .fill(focused ? palette.accent : palette.secondaryInk.opacity(0.28))
                                .frame(width: focused ? 20 : 7, height: 5)
                        }
                        .buttonStyle(.plain)
                        .help("\(chapter.code) \(chapter.title)")
                        .accessibilityLabel("切换到章节 \(chapter.code) \(chapter.title)")
                        .accessibilityIdentifier("home-chapter-dot-\(chapter.rawValue)")
                    }
                }
                .animation(ShiguangbuMotion.tactileSnap(for: effectiveMotion), value: chapterState.activeChapter)

                Spacer()

                HStack(spacing: 4) {
                    Button {
                        stepChapter(by: -1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10.5, weight: .semibold))
                            .frame(width: 22, height: 20)
                            .background(palette.paper, in: Circle())
                            .overlay { Circle().strokeBorder(palette.subtleBorder, lineWidth: 0.8) }
                    }
                    .buttonStyle(.plain)
                    .help("上一章节（←）")
                    .accessibilityLabel("上一章节")
                    .accessibilityIdentifier("home-chapter-prev")

                    Button {
                        stepChapter(by: 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10.5, weight: .semibold))
                            .frame(width: 22, height: 20)
                            .background(palette.paper, in: Circle())
                            .overlay { Circle().strokeBorder(palette.subtleBorder, lineWidth: 0.8) }
                    }
                    .buttonStyle(.plain)
                    .help("下一章节（→）")
                    .accessibilityLabel("下一章节")
                    .accessibilityIdentifier("home-chapter-next")
                }
            }

            ViewThatFits(in: .horizontal) {
                if interfaceScale <= 1.16 {
                    HStack(spacing: 8) {
                        ForEach(AtelierChapter.allCases) { chapter in
                            chapterCaseCard(chapter, palette: palette, action: action)
                        }
                    }
                    .frame(minWidth: 700)
                }

                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(AtelierChapter.allCases) { chapter in
                        chapterCaseCard(chapter, palette: palette, action: action)
                    }
                }
            }
        }
    }

    private func chapterCaseCard(
        _ chapter: AtelierChapter,
        palette: WarmAlbumPalette,
        action: @escaping (HomeDestination) -> Void
    ) -> some View {
        let focused = chapterState.activeChapter == chapter
        let distance = abs(chapterState.relativeOffset(of: chapter))
        let allow3D = ShiguangbuMotion.allows3DParallax(for: effectiveMotion)

        return Button {
            selectChapter(chapter)
            if let destination = chapter.destination {
                AtelierSoundFeedback.play(.confirm, enabled: soundEnabled, mutedByActivePlayback: audio?.isPlaying == true)
                action(destination)
            } else {
                setHallMode(.box3D)
            }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(verbatim: chapter.code)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(focused ? palette.navigationAccent : palette.accent)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(
                            focused ? palette.navigationSelection : palette.surfaceTint,
                            in: Capsule()
                        )
                    Image(systemName: chapter.symbolName)
                        .font(.system(size: AppInterfaceScale.scaledFont(13, by: interfaceScale, minSize: 11, maxSize: 18), weight: .semibold))
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                    Text(verbatim: chapter.title)
                        .font(.system(size: AppInterfaceScale.scaledFont(13, by: interfaceScale, minSize: 11.5, maxSize: 18), weight: .semibold))
                        .foregroundStyle(palette.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                Text(verbatim: chapter.subtitle)
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryInk)
                    .lineLimit(2)
                    .truncationMode(.tail)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(focused ? palette.paperElevated : palette.paper, in: RoundedRectangle(cornerRadius: 13))
            .overlay(alignment: .top) {
                if focused {
                    Capsule()
                        .fill(LinearGradient(colors: [palette.copperGlow, palette.goldLeaf], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 2.5)
                        .padding(.horizontal, 14)
                        .padding(.top, 2)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .strokeBorder(focused ? palette.accent : palette.border, lineWidth: focused ? 1.5 : 1)
                    .allowsHitTesting(false)
            }
            .shadow(color: palette.shadow, radius: focused ? 10 : 5, x: 0, y: focused ? 5 : 2)
            .scaleEffect(allow3D ? (focused ? 1.02 : max(0.96, 1.0 - Double(distance) * 0.015)) : 1.0)
            .hoverTilt3D(cornerRadius: 13, maxDegrees: 3.0, liftOffset: -2.0)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle(motionLevel: effectiveMotion))
        .accessibilityLabel(Text("\(chapter.title)，\(chapter.subtitle)"))
        .accessibilityAddTraits(focused ? .isSelected : [])
        .accessibilityIdentifier(chapter.accessibilityIdentifier)
    }

    // MARK: - Skippable Intro Curtain ("启封光影")

    private func introCurtainView(palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 16) {
            Capsule()
                .fill(LinearGradient(colors: [palette.goldLeaf, palette.copperGlow], startPoint: .leading, endPoint: .trailing))
                .frame(width: 48 + CGFloat(introProgress) * 44, height: 3.5)

            Text("拾 光 簿")
                .font(.system(size: 40, weight: .semibold, design: .serif))
                .foregroundStyle(palette.ink)

            Text("光影典藏室 · 正在启封今日光影")
                .font(.subheadline)
                .foregroundStyle(palette.secondaryInk)

            KineticNumberText(
                String(format: "ARCHIVE %02d%%", Int((introProgress * 100).rounded())),
                font: .caption.weight(.semibold),
                color: palette.accent
            )

            Button("立即进入典藏大厅") {
                skipIntroImmediately()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .keyboardShortcut(.return, modifiers: [])
            .accessibilityIdentifier("home-intro-skip")
        }
        .padding(34)
        .background(palette.paper.opacity(0.95), in: RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(palette.goldLeaf.opacity(0.45), lineWidth: 1.2)
                .allowsHitTesting(false)
        }
        .shadow(color: palette.shadow, radius: 22, x: 0, y: 10)
        .contentShape(Rectangle())
        .onTapGesture { skipIntroImmediately() }
        .onKeyPress(.escape) {
            skipIntroImmediately()
            return .handled
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home-intro-curtain")
    }

    // MARK: - Actions

    private func playIntroCurtain() {
        introCompletedOnce = true
        introProgress = 0.08
        showsIntroCurtain = true
        AtelierSoundFeedback.play(.unfold, enabled: soundEnabled, mutedByActivePlayback: audio?.isPlaying == true)
        withAnimation(.easeOut(duration: 0.95)) {
            introProgress = 1.0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1050))
            if showsIntroCurtain {
                skipIntroImmediately()
            }
        }
    }

    private func skipIntroImmediately() {
        if let anim = ShiguangbuMotion.ceremonialUnfold(for: effectiveMotion) {
            withAnimation(anim) { showsIntroCurtain = false }
        } else {
            showsIntroCurtain = false
        }
    }

    private func setHallMode(_ mode: HallMode) {
        AtelierSoundFeedback.play(.unfold, enabled: soundEnabled, mutedByActivePlayback: audio?.isPlaying == true)
        if let anim = ShiguangbuMotion.ceremonialUnfold(for: effectiveMotion) {
            withAnimation(anim) { hallMode = mode }
        } else {
            hallMode = mode
        }
    }

    private func stepChapter(by delta: Int) {
        AtelierSoundFeedback.play(.chapterTick, enabled: soundEnabled, mutedByActivePlayback: audio?.isPlaying == true)
        triggerRapidBookmarkRibbon()
        if let anim = ShiguangbuMotion.tactileSnap(for: effectiveMotion) {
            withAnimation(anim) {
                chapterState.step(by: delta, persistTo: .standard)
            }
        } else {
            chapterState.step(by: delta, persistTo: .standard)
        }
    }

    private func selectChapter(_ chapter: AtelierChapter) {
        AtelierSoundFeedback.play(.chapterTick, enabled: soundEnabled, mutedByActivePlayback: audio?.isPlaying == true)
        triggerRapidBookmarkRibbon()
        if let anim = ShiguangbuMotion.tactileSnap(for: effectiveMotion) {
            withAnimation(anim) {
                chapterState.select(chapter, persistTo: .standard)
            }
        } else {
            chapterState.select(chapter, persistTo: .standard)
        }
    }

    private func triggerRapidBookmarkRibbon() {
        guard !prefersReducedMotion else { return }
        ribbonCompacted = true
        ribbonSettleTask?.cancel()
        ribbonSettleTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            guard !Task.isCancelled else { return }
            withAnimation(ShiguangbuMotion.tactileSnap(for: effectiveMotion)) {
                ribbonCompacted = false
                chapterState.settleRapidSwitching()
            }
        }
    }

    private func handle3DLayerAction(_ layer: KeepsakeBox3DState.LayerKind) {
        switch layer {
        case .outerHaloGlass:
            onEnterFullscreenCelebration?()
        case .goldSpinePlate, .blessingLetter:
            setHallMode(.hall)
        case .candleWishArt:
            if let onOpenWishNotes {
                onOpenWishNotes()
            } else {
                setHallMode(.hall)
                toggleCandles()
            }
        case .secretEggSlip:
            (openAccessibleEgg ?? onEasterEgg)?()
        case .musicBoxBase:
            onToggleAudio?()
        }
    }
}
