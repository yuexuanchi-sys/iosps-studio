import CoreGraphics
import Foundation
import SwiftUI

/// Procedural warm cotton-paper and night-gallery archival backdrop.
/// Honors Day/Night eye-care palettes while rendering deterministically offline (including in ImageRenderer).
@MainActor
public struct ArchivalPaperBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    private let surface: WarmAlbumPalette.Surface

    private struct GrainSpeck: Sendable {
        let nx: Double
        let ny: Double
        let width: Double
        let height: Double
        let opacity: Double
        let warm: Bool
    }

    private static let specks: [GrainSpeck] = (0..<140).map { i in
        let s = Double(i + 1)
        let rx = (sin(s * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1.0)
        let ry = (sin(s * 78.233) * 19341.123).truncatingRemainder(dividingBy: 1.0)
        let rw = (sin(s * 39.425) * 12345.678).truncatingRemainder(dividingBy: 1.0)
        return GrainSpeck(
            nx: rx < 0 ? rx + 1 : rx,
            ny: ry < 0 ? ry + 1 : ry,
            width: 1.2 + abs(rw) * 3.8,
            height: 0.9 + Double(i % 3) * 0.55,
            opacity: 0.025 + Double(i % 5) * 0.010,
            warm: i.isMultiple(of: 2)
        )
    }

    public init(surface: WarmAlbumPalette.Surface = .keepsake) {
        self.surface = surface
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: surface, eyeCareTone: eyeCareTone)
        let dark = palette.isDarkTheme
        ZStack {
            LinearGradient(
                colors: [palette.backgroundHighlight, palette.backgroundBase],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas { context, size in
                guard size.width > 0, size.height > 0 else { return }

                // Soft diagonal warm sunlight wash (light) or ambient gallery sconce rim (dark).
                let glowCenter = CGPoint(x: size.width * 0.18, y: size.height * 0.14)
                let glowRadius = max(size.width, size.height) * 0.68
                let glowColor = dark
                    ? palette.copperGlow.opacity(surface == .keepsake ? 0.10 : 0.06)
                    : palette.artGlow.opacity(surface == .keepsake ? 0.42 : 0.24)
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: glowCenter.x - glowRadius,
                        y: glowCenter.y - glowRadius,
                        width: glowRadius * 2,
                        height: glowRadius * 2
                    )),
                    with: .radialGradient(
                        Gradient(colors: [glowColor, glowColor.opacity(0)]),
                        center: glowCenter,
                        startRadius: 8,
                        endRadius: glowRadius
                    )
                )

                // Subtle bottom-right copper warmth balancing the composition.
                let cornerCenter = CGPoint(x: size.width * 0.88, y: size.height * 0.88)
                let cornerRadius = max(size.width, size.height) * 0.48
                let cornerColor = dark
                    ? palette.goldLeaf.opacity(0.06)
                    : palette.goldLeaf.opacity(0.11)
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: cornerCenter.x - cornerRadius,
                        y: cornerCenter.y - cornerRadius,
                        width: cornerRadius * 2,
                        height: cornerRadius * 2
                    )),
                    with: .radialGradient(
                        Gradient(colors: [cornerColor, cornerColor.opacity(0)]),
                        center: cornerCenter,
                        startRadius: 4,
                        endRadius: cornerRadius
                    )
                )

                // Procedural cotton-paper fiber micro-grain (subtle enough never to reduce text contrast).
                let grainScale = motionLevel == .staticEyeCare ? 0.75 : 1.0
                for speck in Self.specks {
                    let x = speck.nx * size.width
                    let y = speck.ny * size.height
                    let rect = CGRect(x: x, y: y, width: speck.width, height: speck.height)
                    let tint: Color = if dark {
                        speck.warm
                            ? palette.goldLeaf.opacity(speck.opacity * 0.9 * grainScale)
                            : Color.white.opacity(speck.opacity * 0.55 * grainScale)
                    } else {
                        speck.warm
                            ? palette.accent.opacity(speck.opacity * 0.75 * grainScale)
                            : palette.ink.opacity(speck.opacity * 0.45 * grainScale)
                    }
                    context.fill(Path(roundedRect: rect, cornerRadius: 0.5), with: .color(tint))
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// Monospaced rolling numeric counter with `.numericText()` transition that respects static eye-care mode.
@MainActor
public struct KineticNumberText: View {
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    private let text: String
    private let font: Font
    private let color: Color

    public init(_ text: String, font: Font = .caption.weight(.semibold), color: Color = .primary) {
        self.text = text
        self.font = font
        self.color = color
    }

    public var body: some View {
        if motionLevel == .staticEyeCare {
            Text(verbatim: text)
                .font(font.monospacedDigit())
                .foregroundStyle(color)
        } else {
            Text(verbatim: text)
                .font(font.monospacedDigit())
                .foregroundStyle(color)
                .contentTransition(.numericText())
                .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: text)
        }
    }
}

/// Archival copper spine ribbon header: compacts gracefully to a slim copper bookmark bar
/// during rapid chapter/photo browsing, then smoothly unfolds once settled.
@MainActor
public struct SpineRibbonHeader: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.shiguangbuMotionLevel) private var motionLevel

    private let indexLabel: String
    private let title: String
    private let subtitle: String?
    private let isCompacted: Bool
    private let counterIdentifier: String?

    public init(
        indexLabel: String,
        title: String,
        subtitle: String? = nil,
        isCompacted: Bool = false,
        counterIdentifier: String? = nil
    ) {
        self.indexLabel = indexLabel
        self.title = title
        self.subtitle = subtitle
        self.isCompacted = isCompacted
        self.counterIdentifier = counterIdentifier
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, eyeCareTone: eyeCareTone)
        HStack(spacing: 8) {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [palette.copperGlow, palette.goldLeaf],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: isCompacted ? 36 : 22, height: 3.5)
                .accessibilityHidden(true)

            KineticNumberText(indexLabel, font: .caption.weight(.bold), color: palette.accent)
                .modifier(OptionalAccessibilityIdentifier(id: counterIdentifier))
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(palette.surfaceTint, in: Capsule())
                .overlay {
                    Capsule()
                        .strokeBorder(palette.border, lineWidth: 0.75)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }

            if !isCompacted {
                Text(verbatim: title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                    .transition(.opacity.combined(with: .move(edge: .leading)))

                if let subtitle, !subtitle.isEmpty {
                    Text(verbatim: "· \(subtitle)")
                        .font(.caption2)
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .transition(.opacity)
                }
            } else {
                Text(verbatim: title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(palette.accent)
                    .lineLimit(1)
            }
        }
        .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: isCompacted)
    }
}

private struct OptionalAccessibilityIdentifier: ViewModifier {
    let id: String?
    func body(content: Content) -> some View {
        if let id {
            content.accessibilityIdentifier(id)
        } else {
            content
        }
    }
}

/// Tactile press button style with subtle scale spring (`0.975`) and zero hit-testing interference.
public struct TactilePressButtonStyle: ButtonStyle {
    private let motionLevel: MotionLevel

    public init(motionLevel: MotionLevel = .full) {
        self.motionLevel = motionLevel
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && motionLevel != .staticEyeCare ? 0.975 : 1.0)
            .brightness(configuration.isPressed ? -0.02 : 0)
            .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: configuration.isPressed)
    }
}

/// Subtle 3D hover tilt & warm diagonal glass sheen modifier (active only in `.full` motion mode).
@MainActor
public struct HoverTilt3DModifier: ViewModifier {
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @State private var isHovered = false
    private let cornerRadius: CGFloat
    private let maxDegrees: Double
    private let liftOffset: CGFloat

    public init(cornerRadius: CGFloat = 14, maxDegrees: Double = 3.5, liftOffset: CGFloat = -2.5) {
        self.cornerRadius = cornerRadius
        self.maxDegrees = maxDegrees
        self.liftOffset = liftOffset
    }

    public func body(content: Content) -> some View {
        let allow3D = ShiguangbuMotion.allows3DParallax(for: motionLevel)
        let allowLift = motionLevel != .staticEyeCare
        content
            .overlay {
                if allow3D && isHovered {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.16),
                                    Color.white.opacity(0.02),
                                    Color.clear,
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .allowsHitTesting(false)
                }
            }
            .rotation3DEffect(
                .degrees(allow3D && isHovered ? maxDegrees : 0),
                axis: (x: -0.6, y: 1.0, z: 0),
                perspective: 0.65
            )
            .offset(y: allowLift && isHovered ? liftOffset : 0)
            .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

/// Shimmering warm-copper skeleton card for loading states (e.g. active Online CC0 search).
@MainActor
public struct CopperShimmerPlaceholder: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @State private var phase: CGFloat = -1.0

    public init() {}

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: 8)
                .fill(palette.surfaceTint)
                .frame(height: 76)
            RoundedRectangle(cornerRadius: 4)
                .fill(palette.surfaceTint)
                .frame(height: 12)
                .frame(maxWidth: 120)
            RoundedRectangle(cornerRadius: 4)
                .fill(palette.surfaceTint.opacity(0.7))
                .frame(height: 10)
                .frame(maxWidth: 84)
            RoundedRectangle(cornerRadius: 6)
                .fill(palette.surfaceTint)
                .frame(height: 22)
        }
        .padding(10)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            if motionLevel != .staticEyeCare {
                GeometryReader { proxy in
                    LinearGradient(
                        colors: [
                            Color.clear,
                            palette.copperGlow.opacity(0.18),
                            Color.clear,
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: max(48, proxy.size.width * 0.55))
                    .offset(x: phase * proxy.size.width)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .allowsHitTesting(false)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(palette.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .onAppear {
            guard motionLevel != .staticEyeCare else { return }
            withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) {
                phase = 1.4
            }
        }
    }
}

public extension View {
    /// Applies subtle 3D tilt, lift, and diagonal sheen on hover (disabled in Lite/Static Eye-Care modes).
    func hoverTilt3D(cornerRadius: CGFloat = 14, maxDegrees: Double = 3.5, liftOffset: CGFloat = -2.5) -> some View {
        modifier(HoverTilt3DModifier(cornerRadius: cornerRadius, maxDegrees: maxDegrees, liftOffset: liftOffset))
    }
}
