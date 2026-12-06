import AppKit
import CoreGraphics
import Foundation
import GiftKit
import SwiftUI

/// Commands emitted from the 360° Unified LightBox HUD down to the live WebGL `BoxScene`.
public enum BoxStageCommand: Equatable, Sendable {
    case setExploded(Bool)
    case setExplosionAmount(Double)
    case setMaterial(KeepsakeBox3DState.MaterialStyle)
    case setActiveLayer(KeepsakeBox3DState.LayerKind?)
    case setHoveredLayer(KeepsakeBox3DState.LayerKind?)
    case resetView
    case rotateRight
    case zoomIn
    case zoomOut
    case pan(dx: Double, dy: Double)
}

/// V2 Frameless 360° Unified Sculptural LightBox & Linked 6-Layer Disassembly Studio.
/// Overlays transparent architectural HUD controls directly on top of the live WebGL `BoxScene`
/// (which mounts the EXACT SAME LightBox entity as the Homepage Hall!) while automatically
/// providing a rich pure-SwiftUI interactive fallback in `staticEyeCare` / headless mode.
@MainActor
public struct KeepsakeBox3DView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @Environment(\.shiguangbuSoundFeedbackEnabled) private var soundEnabled

    @Binding var state: KeepsakeBox3DState
    let activeItem: ArchiveLightBoxItem
    let wishes: String
    let birthday: LocalDay?
    let metrics: GiftMetrics?
    let audio: BirthdayAudioStatus?
    let usesLiveWebGLStage: Bool
    let liveYawDegrees: Int?
    let liveZoomPercent: Int?
    let onStageCommand: ((BoxStageCommand) -> Void)?
    let onLayerAction: (KeepsakeBox3DState.LayerKind) -> Void
    let onClose: () -> Void

    @State private var explosionSlider: Double = 0
    @State private var hoveredLayer: KeepsakeBox3DState.LayerKind?
    @State private var dragBaseYaw: Double?
    @State private var dragBasePitch: Double?

    public init(
        state: Binding<KeepsakeBox3DState>,
        activeItem: ArchiveLightBoxItem = ArchiveLightBoxItem.defaultCoreModules(wishes: nil)[0],
        wishes: String,
        birthday: LocalDay?,
        metrics: GiftMetrics?,
        audio: BirthdayAudioStatus?,
        usesLiveWebGLStage: Bool = false,
        liveYawDegrees: Int? = nil,
        liveZoomPercent: Int? = nil,
        onStageCommand: ((BoxStageCommand) -> Void)? = nil,
        onLayerAction: @escaping (KeepsakeBox3DState.LayerKind) -> Void,
        onClose: @escaping () -> Void
    ) {
        _state = state
        self.activeItem = activeItem
        self.wishes = wishes
        self.birthday = birthday
        self.metrics = metrics
        self.audio = audio
        self.usesLiveWebGLStage = usesLiveWebGLStage
        self.liveYawDegrees = liveYawDegrees
        self.liveZoomPercent = liveZoomPercent
        self.onStageCommand = onStageCommand
        self.onLayerAction = onLayerAction
        self.onClose = onClose
    }

    public var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        ZStack {
            // Pure-SwiftUI fallback turntable ONLY when live WebGL2 canvas is inactive (e.g. staticEyeCare)
            if !usesLiveWebGLStage {
                staticFallbackStage(palette: palette)
                    .padding(.trailing, 250)
            }

            // Frameless architectural spatial HUD floating transparently around the 3D LightBox
            VStack(spacing: 0) {
                topSpatialHeader(palette: palette)

                Spacer(minLength: 8)

                HStack(alignment: .center) {
                    Spacer()
                    rightAssemblyInspector(palette: palette)
                        .frame(width: 248)
                }

                Spacer(minLength: 8)

                bottomFloatingDock(palette: palette)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("keepsake-box-3d-view")
        .onAppear {
            explosionSlider = state.isExploded ? 1.0 : 0.0
        }
        .onChange(of: state.isExploded) { _, newValue in
            explosionSlider = newValue ? 1.0 : 0.0
        }
        .onKeyPress(.escape) {
            onClose()
            return .handled
        }
        .onKeyPress(.home) {
            resetCamera()
            return .handled
        }
    }

    private func topSpatialHeader(palette: WarmAlbumPalette) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Button(action: onClose) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.left")
                            .font(.caption.weight(.semibold))
                        Text("返回典藏大厅")
                            .font(.subheadline.weight(.medium))
                        Text("ESC")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1.5)
                            .overlay {
                                RoundedRectangle(cornerRadius: 3)
                                    .strokeBorder(palette.border, lineWidth: 0.7)
                            }
                    }
                    .foregroundStyle(palette.ink)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("keepsake-box-close")

                Text("SHIGUANGBU / OBJECT STUDY · \(activeItem.code)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(1.6)
                    .foregroundStyle(palette.accent)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("360° 端详与拆解拾光盒")
                        .font(.system(size: 20, weight: .regular, design: .serif))
                        .foregroundStyle(palette.ink)
                        .accessibilityIdentifier("keepsake-box-title")
                    Text("· \(activeItem.title)")
                        .font(.subheadline)
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    KineticNumberText(
                        String(format: "偏航 %03d°", liveYawDegrees ?? state.normalizedYawDisplay),
                        font: .system(size: 11, weight: .medium, design: .monospaced),
                        color: palette.secondaryInk
                    )
                    .accessibilityIdentifier("keepsake-box-yaw-label")

                    KineticNumberText(
                        String(format: "缩放 %d%%", liveZoomPercent ?? state.zoomPercentage),
                        font: .system(size: 11, weight: .medium, design: .monospaced),
                        color: palette.secondaryInk
                    )
                    .accessibilityIdentifier("keepsake-box-zoom-label")

                    Text("360°")
                        .font(.system(size: 24, weight: .light, design: .monospaced))
                        .foregroundStyle(palette.ink)
                }

                // Hairline Clear Glass / Frosted Paper switch (preserves camera angle & explosion state!)
                HStack(spacing: 4) {
                    Text(verbatim: state.material.displayName)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.accent)
                        .padding(.trailing, 4)
                        .accessibilityIdentifier("keepsake-box-material-badge")

                    ForEach(KeepsakeBox3DState.MaterialStyle.allCases) { style in
                        let selected = state.material == style
                        Button {
                            AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                            state.setMaterial(style)
                            onStageCommand?(.setMaterial(style))
                        } label: {
                            Text(verbatim: style.displayName)
                                .font(.caption.weight(selected ? .semibold : .regular))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .foregroundStyle(selected ? palette.navigationInk : palette.ink)
                                .background(selected ? palette.navigationSelection : palette.paper.opacity(0.65), in: RoundedRectangle(cornerRadius: 4))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 4)
                                        .strokeBorder(selected ? palette.accent : palette.subtleBorder, lineWidth: 0.8)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("keepsake-box-material-\(style.rawValue)")
                    }
                }
            }
        }
    }

    private func rightAssemblyInspector(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("ASSEMBLY · 六层联动结构")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundStyle(palette.secondaryInk)
                Spacer()
                Text(state.isExploded ? "已拆解" : "已合拢")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(state.isExploded ? palette.accent : palette.secondaryInk)
                    .accessibilityIdentifier("keepsake-box-exploded-badge")
            }

            Rectangle()
                .fill(palette.subtleBorder)
                .frame(height: 0.75)

            VStack(spacing: 3) {
                ForEach(KeepsakeBox3DState.LayerKind.allCases) { layer in
                    let isSelected = state.selectedLayer == layer
                    let isHovered = hoveredLayer == layer
                    let meta = layerDisplayMeta(for: layer)

                    Button {
                        AtelierSoundFeedback.play(.chapterTick, enabled: soundEnabled)
                        if !state.isExploded {
                            state.setExploded(true)
                            onStageCommand?(.setExploded(true))
                        }
                        state.selectedLayer = layer
                        onStageCommand?(.setActiveLayer(layer))
                    } label: {
                        HStack(spacing: 9) {
                            Text(verbatim: layer.code)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(isSelected ? palette.accent : palette.secondaryInk)
                                .frame(width: 20, alignment: .leading)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: meta.title)
                                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                                    .foregroundStyle(palette.ink)
                                    .lineLimit(1)
                                Text(verbatim: meta.en)
                                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                                    .foregroundStyle(palette.secondaryInk)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            if isSelected {
                                Circle()
                                    .fill(palette.accent)
                                    .frame(width: 5, height: 5)
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6.5)
                        .background(
                            (isSelected ? palette.surfaceTint.opacity(0.92) : (isHovered ? palette.paper.opacity(0.55) : Color.clear)),
                            in: RoundedRectangle(cornerRadius: 5)
                        )
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(isSelected ? palette.accent.opacity(0.65) : palette.subtleBorder.opacity(0.6))
                                .frame(height: 0.6)
                        }
                    }
                    .buttonStyle(.plain)
                    .onHover { over in
                        hoveredLayer = over ? layer : nil
                        onStageCommand?(.setHoveredLayer(over ? layer : nil))
                    }
                    .accessibilityIdentifier("keepsake-box-inspector-\(layer.rawValue)")
                }
            }

            // Live linked content & direct action panel for the selected physical layer!
            if let activeLayer = state.selectedLayer {
                let meta = layerDisplayMeta(for: activeLayer)
                VStack(alignment: .leading, spacing: 7) {
                    Text(verbatim: meta.liveDetail)
                        .font(.caption)
                        .foregroundStyle(palette.ink.opacity(0.88))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)

                    Button {
                        AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
                        if activeLayer == .outerHaloGlass {
                            state.toggleMaterial()
                            onStageCommand?(.setMaterial(state.material))
                        } else {
                            onLayerAction(activeLayer)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(verbatim: meta.actionTitle)
                                .font(.caption.weight(.semibold))
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(palette.accent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("keepsake-box-layer-action")
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.paper.opacity(0.82), in: RoundedRectangle(cornerRadius: 6))
                .overlay {
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(palette.subtleBorder, lineWidth: 0.8)
                }
            }
        }
        .padding(12)
        .background(palette.paper.opacity(0.68), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(palette.subtleBorder, lineWidth: 0.75)
        }
    }

    private func bottomFloatingDock(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 12) {
            Text("拖动 360° 旋转 · 滚轮缩放 · 点击任意物理夹层联动操作")
                .font(.system(size: 11))
                .foregroundStyle(palette.secondaryInk)
                .lineLimit(1)

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                Button {
                    AtelierSoundFeedback.play(.unfold, enabled: soundEnabled)
                    state.toggleExploded()
                    onStageCommand?(.setExploded(state.isExploded))
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: state.isExploded ? "square.stack.3d.down.right" : "square.stack.3d.up")
                            .font(.caption.weight(.semibold))
                        Text(state.isExploded ? "一键重组" : "拆解拾光盒")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(palette.navigationInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(palette.navigationSelection, in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("keepsake-box-explode-toggle")

                // Continuous axial spread slider for silky physical disassembly inspection
                Slider(value: $explosionSlider, in: 0...1) { _ in }
                    .frame(width: 82)
                    .controlSize(.mini)
                    .tint(palette.accent)
                    .onChange(of: explosionSlider) { _, newValue in
                        let nowExploded = newValue >= 0.5
                        if state.isExploded != nowExploded {
                            state.setExploded(nowExploded)
                        }
                        onStageCommand?(.setExplosionAmount(newValue))
                    }
                    .accessibilityLabel("拆解展开幅度")
                    .accessibilityIdentifier("keepsake-box-spread-slider")

                Rectangle()
                    .fill(palette.subtleBorder)
                    .frame(width: 0.75, height: 16)

                Button {
                    state.rotate(deltaYaw: 28, deltaPitch: 0)
                    onStageCommand?(.rotateRight)
                } label: {
                    Image(systemName: "rotate.right")
                        .font(.caption)
                        .foregroundStyle(palette.ink)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .help("旋转视角")
                .accessibilityIdentifier("keepsake-box-rotate-right")

                Button {
                    state.adjustZoom(by: 0.15)
                    onStageCommand?(.zoomIn)
                } label: {
                    Image(systemName: "plus.magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(palette.ink)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .help("放大")
                .accessibilityIdentifier("keepsake-box-zoom-in")

                Button {
                    state.adjustZoom(by: -0.15)
                    onStageCommand?(.zoomOut)
                } label: {
                    Image(systemName: "minus.magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(palette.ink)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .help("缩小")
                .accessibilityIdentifier("keepsake-box-zoom-out")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(palette.paper.opacity(0.84), in: RoundedRectangle(cornerRadius: 7))
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(palette.subtleBorder, lineWidth: 0.8)
            }

            Button("复位视角 ↗", action: resetCamera)
                .buttonStyle(.plain)
                .font(.caption.weight(.medium))
                .foregroundStyle(palette.ink)
                .accessibilityIdentifier("keepsake-box-reset")
        }
    }

    private func layerDisplayMeta(for layer: KeepsakeBox3DState.LayerKind) -> (title: String, en: String, liveDetail: String, actionTitle: String) {
        switch layer {
        case .outerHaloGlass:
            return (
                "光学护封罩",
                "OPTICAL COVER",
                "当前材质：\(state.material.displayName)。点击立即在澄澈玻璃与磨砂宣纸间无损切换。",
                "切换为\(state.material == .clearGlass ? "磨砂宣纸" : "澄澈玻璃")"
            )
        case .goldSpinePlate:
            return (
                "黄铜铭框与紧固件",
                "BRASS BEZEL & PLAQUE",
                "编号 \(activeItem.code) · \(activeItem.category) · \(activeItem.dateLabel)。四角沉头六角黄铜螺钉封装。",
                "回到档案介绍页"
            )
        case .blessingLetter:
            return (
                "雕塑折光光圈环",
                "APERTURE OPTICS",
                activeItem.kind == .memory
                    ? "无遮挡香槟铜博物馆画框装裱，完整呈现你的回忆照片。"
                    : "车削陶瓷与拉丝香槟铜同心光学光圈，可直达全屏庆生仪式。",
                "进入全屏庆生"
            )
        case .candleWishArt:
            return (
                "实景影像片芯",
                "ARCHIVAL PHOTO PLATE",
                activeItem.kind == .memory
                    ? "承载回忆照片「\(activeItem.title)」\(activeItem.resolutionLabel.map { "（\($0)）" } ?? "")。"
                    : "承载「\(activeItem.title)」光学典藏内芯，可直达该模块或心愿墙。",
                activeItem.kind == .memory ? "在修图工坊打开此作品" : "打开心愿手札墙"
            )
        case .secretEggSlip:
            return (
                "拾光手记与封蜡密笺",
                "STORY VELLUM & WAX SEAL",
                activeItem.story,
                "翻阅和纸悄悄话密笺"
            )
        case .musicBoxBase:
            let musicState = audio?.isPlaying == true ? "音筒正在实时旋动 · \(audio?.sourceTitle ?? "")" : "已暂停 · 点击驱动底层黄铜八音盒旋动"
            return (
                "典藏基底与八音盒机芯",
                "ACOUSTIC MUSIC CARRIER",
                musicState,
                audio?.isPlaying == true ? "暂停主页音乐" : "播放主页音乐"
            )
        }
    }

    private func resetCamera() {
        AtelierSoundFeedback.play(.tap, enabled: soundEnabled)
        state.resetCamera()
        onStageCommand?(.resetView)
    }

    /// Pure-SwiftUI fallback view rendered only when WebGL stage is disabled (Static Eye Care / Reduce Motion).
    private func staticFallbackStage(palette: WarmAlbumPalette) -> some View {
        let projected = state.projectedLayers(separation: state.isExploded ? 40.0 : 5.0)
        let focalLayer = state.selectedLayer ?? projected.last?.layer
        return ZStack {
            ForEach(projected, id: \.layer) { item in
                let isSelected = state.selectedLayer == item.layer
                let isFocal = item.layer == focalLayer
                let meta = layerDisplayMeta(for: item.layer)
                RoundedRectangle(cornerRadius: 10)
                    .fill(
                        item.layer == .outerHaloGlass
                            ? palette.paperElevated.opacity(state.material == .clearGlass ? 0.30 : 0.88)
                            : palette.paperElevated.opacity(isFocal ? 0.98 : 0.94)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(isSelected ? palette.accent : palette.goldLeaf.opacity(0.55), lineWidth: isSelected ? 2 : 1)
                    }
                    .overlay(alignment: isFocal ? .center : .bottomLeading) {
                        if isFocal {
                            VStack(spacing: 6) {
                                Text(verbatim: "\(item.layer.code) · \(meta.title)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(palette.ink)
                                if item.layer == .candleWishArt, let url = activeItem.photoURL, let nsImage = NSImage(contentsOf: url) {
                                    Image(nsImage: nsImage)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxHeight: 110)
                                } else {
                                    Text(verbatim: meta.liveDetail)
                                        .font(.caption2)
                                        .foregroundStyle(palette.secondaryInk)
                                        .multilineTextAlignment(.center)
                                        .lineLimit(3)
                                        .padding(.horizontal, 14)
                                }
                            }
                        } else if state.isExploded {
                            Text(verbatim: "\(item.layer.code) · \(meta.title)")
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(palette.secondaryInk)
                                .padding(.horizontal, 10)
                                .padding(.bottom, 6)
                        }
                    }
                    .frame(width: 268 * state.zoom, height: 186 * state.zoom)
                    .offset(x: item.offsetX, y: item.offsetY)
                    .zIndex(isFocal ? item.depthZ + 1000 : item.depthZ)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    if dragBaseYaw == nil {
                        dragBaseYaw = state.yawDegrees
                        dragBasePitch = state.pitchDegrees
                    }
                    let baseY = dragBaseYaw ?? state.yawDegrees
                    let baseP = dragBasePitch ?? state.pitchDegrees
                    state = KeepsakeBox3DState(
                        yawDegrees: baseY + Double(value.translation.width) * 0.6,
                        pitchDegrees: baseP - Double(value.translation.height) * 0.4,
                        zoom: state.zoom,
                        panOffset: state.panOffset,
                        material: state.material,
                        isExploded: state.isExploded,
                        selectedLayer: state.selectedLayer
                    )
                }
                .onEnded { _ in
                    dragBaseYaw = nil
                    dragBasePitch = nil
                }
        )
    }
}
