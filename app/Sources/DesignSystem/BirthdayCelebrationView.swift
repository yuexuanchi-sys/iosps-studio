import AppKit
import CoreGraphics
import Foundation
import GiftKit
import SwiftUI

/// Immersive fullscreen birthday celebration view with warm offline confetti,
/// starlight, candlelight ambience, and strict Reduce Motion static fallback.
@MainActor
public struct BirthdayCelebrationView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    private static let artwork = Bundle.module.url(forResource: "birthday-card-art", withExtension: "png")
        .flatMap { NSImage(contentsOf: $0) }

    private let wishes: String?
    private let birthday: LocalDay?
    private let metrics: GiftMetrics?
    private let reduceMotion: Bool
    private let audio: BirthdayAudioStatus?
    private let onToggleAudio: (() -> Void)?
    private let onReplayAudio: (() -> Void)?
    private let onDismiss: () -> Void

    @State private var revealed = false
    @State private var candlesLit = true
    @State private var wishCount = 0
    @State private var ripplePhase: CGFloat = 0
    @State private var showsRipple = false

    public init(
        wishes: String? = nil,
        birthday: LocalDay? = nil,
        metrics: GiftMetrics? = nil,
        reduceMotion: Bool = false,
        audio: BirthdayAudioStatus? = nil,
        onToggleAudio: (() -> Void)? = nil,
        onReplayAudio: (() -> Void)? = nil,
        onDismiss: @escaping () -> Void
    ) {
        self.wishes = wishes
        self.birthday = birthday
        self.metrics = metrics
        self.reduceMotion = reduceMotion
        self.audio = audio
        self.onToggleAudio = onToggleAudio
        self.onReplayAudio = onReplayAudio
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, eyeCareTone: eyeCareTone)
        ZStack {
            WarmAlbumBackdrop()
                .ignoresSafeArea()

            CelebrationAmbienceLayer(palette: palette, reduceMotion: reduceMotion)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            VStack(spacing: 22) {
                celebrationCard(palette: palette)
            }
            .padding(36)
            .opacity(reduceMotion || revealed ? 1 : 0.01)
            .scaleEffect(reduceMotion || revealed ? 1 : 0.96)
        }
        .overlay(alignment: .bottomTrailing) {
            Button("返回主页", action: onDismiss)
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .keyboardShortcut(.cancelAction)
                .controlSize(.large)
                .padding(32)
                .accessibilityIdentifier(reduceMotion ? "birthday-celebration-static-close" : "birthday-celebration-close")
        }
        .onAppear {
            if reduceMotion {
                revealed = true
            } else {
                withAnimation(.easeOut(duration: 0.55)) {
                    revealed = true
                }
            }
        }
    }

    private func celebrationCard(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 36) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    Capsule()
                        .fill(palette.gold)
                        .frame(width: 28, height: 4)
                    Text("拾光簿 · 生日欢庆")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(palette.accent)
                }

                Text("生日快乐")
                    .font(.system(size: 52, weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("birthday-celebration-title")

                Text(verbatim: resolvedWish)
                    .font(.system(size: 20))
                    .foregroundStyle(palette.secondaryInk)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("birthday-celebration-wishes")

                commemorativeBadges(palette: palette)

                HStack(spacing: 12) {
                    Button {
                        toggleCandleWish()
                    } label: {
                        Label(
                            candlesLit ? "吹灭蜡烛许个愿" : "重新点亮蜡烛",
                            systemImage: candlesLit ? "wind" : "flame.fill"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.buttonTint)
                    .controlSize(.large)
                    .accessibilityIdentifier("birthday-celebration-wish-button")

                    if reduceMotion {
                        Label("静态欢庆版式", systemImage: "sparkles")
                            .font(.footnote)
                            .foregroundStyle(palette.secondaryInk)
                            .accessibilityIdentifier("birthday-celebration-static-badge")
                    }
                }

                if !candlesLit {
                    Text(verbatim: GiftCandleBlessing.message(forWishIndex: max(0, wishCount - 1)))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(palette.border, lineWidth: 1)
                        }
                        .accessibilityIdentifier("birthday-celebration-wish-banner")
                }

                if let audio, let onToggleAudio, let onReplayAudio {
                    BirthdayAudioBar(
                        status: audio,
                        onTogglePlayback: onToggleAudio,
                        onReplay: onReplayAudio
                    )
                }
            }
            .frame(maxWidth: 460, alignment: .leading)

            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    (candlesLit ? palette.gold : palette.artGlow).opacity(candlesLit ? 0.45 : 0.25),
                                    palette.paper.opacity(0),
                                ],
                                center: .center,
                                startRadius: 8,
                                endRadius: 135
                            )
                        )
                        .frame(width: 260, height: 260)

                    if let artwork = Self.artwork {
                        Image(nsImage: artwork)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 224, height: 224)
                            .saturation(candlesLit ? 1.04 : 0.90)
                    }

                    CandleGlowOverlay(lit: candlesLit, reduceMotion: reduceMotion, palette: palette)
                        .frame(width: 224, height: 224)
                        .allowsHitTesting(false)

                    if showsRipple && !reduceMotion {
                        Circle()
                            .strokeBorder(palette.goldLeaf.opacity(max(0, 1.0 - ripplePhase)), lineWidth: 2.5)
                            .frame(width: 60 + ripplePhase * 195, height: 60 + ripplePhase * 195)
                            .allowsHitTesting(false)
                    }
                }
                .accessibilityHidden(true)

                Text(candlesLit ? "烛光正暖，许个心愿吧" : "心愿已点亮，愿你岁岁欢喜")
                    .font(.footnote)
                    .foregroundStyle(palette.secondaryInk)
            }
        }
        .padding(.horizontal, 42)
        .padding(.vertical, 36)
        .background(palette.paper.opacity(0.95), in: RoundedRectangle(cornerRadius: 28))
        .overlay {
            RoundedRectangle(cornerRadius: 28)
                .strokeBorder(palette.border, lineWidth: 1.5)
                .allowsHitTesting(false)
        }
        .shadow(color: palette.shadow, radius: 28, x: 0, y: 14)
        .frame(maxWidth: 880)
    }

    @ViewBuilder
    private func commemorativeBadges(palette: WarmAlbumPalette) -> some View {
        let milestones = GiftMilestone.milestones(birthday: birthday, metrics: metrics)
        if !milestones.isEmpty {
            HStack(spacing: 10) {
                ForEach(milestones.prefix(2)) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.label)
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                        Text(verbatim: item.value)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(palette.ink)
                        Text(verbatim: item.detail)
                            .font(.caption2)
                            .foregroundStyle(palette.secondaryInk)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(palette.subtleBorder, lineWidth: 1)
                    }
                }
            }
        }
    }

    private var resolvedWish: String {
        if let wishes, !wishes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return wishes
        }
        return "愿新的一岁，有好天气，也有值得珍藏的小日子。"
    }

    private func toggleCandleWish() {
        let update = {
            if candlesLit {
                candlesLit = false
                wishCount += 1
            } else {
                candlesLit = true
            }
        }
        if reduceMotion {
            update()
        } else {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) {
                update()
            }
            if !candlesLit {
                ripplePhase = 0
                showsRipple = true
                withAnimation(.easeOut(duration: 0.85)) {
                    ripplePhase = 1.0
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(880))
                    showsRipple = false
                }
            }
        }
    }
}

/// Pure offline SwiftUI Canvas rendering drifting warm ribbons, twinkling gold starlight,
/// and soft candlelight bokeh. Switches to a calm static frame when Reduce Motion is enabled.
private struct CelebrationAmbienceLayer: View {
    let palette: WarmAlbumPalette
    let reduceMotion: Bool

    private struct Particle: Sendable {
        let x: Double
        let y: Double
        let size: Double
        let speed: Double
        let phase: Double
        let sway: Double
        let kind: Int
        let colorIndex: Int
    }

    private static let particles: [Particle] = (0..<42).map { index in
        let seed = Double(index + 1)
        let x = (sin(seed * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1.0)
        let y = (sin(seed * 78.233) * 19341.123).truncatingRemainder(dividingBy: 1.0)
        let normX = x < 0 ? x + 1 : x
        let normY = y < 0 ? y + 1 : y
        return Particle(
            x: normX,
            y: normY,
            size: 6.0 + Double(index % 5) * 2.8,
            speed: 0.025 + Double(index % 7) * 0.006,
            phase: seed * 1.37,
            sway: 14.0 + Double(index % 4) * 7.0,
            kind: index % 3,
            colorIndex: index % 5
        )
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: reduceMotion)) { timeline in
            let elapsed = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let colors: [Color] = [
                    palette.gold.opacity(0.75),
                    palette.accent.opacity(0.68),
                    Color(red: 0.96, green: 0.72, blue: 0.56).opacity(0.72),
                    Color(red: 0.98, green: 0.87, blue: 0.64).opacity(0.78),
                    Color(red: 0.86, green: 0.50, blue: 0.48).opacity(0.60),
                ]

                // Soft warm candlelight corner bokeh halos
                let bokehCenters: [(CGFloat, CGFloat, CGFloat)] = [
                    (size.width * 0.12, size.height * 0.16, 130),
                    (size.width * 0.88, size.height * 0.20, 150),
                    (size.width * 0.16, size.height * 0.84, 140),
                    (size.width * 0.86, size.height * 0.82, 120),
                ]
                for (index, item) in bokehCenters.enumerated() {
                    let pulse = reduceMotion ? 1.0 : (0.86 + 0.14 * sin(elapsed * 1.1 + Double(index)))
                    let rect = CGRect(
                        x: item.0 - item.2,
                        y: item.1 - item.2,
                        width: item.2 * 2,
                        height: item.2 * 2
                    )
                    context.fill(
                        Path(ellipseIn: rect),
                        with: .radialGradient(
                            Gradient(colors: [
                                palette.gold.opacity(0.20 * pulse),
                                palette.gold.opacity(0),
                            ]),
                            center: CGPoint(x: item.0, y: item.1),
                            startRadius: 4,
                            endRadius: item.2
                        )
                    )
                }

                for particle in Self.particles {
                    let driftY = reduceMotion
                        ? particle.y
                        : (particle.y + elapsed * particle.speed).truncatingRemainder(dividingBy: 1.0)
                    let px = particle.x * size.width + (reduceMotion ? 0 : sin(elapsed * 1.4 + particle.phase) * particle.sway)
                    let py = driftY * size.height
                    let color = colors[particle.colorIndex]

                    if particle.kind == 0 {
                        // Gently tumbling warm paper confetti ribbon
                        let angle = reduceMotion ? particle.phase : elapsed * 1.2 + particle.phase
                        var ribbon = Path(roundedRect: CGRect(
                            x: -particle.size * 0.7,
                            y: -particle.size * 0.28,
                            width: particle.size * 1.4,
                            height: particle.size * 0.56
                        ), cornerRadius: 2)
                        let transform = CGAffineTransform(translationX: px, y: py)
                            .rotated(by: angle)
                        ribbon = ribbon.applying(transform)
                        context.fill(ribbon, with: .color(color))
                    } else if particle.kind == 1 {
                        // Four-point warm gold starlight sparkle
                        let twinkle = reduceMotion ? 0.85 : (0.45 + 0.55 * abs(sin(elapsed * 1.8 + particle.phase)))
                        let star = fourPointStarPath(center: CGPoint(x: px, y: py), outer: particle.size * 0.72, inner: particle.size * 0.22)
                        context.fill(star, with: .color(palette.gold.opacity(twinkle)))
                    } else {
                        // Soft floating warm dust mote
                        let radius = particle.size * 0.34
                        let circle = Path(ellipseIn: CGRect(x: px - radius, y: py - radius, width: radius * 2, height: radius * 2))
                        context.fill(circle, with: .color(color.opacity(0.75)))
                    }
                }
            }
        }
    }

    private func fourPointStarPath(center: CGPoint, outer: Double, inner: Double) -> Path {
        var path = Path()
        for step in 0..<8 {
            let angle = Double(step) * (.pi / 4.0) - (.pi / 2.0)
            let radius = step.isMultiple(of: 2) ? outer : inner
            let point = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if step == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

/// Subtle candle flame shimmer overlay used on both Birthday Home and Fullscreen Celebration.
struct CandleGlowOverlay: View {
    let lit: Bool
    let reduceMotion: Bool
    let palette: WarmAlbumPalette

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 10.0, paused: reduceMotion || !lit)) { timeline in
            let t = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                if lit {
                    let flicker = reduceMotion ? 1.0 : (0.90 + 0.10 * sin(t * 6.4))
                    let glowCenter = CGPoint(x: size.width * 0.50, y: size.height * 0.22)
                    let radius = size.width * 0.16 * flicker
                    let rect = CGRect(x: glowCenter.x - radius, y: glowCenter.y - radius, width: radius * 2, height: radius * 2)
                    context.fill(
                        Path(ellipseIn: rect),
                        with: .radialGradient(
                            Gradient(colors: [
                                Color(red: 1.0, green: 0.94, blue: 0.66).opacity(0.65 * flicker),
                                palette.gold.opacity(0.24 * flicker),
                                palette.gold.opacity(0),
                            ]),
                            center: glowCenter,
                            startRadius: 2,
                            endRadius: radius
                        )
                    )
                } else {
                    // Subtle warm golden sparkles after making a wish
                    let offsets: [(CGFloat, CGFloat, CGFloat)] = [
                        (0.42, 0.18, 6),
                        (0.54, 0.13, 8),
                        (0.60, 0.21, 5),
                    ]
                    for (fx, fy, r) in offsets {
                        let center = CGPoint(x: size.width * fx, y: size.height * fy)
                        let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(palette.gold.opacity(0.55)))
                    }
                }
            }
        }
    }
}
