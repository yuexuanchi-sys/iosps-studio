import AppKit
import DesignSystem
import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// Unified Settings page providing Day/Night eye-care controls, Global UI scaling,
/// T-0104 local gift content import/reload, and Asset Library / Licenses entry points.
struct AppSettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.iospsInterfaceScale) private var interfaceScale

    @Bindable var displaySettings: AppDisplaySettings
    let birthday: BirthdayHomeSession
    let assetLibrary: StudioAssetLibrary
    let onOpenAssetLibrary: () -> Void
    let onOpenAbout: () -> Void
    let onClose: () -> Void

    var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        VStack(spacing: 0) {
            header(palette: palette)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    eyeCareSection(palette: palette)
                    interfaceScaleSection(palette: palette)
                    giftContentSection(palette: palette)
                    libraryAndLicenseSection(palette: palette)
                }
                .padding(18)
                .frame(maxWidth: 860, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { WarmAlbumBackdrop(surface: .gallery) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("app-settings-view")
    }

    private func header(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 10) {
            Text("拾光簿设置")
                .font(.system(size: AppInterfaceScale.scaledFont(22, by: interfaceScale, minSize: 18, maxSize: 30), weight: .semibold, design: .serif))
                .foregroundStyle(palette.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("settings-title")
            Spacer()
            Button("返回主界面", action: onClose)
                .buttonStyle(.borderedProminent)
                .tint(palette.buttonTint)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("settings-close")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(palette.paper.opacity(0.86))
    }

    private func eyeCareSection(palette: WarmAlbumPalette) -> some View {
        settingsCard(title: "日间与夜间护眼设置", symbol: "eye", palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        ForEach(EyeCareMode.allCases) { mode in
                            eyeCareModeButton(mode, palette: palette)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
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
        return Button {
            displaySettings.autoScheduleByLocalTime = false
            displaySettings.eyeCareMode = mode
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(verbatim: mode.displayName)
                        .font(.subheadline.weight(.semibold))
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                    }
                }
                Text(verbatim: mode.descriptionText)
                    .font(.caption2)
                    .foregroundStyle(selected ? palette.navigationInk.opacity(0.9) : palette.secondaryInk)
                    .lineLimit(2)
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
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("settings-eyecare-\(mode.rawValue)")
    }

    private func interfaceScaleSection(palette: WarmAlbumPalette) -> some View {
        settingsCard(title: "全局界面缩放", symbol: "textformat.size", palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text("当前比例：\(AppInterfaceScale.percentageLabel(for: displaySettings.interfaceScale))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.ink)
                        .monospacedDigit()
                        .accessibilityIdentifier("settings-scale-value")
                    Spacer()
                    Button("恢复 100%") {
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
                                displaySettings.interfaceScale = preset
                            }
                            .buttonStyle(.plain)
                            .font(.caption.weight(active ? .semibold : .medium))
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

                Text("全局缩放与视频剪辑中的界面大小同步持久化；照片画布缩放、时间轴缩放与导出分辨率均保持各自独立。")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func giftContentSection(palette: WarmAlbumPalette) -> some View {
        settingsCard(title: "专属生日素材（本机私密存储）", symbol: "gift", palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                Text("当前状态：\(birthday.statusSummary)")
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
        settingsCard(title: "素材库与开源许可", symbol: "square.grid.2x2", palette: palette) {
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
        symbol: String,
        palette: WarmAlbumPalette,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .foregroundStyle(palette.ink)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(palette.border, lineWidth: 1)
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
