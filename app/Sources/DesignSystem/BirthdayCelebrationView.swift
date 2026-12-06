import AppKit
import CoreGraphics
import Foundation
import GiftKit
import SwiftUI

/// V2 Borderless Widescreen Cinema Fullscreen Birthday Celebration Stage.
/// Replaces the legacy centered white box with an atmospheric optical bokeh & golden starlight stage,
/// editorial Songti SC typography & milestone coordinates on the left, interactive sculpted glowing
/// candle-cake altar on the right (with animated flicker, blow-out smoke, bokeh ripple, and optional
/// 1-click wish-wall save), hairline bottom audio strip, and a bespoke gold-foil static print edition
/// under Reduce Motion / Static Eye Care.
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
    private let onSaveWish: ((String) -> Void)?
    private let onDismiss: () -> Void

    @State private var revealed = false
    @State private var candlesLit = true
    @State private var wishCount = 0
    @State private var ripplePhase: CGFloat = 0
    @State private var showsRipple = false
    @State private var smokePhase: CGFloat = 0
    @State private var showsSmoke = false
    @State private var quickWishDraft = ""
    @State private var quickWishSaved = false

    public init(
        wishes: String? = nil,
        birthday: LocalDay? = nil,
        metrics: GiftMetrics? = nil,
        reduceMotion: Bool = false,
        audio: BirthdayAudioStatus? = nil,
        onToggleAudio: (() -> Void)? = nil,
        onReplayAudio: (() -> Void)? = nil,
        onSaveWish: ((String) -> Void)? = nil,
        onDismiss: @escaping () -> Void
    ) {
        self.wishes = wishes
        self.birthday = birthday
        self.metrics = metrics
        self.reduceMotion = reduceMotion
        self.audio = audio
        self.onToggleAudio = onToggleAudio
        self.onReplayAudio = onReplayAudio
        self.onSaveWish = onSaveWish
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .keepsake, eyeCareTone: eyeCareTone)
        ZStack {
            // Borderless optical plaster / obsidian cinema backdrop
            ArchivalPaperBackdrop(surface: .keepsake)
                .ignoresSafeArea()

            CelebrationOpticalBokehLayer(
                palette: palette,
                candlesLit: candlesLit,
                reduceMotion: reduceMotion
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            // Static commemorative edition gold-foil outer framing rules (Reduce Motion / Static Eye Care)
            if reduceMotion {
                Rectangle()
                    .strokeBorder(palette.goldLeaf.opacity(0.34), lineWidth: 1)
                    .padding(22)
                    .overlay {
                        Rectangle()
                            .strokeBorder(palette.goldLeaf.opacity(0.18), lineWidth: 0.6)
                            .padding(28)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 0) {
                // Top hairline cinema header
                HStack(spacing: 12) {
                    Button(action: onDismiss) {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.left")
                                .font(.caption.weight(.semibold))
                            Text("返回主页")
                                .font(.subheadline.weight(.medium))
                            Text("ESC")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 3)
                                        .strokeBorder(palette.border, lineWidth: 0.8)
                                }
                        }
                        .foregroundStyle(palette.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(palette.paper.opacity(0.62), in: Capsule())
                        .overlay { Capsule().strokeBorder(palette.subtleBorder, lineWidth: 0.8) }
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier(reduceMotion ? "birthday-celebration-static-close" : "birthday-celebration-close")

                    Spacer()

                    HStack(spacing: 10) {
                        if reduceMotion {
                            Label("静态烫金典藏版式", systemImage: "sparkles")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(palette.accent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .overlay {
                                    Capsule().strokeBorder(palette.goldLeaf.opacity(0.45), lineWidth: 0.8)
                                }
                                .accessibilityIdentifier("birthday-celebration-static-badge")
                        }
                        Text(verbatim: milestoneHeaderCode)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .tracking(1.6)
                            .foregroundStyle(palette.secondaryInk)
                    }
                }
                .padding(.horizontal, 44)
                .padding(.top, 30)

                Spacer(minLength: 12)

                // Borderless widescreen two-column editorial stage (NO heavy card box!)
                HStack(alignment: .center, spacing: 56) {
                    editorialTypographyColumn(palette: palette)
                        .frame(maxWidth: 480, alignment: .leading)

                    sculptedCandleStage(palette: palette)
                        .frame(width: 340)
                }
                .padding(.horizontal, 56)
                .opacity(reduceMotion || revealed ? 1 : 0.01)
                .offset(y: reduceMotion || revealed ? 0 : 14)

                Spacer(minLength: 16)

                // Bottom hairline optical audio & ritual status bar
                VStack(spacing: 10) {
                    Rectangle()
                        .fill(palette.subtleBorder)
                        .frame(height: 0.75)

                    HStack(spacing: 16) {
                        if let audio, let onToggleAudio, let onReplayAudio {
                            BirthdayAudioBar(
                                status: audio,
                                onTogglePlayback: onToggleAudio,
                                onReplay: onReplayAudio
                            )
                            .frame(maxWidth: 480)
                        } else {
                            Text("拾光簿 · 光学典藏庆生舞台（纯离线）")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(palette.secondaryInk)
                        }

                        Spacer()

                        Text(candlesLit ? "轻点右侧烛火或按钮 · 吹灭三支蜡烛许愿" : "烛焰化作微光 · 愿这一岁平安顺遂")
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                    }
                }
                .padding(.horizontal, 44)
                .padding(.bottom, 26)
            }
        }
        .onAppear {
            if reduceMotion {
                revealed = true
            } else {
                withAnimation(.easeOut(duration: 0.65)) {
                    revealed = true
                }
            }
        }
    }

    private func editorialTypographyColumn(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Rectangle()
                    .fill(palette.goldLeaf)
                    .frame(width: 28, height: 1.5)
                    .accessibilityHidden(true)
                Text("SHIGUANGBU · CELEBRATION STAGE")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .tracking(2.0)
                    .foregroundStyle(palette.accent)
            }

            Text("生日快乐")
                .font(.system(size: 58, weight: .regular, design: .serif))
                .foregroundStyle(palette.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("birthday-celebration-title")

            // Single-line architectural milestone strip
            milestoneLine(palette: palette)

            Rectangle()
                .fill(palette.ink.opacity(0.22))
                .frame(height: 1)

            Text(verbatim: resolvedWish)
                .font(.system(size: 19, weight: .regular, design: .serif))
                .foregroundStyle(palette.ink.opacity(0.86))
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("birthday-celebration-wishes")

            HStack(spacing: 14) {
                Button {
                    toggleCandleWish()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: candlesLit ? "wind" : "flame.fill")
                            .font(.subheadline)
                        Text(candlesLit ? "吹灭蜡烛许个愿" : "重新点亮烛火")
                            .font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(palette.navigationInk)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(palette.navigationSelection, in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("birthday-celebration-wish-button")
            }

            if !candlesLit {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(palette.goldLeaf)
                            .frame(width: 6, height: 6)
                        Text(verbatim: GiftCandleBlessing.message(forWishIndex: max(0, wishCount - 1)))
                            .font(.system(size: 14, weight: .medium, design: .serif))
                            .foregroundStyle(palette.accent)
                            .accessibilityIdentifier("birthday-celebration-wish-banner")
                    }

                    if let onSaveWish {
                        HStack(spacing: 8) {
                            TextField("顺手记下此刻的心愿，收进亚麻手札墙…", text: $quickWishDraft)
                                .textFieldStyle(.plain)
                                .font(.subheadline)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(palette.paper.opacity(0.72), in: RoundedRectangle(cornerRadius: 5))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 5)
                                        .strokeBorder(palette.subtleBorder, lineWidth: 0.8)
                                }
                                .accessibilityIdentifier("birthday-celebration-quick-wish-input")

                            Button(quickWishSaved ? "已入墙 ✓" : "记入心愿墙") {
                                let trimmed = quickWishDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !trimmed.isEmpty else { return }
                                onSaveWish(trimmed)
                                quickWishDraft = ""
                                quickWishSaved = true
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(quickWishDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            .accessibilityIdentifier("birthday-celebration-quick-wish-save")
                        }
                    }
                }
                .padding(.top, 2)
                .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func sculptedCandleStage(palette: WarmAlbumPalette) -> some View {
        VStack(spacing: 16) {
            ZStack {
                // Soft optical amber halo behind sculpted candle altar
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                (candlesLit ? palette.goldLeaf : palette.artGlow).opacity(candlesLit ? 0.36 : 0.16),
                                palette.goldLeaf.opacity(0.06),
                                Color.clear,
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: 165
                        )
                    )
                    .frame(width: 330, height: 330)

                // Fine concentric optical lens rings framing the altar
                Circle()
                    .strokeBorder(palette.goldLeaf.opacity(0.24), lineWidth: 0.8)
                    .frame(width: 276, height: 276)
                Circle()
                    .strokeBorder(style: StrokeStyle(lineWidth: 0.7, dash: [4, 6]))
                    .foregroundStyle(palette.subtleBorder)
                    .frame(width: 244, height: 244)

                // Sculpted minimal architectural cake & interactive triple candles
                SculptedCandleAltarCanvas(
                    lit: candlesLit,
                    reduceMotion: reduceMotion,
                    smokePhase: showsSmoke ? smokePhase : 0,
                    palette: palette
                )
                .frame(width: 240, height: 240)

                // Expanding golden optical ripples on blow-out
                if showsRipple && !reduceMotion {
                    Circle()
                        .strokeBorder(palette.goldLeaf.opacity(max(0, 0.9 - ripplePhase)), lineWidth: 1.8)
                        .frame(width: 60 + ripplePhase * 240, height: 60 + ripplePhase * 240)
                        .allowsHitTesting(false)
                    Circle()
                        .strokeBorder(palette.copperGlow.opacity(max(0, 0.55 - ripplePhase * 0.75)), lineWidth: 1.0)
                        .frame(width: 90 + ripplePhase * 260, height: 90 + ripplePhase * 260)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Circle())
            .onTapGesture {
                toggleCandleWish()
            }
            .accessibilityHidden(true)

            Text(candlesLit ? "轻触烛光 · 吹灭蜡烛许愿" : "三支烛火已化作星光")
                .font(.system(size: 12, weight: .medium, design: .serif))
                .foregroundStyle(palette.secondaryInk)
        }
    }

    @ViewBuilder
    private func milestoneLine(palette: WarmAlbumPalette) -> some View {
        let milestones = GiftMilestone.milestones(birthday: birthday, metrics: metrics)
        if !milestones.isEmpty {
            HStack(spacing: 16) {
                ForEach(milestones.prefix(3)) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.label)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.secondaryInk)
                        Text(verbatim: item.value)
                            .font(.system(size: 16, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.ink)
                    }
                    if item.id != milestones.prefix(3).last?.id {
                        Rectangle()
                            .fill(palette.subtleBorder)
                            .frame(width: 0.75, height: 26)
                    }
                }
            }
        }
    }

    private var milestoneHeaderCode: String {
        if let birthday {
            return String(format: "%02d · %02d  ·  ARCHIVE CELEBRATION", birthday.month, birthday.day)
        }
        return "SHIGUANGBU · ARCHIVE CELEBRATION"
    }

    private var resolvedWish: String {
        if let wishes, !wishes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return wishes
        }
        return "愿这一刻的微光穿过漫长岁月，为你照亮所有寻常晨昏。\n闭上眼睛许个愿吧，把今年的欢喜好好的装进拾光簿。"
    }

    private func toggleCandleWish() {
        let nextLit = !candlesLit
        if reduceMotion {
            candlesLit = nextLit
            if !nextLit {
                wishCount += 1
                quickWishSaved = false
            }
        } else {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
                candlesLit = nextLit
                if !nextLit {
                    wishCount += 1
                    quickWishSaved = false
                }
            }
            if !nextLit {
                ripplePhase = 0
                showsRipple = true
                smokePhase = 0
                showsSmoke = true
                withAnimation(.easeOut(duration: 0.95)) {
                    ripplePhase = 1.0
                }
                withAnimation(.easeOut(duration: 1.8)) {
                    smokePhase = 1.0
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(980))
                    showsRipple = false
                    try? await Task.sleep(for: .milliseconds(900))
                    showsSmoke = false
                }
            }
        }
    }
}

/// Sculpted architectural dual-tier optical birthday cake with 3 dynamic flickering flames & curling smoke trails.
@MainActor
public struct SculptedCandleAltarCanvas: View {
    public let lit: Bool
    public let reduceMotion: Bool
    public let smokePhase: CGFloat
    public let palette: WarmAlbumPalette

    public init(lit: Bool, reduceMotion: Bool, smokePhase: CGFloat = 0, palette: WarmAlbumPalette) {
        self.lit = lit
        self.reduceMotion = reduceMotion
        self.smokePhase = smokePhase
        self.palette = palette
    }

    public var body: some View {
        if reduceMotion {
            drawAltar(phase: 0)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                drawAltar(phase: context.date.timeIntervalSinceReferenceDate)
            }
        }
    }

    private func drawAltar(phase: TimeInterval) -> some View {
        Canvas { context, size in
            let cx = size.width * 0.5
            let baseY = size.height * 0.78
            let lineColor = palette.accent.opacity(palette.isDarkTheme ? 0.85 : 0.75)
            let tierFill = palette.paperElevated.opacity(palette.isDarkTheme ? 0.88 : 0.94)

            // Porcelain platter shadow ellipse
            let plateRect = CGRect(x: cx - 78, y: baseY - 8, width: 156, height: 22)
            context.fill(Path(ellipseIn: plateRect), with: .color(palette.surfaceTint.opacity(0.92)))
            context.stroke(Path(ellipseIn: plateRect), with: .color(lineColor.opacity(0.65)), lineWidth: 1.1)

            // Lower cake tier (sculpted cylindrical silhouette)
            let lowerRect = CGRect(x: cx - 60, y: baseY - 50, width: 120, height: 48)
            let lowerBody = Path(roundedRect: lowerRect, cornerRadius: 8)
            context.fill(lowerBody, with: .color(tierFill))
            context.stroke(lowerBody, with: .color(lineColor), lineWidth: 1.2)
            let lowerTop = CGRect(x: cx - 60, y: baseY - 56, width: 120, height: 14)
            context.fill(Path(ellipseIn: lowerTop), with: .color(palette.paper))
            context.stroke(Path(ellipseIn: lowerTop), with: .color(lineColor.opacity(0.8)), lineWidth: 1.0)

            // Upper cake tier
            let upperRect = CGRect(x: cx - 42, y: baseY - 82, width: 84, height: 34)
            let upperBody = Path(roundedRect: upperRect, cornerRadius: 7)
            context.fill(upperBody, with: .color(tierFill))
            context.stroke(upperBody, with: .color(lineColor), lineWidth: 1.15)
            let upperTop = CGRect(x: cx - 42, y: baseY - 87, width: 84, height: 11)
            context.fill(Path(ellipseIn: upperTop), with: .color(palette.paper))
            context.stroke(Path(ellipseIn: upperTop), with: .color(lineColor.opacity(0.8)), lineWidth: 1.0)

            // Three slim brushed-brass candles
            let candles: [(dx: CGFloat, h: CGFloat, freq: Double)] = [
                (-22, 34, 4.1),
                (0, 42, 3.6),
                (22, 34, 4.5),
            ]
            for (idx, c) in candles.enumerated() {
                let x = cx + c.dx
                let topY = baseY - 84 - c.h
                let stem = CGRect(x: x - 2.2, y: topY, width: 4.4, height: c.h)
                context.fill(Path(roundedRect: stem, cornerRadius: 2), with: .color(palette.goldLeaf.opacity(0.88)))

                // Tiny wick
                var wick = Path()
                wick.move(to: CGPoint(x: x, y: topY))
                wick.addLine(to: CGPoint(x: x, y: topY - 4))
                context.stroke(wick, with: .color(palette.ink.opacity(0.7)), lineWidth: 1)

                if lit {
                    let sway = reduceMotion ? 0.0 : sin(phase * c.freq + Double(idx) * 1.4) * 2.2
                    let stretch = reduceMotion ? 1.0 : 0.94 + 0.12 * sin(phase * (c.freq + 1.8) + Double(idx))
                    let flameCenter = CGPoint(x: x + sway * 0.5, y: topY - 12 * stretch)

                    // Soft golden bokeh halo around each candle flame
                    let haloR: CGFloat = 26 * CGFloat(stretch)
                    let haloRect = CGRect(x: flameCenter.x - haloR, y: flameCenter.y - haloR, width: haloR * 2, height: haloR * 2)
                    context.fill(
                        Path(ellipseIn: haloRect),
                        with: .radialGradient(
                            Gradient(colors: [
                                palette.goldLeaf.opacity(0.45),
                                palette.copperGlow.opacity(0.16),
                                Color.clear,
                            ]),
                            center: flameCenter,
                            startRadius: 2,
                            endRadius: haloR
                        )
                    )

                    // Sculpted teardrop flame outer (warm amber-vermilion)
                    var outerFlame = Path()
                    let tip = CGPoint(x: x + sway, y: topY - 22 * CGFloat(stretch))
                    outerFlame.move(to: CGPoint(x: x, y: topY - 4))
                    outerFlame.addQuadCurve(to: tip, control: CGPoint(x: x - 7, y: topY - 11))
                    outerFlame.addQuadCurve(to: CGPoint(x: x, y: topY - 4), control: CGPoint(x: x + 7, y: topY - 11))
                    context.fill(outerFlame, with: .color(palette.vermilion.opacity(0.88)))

                    // Bright incandescent white-gold inner core
                    var innerFlame = Path()
                    let innerTip = CGPoint(x: x + sway * 0.65, y: topY - 16 * CGFloat(stretch))
                    innerFlame.move(to: CGPoint(x: x, y: topY - 5))
                    innerFlame.addQuadCurve(to: innerTip, control: CGPoint(x: x - 3.6, y: topY - 10))
                    innerFlame.addQuadCurve(to: CGPoint(x: x, y: topY - 5), control: CGPoint(x: x + 3.6, y: topY - 10))
                    context.fill(innerFlame, with: .color(Color(red: 1.0, green: 0.96, blue: 0.80)))
                } else if smokePhase > 0.01 && smokePhase < 0.99 {
                    // Rising curling smoke wisp after blowing candles out!
                    let opacity = Double(1.0 - smokePhase) * 0.55
                    var smoke = Path()
                    let rise = smokePhase * 42.0
                    let startY = topY - 5 - rise * 0.25
                    smoke.move(to: CGPoint(x: x, y: startY))
                    smoke.addCurve(
                        to: CGPoint(x: x + sin(smokePhase * 5.0 + CGFloat(idx)) * 11, y: startY - rise),
                        control1: CGPoint(x: x - 8, y: startY - rise * 0.35),
                        control2: CGPoint(x: x + 10, y: startY - rise * 0.72)
                    )
                    context.stroke(
                        smoke,
                        with: .color(palette.secondaryInk.opacity(opacity)),
                        style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
                    )
                }
            }
        }
    }
}

/// Atmospheric optical golden bokeh & slow rising dust motes for the widescreen celebration stage.
private struct CelebrationOpticalBokehLayer: View {
    private struct Orb: Sendable {
        let nx: Double
        let ny: Double
        let radius: Double
        let speed: Double
        let phase: Double
        let warmGold: Bool
    }

    private static let orbs: [Orb] = (0..<24).map { i in
        let s = Double(i + 1)
        return Orb(
            nx: ((sin(s * 17.31) * 43758.5453).truncatingRemainder(dividingBy: 1.0) + 1.0).truncatingRemainder(dividingBy: 1.0),
            ny: ((sin(s * 41.17) * 19283.1234).truncatingRemainder(dividingBy: 1.0) + 1.0).truncatingRemainder(dividingBy: 1.0),
            radius: 18 + Double(i % 6) * 20,
            speed: 0.012 + Double(i % 5) * 0.005,
            phase: s * 0.9,
            warmGold: i.isMultiple(of: 2)
        )
    }

    let palette: WarmAlbumPalette
    let candlesLit: Bool
    let reduceMotion: Bool

    var body: some View {
        if reduceMotion {
            render(t: 0)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { context in
                render(t: context.date.timeIntervalSinceReferenceDate)
            }
        }
    }

    private func render(t: TimeInterval) -> some View {
        Canvas { context, size in
            let energy = candlesLit ? 1.0 : 1.25
            for orb in Self.orbs {
                let yProgress = reduceMotion ? orb.ny : (orb.ny - t * orb.speed).truncatingRemainder(dividingBy: 1.0)
                let ny = yProgress < 0 ? yProgress + 1.0 : yProgress
                let xDrift = reduceMotion ? 0.0 : sin(t * 0.55 + orb.phase) * 0.025
                let pt = CGPoint(x: (orb.nx + xDrift) * size.width, y: ny * size.height)
                let r = CGFloat(orb.radius)
                let rect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                let color = orb.warmGold ? palette.goldLeaf : palette.copperGlow
                let alpha = (palette.isDarkTheme ? 0.14 : 0.12) * energy
                context.fill(
                    Path(ellipseIn: rect),
                    with: .radialGradient(
                        Gradient(colors: [color.opacity(alpha), color.opacity(0)]),
                        center: pt,
                        startRadius: 2,
                        endRadius: r
                    )
                )
            }
        }
    }
}

/// Kept public for backwards compatibility with any external references.
@MainActor
public struct CandleGlowOverlay: View {
    public let lit: Bool
    public let reduceMotion: Bool
    public let palette: WarmAlbumPalette

    public init(lit: Bool, reduceMotion: Bool, palette: WarmAlbumPalette) {
        self.lit = lit
        self.reduceMotion = reduceMotion
        self.palette = palette
    }

    public var body: some View {
        SculptedCandleAltarCanvas(lit: lit, reduceMotion: reduceMotion, palette: palette)
    }
}
