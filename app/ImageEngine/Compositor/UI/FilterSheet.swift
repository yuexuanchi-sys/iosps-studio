import AppKit
import SwiftUI

/// The open filter's panel: its settings, Preview, and Cancel / OK.
struct FilterSheet: View {
    @Bindable var session: EditorSession
    private var edit: FilterEdit? { session.filterEdit }
    private var settings: FilterSettings { edit?.settings ?? FilterSettings() }
    private func update(_ change: (inout FilterSettings) -> Void) {
        var value = settings
        change(&value)
        session.updateFilter(value, preview: edit?.preview ?? true)
    }

    private var isCameraRaw: Bool { edit?.kind == .cameraRaw }
    /// The widest slider title in the panel, so every slider starts and ends in the same place.
    @State private var labelWidth: CGFloat = 60

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch edit?.kind ?? .gaussianBlur {
            case .curves:
                CurvesControls(settings: Binding(get: { settings.curves }, set: { new in update { $0.curves = new } }))
            case .exposure:
                ColorPresetPicker(id: "exposure-preset", current: settings.exposure, values: \.exposure) {
                    var value = settings
                    value.exposure = $0
                    session.updateFilter(value, preview: true)
                }
                control("曝光", id: "exposure-exposure", \.exposure.exposure, range: ExposureSettings.exposureRange, unit: "", decimals: 2, logarithmic: false)
                control("偏移", id: "exposure-offset", \.exposure.offset, range: ExposureSettings.offsetRange, unit: "", decimals: 4, logarithmic: false)
                control("伽马", id: "exposure-gamma", \.exposure.gamma, range: ExposureSettings.gammaRange, unit: "", decimals: 2, logarithmic: true)
            case .gradientMap:
                GradientMapControls(settings: Binding(get: { settings.gradientMap }, set: { new in update { $0.gradientMap = new } }),
                                    pick: { session.openGradientMapColorPicker(highlights: $0) })
            case .blackWhite:
                // Each slider says how bright that family of colors becomes, as Photoshop's do.
                control("红色", id: "blackWhite-reds", \.blackWhite.reds, range: BlackWhiteSettings.range, unit: "%", decimals: 0, logarithmic: false, track: .luminance(0))
                control("黄色", id: "blackWhite-yellows", \.blackWhite.yellows, range: BlackWhiteSettings.range, unit: "%", decimals: 0, logarithmic: false, track: .luminance(60))
                control("绿色", id: "blackWhite-greens", \.blackWhite.greens, range: BlackWhiteSettings.range, unit: "%", decimals: 0, logarithmic: false, track: .luminance(120))
                control("青色", id: "blackWhite-cyans", \.blackWhite.cyans, range: BlackWhiteSettings.range, unit: "%", decimals: 0, logarithmic: false, track: .luminance(180))
                control("蓝色", id: "blackWhite-blues", \.blackWhite.blues, range: BlackWhiteSettings.range, unit: "%", decimals: 0, logarithmic: false, track: .luminance(240))
                control("品红", id: "blackWhite-magentas", \.blackWhite.magentas, range: BlackWhiteSettings.range, unit: "%", decimals: 0, logarithmic: false, track: .luminance(300))
                Toggle("着色", isOn: flag(\.blackWhite.tint))
                    .accessibilityIdentifier("filter-black-white-tint")
                    .help("保留明暗层次，为黑白照片着色。")
                if settings.blackWhite.tint {
                    control("色相", id: "blackWhite-tintHue", \.blackWhite.tintHue, range: 0...360, unit: "°", decimals: 0, logarithmic: false, track: .plain)
                    control("饱和度", id: "blackWhite-tintSaturation", \.blackWhite.tintSaturation, range: 0...100, unit: "%", decimals: 0, logarithmic: false,
                            track: .saturation(settings.blackWhite.tintHue))
                }
            case .cameraRaw:
                CameraRawControls(session: session)
                    .frame(maxHeight: .infinity, alignment: .top)
            case .basicAdjustments:
                BasicAdjustmentControls(
                    settings: Binding(get: { settings.basicAdjustments }, set: { new in update { $0.basicAdjustments = new } }),
                    previews: Binding(get: { edit?.preview ?? true }, set: { session.updateFilter(settings, preview: $0) })
                )
            case .lutFilter:
                LUTFilterControls(
                    settings: Binding(get: { settings.lutFilter }, set: { new in update { $0.lutFilter = new } }),
                    previews: Binding(get: { edit?.preview ?? true }, set: { session.updateFilter(settings, preview: $0) }),
                    previewSource: edit?.previewSource
                )
            case .portraitBeauty:
                BeautyFilterControls(
                    settings: Binding(get: { settings.portraitBeauty }, set: { new in update { $0.portraitBeauty = new } }),
                    previews: Binding(get: { edit?.preview ?? true }, set: { session.updateFilter(settings, preview: $0) })
                )
            case .colorBalance:
                ColorPresetPicker(id: "color-balance-preset", current: settings.colorBalance, values: \.colorBalance) {
                    var value = settings
                    value.colorBalance = $0
                    session.updateFilter(value, preview: true)
                }
                Text("阴影").font(.headline)
                control("青色／红色", id: "colorBalance-shadowCyanRed", \.colorBalance.shadowCyanRed, range: ColorBalanceSettings.range, unit: "", decimals: 0, logarithmic: false, track: Self.cyanRedTrack)
                control("品红／绿色", id: "colorBalance-shadowMagentaGreen", \.colorBalance.shadowMagentaGreen, range: ColorBalanceSettings.range, unit: "", decimals: 0, logarithmic: false, track: Self.magentaGreenTrack)
                control("黄色／蓝色", id: "colorBalance-shadowYellowBlue", \.colorBalance.shadowYellowBlue, range: ColorBalanceSettings.range, unit: "", decimals: 0, logarithmic: false, track: Self.yellowBlueTrack)
                Text("中间调").font(.headline)
                control("青色／红色", id: "colorBalance-midCyanRed", \.colorBalance.midCyanRed, range: ColorBalanceSettings.range, unit: "", decimals: 0, logarithmic: false, track: Self.cyanRedTrack)
                control("品红／绿色", id: "colorBalance-midMagentaGreen", \.colorBalance.midMagentaGreen, range: ColorBalanceSettings.range, unit: "", decimals: 0, logarithmic: false, track: Self.magentaGreenTrack)
                control("黄色／蓝色", id: "colorBalance-midYellowBlue", \.colorBalance.midYellowBlue, range: ColorBalanceSettings.range, unit: "", decimals: 0, logarithmic: false, track: Self.yellowBlueTrack)
                Text("高光").font(.headline)
                control("青色／红色", id: "colorBalance-highlightCyanRed", \.colorBalance.highlightCyanRed, range: ColorBalanceSettings.range, unit: "", decimals: 0, logarithmic: false, track: Self.cyanRedTrack)
                control("品红／绿色", id: "colorBalance-highlightMagentaGreen", \.colorBalance.highlightMagentaGreen, range: ColorBalanceSettings.range, unit: "", decimals: 0, logarithmic: false, track: Self.magentaGreenTrack)
                control("黄色／蓝色", id: "colorBalance-highlightYellowBlue", \.colorBalance.highlightYellowBlue, range: ColorBalanceSettings.range, unit: "", decimals: 0, logarithmic: false, track: Self.yellowBlueTrack)
                Toggle("保留亮度", isOn: flag(\.colorBalance.preserveLuminosity))
                    .accessibilityIdentifier("filter-color-balance-preserve-luminosity")
                    .help("改变色彩时保留每个像素原有的亮度。")
            case .grain:
                control("强度", id: "grain-amount", \.grain.amount, range: GrainSettings.amountRange, unit: "", decimals: 0, logarithmic: false)
                control("大小", id: "grain-size", \.grain.size, range: GrainSettings.sizeRange, unit: "px", decimals: 1, logarithmic: true)
                control("粗糙度", id: "grain-roughness", \.grain.roughness, range: GrainSettings.roughnessRange, unit: "", decimals: 0, logarithmic: false)
            case .removeBackground:
                Text("用图层蒙版隐藏背景并保留前景主体。随时可用画笔恢复背景。")
                    .fixedSize(horizontal: false, vertical: true)
                Picker("质量", selection: Binding(get: { settings.backgroundQuality },
                                                     set: { new in update { $0.backgroundQuality = new } })) {
                    ForEach(BackgroundQuality.allCases, id: \.self) { Text($0.displayName).tag($0)
                        .accessibilityIdentifier("filter-option-" + $0.rawValue) }
                }
                .pickerStyle(.segmented).labelsHidden()
                .accessibilityIdentifier("filter-background-quality")
                .help("快速模式直接提取主体。精细模式可保留毛发等边缘细节。")
                if settings.backgroundQuality == .advanced {
                    control("细化边缘", id: "refineEdges", \.refineEdges, range: 0...40, unit: "px", decimals: 0, logarithmic: false)
                        .help("让蒙版贴合真实边缘，保留毛发等细节。")
                    control("对比度", id: "matteContrast", \.matteContrast, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                        .help("减少主体薄边缘残留的背景。")
                    control("移动边缘", id: "shiftEdge", \.shiftEdge, range: -10...10, unit: "px", decimals: 0, logarithmic: false)
                        .help("收缩蒙版可去除背景杂边，也可扩展蒙版。")
                }
            case .contentAwareFill:
                Text("用当前图层的周围像素填充选区。")
                    .fixedSize(horizontal: false, vertical: true)
            case .gaussianBlur:
                control("半径", id: "radius", \.radius, range: 0.1...250, unit: "px", decimals: 1, logarithmic: true)
                Toggle("保留透明度", isOn: flag(\.preserveTransparency))
                    .accessibilityIdentifier("filter-preserve-transparency")
                    .help("只模糊颜色，保留图层的轮廓和透明度。")
            case .progressiveBlur:
                Text("在画布上拖动两个端点，设置模糊范围。")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Text("形状")
                    Picker("形状", selection: flag(\.progressiveRadial)) {
                        Text("线性").tag(false).accessibilityIdentifier("filter-shape-linear")
                        Text("径向").tag(true).accessibilityIdentifier("filter-shape-radial")
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                    .accessibilityIdentifier("filter-progressive-shape")
                    .help("线性沿直线渐变。径向从起点向四周渐变。")
                }
                control("起点模糊", id: "progressiveFrom", \.progressiveFrom, range: 0...250, unit: "px", decimals: 1, logarithmic: false)
                    .help("设置起点的模糊程度。")
                control("终点模糊", id: "progressiveTo", \.progressiveTo, range: 0...250, unit: "px", decimals: 1, logarithmic: false)
                    .help("设置终点及更远处的模糊程度。")
                Toggle("反转方向", isOn: flag(\.progressiveInverted))
                    .accessibilityIdentifier("filter-progressive-invert")
                    .help("交换起点与终点的模糊程度。")
            case .rgbSplit:
                HStack(spacing: 10) {
                    Text("形状")
                    Picker("形状", selection: flag(\.rgbSplitRadial)) {
                        Text("线性").tag(false).accessibilityIdentifier("filter-shape-linear")
                        Text("径向").tag(true).accessibilityIdentifier("filter-shape-radial")
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                    .accessibilityIdentifier("filter-rgb-shape")
                    .help("线性沿指定方向分离。径向从中心向外分离。")
                }
                if settings.rgbSplitRadial {
                    Text("在画布上点击或拖动，设置分离中心。")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                control("距离", id: "rgbSplitDistance", \.rgbSplitDistance, range: 0...200, unit: "px", decimals: 0, logarithmic: false)
                    .help("红色与蓝色向相反方向移动的距离。")
                control("模糊", id: "rgbSplitBlur", \.rgbSplitBlur, range: 0...400, unit: "px", decimals: 0, logarithmic: false)
                    .help("让分离的色彩沿方向拖出条纹。")
                if !settings.rgbSplitRadial {
                    control("角度", id: "rgbSplitAngle", \.rgbSplitAngle, range: -180...180, unit: "°", decimals: 0, logarithmic: false)
                        .help("设置色彩分离方向。")
                }
            case .lensEffects:
                ScrollView { VStack(alignment: .leading, spacing: 12) { lensEffectsControls } }
                    .frame(height: 280)
            case .rimLight:
                ScrollView { VStack(alignment: .leading, spacing: 10) { rimLightControls } }
                    .frame(height: 350)
            case .volumetricLight:
                volumetricLightControls
            case .motionBlur:
                control("角度", id: "angle", \.angle, range: -90...90, unit: "°", decimals: 0, logarithmic: false)
                control("距离", id: "distance", \.distance, range: 1...2000, unit: "px", decimals: 0, logarithmic: true)
            case .addNoise:
                control("强度", id: "amount", \.amount, range: 0.1...400, unit: "%", decimals: 1, logarithmic: true)
                HStack(spacing: 10) {
                    Text("分布")
                    Picker("分布", selection: flag(\.gaussian)) {
                        Text("均匀").tag(false).accessibilityIdentifier("filter-distribution-uniform")
                        Text("高斯").tag(true).accessibilityIdentifier("filter-distribution-gaussian")
                    }
                    .pickerStyle(.segmented).labelsHidden()
                    .accessibilityIdentifier("filter-noise-distribution")
                }
                Toggle("仅明暗", isOn: flag(\.monochromatic))
                    .accessibilityIdentifier("filter-noise-monochrome")
            case .dither:
                ScrollView { VStack(alignment: .leading, spacing: 12) { ditherControls } }
                    .frame(height: 310)
            case .scanlines:
                ScrollView { VStack(alignment: .leading, spacing: 10) { scanlinesControls } }
                    .frame(height: 410)
            case .vignette:
                HStack(spacing: 10) {
                    Text("颜色").frame(width: labelWidth, alignment: .leading)
                    Spacer()
                    Button { session.openVignetteColorPicker() } label: {
                        ColorSwatch(color: Color(.sRGB, red: settings.vignetteColor.red,
                                                 green: settings.vignetteColor.green, blue: settings.vignetteColor.blue))
                    }
                    .buttonStyle(.plain)
                    .help("选择暗角颜色。")
                    .accessibilityLabel("暗角颜色")
                    .accessibilityIdentifier("filter-vignette-color")
                }
                control("强度", id: "vignetteAmount", \.vignetteAmount, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                    .help("将指定颜色叠加到边缘，保留原有中心。")
                control("中点", id: "vignetteMidpoint", \.vignetteMidpoint, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                control("圆度", id: "vignetteRoundness", \.vignetteRoundness, range: -100...100, unit: "", decimals: 0, logarithmic: false)
                control("羽化", id: "vignetteFeather", \.vignetteFeather, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                control("高光", id: "vignetteHighlights", \.vignetteHighlights, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                    .help("保护边缘附近的亮部。")
            case .sharpen:
                control("强度", id: "sharpenAmount", \.sharpenAmount, range: 0...300, unit: "%", decimals: 0, logarithmic: false)
                    .help("调节边缘和细节的清晰程度。")
                control("半径", id: "sharpenRadius", \.sharpenRadius, range: 0.1...20, unit: "px", decimals: 1, logarithmic: true)
                    .help("小半径突出细纹，大半径增强轮廓。")
            case .reduceNoise:
                control("强度", id: "reduceNoiseLuminance", \.reduceNoiseLuminance, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                    .help("平滑明暗噪点的强度。")
                control("保留细节", id: "reduceNoiseDetail", \.reduceNoiseDetail, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                    .help("降噪时保留的细纹和边缘细节。")
                control("彩色噪点", id: "reduceNoiseColor", \.reduceNoiseColor, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                    .help("平滑彩色噪点的强度。")
            case .bloomGlow:
                control("强度", id: "bloomAmount", \.bloomAmount, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                control("半径", id: "bloomRadius", \.bloomRadius, range: 1...150, unit: "px", decimals: 0, logarithmic: true)
                control("高光阈值", id: "bloom-threshold", \.bloomThreshold, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                    .help("提高阈值，让较亮的区域产生泛光。")
            case .tonalContrast:
                control("强度", id: "tonalAmount", \.tonalAmount, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                control("阴影", id: "tonalShadows", \.tonalShadows, range: -100...100, unit: "%", decimals: 0, logarithmic: false)
                control("中间调", id: "tonalMidtones", \.tonalMidtones, range: -100...100, unit: "%", decimals: 0, logarithmic: false)
                control("高光", id: "tonalHighlights", \.tonalHighlights, range: -100...100, unit: "%", decimals: 0, logarithmic: false)
                control("半径", id: "tonalRadius", \.tonalRadius, range: 1...100, unit: "px", decimals: 0, logarithmic: true)
            case .lensCorrection:
                control("校正畸变", id: "distortion", \.distortion, range: -100...100, unit: "", decimals: 0, logarithmic: false)
                Text("正值校正向外鼓起的线条，负值校正向内凹陷的线条。")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                control("红色偏移", id: "lens-red", \.lensRedCorrection, range: -100...100, unit: "%", decimals: 0, logarithmic: false)
                control("蓝色偏移", id: "lens-blue", \.lensBlueCorrection, range: -100...100, unit: "%", decimals: 0, logarithmic: false)
            }
            if edit?.kind != .basicAdjustments && edit?.kind != .lutFilter && edit?.kind != .portraitBeauty {
                Toggle("预览效果", isOn: Binding(get: { edit?.preview ?? true },
                                                set: { session.updateFilter(settings, preview: $0) }))
                    .accessibilityIdentifier("filter-preview")
            }
            if edit?.previewError != nil {
                Text("无法生成滤镜预览。请调整参数或换一张照片后重试。").foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            if session.adjustmentOriginal == nil && edit?.selection != nil {
                Text("仅应用于选区").font(.callout).foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                Button("取消") { session.cancelFilter() }.configuredNativeShortcut(.escape)
                    .accessibilityIdentifier("filter-cancel")
                // The utility beside the effect: the layer's own channels, unshifted, as layers for Export As › Channel Pack.
                // Not on an RGB Split adjustment layer, which has no pixels of its own to split.
                if edit?.kind == .rgbSplit, session.adjustmentOriginal == nil {
                    Button("拆分为图层") {
                        session.cancelFilter()
                        session.splitChannels()
                    }
                    .accessibilityIdentifier("filter-split-channels")
                    .help("将原图分成红、绿、蓝和透明度四个灰度图层。全透明像素下的色彩无法恢复。")
                }
                Spacer()
                // While the preview is being worked out (Remove Background's mask, Content-Aware Fill) OK waits, so
                // the panel says what it is waiting for rather than showing a disabled button and nothing else.
                // Only the slow filters say so: a quick preview (Dither, a blur) toggling this at every slider step would
                // make the panel flicker as it grows and shrinks.
                if edit?.committing == true || (edit?.preparing == true && edit?.kind.isAutomatic == true) {
                    ProgressView().controlSize(.small)
                    Text(edit?.committing == true ? "正在应用…" : "正在处理…")
                        .font(.callout).foregroundStyle(.secondary)
                } else if let edit, edit.preparing, edit.kind == .rimLight && !RimLighting.hasSubject(for: edit.hdrPreviewSource ?? edit.previewSource)
                            || edit.kind == .volumetricLight && !VolumetricLighting.hasLooked(for: edit.hdrPreviewSource ?? edit.previewSource) {
                    // Only the first preview, which finds the subject: relighting it afterwards is quick.
                    ProgressView().controlSize(.small)
                    Text("正在查找主体…").font(.callout).foregroundStyle(.secondary)
                }
                if edit?.kind == .volumetricLight {
                    Button("提取深度") { Task { await session.extractDepth() } }
                        .help("关闭滤镜并添加深度图层，白色表示近处，黑色表示远处。")
                        .accessibilityIdentifier("volumetric-extract-depth")
                        .disabled(volumetricWaiting)
                }
                Button("应用") { Task { await session.commitFilter() } }
                    .configuredNativeShortcut(.return).buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("filter-apply")
                    .disabled(edit?.kind.isAutomatic == true && (edit?.preparing == true || edit?.previewError != nil) || volumetricWaiting)
            }
        }
        .onPreferenceChange(LabelWidthKey.self) { labelWidth = max(60, $0) }
        .padding(24)
        // Volumetric Light's a little wider: Extract Depth shares the row with Cancel and OK.
        .frame(width: isCameraRaw ? FloatingPanelController.dockedWidth : panelWidth)
        .frame(maxHeight: isCameraRaw ? .infinity : nil, alignment: .top)
        .fixedSize(horizontal: false, vertical: !isCameraRaw)

        .disabled(edit?.committing == true)
        // Filter colors preview live while the app's color picker is open.
        .onChange(of: session.colorPicker?.color) { _, _ in
            session.previewGradientMapColor()
            session.previewVignetteColor()
            session.previewRimLightColor()
            session.previewVolumetricLightColor()
            session.previewDitherColor()
        }
    }

    private var panelWidth: CGFloat {
        switch edit?.kind {
        case .basicAdjustments, .lutFilter: 480
        case .volumetricLight, .portraitBeauty: 440
        default: 380
        }
    }

    @ViewBuilder private var ditherControls: some View {
        let dither = settings.dither
        Picker("样式", selection: Binding(get: { dither.style }, set: { new in update { $0.dither.style = new } })) {
            ForEach(DitherStyle.groups.indices, id: \.self) { group in
                if group > 0 { Divider() }
                ForEach(DitherStyle.groups[group], id: \.self) { Text($0.displayName).tag($0)
                        .accessibilityIdentifier("filter-option-" + $0.rawValue) }
            }
        }
        .accessibilityIdentifier("filter-dither-style")
        if dither.style.usesPixelSize {
        control("像素大小", id: "dither-pixelSize", \.dither.pixelSize, range: DitherSettings.pixelSizeRange, unit: "px", decimals: 0, logarithmic: false)
            .help("放大色块可模拟复古屏幕。")
        }
        if dither.style == .ascii {
            control("字符大小", id: "dither-textSize", \.dither.textSize, range: DitherSettings.textSizeRange, unit: "px", decimals: 0, logarithmic: false)
                .help("设置每行字符的高度。")
        }
        if dither.style.isHalftone {
            control("网格大小", id: "dither-cellSize", \.dither.cellSize, range: DitherSettings.cellSizeRange, unit: "px", decimals: 0, logarithmic: false)
        }
        if dither.style.isHalftone {
            control("角度", id: "dither-angle", \.dither.angle, range: -90...90, unit: "°", decimals: 0, logarithmic: false)
        }
        if dither.style == .ascii {
            HStack(spacing: 10) {
                Text("字符")
                TextField("字符", text: Binding(get: { dither.characters }, set: { new in update { $0.dither.characters = new } }))
                    .textFieldStyle(.roundedBorder).font(.body.monospaced())
                    .accessibilityIdentifier("filter-dither-characters")
            }
            .help("输入绘制用的字符。每处采用与明暗最接近的字符。")
        }
        if dither.style.hasTones {
            control("色阶数", id: "dither-levels", \.dither.levels, range: DitherSettings.levelsRange, unit: "", decimals: 0, logarithmic: false)
                .help("每个通道的色阶数量。设为 2 时仅保留两级。")
        }
        if dither.style.diffuses {
            control("扩散", id: "dither-diffusion", \.dither.diffusion, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                .help("控制抖动误差向邻近像素扩散的程度。较低时色块更平整。")
        }
        control("浓淡", id: "dither-density", \.dither.density, range: -100...100, unit: "", decimals: 0, logarithmic: false)
            .help("调整抖动前的整体深浅。")
        control("对比度", id: "dither-contrast", \.dither.contrast, range: -100...100, unit: "", decimals: 0, logarithmic: false)
        // A menu, like Style: the three choices as segments are wider than the panel, which then flips between
        // squeezing the row and wrapping it, resizing itself at every slider step.
        Picker("配色", selection: Binding(get: { dither.colors }, set: { new in update { $0.dither.colors = new } })) {
            ForEach(DitherColors.allCases, id: \.self) { Text($0.displayName).tag($0)
                        .accessibilityIdentifier("filter-option-" + $0.rawValue) }
        }
        .fixedSize()
        .accessibilityIdentifier("filter-dither-colors")
        if dither.colors == .twoColors {
            HStack(spacing: 8) {
                Text("暗部")
                swatch(dither.dark, id: "dither-dark", help: "选择暗部颜色。") { session.openDitherColorPicker(light: false) }
                Text("亮部").padding(.leading, 10)
                swatch(dither.light, id: "dither-light", help: "选择亮部颜色。") { session.openDitherColorPicker(light: true) }
                Spacer()
            }
        }
        if dither.pixelSize > 1, dither.style.usesPixelSize {
            Picker("像素形状", selection: Binding(get: { dither.pixelShape }, set: { new in update { $0.dither.pixelShape = new } })) {
                ForEach(DitherPixelShape.allCases, id: \.self) { Text($0.displayName).tag($0)
                        .accessibilityIdentifier("filter-option-" + $0.rawValue) }
            }
            .fixedSize()
            .accessibilityIdentifier("filter-dither-pixel-shape")
            .help("将放大的像素绘成方块或圆点。")
        }
        if dither.style.drawsMarks {
            Toggle("深底亮纹", isOn: flag(\.dither.lightOnDark))
                .accessibilityIdentifier("filter-dither-light-on-dark")
                .help("在深色底上绘制亮纹，模拟发光屏幕。")
        }
    }

    @ViewBuilder private var scanlinesControls: some View {
        let lines = settings.scanlines
        Picker("方向", selection: flag(\.scanlines.vertical)) {
            Text("横向").tag(false).accessibilityIdentifier("scanline-horizontal")
            Text("纵向").tag(true).accessibilityIdentifier("scanline-vertical")
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("scanline-direction")
        control("行距", id: "scanlines-lineSpacing", \.scanlines.lineSpacing, range: ScanlinesSettings.lineSpacingRange, unit: "px", decimals: 0, logarithmic: false)
            .help("设置相邻扫描线的间距。")
        control("线宽", id: "scanlines-thickness", \.scanlines.thickness, range: 5...100, unit: "%", decimals: 0, logarithmic: false)
            .help("设置亮线占据行距的比例。暗处的线条更细。")
        control("发光", id: "scanlines-glow", \.scanlines.glow, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("模拟显像管扫描线周围的发光。")
        control("点状", id: "scanlines-dots", \.scanlines.dots, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("暗处的扫描线变成点，亮处平滑过渡为实线。")
        control("起伏", id: "scanlines-displace", \.scanlines.displace, range: ScanlinesSettings.displaceRange, unit: "px", decimals: 0, logarithmic: false)
            .help("让扫描线随亮度向上或向下弯曲。")
        control("平滑度", id: "scanlines-smoothness", \.scanlines.smoothness, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("平滑扫描线随亮度起伏时的棱角。")
        control("阈值", id: "scanlines-threshold", \.scanlines.threshold, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("低于此亮度时保留暗底，不绘制扫描线。")
        control("抖动", id: "scanlines-wobble", \.scanlines.wobble, range: ScanlinesSettings.wobbleRange, unit: "px", decimals: 0, logarithmic: false)
            .help("让扫描线左右摆动，模拟旧屏幕信号不稳。")
        control("色偏", id: "scanlines-split", \.scanlines.split, range: ScanlinesSettings.splitRange, unit: "px", decimals: 0, logarithmic: false)
            .help("将红色与蓝色错开，形成彩色边缘。")
        control("浓淡", id: "scanlines-density", \.scanlines.density, range: -100...100, unit: "", decimals: 0, logarithmic: false)
            .help("绘制扫描线前调节整体明暗。")
        control("对比度", id: "scanlines-contrast", \.scanlines.contrast, range: -100...100, unit: "", decimals: 0, logarithmic: false)
        control("黑位", id: "scanlines-blackLevel", \.scanlines.blackLevel, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("设置纯黑区域的扫描线亮度。")
        Picker("配色", selection: Binding(get: { lines.colors }, set: { new in update { $0.scanlines.colors = new } })) {
            ForEach(DitherColors.allCases, id: \.self) { Text($0.displayName).tag($0)
                        .accessibilityIdentifier("filter-option-" + $0.rawValue) }
        }
        .fixedSize()
        .accessibilityIdentifier("filter-scanlines-colors")
        if lines.colors == .twoColors {
            HStack(spacing: 8) {
                Text("暗部")
                swatch(lines.dark, id: "scanlines-dark", help: "选择底色。") { session.openDitherColorPicker(light: false) }
                Text("亮部").padding(.leading, 10)
                swatch(lines.light, id: "scanlines-light", help: "选择扫描线颜色。") { session.openDitherColorPicker(light: true) }
                Spacer()
            }
        }
    }

    private func swatch(_ color: AdjustmentColor, id: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ColorSwatch(color: Color(.sRGB, red: color.red, green: color.green, blue: color.blue))
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
        .accessibilityIdentifier("filter-" + id)
    }

    /// Lens Effects: which effect, then its own settings.
    /// Rim Light: Glow, then each light's color, angle, strength, width and choke, with room for up to three.
    /// Extract Depth and Apply wait for the first local estimate, while Cancel stays available.
    private var volumetricWaiting: Bool {
        guard let edit, edit.kind == .volumetricLight else { return false }
        return edit.committing || (edit.preparing && edit.preparedPreview == nil)
    }

    @ViewBuilder private var volumetricLightControls: some View {
        let color = settings.volumetric.color
        HStack {
            Text("氛围预设")
            ForEach(VolumetricLightPreset.allCases, id: \.self) { preset in
                Button(preset.displayName) {
                    update { $0.volumetric = preset.settings(center: $0.volumetric.center) }
                }
                .accessibilityIdentifier("volumetric-preset-\(preset.rawValue)")
            }
        }
        HStack(spacing: 8) {
            Text("在画布上点击或拖动光源。")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button { session.openVolumetricLightColorPicker() } label: {
                ColorSwatch(color: Color(.sRGB, red: color.red, green: color.green, blue: color.blue))
            }
            .buttonStyle(.plain)
            .help("选择光源颜色。")
            .accessibilityLabel("光源颜色")
            .accessibilityIdentifier("volumetric-color")
        }
        control("光雾", id: "volumetric-haze", \.volumetric.haze, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("控制空气中可见的光雾浓度。")
        control("距离", id: "volumetric-distance", \.volumetric.distance, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("控制光雾从多远的位置开始出现。")
        control("深度对比", id: "volumetric-depthContrast", \.volumetric.depthContrast, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("拉开相近景物的深度，让光雾更有层次。")
        control("大小", id: "volumetric-size", \.volumetric.size, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("设置光源大小。")
        control("亮度", id: "volumetric-intensity", \.volumetric.intensity, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("设置光束亮度。")
        control("长度", id: "volumetric-length", \.volumetric.length, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("设置光束延伸距离。")
        control("光束", id: "volumetric-shafts", \.volumetric.shafts, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("调整光束分散程度。")
        Toggle("保留清晰主体", isOn: flag(\.volumetric.keepsSubjectClear))
            .help("让光雾绕开主体。关闭后，远处的主体也会笼罩在雾中。")
    }

    @ViewBuilder private var rimLightControls: some View {
        let rim = settings.rimLight
        control("发光", id: "rimLight-glow", \.rimLight.glow, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            .help("让光线从主体边缘散到周围背景。")
        ForEach(Array(rim.lights.enumerated()), id: \.element.id) { index, light in
            Divider()
            HStack(spacing: 8) {
                Text("光源 \(index + 1)").font(.headline)
                Spacer()
                let color = light.color
                Button { session.openRimLightColorPicker(index: index) } label: {
                    ColorSwatch(color: Color(.sRGB, red: color.red, green: color.green, blue: color.blue))
                }
                .buttonStyle(.plain)
                .help("选择这盏光的颜色。")
                .accessibilityLabel("光源颜色")
                .accessibilityIdentifier("filter-rim-light-\(index + 1)-color")
                if rim.lights.count > 1 {
                    Button {
                        // A color still being picked belongs to the lights as they were numbered.
                        if case .rimLight = session.colorPicker?.target { session.closeColorPicker(commit: true) }
                        update { $0.rimLight.lights.removeAll { $0.id == light.id } }
                    } label: { Image(systemName: "minus.circle") }
                    .buttonStyle(.borderless)
                    .help("删除这盏光。")
                    .accessibilityLabel("删除光源")
                    .accessibilityIdentifier("filter-rim-light-\(index + 1)-remove")
                }
            }
            control("角度", id: "rim-light-\(index + 1)-angle", \.rimLight[light: light.id].angle, range: -180...180, unit: "°", decimals: 0, logarithmic: false)
                .help("光从主体背后照来。0° 为右侧，90° 为上方。")
            control("强度", id: "rim-light-\(index + 1)-strength", \.rimLight[light: light.id].strength, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            control("宽度", id: "rim-light-\(index + 1)-width", \.rimLight[light: light.id].width, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                .help("设置光线沿主体边缘包裹的范围。")
            control("收边", id: "rim-light-\(index + 1)-choke", \.rimLight[light: light.id].choke, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                .help("较低时光线向内柔和淡出，较高时边缘更清晰。")
        }
        if rim.lights.count < RimLightSettings.maximumLights {
            Button("添加光源") {
                if case .rimLight = session.colorPicker?.target { session.closeColorPicker(commit: true) }
                update { $0.rimLight.lights.append($0.rimLight.nextLight) }
            }
            .help("从另一个方向为主体补光。")
            .accessibilityIdentifier("filter-rim-light-add")
        }
    }

    @ViewBuilder private var lensEffectsControls: some View {
        HStack(spacing: 10) {
            Text("效果")
            Picker("效果", selection: Binding(get: { settings.lens.effect }, set: { new in update { $0.lens.effect = new } })) {
                ForEach(LensEffect.allCases, id: \.self) { Text($0.displayName).tag($0)
                        .accessibilityIdentifier("filter-option-" + $0.rawValue) }
            }
            .labelsHidden().fixedSize()
            .accessibilityIdentifier("filter-lens-effect")
        }
        switch settings.lens.effect {
        case .anamorphicFlare:
            control("强度", id: "lens-flareAmount", \.lens.flareAmount, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            control("长度", id: "lens-flareLength", \.lens.flareLength, range: 1...100, unit: "%", decimals: 0, logarithmic: false)
                .help("设置光条延伸范围。")
            control("阈值", id: "lens-threshold", \.lens.threshold, range: 50...100, unit: "%", decimals: 0, logarithmic: false)
                .help("设置出现光条所需的亮度。接近 100 时仅影响最亮的光点。")
            control("偏蓝", id: "lens-flareBlue", \.lens.flareBlue, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                .help("让光条逐渐偏蓝。设为 0 时保留原有颜色。")
        case .starburst:
            control("强度", id: "lens-starAmount", \.lens.starAmount, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            control("长度", id: "lens-starLength", \.lens.starLength, range: 2...40, unit: "%", decimals: 0, logarithmic: false)
                .help("设置星芒伸出的长度。")
            control("阈值", id: "lens-threshold", \.lens.threshold, range: 50...100, unit: "%", decimals: 0, logarithmic: false)
                .help("设置产生星芒的最低亮度。")
            control("角度", id: "lens-starAngle", \.lens.starAngle, range: -180...180, unit: "°", decimals: 0, logarithmic: false)
            HStack(spacing: 10) {
                Text("星芒角数")
                Picker("星芒角数", selection: Binding(get: { settings.lens.starPoints }, set: { new in update { $0.lens.starPoints = new } })) {
                    ForEach(LensEffectSettings.starPointChoices, id: \.self) { points in
                        Text("\(points)").tag(points).accessibilityIdentifier("filter-lens-points-\(points)")
                    }
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
                .accessibilityIdentifier("filter-lens-points")
                .help("设置每处光点的星芒角数。")
            }
        case .mist:
            control("强度", id: "lens-mistStrength", \.lens.mistStrength, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                .help("散射光可柔化亮部周边并略微提亮阴影。")
            control("大小", id: "lens-mistSize", \.lens.mistSize, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                .help("设置光线散开的范围。")
        case .prism:
            control("强度", id: "lens-prismAmount", \.lens.prismAmount, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
            control("重影数量", id: "lens-prismCopies", \.lens.prismCopies, range: 1...8, unit: "", decimals: 0, logarithmic: false)
                .help("设置逐渐淡出的重影数量。")
            control("偏移", id: "lens-prismOffset", \.lens.prismOffset, range: 0...50, unit: "%", decimals: 0, logarithmic: false)
                .help("设置相邻重影的间距。")
            control("角度", id: "lens-prismAngle", \.lens.prismAngle, range: -180...180, unit: "°", decimals: 0, logarithmic: false)
                .help("设置重影偏移的方向。")
            control("模糊", id: "lens-prismBlur", \.lens.prismBlur, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                .help("柔化重影，离原位置越远越模糊。")
            control("彩边", id: "lens-prismFringe", \.lens.prismFringe, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                .help("错开重影的红蓝通道，模拟棱镜色散。设为 0 时保持清晰。")
            HStack(spacing: 10) {
                Text("方向")
                Picker("方向", selection: Binding(get: { settings.lens.prismBothWays }, set: { new in update { $0.lens.prismBothWays = new } })) {
                    Text("单向").tag(false).accessibilityIdentifier("filter-lens-prism-one-way")
                    Text("双向").tag(true).accessibilityIdentifier("filter-lens-prism-both-ways")
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
                .accessibilityIdentifier("filter-lens-prism-direction")
                .help("让重影移向单侧或两侧。")
            }
        case .bokeh:
            control("大小", id: "lens-bokehRadius", \.lens.bokehRadius, range: LensEffectSettings.bokehSizes, unit: "%", decimals: 1, logarithmic: false)
                .help("设置失焦光斑的大小。")
            control("亮度", id: "lens-bokehBrightness", \.lens.bokehBrightness, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                .help("调整失焦光斑的亮度。")
            control("边缘亮度", id: "lens-bokehRing", \.lens.bokehRing, range: 0...100, unit: "%", decimals: 0, logarithmic: false)
                .help("控制光斑边缘的亮度。")
            HStack(spacing: 10) {
                Text("形状")
                Picker("形状", selection: Binding(get: { settings.lens.bokehShape }, set: { new in update { $0.lens.bokehShape = new } })) {
                    ForEach(BokehShape.allCases, id: \.self) { Text($0.displayName).tag($0)
                        .accessibilityIdentifier("filter-option-" + $0.rawValue) }
                }
                .labelsHidden().fixedSize()
                .accessibilityIdentifier("filter-lens-bokeh-shape")
                .help("选择圆形、六边形、椭圆或随画面边缘变化的猫眼形光斑。")
            }
        }
    }

    private func flag(_ key: WritableKeyPath<FilterSettings, Bool>) -> Binding<Bool> {
        Binding(get: { settings[keyPath: key] }, set: { value in update { $0[keyPath: key] = value } })
    }

    /// The setting put back to its filter's default, as a double-click on a colored slider does.
    static func resetting(_ key: WritableKeyPath<FilterSettings, Double>, in settings: FilterSettings) -> FilterSettings {
        var value = settings
        value[keyPath: key] = FilterSettings()[keyPath: key]
        return value
    }

    static let cyanRedTrack = CameraRawSliderTrack.opposing(NSColor(srgbRed: 0.10, green: 0.72, blue: 0.80, alpha: 1),
                                                            NSColor(srgbRed: 0.86, green: 0.18, blue: 0.20, alpha: 1))
    static let magentaGreenTrack = CameraRawSliderTrack.opposing(NSColor(srgbRed: 0.80, green: 0.22, blue: 0.70, alpha: 1),
                                                                 NSColor(srgbRed: 0.24, green: 0.70, blue: 0.30, alpha: 1))
    static let yellowBlueTrack = CameraRawSliderTrack.opposing(NSColor(srgbRed: 0.95, green: 0.82, blue: 0.18, alpha: 1),
                                                               NSColor(srgbRed: 0.22, green: 0.40, blue: 0.92, alpha: 1))

    /// A slider plus an exact field. Logarithmic sliders give the small values used most most of the travel.
    /// A colored track draws the slider as Camera Raw's, where a double-click on the title or knob resets it.
    private func control(_ title: String, id: String, _ key: WritableKeyPath<FilterSettings, Double>, range: ClosedRange<Double>,
                         unit: String, decimals: Int, logarithmic: Bool, track: CameraRawSliderTrack? = nil) -> some View {
        let step = pow(10, Double(decimals))
        let reset = { update { $0 = Self.resetting(key, in: $0) } }
        return HStack(spacing: 10) {
            Text(title).fixedSize()
                .background(GeometryReader { Color.clear.preference(key: LabelWidthKey.self, value: $0.size.width) })
                .frame(width: labelWidth, alignment: .leading)
                .onTapGesture(count: 2) { if track != nil { reset() } }
                .scrubbable(sensitivity: 1 / step,
                            value: Binding(get: { settings[keyPath: key] }, set: { value in update { $0[keyPath: key] = value } }),
                            range: range)
            if let track {
                CameraRawSlider(value: settings[keyPath: key], range: range, track: track,
                                help: "\(title)。双击重置。",
                                onChange: { value in update { $0[keyPath: key] = (value * step).rounded() / step } },
                                onReset: reset)
                    .accessibilityIdentifier("filter-" + id + "-slider")
            } else {
                AppSlider(value: Binding(get: { logarithmic ? log(settings[keyPath: key]) : settings[keyPath: key] },
                                      set: { value in update { $0[keyPath: key] = ((logarithmic ? exp(value) : value) * step).rounded() / step } }),
                       in: logarithmic ? log(range.lowerBound)...log(range.upperBound) : range)
                    .accessibilityLabel(title)
                    .accessibilityIdentifier("filter-" + id + "-slider")
            }
            TextField(title, value: Binding(get: { settings[keyPath: key] }, set: { value in update { $0[keyPath: key] = value } }),
                      format: .number.precision(.fractionLength(0...decimals)))
                .frame(width: 56).textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing)
                .unitSuffix(unit)
                .accessibilityIdentifier("filter-" + id)
        }
    }
}

/// Gradient Map's two colors, the gradient they make, and Reverse. The colors are swatches like the
/// tool rail's, and open the app's own color picker.
struct GradientMapControls: View {
    @Binding var settings: GradientMapSettings
    /// Opens the color picker on an end: false for Shadows, true for Highlights.
    let pick: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let ends = settings.ends
            LinearGradient(colors: [color(ends.dark), color(ends.light)], startPoint: .leading, endPoint: .trailing)
                .frame(height: 20)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(.primary.opacity(0.35)) }
                .accessibilityHidden(true)
            HStack(spacing: 20) {
                swatch("阴影", id: "shadows", settings.shadows) { pick(false) }
                swatch("高光", id: "highlights", settings.highlights) { pick(true) }
                Spacer()
            }
            Toggle("交换端点", isOn: $settings.reversed)
                .accessibilityIdentifier("gradient-map-reverse")
        }
    }

    private func color(_ value: AdjustmentColor) -> Color { Color(.sRGB, red: value.red, green: value.green, blue: value.blue) }

    private func swatch(_ title: String, id: String, _ value: AdjustmentColor, action: @escaping () -> Void) -> some View {
        return HStack(spacing: 8) {
            Button(action: action) {
                ColorSwatch(color: color(value))
            }
            .buttonStyle(.plain)
            .help("选择\(title)颜色")
            .accessibilityLabel("\(title)颜色")
            .accessibilityIdentifier("gradient-map-" + id)
            Text(title)
        }
    }
}

private struct LabelWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
