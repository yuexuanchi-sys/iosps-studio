import AppKit
import CoreGraphics
import Foundation
import GiftKit
import SwiftUI

/// Interactive pure-native 360° Keepsake Box inspection & 6-layer structural deconstruction view.
/// Supports 360° drag rotation, zoom, pan, view reset, Clear Glass / Frosted Paper material toggle,
/// and 6 clickable exploded memory layers linked to real app interactions.
@MainActor
public struct KeepsakeBox3DView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @Environment(\.shiguangbuSoundFeedbackEnabled) private var soundEnabled

    private static let artwork = Bundle.module.url(forResource: "birthday-card-art", withExtension: "png")
        .flatMap { NSImage(contentsOf: $0) }

    @Binding var state: KeepsakeBox3DState
    let wishes: String
    let birthday: LocalDay?
    let metrics: GiftMetrics?
    let audio: BirthdayAudioStatus?
    let onLayerAction: (KeepsakeBox3DState.LayerKind) -> Void
    let onClose: () -> Void

    @State private var dragBaseYaw: Double?
    @State private var dragBasePitch: Double?

    public init(
        state: Binding<KeepsakeBox3DState>,
        wishes: String,
        birthday: LocalDay?,
        metrics: GiftMetrics?,
        audio: BirthdayAudioStatus?,
        onLayerAction: @escaping (KeepsakeBox3DState.LayerKind) -> Void,
        onClose: @escaping () -> Void
    ) {
        _state = state
        self.wishes = wishes
        self.birthday = birthday
        self.metrics = metrics
        self.audio = audio
        self.onLayerAction = onLayerAction
        self.onClose = onClose
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, eyeCareTone: eyeCareTone)
        VStack(spacing: 10) {
            topTelemetryBar(palette: palette)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    stageCanvas(palette: palette)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    layerInspectorPanel(palette: palette)
                        .frame(width: 248)
                }
                .frame(minWidth: 680)

                VStack(spacing: 10) {
                    stageCanvas(palette: palette)
                        .frame(minHeight: 270)
                    layerInspectorPanel(palette: palette)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            controlDock(palette: palette)
        }
        .padding(14)
        .background(palette.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(palette.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .shadow(color: palette.shadow, radius: 18, x: 0, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("keepsake-box-3d-view")
        .onKeyPress(.leftArrow) {
            state.pan(deltaX: -16, deltaY: 0)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            state.pan(deltaX: 16, deltaY: 0)
            return .handled
        }
        .onKeyPress(.upArrow) {
            state.pan(deltaX: 0, deltaY: -16)
            return .handled
        }
        .onKeyPress(.downArrow) {
            state.pan(deltaX: 0, deltaY: 16)
            return .handled
        }
        .onKeyPress(.home) {
            resetCameraAnimated()
            return .handled
        }
    }

    private func topTelemetryBar(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "cube.transparent")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.accent)
                Text("360° 端详与拆解拾光盒")
                    .font(.system(size: 16, weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                    .accessibilityIdentifier("keepsake-box-title")
            }

            Spacer(minLength: 4)

            HStack(spacing: 8) {
                KineticNumberText(
                    String(format: "偏航 %03d°", state.normalizedYawDisplay),
                    font: .caption2.weight(.semibold),
                    color: palette.secondaryInk
                )
                .accessibilityIdentifier("keepsake-box-yaw-label")
                KineticNumberText(
                    String(format: "缩放 %d%%", state.zoomPercentage),
                    font: .caption2.weight(.semibold),
                    color: palette.secondaryInk
                )
                .accessibilityIdentifier("keepsake-box-zoom-label")
                Text(verbatim: state.material.displayName)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(palette.surfaceTint, in: Capsule())
                    .accessibilityIdentifier("keepsake-box-material-badge")
            }

            Button("返回典藏扉页", action: onClose)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("keepsake-box-close")
        }
    }

    private func stageCanvas(palette: WarmAlbumPalette) -> some View {
        let projected = state.projectedLayers()
        return ZStack {
            // Architectural darkroom/paper inspection turntable backdrop
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    RadialGradient(
                        colors: [
                            palette.isDarkTheme ? Color(white: 0.17) : palette.surfaceTint,
                            palette.isDarkTheme ? Color(white: 0.10) : palette.backgroundBase.opacity(0.85),
                        ],
                        center: .center,
                        startRadius: 12,
                        endRadius: 260
                    )
                )

            // Turntable compass ring & axial guide lines
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2 + state.panOffset.width, y: size.height / 2 + state.panOffset.height)
                let rx = min(size.width, size.height) * 0.38 * state.zoom
                let ry = rx * 0.34
                let ringRect = CGRect(x: center.x - rx, y: center.y + 72 * state.zoom - ry / 2, width: rx * 2, height: ry)
                context.stroke(
                    Path(ellipseIn: ringRect),
                    with: .color(palette.goldLeaf.opacity(0.32)),
                    style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                )
                if state.isExploded {
                    var axis = Path()
                    let yawRad = state.yawDegrees * .pi / 180.0
                    let pitchRad = state.pitchDegrees * .pi / 180.0
                    let dx = cos(pitchRad) * sin(yawRad) * 145 * state.zoom
                    let dy = -sin(pitchRad) * 145 * state.zoom
                    axis.move(to: CGPoint(x: center.x - dx, y: center.y - dy))
                    axis.addLine(to: CGPoint(x: center.x + dx, y: center.y + dy))
                    context.stroke(
                        axis,
                        with: .color(palette.copperGlow.opacity(0.45)),
                        style: StrokeStyle(lineWidth: 1.2, dash: [3, 3])
                    )
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            // 6 Depth-Sorted Interactive 3D Memory Layers
            ZStack {
                ForEach(projected, id: \.layer) { item in
                    let isSelected = state.selectedLayer == item.layer
                    let fanBoost: CGFloat = state.isExploded ? 1.32 : 1.0
                    let liftY: CGFloat = (state.isExploded && isSelected) ? (-8 * state.zoom) : 0
                    layerPlane(item, palette: palette)
                        .offset(x: item.offsetX * fanBoost, y: item.offsetY * fanBoost + liftY)
                        .zIndex(item.depthZ)
                }
            }
            .offset(state.panOffset)
            .animation(ShiguangbuMotion.ceremonialUnfold(for: motionLevel), value: state.isExploded)
            .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: state.material)
            .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: state.zoom)
            .animation(ShiguangbuMotion.tactileSnap(for: motionLevel), value: state.panOffset)

            // Subtle interactive hint pill at bottom-left of stage
            VStack {
                Spacer()
                HStack {
                    Text(state.isExploded ? "已拆解为 6 层记忆夹层 · 拖动可继续 360° 端详，点选任意夹层直达互动" : "按住拖动 360° 旋转 · 点击「拆解拾光结构」展开 6 层夹层")
                        .font(.caption2)
                        .foregroundStyle(palette.secondaryInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(palette.paper.opacity(0.84), in: Capsule())
                    Spacer()
                }
                .padding(10)
            }
            .allowsHitTesting(false)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(palette.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .clipped()
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    if dragBaseYaw == nil {
                        dragBaseYaw = state.yawDegrees
                        dragBasePitch = state.pitchDegrees
                    }
                    let baseYaw = dragBaseYaw ?? state.yawDegrees
                    let basePitch = dragBasePitch ?? state.pitchDegrees
                    state.yawDegrees = KeepsakeBox3DState(
                        yawDegrees: baseYaw + Double(value.translation.width) * 0.65,
                        pitchDegrees: basePitch - Double(value.translation.height) * 0.45
                    ).yawDegrees
                    state.pitchDegrees = KeepsakeBox3DState(
                        yawDegrees: state.yawDegrees,
                        pitchDegrees: basePitch - Double(value.translation.height) * 0.45
                    ).pitchDegrees
                }
                .onEnded { _ in
                    dragBaseYaw = nil
                    dragBasePitch = nil
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("360° 拾光盒互动展台")
        .accessibilityIdentifier("keepsake-box-stage")
    }

    private func layerPlane(_ projected: KeepsakeBox3DState.ProjectedLayer, palette: WarmAlbumPalette) -> some View {
        let layer = projected.layer
        let selected = state.selectedLayer == layer
        let isGlass = state.material == .clearGlass
        let cardWidth: CGFloat = 178 * state.zoom
        let cardHeight: CGFloat = 216 * state.zoom
        let shimmerPos = (sin(state.yawDegrees * .pi / 180.0) + 1.0) * 0.5

        return Button {
            AtelierSoundFeedback.play(.bookmark, enabled: soundEnabled)
            if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                withAnimation(anim) {
                    state.selectedLayer = layer
                    if !state.isExploded {
                        state.setExploded(true)
                    }
                }
            } else {
                state.selectedLayer = layer
                if !state.isExploded {
                    state.setExploded(true)
                }
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 14 * state.zoom, style: .continuous)
                    .fill(layerFill(for: layer, isGlass: isGlass, palette: palette))

                if isGlass {
                    // Dynamic specular glass reflection tied to 360° yaw angle
                    RoundedRectangle(cornerRadius: 14 * state.zoom, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.04),
                                    Color.white.opacity(0.28),
                                    palette.goldLeaf.opacity(0.14),
                                    Color.clear,
                                ],
                                startPoint: UnitPoint(x: max(0, shimmerPos - 0.35), y: 0),
                                endPoint: UnitPoint(x: min(1, shimmerPos + 0.35), y: 1)
                            )
                        )
                } else {
                    // Frosted archival cotton-paper edge frame
                    RoundedRectangle(cornerRadius: 11 * state.zoom, style: .continuous)
                        .strokeBorder(palette.goldLeaf.opacity(0.32), lineWidth: 0.8)
                        .padding(6 * state.zoom)
                }

                // Book spine foil bar on leading edge
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [palette.goldLeaf, palette.copperGlow],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: max(3, 5 * state.zoom))
                        .opacity(layer == .goldSpinePlate || layer == .outerHaloGlass ? 0.92 : 0.45)
                    Spacer()
                }
                .clipShape(RoundedRectangle(cornerRadius: 14 * state.zoom, style: .continuous))

                if projected.isBackFacing {
                    // Back cover engraving visible when rotated past 90°..270°
                    VStack(spacing: 6 * state.zoom) {
                        Image(systemName: "seal.fill")
                            .font(.system(size: max(14, 22 * state.zoom)))
                            .foregroundStyle(palette.goldLeaf)
                        Text("拾光簿 · 藏书印")
                            .font(.system(size: max(10, 12 * state.zoom), weight: .semibold, design: .serif))
                            .foregroundStyle(palette.ink)
                        Text(verbatim: "\(layer.code) \(layer.title)")
                            .font(.system(size: max(8, 10 * state.zoom), design: .monospaced))
                            .foregroundStyle(palette.secondaryInk)
                    }
                    .scaleEffect(x: -1, y: 1)
                    .padding(10 * state.zoom)
                } else {
                    layerFrontContent(layer, palette: palette)
                        .padding(11 * state.zoom)
                }
            }
            .frame(width: cardWidth, height: cardHeight)
            .overlay {
                RoundedRectangle(cornerRadius: 14 * state.zoom, style: .continuous)
                    .strokeBorder(
                        selected
                            ? palette.goldLeaf
                            : (isGlass ? Color.white.opacity(palette.isDarkTheme ? 0.34 : 0.72) : palette.border),
                        lineWidth: selected ? 2.2 : 1.1
                    )
            }
            .shadow(
                color: selected ? palette.goldLeaf.opacity(0.35) : Color.black.opacity(palette.isDarkTheme ? 0.34 : 0.14),
                radius: selected ? 14 : 8,
                x: 0,
                y: 5
            )
            .rotation3DEffect(
                .degrees(state.yawDegrees),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.45
            )
            .rotation3DEffect(
                .degrees(state.pitchDegrees),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.45
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(layer.code) \(layer.title)，\(layer.subtitle)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("keepsake-box-layer-\(layer.rawValue)")
    }

    private func layerFill(for layer: KeepsakeBox3DState.LayerKind, isGlass: Bool, palette: WarmAlbumPalette) -> AnyShapeStyle {
        if isGlass {
            let alpha: Double = switch layer {
            case .outerHaloGlass: 0.36
            case .goldSpinePlate: 0.56
            case .blessingLetter: 0.78
            case .candleWishArt: 0.68
            case .secretEggSlip: 0.64
            case .musicBoxBase: 0.82
            }
            return AnyShapeStyle(
                LinearGradient(
                    colors: [
                        palette.paperElevated.opacity(alpha),
                        palette.surfaceTint.opacity(alpha * 0.85),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        } else {
            let base = layer == .musicBoxBase ? palette.surfaceTint : palette.paper
            return AnyShapeStyle(
                LinearGradient(
                    colors: [palette.paperElevated.opacity(0.95), base.opacity(0.93)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
    }

    @ViewBuilder
    private func layerFrontContent(_ layer: KeepsakeBox3DState.LayerKind, palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 5 * state.zoom) {
            HStack {
                Text(verbatim: layer.code)
                    .font(.system(size: max(8, 10 * state.zoom), weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.goldLeaf)
                Spacer()
                Image(systemName: layer.symbolName)
                    .font(.system(size: max(10, 12 * state.zoom), weight: .semibold))
                    .foregroundStyle(palette.accent)
            }

            switch layer {
            case .outerHaloGlass:
                Spacer(minLength: 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text("拾光簿")
                        .font(.system(size: max(16, 22 * state.zoom), weight: .semibold, design: .serif))
                        .foregroundStyle(palette.ink)
                    Text("光影典藏礼盒")
                        .font(.system(size: max(9, 11 * state.zoom), weight: .medium))
                        .foregroundStyle(palette.accent)
                }
                Spacer(minLength: 2)
                Text("6 层可拆解记忆结构")
                    .font(.system(size: max(8, 9.5 * state.zoom)))
                    .foregroundStyle(palette.secondaryInk)

            case .goldSpinePlate:
                Text("纪念铭牌")
                    .font(.system(size: max(11, 13 * state.zoom), weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                if let birthday {
                    Text("公历 \(birthday.month) 月 \(birthday.day) 日")
                        .font(.system(size: max(9, 11 * state.zoom), weight: .medium).monospacedDigit())
                        .foregroundStyle(palette.accent)
                } else {
                    Text("专属拾光纪念")
                        .font(.system(size: max(9, 11 * state.zoom), weight: .medium))
                        .foregroundStyle(palette.accent)
                }
                if let days = metrics?.daysUntilBirthday {
                    Text(metrics?.isBirthday == true ? "今天是生日" : "距生日 \(days) 天")
                        .font(.system(size: max(8, 10 * state.zoom)).monospacedDigit())
                        .foregroundStyle(palette.secondaryInk)
                }
                Spacer(minLength: 0)

            case .blessingLetter:
                Text("专属祝福信笺")
                    .font(.system(size: max(10, 12 * state.zoom), weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                Text(verbatim: wishes)
                    .font(.system(size: max(8.5, 10 * state.zoom)))
                    .foregroundStyle(palette.secondaryInk)
                    .lineLimit(5)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)

            case .candleWishArt:
                if let artwork = Self.artwork {
                    Image(nsImage: artwork)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 112 * state.zoom)
                }
                Text("烛光许愿画层")
                    .font(.system(size: max(9, 11 * state.zoom), weight: .semibold))
                    .foregroundStyle(palette.ink)

            case .secretEggSlip:
                Spacer(minLength: 2)
                Image(systemName: "heart.fill")
                    .font(.system(size: max(14, 20 * state.zoom)))
                    .foregroundStyle(palette.accent)
                Text("悄悄话密笺夹层")
                    .font(.system(size: max(10, 12 * state.zoom), weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                Text("藏着写给你的多签心意")
                    .font(.system(size: max(8, 10 * state.zoom)))
                    .foregroundStyle(palette.secondaryInk)
                Spacer(minLength: 2)

            case .musicBoxBase:
                Text("八音盒声纹基底")
                    .font(.system(size: max(10, 12 * state.zoom), weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach([0.4, 0.8, 0.55, 1.0, 0.7, 0.9, 0.5, 0.75, 0.45], id: \.self) { h in
                        Capsule()
                            .fill(palette.copperGlow)
                            .frame(width: max(3, 5 * state.zoom), height: max(8, 28 * h * state.zoom))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 6 * state.zoom)
                Text(verbatim: audio?.sourceTitle ?? "原创八音盒旋律")
                    .font(.system(size: max(8, 10 * state.zoom)))
                    .foregroundStyle(palette.secondaryInk)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
        }
    }

    private func layerInspectorPanel(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("六层记忆结构")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.ink)
                Spacer()
                Text(state.isExploded ? "已拆解" : "已合拢")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(state.isExploded ? palette.accent : palette.secondaryInk)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(palette.surfaceTint, in: Capsule())
                    .accessibilityIdentifier("keepsake-box-exploded-badge")
            }

            ScrollView {
                VStack(spacing: 5) {
                    ForEach(KeepsakeBox3DState.LayerKind.allCases) { layer in
                        let selected = state.selectedLayer == layer
                        Button {
                            AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                            if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                                withAnimation(anim) {
                                    state.selectedLayer = layer
                                    if !state.isExploded { state.setExploded(true) }
                                }
                            } else {
                                state.selectedLayer = layer
                                if !state.isExploded { state.setExploded(true) }
                            }
                        } label: {
                            HStack(spacing: 7) {
                                Text(verbatim: layer.code)
                                    .font(.caption2.monospaced().weight(.bold))
                                    .foregroundStyle(selected ? palette.navigationAccent : palette.accent)
                                Image(systemName: layer.symbolName)
                                    .font(.caption)
                                    .frame(width: 14)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(verbatim: layer.title)
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                    Text(verbatim: layer.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(selected ? palette.navigationInk.opacity(0.85) : palette.secondaryInk)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .foregroundStyle(selected ? palette.navigationInk : palette.ink)
                            .background(selected ? palette.navigationSelection : palette.surfaceTint.opacity(0.65), in: RoundedRectangle(cornerRadius: 8))
                            .overlay {
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(selected ? palette.accent : palette.subtleBorder, lineWidth: 1)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("keepsake-box-inspector-\(layer.rawValue)")
                    }
                }
            }

            if let active = state.selectedLayer {
                Button {
                    AtelierSoundFeedback.play(.confirm, enabled: soundEnabled)
                    onLayerAction(active)
                } label: {
                    Label(active.actionTitle, systemImage: active.symbolName)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .controlSize(.small)
                .accessibilityIdentifier("keepsake-box-layer-action")
            }
        }
        .padding(10)
        .background(palette.paperElevated, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(palette.subtleBorder, lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private func controlDock(palette: WarmAlbumPalette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    AtelierSoundFeedback.play(.unfold, enabled: soundEnabled)
                    if let anim = ShiguangbuMotion.ceremonialUnfold(for: motionLevel) {
                        withAnimation(anim) { state.toggleExploded() }
                    } else {
                        state.toggleExploded()
                    }
                } label: {
                    Label(
                        state.isExploded ? "重组归位" : "拆解拾光结构",
                        systemImage: state.isExploded ? "arrow.down.right.and.arrow.up.left" : "square.3.layers.3d.down.right"
                    )
                    .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .controlSize(.small)
                .accessibilityIdentifier("keepsake-box-explode-toggle")

                HStack(spacing: 2) {
                    ForEach(KeepsakeBox3DState.MaterialStyle.allCases) { style in
                        let active = state.material == style
                        Button(style.displayName) {
                            AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                            if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                                withAnimation(anim) { state.setMaterial(style) }
                            } else {
                                state.setMaterial(style)
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.caption.weight(active ? .semibold : .medium))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .foregroundStyle(active ? palette.navigationInk : palette.ink)
                        .background(active ? palette.navigationSelection : Color.clear, in: Capsule())
                        .accessibilityAddTraits(active ? .isSelected : [])
                        .accessibilityIdentifier("keepsake-box-material-\(style.rawValue)")
                    }
                }
                .padding(2)
                .background(palette.surfaceTint, in: Capsule())
                .overlay { Capsule().strokeBorder(palette.subtleBorder, lineWidth: 1) }

                Divider().frame(height: 16)

                HStack(spacing: 4) {
                    Button {
                        state.adjustZoom(by: -0.15)
                    } label: { Image(systemName: "minus.magnifyingglass") }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("缩小拾光盒")
                    .accessibilityLabel("缩小拾光盒")
                    .accessibilityIdentifier("keepsake-box-zoom-out")

                    Button {
                        state.adjustZoom(by: 0.15)
                    } label: { Image(systemName: "plus.magnifyingglass") }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("放大拾光盒")
                    .accessibilityLabel("放大拾光盒")
                    .accessibilityIdentifier("keepsake-box-zoom-in")

                    Button {
                        state.rotate(deltaYaw: -45, deltaPitch: 0)
                    } label: { Image(systemName: "rotate.left") }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("向左旋转 45°")
                    .accessibilityLabel("向左旋转")
                    .accessibilityIdentifier("keepsake-box-rotate-left")

                    Button {
                        state.rotate(deltaYaw: 45, deltaPitch: 0)
                    } label: { Image(systemName: "rotate.right") }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("向右旋转 45°")
                    .accessibilityLabel("向右旋转")
                    .accessibilityIdentifier("keepsake-box-rotate-right")
                }

                Divider().frame(height: 16)

                Button("重置视角", systemImage: "arrow.counterclockwise") {
                    resetCameraAnimated()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("keepsake-box-reset")
            }
            .padding(.vertical, 2)
        }
    }

    private func resetCameraAnimated() {
        AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
        if let anim = ShiguangbuMotion.ceremonialUnfold(for: motionLevel) {
            withAnimation(anim) { state.resetCamera() }
        } else {
            state.resetCamera()
        }
    }
}
