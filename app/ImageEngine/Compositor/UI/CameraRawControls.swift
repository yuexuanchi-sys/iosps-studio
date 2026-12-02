import AppKit
import SwiftUI

/// Camera Raw Filter's adjustment column: the histogram, then Light, Color, Color Grading, Effects, Curve,
/// Color Mixer, Detail, Optics, Geometry, and Calibration.
struct CameraRawControls: View {
    @Bindable var session: EditorSession
    @State private var expanded: Set<Section> = [.light, .color, .colorGrading]
    @State private var optionMonitor: Any?

    private var settings: FilterSettings { session.filterEdit?.settings ?? FilterSettings() }
    private var raw: CameraRawSettings { settings.cameraRaw }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Grid(alignment: .leading, horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    presetButton(.camera)
                    presetButton(.portrait)
                }
                GridRow {
                    presetButton(.landscape)
                    presetButton(.lowLight)
                }
            }
            .accessibilityIdentifier("camera-raw-presets")
            histogram
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Section.allCases) { section in
                        disclosure(section)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 20)
            }
            .padding(.trailing, -20)
            .frame(maxHeight: .infinity)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .onAppear { installOptionMonitor() }
        .onDisappear { removeOptionMonitor() }
    }

    private func presetButton(_ preset: RawScenePreset) -> some View {
        Button(preset.displayName) {
            for group in CameraRawGroup.allCases { session.filterEdit?.setShows(group, true) }
            update { $0.cameraRaw = preset.grade }
        }
        .controlSize(.small)
        .accessibilityIdentifier("camera-raw-preset-\(preset.rawValue)")
    }

    private var histogram: some View {
        let scope = session.filterEdit?.cameraRawScope
        let mode = session.filterEdit?.cameraRawScopeMode ?? .histogram
        return VStack(alignment: .leading, spacing: 4) {
            ZStack {
                graph(scope, mode: mode)
                    .frame(height: 110)
                    .background(Color.black.opacity(0.35))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                HStack {
                    clipButton(shadows: true)
                    Spacer()
                    clipButton(shadows: false)
                }
                .padding(4)
            }
            .contextMenu {
                Button("直方图") { session.filterEdit?.cameraRawScopeMode = .histogram }
                Button("颜色示波器") { session.filterEdit?.cameraRawScopeMode = .vectorscope }
            }
            .help(mode == .histogram
                  ? "从左到右显示黑色、阴影、中间调、高光和白色的分布。右键可切换到颜色示波器。"
                  : "角度表示色相，离中心的距离表示饱和度。右键可切换到直方图。")
            Text(readout)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .help("指针下像素的红、绿、蓝色阶。")
        }
    }

    private var readout: String {
        guard let value = session.filterEdit?.cameraRawReadout else { return "红 —   绿 —   蓝 —" }
        return "红 \(value.red)   绿 \(value.green)   蓝 \(value.blue)"
    }

    private func clipButton(shadows: Bool) -> some View {
        let on = shadows ? session.filterEdit?.showsShadowClipping == true : session.filterEdit?.showsHighlightClipping == true
        return Button {
            if shadows { session.filterEdit?.showsShadowClipping.toggle() }
            else { session.filterEdit?.showsHighlightClipping.toggle() }
            if let edit = session.filterEdit { session.updateFilter(edit.settings, preview: edit.preview) }
        } label: {
            Image(systemName: "triangle.fill")
                .font(.caption2)
                .foregroundStyle(on ? (shadows ? Color.blue : Color.red) : Color.white.opacity(0.55))
        }
        .buttonStyle(.plain)
        .help(shadows ? "在预览中用蓝色标记过暗而丢失细节的区域。" : "在预览中用红色标记过亮而丢失细节的区域。")
        .accessibilityLabel(shadows ? "阴影溢出指示" : "高光溢出指示")
        .accessibilityIdentifier(shadows ? "camera-raw-show-shadow-clipping" : "camera-raw-show-highlight-clipping")
    }

    private func graph(_ scope: CameraRawScope?, mode: CameraRawScopeMode) -> some View {
        Canvas { context, size in
            guard let scope else { return }
            switch mode {
            case .histogram:
                let peak = scope.peak
                guard peak > 0 else { return }
                ribbon(scope.red, color: .red, peak: peak, in: context, size: size)
                ribbon(scope.green, color: .green, peak: peak, in: context, size: size)
                ribbon(scope.blue, color: .blue, peak: peak, in: context, size: size)
            case .vectorscope:
                let peak = scope.vectorscope.max() ?? 0
                guard peak > 0 else { return }
                let cell = size.width / CGFloat(CameraRawScope.scopeSide)
                for index in scope.vectorscope.indices where scope.vectorscope[index] > 0 {
                    let column = index % CameraRawScope.scopeSide
                    let row = index / CameraRawScope.scopeSide
                    let amount = min(1, scope.vectorscope[index] / peak)
                    let rect = CGRect(x: CGFloat(column) * cell, y: size.height - CGFloat(row + 1) * cell, width: cell + 0.2, height: cell + 0.2)
                    context.fill(Path(rect), with: .color(.white.opacity(0.15 + 0.85 * amount)))
                }
            }
        }
        .accessibilityLabel(mode == .histogram ? "RGB 直方图" : "颜色示波器")
    }

    private func ribbon(_ bins: [Double], color: Color, peak: Double, in context: GraphicsContext, size: CGSize) {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: size.height))
        for index in bins.indices {
            let x = CGFloat(index) * size.width / CGFloat(bins.count)
            let height = size.height * min(1, max(0, bins[index] / peak))
            path.addLine(to: CGPoint(x: x, y: size.height - height))
        }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.closeSubpath()
        context.fill(path, with: .color(color.opacity(0.55)))
    }

    @ViewBuilder private func disclosure(_ section: Section) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Button {
                    if expanded.contains(section) { expanded.remove(section) } else { expanded.insert(section) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: expanded.contains(section) ? "chevron.down" : "chevron.right")
                            .font(.caption.weight(.semibold))
                            .frame(width: 12)
                        Text(section.group.displayName).font(.headline)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(section.group.displayName)
                .accessibilityIdentifier("camera-raw-section-\(section.group.controlID)")
                Spacer(minLength: 0)
                if section == .light, raw.adjustsLight {
                    eye(shown: session.filterEdit?.showsCameraRawLight ?? true, name: "光线", group: .light)
                    resetButton(section.group)
                }
                if section == .color, raw.adjustsColor {
                    eye(shown: session.filterEdit?.showsCameraRawColor ?? true, name: "颜色", group: .color)
                    resetButton(section.group)
                }
                if section == .effects, raw.adjustsEffects {
                    eye(shown: session.filterEdit?.showsCameraRawEffects ?? true, name: "效果", group: .effects)
                    resetButton(section.group)
                }
                if section == .curve, raw.adjustsCurve {
                    eye(shown: session.filterEdit?.showsCameraRawCurve ?? true, name: "曲线", group: .curve)
                    resetButton(section.group)
                }
                if section == .colorMixer, raw.adjustsMixer {
                    eye(shown: session.filterEdit?.showsCameraRawMixer ?? true, name: "混色器", group: .mixer)
                    resetButton(section.group)
                }
                if section == .colorGrading, raw.adjustsGrading {
                    eye(shown: session.filterEdit?.showsCameraRawGrading ?? true, name: "色彩分级", group: .grading)
                    resetButton(section.group)
                }
                if section == .detail, raw.adjustsDetail {
                    eye(shown: session.filterEdit?.showsCameraRawDetail ?? true, name: "细节", group: .detail)
                    resetButton(section.group)
                }
                if section == .optics, raw.adjustsOptics {
                    eye(shown: session.filterEdit?.showsCameraRawOptics ?? true, name: "光学", group: .optics)
                    resetButton(section.group)
                }
                if section == .geometry, raw.adjustsGeometry {
                    eye(shown: session.filterEdit?.showsCameraRawGeometry ?? true, name: "几何", group: .geometry)
                    resetButton(section.group)
                }
                if section == .calibration, raw.adjustsCalibration {
                    eye(shown: session.filterEdit?.showsCameraRawCalibration ?? true, name: "校准", group: .calibration)
                    resetButton(section.group)
                }
            }
            if expanded.contains(section) {
                switch section {
                case .light: lightControls.padding(.leading, 18)
                case .color: colorControls.padding(.leading, 18)
                case .effects: effectsControls.padding(.leading, 18)
                case .curve: CameraRawCurveControls(session: session).padding(.leading, 18)
                case .colorMixer: CameraRawMixerControls(session: session).padding(.leading, 18)
                case .colorGrading: CameraRawGradingControls(session: session).padding(.leading, 18)
                case .detail: CameraRawDetailControls(session: session).padding(.leading, 18)
                case .optics: CameraRawOpticsControls(session: session).padding(.leading, 18)
                case .geometry: CameraRawGeometryControls(session: session).padding(.leading, 18)
                case .calibration: CameraRawCalibrationControls(session: session).padding(.leading, 18)
                }
            }
        }
    }

    private var lightControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            slider("曝光", \.exposure, range: CameraRawSettings.exposureRange, id: "exposure", decimals: 2, clipping: .highlights,
                   help: "按曝光档位调整整张照片的亮度。按住 Option 显示高光溢出。")
            slider("对比度", \.contrast, range: CameraRawSettings.toneRange, id: "contrast", decimals: 0, clipping: nil,
                   help: "改变明暗差异，主要影响中间调。")
            slider("高光", \.highlights, range: CameraRawSettings.toneRange, id: "highlights", decimals: 0, clipping: .highlights,
                   help: "调节亮部。按住 Option 显示高光溢出。")
            slider("阴影", \.shadows, range: CameraRawSettings.toneRange, id: "shadows", decimals: 0, clipping: .shadows,
                   help: "调节暗部。按住 Option 显示阴影溢出。")
            slider("白色色阶", \.whites, range: CameraRawSettings.toneRange, id: "whites", decimals: 0, clipping: .highlights,
                   help: "设置最亮色阶。按住 Option 显示高光溢出。")
            slider("黑色色阶", \.blacks, range: CameraRawSettings.toneRange, id: "blacks", decimals: 0, clipping: .shadows,
                   help: "设置最暗色阶。按住 Option 显示阴影溢出。")
        }
    }

    private var colorControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("白平衡").frame(minWidth: Self.labelWidth, alignment: .leading)
                    .help("自动根据整图平均颜色校正，自定义按色温和色调调节。")
                Picker("白平衡", selection: Binding(get: { raw.whiteBalance }, set: setWhiteBalance)) {
                    ForEach(CameraRawWhiteBalance.allCases, id: \.self) { Text(CameraRawDisplay.name($0.rawValue)).tag($0) }
                }
                .labelsHidden()
                .help("自动根据整图平均颜色校正，自定义按色温和色调调节。")
                .accessibilityIdentifier("camera-raw-white-balance")
                Button {
                    session.filterEdit?.samplesWhiteBalance.toggle()
                    session.brushRevision += 1
                } label: {
                    Image(systemName: "eyedropper")
                }
                .buttonStyle(.borderless)
                .tint(session.filterEdit?.samplesWhiteBalance == true ? Color.accentColor : Color.secondary)
                .help("在画面中选取本应为中性灰的像素。")
                .accessibilityLabel("白平衡取样")
            }
            if session.filterEdit?.samplesWhiteBalance == true {
                Text("点击图层取样，再点一次吸管结束。")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            slider("色温", \.temperature, range: CameraRawSettings.toneRange, id: "temperature", decimals: 0, clipping: nil,
                   track: .temperature, help: "在偏蓝的冷色和偏黄的暖色之间调节。")
            slider("色调", \.tint, range: CameraRawSettings.toneRange, id: "tint", decimals: 0, clipping: nil,
                   track: .tint, help: "在偏绿色和偏品红色之间调节。")
            slider("自然饱和度", \.vibrance, range: CameraRawSettings.toneRange, id: "vibrance", decimals: 0, clipping: nil,
                   track: .chroma, help: "优先增强较淡的颜色。")
            slider("饱和度", \.saturation, range: CameraRawSettings.toneRange, id: "saturation", decimals: 0, clipping: nil,
                   track: .chroma, help: "统一提高或降低所有颜色的饱和度。")
        }
    }

    private var effectsControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            slider("纹理", \.texture, range: CameraRawSettings.toneRange, id: "texture", decimals: 0, clipping: nil,
                   help: "增强或柔化细小纹理。")
            slider("清晰度", \.clarity, range: CameraRawSettings.toneRange, id: "clarity", decimals: 0, clipping: nil,
                   help: "增强或柔化较大区域的局部对比。")
            slider("去雾", \.dehaze, range: CameraRawSettings.toneRange, id: "dehaze", decimals: 0, clipping: nil,
                   help: "提高数值可去雾，降低数值可增加朦胧感。")
            Text("柔光").font(.subheadline)
            slider("柔光", \.glow, range: CameraRawSettings.unitRange, id: "glow", decimals: 0, clipping: nil,
                   help: "让亮部的光线向周围扩散。")
            Picker("样式", selection: Binding(get: { raw.glowStyle }, set: { style in update { $0.cameraRaw.glowStyle = style } })) {
                ForEach(CameraRawGlowStyle.allCases, id: \.self) { Text(CameraRawDisplay.name($0.rawValue)).tag($0) }
            }
            .help("漫射较柔和，泛光集中在亮部，红晕在高光边缘着色。")
            VStack(alignment: .leading, spacing: 8) {
                slider("范围", \.glowRange, range: CameraRawSettings.toneRange, id: "glowRange", decimals: 0, clipping: nil,
                       help: "开启柔光后，设定产生柔光所需的亮度。")
                slider("扩散", \.glowSpread, range: CameraRawSettings.toneRange, id: "glowSpread", decimals: 0, clipping: nil,
                       help: "开启柔光后，设定光晕的扩散距离。")
                slider("冷暖", \.glowWarmth, range: CameraRawSettings.toneRange, id: "glowWarmth", decimals: 0, clipping: nil,
                       help: "开启柔光后可修改冷暖，红晕保持红色。")
            }
            .padding(.leading, 16)
            Text("暗角").font(.subheadline)
            slider("强度", \.vignetteAmount, range: CameraRawSettings.toneRange, id: "vignetteAmount", decimals: 0, clipping: nil,
                   help: "压暗或提亮照片边缘。")
            Picker("样式", selection: Binding(get: { raw.vignetteStyle }, set: { style in update { $0.cameraRaw.vignetteStyle = style } })) {
                ForEach(CameraRawVignetteStyle.allCases, id: \.self) { Text(CameraRawDisplay.name($0.rawValue)).tag($0) }
            }
            .help("高光优先可保护亮部，颜色优先会减淡颜色，均匀覆盖可统一处理边缘。")
            VStack(alignment: .leading, spacing: 8) {
                slider("中点", \.vignetteMidpoint, range: CameraRawSettings.unitRange, id: "vignetteMidpoint", decimals: 0, clipping: nil,
                       reset: 50, help: "控制暗角从画面中心向外的起点。")
                slider("圆度", \.vignetteRoundness, range: CameraRawSettings.toneRange, id: "vignetteRoundness", decimals: 0, clipping: nil,
                       help: "调节暗角轮廓的圆方程度。")
                slider("羽化", \.vignetteFeather, range: CameraRawSettings.unitRange, id: "vignetteFeather", decimals: 0, clipping: nil,
                       reset: 50, help: "柔化暗角的过渡。")
                slider("高光", \.vignetteHighlights, range: CameraRawSettings.unitRange, id: "vignetteHighlights", decimals: 0, clipping: nil,
                       help: "在高光优先模式下保护暗角内的亮部。")
            }
            .padding(.leading, 16)
            Text("颗粒").font(.subheadline)
            slider("强度", \.grainAmount, range: CameraRawSettings.unitRange, id: "grainAmount", decimals: 0, clipping: nil,
                   help: "添加胶片颗粒，中间调最明显。")
            slider("大小", \.grainSize, range: CameraRawSettings.unitRange, id: "grainSize", decimals: 0, clipping: nil,
                   reset: 25, help: "调节颗粒的大小。")
            slider("粗糙度", \.grainRoughness, range: CameraRawSettings.unitRange, id: "grainRoughness", decimals: 0, clipping: nil,
                   reset: 50, help: "调节颗粒分布的均匀程度。")
        }
    }

    private func eye(shown: Bool, name: String, group: PanelEye) -> some View {
        Button {
            switch group {
            case .light: session.filterEdit?.showsCameraRawLight.toggle()
            case .color: session.filterEdit?.showsCameraRawColor.toggle()
            case .effects: session.filterEdit?.showsCameraRawEffects.toggle()
            case .curve: session.filterEdit?.showsCameraRawCurve.toggle()
            case .mixer: session.filterEdit?.showsCameraRawMixer.toggle()
            case .grading: session.filterEdit?.showsCameraRawGrading.toggle()
            case .detail: session.filterEdit?.showsCameraRawDetail.toggle()
            case .optics: session.filterEdit?.showsCameraRawOptics.toggle()
            case .geometry: session.filterEdit?.showsCameraRawGeometry.toggle()
            case .calibration: session.filterEdit?.showsCameraRawCalibration.toggle()
            }
            if let edit = session.filterEdit { session.updateFilter(edit.settings, preview: edit.preview) }
        } label: {
            Image(systemName: shown ? "eye" : "eye.slash")
        }
        .buttonStyle(.borderless)
        .help(shown ? "在预览中隐藏\(name)" : "在预览中显示\(name)")
        .accessibilityLabel(shown ? "隐藏\(name)" : "显示\(name)")
    }

    /// Puts an adjusted section back to its defaults.
    private func resetButton(_ group: CameraRawGroup) -> some View {
        Button { session.resetCameraRaw(group) } label: {
            Image(systemName: "arrow.counterclockwise")
        }
        .buttonStyle(.borderless)
        .disabled(session.filterEdit?.committing == true)
        .help("恢复\(group.displayName)默认值")
        .accessibilityLabel("重置\(group.displayName)")
        .accessibilityIdentifier("camera-raw-reset-\(group.controlID)")
    }

    private func slider(_ title: String, _ key: WritableKeyPath<CameraRawSettings, Double>, range: ClosedRange<Double>,
                        id: String, decimals: Int, clipping: CameraRawClipping?, track: CameraRawSliderTrack = .plain,
                        reset resetValue: Double = 0, help: String) -> some View {
        let step = pow(10, Double(decimals))
        return HStack(spacing: 10) {
            Text(title)
                .frame(minWidth: Self.labelWidth, alignment: .leading)
                .help(help)
                .onTapGesture(count: 2) { reset(key, to: resetValue) }
                .scrubbable(sensitivity: 1 / step,
                            value: Binding(get: { raw[keyPath: key] }, set: { assign(key, $0, clipping: nil) }),
                            range: range)
            CameraRawSlider(value: raw[keyPath: key], range: range, track: track, help: help,
                            onChange: { rawValue in assign(key, (rawValue * step).rounded() / step, clipping: clipping) },
                            onReset: { reset(key, to: resetValue) })
                .accessibilityIdentifier("camera-raw-slider-\(id)")
            TextField(title, value: Binding(get: { raw[keyPath: key] }, set: { assign(key, $0, clipping: nil) }),
                      format: .number.precision(.fractionLength(0...decimals)))
                .frame(width: 56).textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing)
                .help(help)
                .accessibilityIdentifier("camera-raw-value-\(id)")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private func setWhiteBalance(_ mode: CameraRawWhiteBalance) {
        if mode == .auto {
            Task { await session.applyCameraRawAutoWhiteBalance() }
            return
        }
        update { settings in
            settings.cameraRaw.whiteBalance = mode
        }
    }

    private func assign(_ key: WritableKeyPath<CameraRawSettings, Double>, _ newValue: Double, clipping: CameraRawClipping?) {
        let showClipping = clipping != nil && NSEvent.modifierFlags.contains(.option)
        session.filterEdit?.cameraRawClipping = showClipping ? clipping : nil
        update { settings in
            settings.cameraRaw[keyPath: key] = newValue
            if key == \.temperature || key == \.tint { settings.cameraRaw.whiteBalance = .custom }
        }
    }

    private func reset(_ key: WritableKeyPath<CameraRawSettings, Double>, to resetValue: Double) {
        session.filterEdit?.cameraRawClipping = nil
        assign(key, resetValue, clipping: nil)
    }

    private enum PanelEye { case light, color, effects, curve, mixer, grading, detail, optics, geometry, calibration }

    private func update(_ change: (inout FilterSettings) -> Void) {
        var value = settings
        change(&value)
        session.updateFilter(value, preview: session.filterEdit?.preview ?? true)
    }

    private func installOptionMonitor() {
        removeOptionMonitor()
        optionMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { event in
            if !event.modifierFlags.contains(.option) {
                let edit = session.filterEdit
                if edit?.cameraRawClipping != nil || edit?.cameraRawSharpenMask == true {
                    edit?.cameraRawClipping = nil
                    edit?.cameraRawSharpenMask = false
                    if let edit { session.updateFilter(edit.settings, preview: edit.preview) }
                }
            }
            return event
        }
    }

    private func removeOptionMonitor() {
        if let optionMonitor { NSEvent.removeMonitor(optionMonitor) }
        optionMonitor = nil
    }

    static let labelWidth: CGFloat = 96

    private enum Section: String, CaseIterable, Identifiable {
        case light = "Light"
        case color = "Color"
        case colorGrading = "Color Grading"
        case effects = "Effects"
        case curve = "Curve"
        case colorMixer = "Color Mixer"
        case detail = "Detail"
        case optics = "Optics"
        case geometry = "Geometry"
        case calibration = "Calibration"
        var id: String { rawValue }
        var group: CameraRawGroup {
            switch self {
            case .light: return .light
            case .color: return .color
            case .colorGrading: return .grading
            case .effects: return .effects
            case .curve: return .curve
            case .colorMixer: return .mixer
            case .detail: return .detail
            case .optics: return .optics
            case .geometry: return .geometry
            case .calibration: return .calibration
            }
        }
    }
}
