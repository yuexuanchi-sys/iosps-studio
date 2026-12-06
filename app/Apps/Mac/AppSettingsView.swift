import AppKit
import DesignSystem
import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// Unified visual control center providing Day/Night eye-care live miniature previews,
/// global UI scaling with visual scale ruler, 3-tier motion & offline micro-sound controls,
/// T-0104 local gift content import/reload, and Asset Library / Licenses entry points.
struct AppSettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.iospsInterfaceScale) private var interfaceScale
    @Environment(\.shiguangbuMotionLevel) private var effectiveMotionLevel

    enum SettingsAnchor: String, CaseIterable, Identifiable {
        case display = "display"
        case optical = "optical"
        case gift = "gift"
        case library = "library"

        var id: String { rawValue }
        var title: String {
            switch self {
            case .display: "护眼与缩放"
            case .optical: "动效与 3D 光学"
            case .gift: "音乐与生日素材"
            case .library: "素材库与许可"
            }
        }
        var symbol: String {
            switch self {
            case .display: "eye"
            case .optical: "cube.transparent"
            case .gift: "music.note"
            case .library: "book.closed"
            }
        }
    }

    @Bindable var displaySettings: AppDisplaySettings
    let birthday: BirthdayHomeSession
    let assetLibrary: StudioAssetLibrary
    let systemReduceMotionActive: Bool
    let onOpenAssetLibrary: () -> Void
    let onOpenAbout: () -> Void
    let onClose: () -> Void
    @State private var activeAnchor: SettingsAnchor = .display
    @State private var gpuReleaseNotice: String?

    var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        GeometryReader { geo in
            let showSidebar = geo.size.width >= 780
            VStack(spacing: 0) {
                header(palette: palette)
                Rectangle().fill(palette.subtleBorder).frame(height: 0.75)
                ScrollViewReader { proxy in
                    HStack(spacing: 0) {
                        if showSidebar {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("PREFERENCES")
                                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                    .tracking(1.5)
                                    .foregroundStyle(palette.secondaryInk)
                                    .padding(.horizontal, 10)
                                    .padding(.bottom, 6)
                                ForEach(SettingsAnchor.allCases) { anchor in
                                    let active = activeAnchor == anchor
                                    Button {
                                        activeAnchor = anchor
                                        if let anim = ShiguangbuMotion.tactileSnap(for: effectiveMotionLevel) {
                                            withAnimation(anim) { proxy.scrollTo(anchor.id, anchor: .top) }
                                        } else {
                                            proxy.scrollTo(anchor.id, anchor: .top)
                                        }
                                    } label: {
                                        HStack(spacing: 8) {
                                            Image(systemName: anchor.symbol)
                                                .font(.caption.weight(.medium))
                                                .foregroundStyle(active ? palette.accent : palette.secondaryInk)
                                                .frame(width: 16)
                                            Text(verbatim: anchor.title)
                                                .font(.subheadline.weight(active ? .semibold : .regular))
                                                .foregroundStyle(active ? palette.ink : palette.secondaryInk)
                                            Spacer()
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 8)
                                        .background(active ? palette.surfaceTint : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                                        .overlay(alignment: .leading) {
                                            if active {
                                                Rectangle().fill(palette.accent).frame(width: 2.5).padding(.vertical, 5)
                                            }
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                                Spacer()
                            }
                            .padding(14)
                            .frame(width: 176)
                            .background(palette.paper.opacity(0.62))

                            Rectangle().fill(palette.subtleBorder).frame(width: 0.75)
                        }

                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                eyeCareSection(palette: palette)
                                    .id(SettingsAnchor.display.id)
                                interfaceScaleSection(palette: palette)
                                motionAndSoundSection(palette: palette)
                                    .id(SettingsAnchor.optical.id)
                                giftContentSection(palette: palette)
                                    .id(SettingsAnchor.gift.id)
                                libraryAndLicenseSection(palette: palette)
                                    .id(SettingsAnchor.library.id)
                            }
                            .padding(20)
                            .frame(maxWidth: 820, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ArchivalPaperBackdrop(surface: .gallery) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("app-settings-view")
    }

    private func header(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Capsule()
                        .fill(LinearGradient(colors: [palette.copperGlow, palette.goldLeaf], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 20, height: 3)
                        .accessibilityHidden(true)
                    Text("拾光簿 · 视觉与偏好中心")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.accent)
                }
                Text("拾光簿设置")
                    .font(.system(size: AppInterfaceScale.scaledFont(22, by: interfaceScale, minSize: 18, maxSize: 30), weight: .semibold, design: .serif))
                    .foregroundStyle(palette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("settings-title")
            }
            Spacer()
            Button("返回主界面", action: onClose)
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("settings-close")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(palette.paper.opacity(0.88))
    }

    private func eyeCareSection(palette: WarmAlbumPalette) -> some View {
        settingsCard(title: "日间与夜间护眼设置", subtitle: "实时迷你界面预览 · 画布与导出像素绝对隔离", symbol: "eye", palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        ForEach(EyeCareMode.allCases) { mode in
                            eyeCareModeButton(mode, palette: palette)
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(EyeCareMode.allCases) { mode in
                            eyeCareModeButton(mode, palette: palette)
                        }
                    }
                }
                .disabled(displaySettings.autoScheduleByLocalTime)

                Toggle("按本地时间自动切换日间与夜间", isOn: $displaySettings.autoScheduleByLocalTime)
                    .accessibilityIdentifier("settings-eyecare-auto-schedule")

                if displaySettings.autoScheduleByLocalTime {
                    HStack(spacing: 14) {
                        Stepper(
                            "日间开始：\(String(format: "%02d:00", displaySettings.dayStartHour))",
                            value: $displaySettings.dayStartHour,
                            in: 4...12
                        )
                        .accessibilityIdentifier("settings-eyecare-day-hour")

                        Stepper(
                            "夜间开始：\(String(format: "%02d:00", displaySettings.nightStartHour))",
                            value: $displaySettings.nightStartHour,
                            in: 16...23
                        )
                        .accessibilityIdentifier("settings-eyecare-night-hour")
                    }
                    .font(.subheadline)
                }

                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield")
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                    Text("当前生效：\(displaySettings.effectiveMode().displayName) · 修图画布、视频监视器、导出颜色与原素材像素不受护眼设置影响。")
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("settings-eyecare-status")
                }
            }
        }
    }

    private func eyeCareModeButton(_ mode: EyeCareMode, palette: WarmAlbumPalette) -> some View {
        let selected = !displaySettings.autoScheduleByLocalTime && displaySettings.eyeCareMode == mode
        let previewPalette = previewPaletteForMode(mode)
        return Button {
            AtelierSoundFeedback.play(.tap, enabled: displaySettings.interactionSoundEnabled)
            if let animation = ShiguangbuMotion.tactileSnap(for: effectiveMotionLevel) {
                withAnimation(animation) {
                    displaySettings.autoScheduleByLocalTime = false
                    displaySettings.eyeCareMode = mode
                }
            } else {
                displaySettings.autoScheduleByLocalTime = false
                displaySettings.eyeCareMode = mode
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                // Live miniature UI preview thumbnail
                miniEyeCareThumbnail(previewPalette: previewPalette, isSystem: mode == .system)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(verbatim: mode.displayName)
                            .font(.subheadline.weight(.semibold))
                        Spacer(minLength: 0)
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(palette.navigationAccent)
                        }
                    }
                    Text(verbatim: mode.descriptionText)
                        .font(.caption2)
                        .foregroundStyle(selected ? palette.navigationInk.opacity(0.9) : palette.secondaryInk)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .foregroundStyle(selected ? palette.navigationInk : palette.ink)
            .background(
                selected ? palette.navigationSelection : palette.surfaceTint,
                in: RoundedRectangle(cornerRadius: 12)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(selected ? palette.accent : palette.border, lineWidth: selected ? 1.6 : 1)
            }
        }
        .buttonStyle(TactilePressButtonStyle(motionLevel: effectiveMotionLevel))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("settings-eyecare-\(mode.rawValue)")
    }

    private func previewPaletteForMode(_ mode: EyeCareMode) -> WarmAlbumPalette {
        switch mode {
        case .system: WarmAlbumPalette(colorScheme: colorScheme, surface: .keepsake, eyeCareTone: .standard)
        case .day: WarmAlbumPalette(colorScheme: .light, surface: .keepsake, eyeCareTone: .dayEyeCare)
        case .night: WarmAlbumPalette(colorScheme: .dark, surface: .keepsake, eyeCareTone: .nightEyeCare)
        }
    }

    private func miniEyeCareThumbnail(previewPalette: WarmAlbumPalette, isSystem: Bool) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 3) {
                Circle().fill(previewPalette.accent).frame(width: 4, height: 4)
                Capsule().fill(previewPalette.navigationSelection).frame(width: 24, height: 4)
                Capsule().fill(previewPalette.secondaryInk.opacity(0.35)).frame(width: 14, height: 4)
                Spacer(minLength: 0)
                if isSystem {
                    Image(systemName: "circle.lefthalf.filled")
                        .font(.system(size: 7))
                        .foregroundStyle(previewPalette.secondaryInk)
                }
            }
            .padding(.horizontal, 6)
            .padding(.top, 5)

            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(previewPalette.paper)
                    .overlay(alignment: .leading) {
                        VStack(alignment: .leading, spacing: 2.5) {
                            Capsule().fill(previewPalette.ink).frame(width: 28, height: 3)
                            Capsule().fill(previewPalette.secondaryInk.opacity(0.6)).frame(width: 38, height: 2)
                            Capsule().fill(previewPalette.buttonTint).frame(width: 16, height: 3.5)
                        }
                        .padding(5)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(previewPalette.border, lineWidth: 0.75)
                    }

                // Neutral gray canvas swatch demonstrating strict pixel isolation
                RoundedRectangle(cornerRadius: 4)
                    .fill(StudioPalette.canvas)
                    .frame(width: 26)
                    .overlay {
                        Circle()
                            .fill(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 10, height: 10)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75)
                    }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 5)
        }
        .frame(height: 48)
        .background(
            LinearGradient(
                colors: [previewPalette.backgroundHighlight, previewPalette.backgroundBase],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 8)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(previewPalette.subtleBorder, lineWidth: 0.75)
        }
        .accessibilityHidden(true)
    }

    private func interfaceScaleSection(palette: WarmAlbumPalette) -> some View {
        settingsCard(title: "全局界面缩放", subtitle: "与视频剪辑台同步持久化，画布与导出分辨率独立", symbol: "textformat.size", palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    KineticNumberText(
                        "当前比例：\(AppInterfaceScale.percentageLabel(for: displaySettings.interfaceScale))",
                        font: .subheadline.weight(.semibold),
                        color: palette.ink
                    )
                    .accessibilityIdentifier("settings-scale-value")
                    Spacer()
                    Button("恢复 100%") {
                        AtelierSoundFeedback.play(.tap, enabled: displaySettings.interactionSoundEnabled)
                        displaySettings.resetInterfaceScale()
                    }
                    .buttonStyle(.bordered)
                    .disabled(displaySettings.isDefaultScale)
                    .accessibilityIdentifier("settings-scale-reset")
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(AppInterfaceScale.presets, id: \.self) { preset in
                            let pct = Int((preset * 100).rounded())
                            let active = abs(displaySettings.interfaceScale - preset) < 0.01
                            Button(pct == 100 ? "100%" : "\(pct)%") {
                                AtelierSoundFeedback.play(.tap, enabled: displaySettings.interactionSoundEnabled)
                                displaySettings.interfaceScale = preset
                            }
                            .buttonStyle(.plain)
                            .font(.caption.weight(active ? .semibold : .medium).monospacedDigit())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .foregroundStyle(active ? Color.white : palette.ink)
                            .background(active ? palette.buttonTint : palette.surfaceTint, in: Capsule())
                            .overlay {
                                Capsule().strokeBorder(active ? palette.buttonTint : palette.border, lineWidth: 1)
                            }
                            .accessibilityAddTraits(active ? .isSelected : [])
                            .accessibilityIdentifier("settings-scale-\(pct)")
                        }
                    }
                    .padding(.vertical, 2)
                }

                // Scale precision ruler bar + slider
                VStack(spacing: 4) {
                    HStack(spacing: 10) {
                        Text("85%").font(.caption2.monospacedDigit()).foregroundStyle(palette.secondaryInk)
                        Slider(
                            value: $displaySettings.interfaceScale,
                            in: AppInterfaceScale.minScale...AppInterfaceScale.maxScale,
                            step: 0.05
                        )
                        .accessibilityLabel("全局界面缩放比例")
                        .accessibilityIdentifier("settings-scale-slider")
                        Text("150%").font(.caption2.monospacedDigit()).foregroundStyle(palette.secondaryInk)
                    }
                    HStack(spacing: 0) {
                        ForEach(0..<14, id: \.self) { tick in
                            Rectangle()
                                .fill(tick == 3 ? palette.accent : palette.secondaryInk.opacity(0.35))
                                .frame(width: tick == 3 ? 2 : 1, height: tick == 3 ? 8 : (tick.isMultiple(of: 2) ? 6 : 4))
                            if tick < 13 {
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(.horizontal, 34)
                    .accessibilityHidden(true)
                }

                // Live typography & control sample preview card
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("拾光簿 · 实时排版比例预览")
                            .font(.system(size: AppInterfaceScale.scaledFont(14, by: displaySettings.interfaceScale, minSize: 12, maxSize: 21), weight: .semibold, design: .serif))
                            .foregroundStyle(palette.ink)
                        Text("正文与操作标签会随比例平滑缩放，两档窗口自动重排。")
                            .font(.system(size: AppInterfaceScale.scaledFont(11.5, by: displaySettings.interfaceScale, minSize: 10, maxSize: 17)))
                            .foregroundStyle(palette.secondaryInk)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 6)
                    Text(AppInterfaceScale.percentageLabel(for: displaySettings.interfaceScale))
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(palette.paperElevated, in: Capsule())
                        .overlay { Capsule().strokeBorder(palette.border, lineWidth: 1) }
                }
                .padding(10)
                .background(palette.surfaceTint.opacity(0.7), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityIdentifier("settings-scale-preview")

                Text("全局缩放与视频剪辑中的界面大小同步持久化；照片画布缩放、时间轴缩放与导出分辨率均保持各自独立。")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func motionAndSoundSection(palette: WarmAlbumPalette) -> some View {
        settingsCard(title: "动效等级与轻音反馈", subtitle: "自动联动系统「减弱动态效果」，交互微音纯离线合成不串音", symbol: "sparkles", palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        ForEach(MotionLevel.allCases) { level in
                            motionLevelCard(level, palette: palette)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(MotionLevel.allCases) { level in
                            motionLevelCard(level, palette: palette)
                        }
                    }
                }

                HStack(spacing: 6) {
                    Image(systemName: systemReduceMotionActive ? "figure.walk.motion" : "wand.and.stars")
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                    Text(
                        systemReduceMotionActive
                            ? "系统已开启「减弱动态效果」，当前自动强制生效：静态护眼。"
                            : "当前生效动效等级：\(effectiveMotionLevel.displayName)。"
                    )
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .accessibilityIdentifier("settings-motion-status")
                }

                Divider()

                HStack(spacing: 10) {
                    Toggle(isOn: $displaySettings.interactionSoundEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("开启纯离线交互轻微音效")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(palette.ink)
                            Text("翻页、切换章节与拆解拾光盒时播放柔和木质轻音；播放生日音乐或剪辑音频时自动避让。")
                                .font(.caption2)
                                .foregroundStyle(palette.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .toggleStyle(.switch)
                    .tint(palette.buttonTint)
                    .accessibilityIdentifier("settings-interaction-sound-toggle")

                    Button("试听轻音") {
                        AtelierSoundFeedback.play(.unfold, enabled: true)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityIdentifier("settings-interaction-sound-test")
                }

                Divider()

                // V2 3D Optical Archive Stage Quality & On-Demand GPU Release
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("主页 3D 光学典藏引擎画质")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(palette.ink)
                            Text("离开首页进入修图或剪辑时自动休眠释放显存；也可在此按需降档或手动释放。")
                                .font(.caption2)
                                .foregroundStyle(palette.secondaryInk)
                        }
                        Spacer()
                        Button("释放 3D 显存") {
                            displaySettings.requestStageGPURelease()
                            gpuReleaseNotice = "已通知首页 3D 光学引擎休眠并释放显存。"
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .accessibilityIdentifier("settings-stage-release-gpu")
                    }

                    HStack(spacing: 8) {
                        ForEach(StageRenderQuality.allCases) { quality in
                            let selected = displaySettings.stageRenderQuality == quality
                            Button {
                                AtelierSoundFeedback.play(.tap, enabled: displaySettings.interactionSoundEnabled)
                                displaySettings.stageRenderQuality = quality
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: quality.displayName)
                                        .font(.caption.weight(.semibold))
                                    Text(verbatim: quality.descriptionText)
                                        .font(.caption2)
                                        .foregroundStyle(selected ? palette.navigationInk.opacity(0.88) : palette.secondaryInk)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .foregroundStyle(selected ? palette.navigationInk : palette.ink)
                                .background(selected ? palette.navigationSelection : palette.surfaceTint, in: RoundedRectangle(cornerRadius: 6))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 6)
                                        .strokeBorder(selected ? palette.accent : palette.subtleBorder, lineWidth: selected ? 1.2 : 0.8)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .accessibilityIdentifier("settings-stage-quality-\(quality.rawValue)")
                        }
                    }

                    if let gpuReleaseNotice {
                        Text(verbatim: gpuReleaseNotice)
                            .font(.caption2)
                            .foregroundStyle(palette.accent)
                            .accessibilityIdentifier("settings-stage-release-notice")
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settings-motion-section")
    }

    private func motionLevelCard(_ level: MotionLevel, palette: WarmAlbumPalette) -> some View {
        let selected = displaySettings.motionLevel == level
        return Button {
            AtelierSoundFeedback.play(.tap, enabled: displaySettings.interactionSoundEnabled)
            if let animation = ShiguangbuMotion.tactileSnap(for: effectiveMotionLevel) {
                withAnimation(animation) { displaySettings.motionLevel = level }
            } else {
                displaySettings.motionLevel = level
            }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: level.symbolName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(selected ? palette.navigationAccent : palette.accent)
                    Text(verbatim: level.displayName)
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(palette.navigationAccent)
                    }
                }
                Text(verbatim: level.descriptionText)
                    .font(.caption2)
                    .foregroundStyle(selected ? palette.navigationInk.opacity(0.9) : palette.secondaryInk)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .foregroundStyle(selected ? palette.navigationInk : palette.ink)
            .background(
                selected ? palette.navigationSelection : palette.surfaceTint,
                in: RoundedRectangle(cornerRadius: 10)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(selected ? palette.accent : palette.border, lineWidth: selected ? 1.5 : 1)
            }
        }
        .buttonStyle(TactilePressButtonStyle(motionLevel: effectiveMotionLevel))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("settings-motion-\(level.rawValue)")
    }

    private func giftContentSection(palette: WarmAlbumPalette) -> some View {
        settingsCard(title: "主页音乐与专属生日素材", subtitle: "本地生日歌、本机导入音频、按需 QQ 音乐与离线私密祝福", symbol: "gift", palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("当前主页曲目：\(birthday.isQQMusicConnected ? "QQ 音乐网页播放中" : birthday.audioStatus.sourceTitle)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(palette.ink)
                        Text("共 \(birthday.availableMusicTracks.count) 首离线可用曲目 · 默认仅启用预设生日歌，可在首页底部切换歌曲或按需连上官方 QQ 音乐。")
                            .font(.caption2)
                            .foregroundStyle(palette.secondaryInk)
                    }
                    Spacer()
                    Toggle("启动自动播放", isOn: Binding(
                        get: { birthday.homeMusicAutoplay },
                        set: { birthday.setHomeMusicAutoplay($0) }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .accessibilityIdentifier("settings-music-autoplay")
                }

                Divider()

                Text("专属素材状态：\(birthday.statusSummary)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.ink)
                    .accessibilityIdentifier("settings-gift-status")

                if let notice = birthday.lastImportNotice {
                    Text(verbatim: notice)
                        .font(.caption)
                        .foregroundStyle(palette.accent)
                        .accessibilityIdentifier("settings-gift-import-notice")
                }

                Text("导入后可在「生日主页」查看专属祝福文案、日期纪念与祝福音频，连点标题行小爱心 3 下（或按 ⌘⇧E）可翻阅多签悄悄话。私人内容仅存本机，绝不上传。")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        giftActionButtons(palette: palette)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        giftActionButtons(palette: palette)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func giftActionButtons(palette: WarmAlbumPalette) -> some View {
        Button("从文件夹导入生日素材…", systemImage: "folder.badge.plus") {
            Task { await pickGiftFolder() }
        }
        .buttonStyle(.borderedProminent)
        .tint(palette.buttonTint)
        .accessibilityIdentifier("settings-gift-import-folder")

        Button("重新加载生日素材", systemImage: "arrow.clockwise") {
            birthday.reload()
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier("settings-gift-reload")
    }

    private func libraryAndLicenseSection(palette: WarmAlbumPalette) -> some View {
        settingsCard(title: "素材库与开源许可", subtitle: "离线贴纸、.cube LUT 与藏书票许可致谢", symbol: "square.grid.2x2", palette: palette) {
            VStack(alignment: .leading, spacing: 8) {
                Text("已收录 \(assetLibrary.allStickers.count) 枚贴纸、\(assetLibrary.allLUTs.count) 套 .cube LUT、\(assetLibrary.allEffectPresets.count) 套特效预设，以及修图/短片/剪辑跨模块模板。")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button("打开素材与模板库", systemImage: "square.grid.2x2", action: onOpenAssetLibrary)
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("settings-open-asset-library")
                    Button("查看许可与致谢", systemImage: "doc.text", action: onOpenAbout)
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("settings-open-about")
                }
            }
        }
    }

    private func settingsCard<Content: View>(
        title: String,
        subtitle: String,
        symbol: String,
        palette: WarmAlbumPalette,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .frame(width: 26, height: 26)
                    .background(palette.surfaceTint, in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: title)
                        .font(.headline)
                        .foregroundStyle(palette.ink)
                    Text(verbatim: subtitle)
                        .font(.caption2)
                        .foregroundStyle(palette.secondaryInk)
                }
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.paper.opacity(0.86), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(palette.subtleBorder, lineWidth: 0.8)
                .allowsHitTesting(false)
        }
    }

    private func pickGiftFolder() async {
        #if DEBUG
        if let fixturePath = ProcessInfo.processInfo.environment["IOSPS_TEST_GIFT_IMPORT_SOURCE"], !fixturePath.isEmpty {
            _ = birthday.importGiftFolder(from: URL(fileURLWithPath: fixturePath, isDirectory: true))
            return
        }
        #endif
        let panel = NSOpenPanel()
        panel.title = "选择包含 memories.json 的生日素材文件夹"
        panel.prompt = "导入"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        let response: NSApplication.ModalResponse = if let window = NSApp.keyWindow {
            await panel.beginSheetModal(for: window)
        } else {
            await panel.begin()
        }
        guard response == .OK, let folder = panel.url else { return }
        _ = birthday.importGiftFolder(from: folder)
    }
}
