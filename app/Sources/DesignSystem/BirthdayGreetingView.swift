import AppKit
import GiftKit
import SwiftUI

/// Shares the app's warm keepsake birthday home view and visual smoke snapshot.
@MainActor
public struct BirthdayGreetingView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.iospsInterfaceScale) private var interfaceScale
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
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

    @State private var candlesLit = true
    @State private var candleWishCount = 0

    /// Renders the greeting, optional civil-day metrics, interactive cake candles, offline audio player, and home quick entries.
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
        titleFocusRequest: Int = 0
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
    }

    private var prefersReducedMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, eyeCareTone: eyeCareTone)
        ViewThatFits(in: .vertical) {
            homeStack(palette: palette)
            ScrollView {
                homeStack(palette: palette)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(minWidth: 360, minHeight: 240)
        .background { WarmAlbumBackdrop() }
        .onChange(of: eggFocusRequest) {
            eggFocused = true
            accessibleEggFocused = true
        }
        .onChange(of: titleFocusRequest) { accessibleTitleFocused = true }
    }

    private func homeStack(palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 12) {
            card(palette: palette)
            if let onSelectDestination, !enlargedText {
                destinationStrip(palette: palette, action: onSelectDestination)
                    .frame(maxWidth: 836)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private func card(palette: WarmAlbumPalette) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 24) {
                greetingContent(palette: palette)
                    .frame(idealWidth: 320, maxWidth: .infinity, alignment: .leading)
                cakeArea(size: enableCandleInteraction ? 180 : 230, palette: palette)
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 18)
            .frame(minWidth: 600, maxWidth: 836)

            VStack(alignment: .leading, spacing: 14) {
                cakeArea(size: 148, palette: palette)
                    .frame(maxWidth: .infinity)
                greetingContent(palette: palette)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(palette.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .shadow(color: palette.shadow, radius: 18, x: 0, y: 8)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func greetingContent(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 9) {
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
            }
            Text("生日快乐", bundle: .module)
                .font(.system(size: enlargedText ? 50 : AppInterfaceScale.scaledFont(38, by: interfaceScale, minSize: 28, maxSize: 52), weight: .semibold, design: .serif))
                .foregroundStyle(palette.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("birthday-title")
                .accessibilityFocused($accessibleTitleFocused)
            greetingWish
                .font(.system(size: enlargedText ? 19 : AppInterfaceScale.scaledFont(15, by: interfaceScale, minSize: 13, maxSize: 23)))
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
    }

    @ViewBuilder
    private func actionButtons(palette: WarmAlbumPalette) -> some View {
        if onEnterFullscreenCelebration != nil || onOpenWishNotes != nil || (replayCelebration != nil && metrics?.isBirthday == true) {
            VStack(alignment: .leading, spacing: 8) {
                if let onEnterFullscreenCelebration {
                    Button(action: onEnterFullscreenCelebration) {
                        Label("进入全屏生日模式", systemImage: "sparkles")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .accessibilityIdentifier("birthday-fullscreen-entry")
                }
                HStack(spacing: 8) {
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
                    if let replayCelebration, metrics?.isBirthday == true {
                        Button(action: replayCelebration) {
                            Text("重播生日祝福", bundle: .module)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                        .accessibilityIdentifier("birthday-celebration-replay")
                    }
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
                            endRadius: size * 0.54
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
        let update = {
            if candlesLit {
                candlesLit = false
                candleWishCount += 1
            } else {
                candlesLit = true
            }
        }
        if prefersReducedMotion {
            update()
        } else {
            withAnimation(.easeInOut(duration: 0.25)) {
                update()
            }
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
            .font(.system(size: enlargedText ? 15 : AppInterfaceScale.scaledFont(13, by: interfaceScale, minSize: 11, maxSize: 19)))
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

    private func destinationStrip(palette: WarmAlbumPalette, action: @escaping (HomeDestination) -> Void) -> some View {
        ViewThatFits(in: .horizontal) {
            if interfaceScale <= 1.16 {
                HStack(spacing: 10) {
                    ForEach(HomeDestination.allCases) { destination in
                        destinationCard(destination, palette: palette, action: action)
                    }
                }
                .frame(minWidth: 680)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(HomeDestination.allCases) { destination in
                    destinationCard(destination, palette: palette, action: action)
                }
            }
        }
    }

    private func destinationCard(
        _ destination: HomeDestination,
        palette: WarmAlbumPalette,
        action: @escaping (HomeDestination) -> Void
    ) -> some View {
        Button {
            action(destination)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: destination.symbolName)
                        .font(.system(size: AppInterfaceScale.scaledFont(14, by: interfaceScale, minSize: 12, maxSize: 20), weight: .semibold))
                        .foregroundStyle(palette.accent)
                        .frame(width: 28, height: 28)
                        .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)
                    Text(verbatim: destination.title)
                        .font(.system(size: AppInterfaceScale.scaledFont(14, by: interfaceScale, minSize: 12, maxSize: 20), weight: .semibold))
                        .foregroundStyle(palette.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                Text(verbatim: destination.subtitle)
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .lineLimit(2)
                    .truncationMode(.tail)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.paper, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(palette.border, lineWidth: 1)
            }
            .shadow(color: palette.shadow, radius: 6, x: 0, y: 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(destination.title)，\(destination.subtitle)"))
        .accessibilityIdentifier(destination.accessibilityIdentifier)
    }
}
