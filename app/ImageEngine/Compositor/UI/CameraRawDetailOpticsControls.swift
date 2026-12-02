import AppKit
import SwiftUI

struct CameraRawDetailControls: View {
    @Bindable var session: EditorSession
    private var settings: FilterSettings { session.filterEdit?.settings ?? FilterSettings() }
    private var raw: CameraRawSettings { settings.cameraRaw }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("锐化").font(.subheadline)
            sharpenSlider("强度", \.sharpenAmount, id: "sharpenAmount", range: CameraRawDetailSettings.sharpenAmountRange, decimals: 0, reset: 0,
                          help: "设置锐化强度。")
            sharpenSlider("半径", \.sharpenRadius, id: "sharpenRadius", range: CameraRawDetailSettings.unitRange, decimals: 0, reset: 10,
                          help: "设置锐化影响边缘两侧的像素距离。")
            sharpenSlider("细节", \.sharpenDetail, id: "sharpenDetail", range: CameraRawDetailSettings.unitRange, decimals: 0, reset: 25,
                          help: "设置锐化对细小纹理的强调程度。")
            sharpenSlider("遮罩", \.sharpenMasking, id: "sharpenMasking", range: CameraRawDetailSettings.unitRange, decimals: 0, reset: 0,
                          maskingPreview: true, help: "把锐化集中到明显边缘。按住 Option 可查看遮罩。")
            Text("降噪").font(.subheadline)
            slider("明亮度", \.noiseLuminance, id: "noiseLuminance", range: CameraRawDetailSettings.unitRange, decimals: 0, reset: 0,
                   help: "减少明暗噪点。")
            Group {
                slider("明暗细节", \.noiseLuminanceDetail, id: "noiseLuminanceDetail", range: CameraRawDetailSettings.unitRange, decimals: 0, reset: 50,
                       help: "明暗降噪时保留细微纹理。")
                slider("明暗对比度", \.noiseLuminanceContrast, id: "noiseLuminanceContrast", range: CameraRawDetailSettings.unitRange, decimals: 0, reset: 0,
                       help: "明暗降噪时保留局部对比。")
            }
            .opacity(raw.detail.noiseLuminance > 0 ? 1 : 0.45)
            .disabled(raw.detail.noiseLuminance <= 0)
            slider("颜色", \.noiseColor, id: "noiseColor", range: CameraRawDetailSettings.unitRange, decimals: 0, reset: 0,
                   help: "减少彩色斑点。")
            Group {
                slider("色彩细节", \.noiseColorDetail, id: "noiseColorDetail", range: CameraRawDetailSettings.unitRange, decimals: 0, reset: 50,
                       help: "色彩降噪时保留颜色边缘。")
                slider("色彩平滑度", \.noiseColorSmoothness, id: "noiseColorSmoothness", range: CameraRawDetailSettings.unitRange, decimals: 0, reset: 50,
                       help: "设置彩色噪点的平滑程度。")
            }
            .opacity(raw.detail.noiseColor > 0 ? 1 : 0.45)
            .disabled(raw.detail.noiseColor <= 0)
        }
    }

    private func sharpenSlider(_ title: String, _ key: WritableKeyPath<CameraRawDetailSettings, Double>, id: String, range: ClosedRange<Double>,
                               decimals: Int, reset: Double, maskingPreview: Bool = false, help: String) -> some View {
        let step = pow(10, Double(decimals))
        let value = raw.detail[keyPath: key]
        return HStack(spacing: 10) {
            Text(title).frame(minWidth: CameraRawControls.labelWidth, alignment: .leading).help(help)
                .scrubbable(sensitivity: 1 / step,
                            value: Binding(get: { raw.detail[keyPath: key] },
                                           set: { assignDetail(key, $0, maskingPreview: false) }), range: range)
            CameraRawSlider(value: value, range: range, track: .plain, help: help,
                            onChange: { rawValue in
                                let stepped = (rawValue * step).rounded() / step
                                assignDetail(key, stepped, maskingPreview: maskingPreview)
                            },
                            onReset: { assignDetail(key, reset, maskingPreview: false) })
                .accessibilityIdentifier("camera-raw-detail-\(id)")
            TextField(title, value: Binding(get: { raw.detail[keyPath: key] }, set: { assignDetail(key, $0, maskingPreview: false) }),
                      format: .number.precision(.fractionLength(0...decimals)))
                .frame(width: 56).textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).help(help)
        }
    }

    private func slider(_ title: String, _ key: WritableKeyPath<CameraRawDetailSettings, Double>, id: String, range: ClosedRange<Double>,
                        decimals: Int, reset: Double, help: String) -> some View {
        sharpenSlider(title, key, id: id, range: range, decimals: decimals, reset: reset, help: help)
    }

    private func assignDetail(_ key: WritableKeyPath<CameraRawDetailSettings, Double>, _ newValue: Double, maskingPreview: Bool) {
        if maskingPreview {
            session.filterEdit?.cameraRawSharpenMask = NSEvent.modifierFlags.contains(.option)
        } else {
            session.filterEdit?.cameraRawSharpenMask = false
        }
        update { settings in settings.cameraRaw.detail[keyPath: key] = newValue }
    }

    private func update(_ change: (inout FilterSettings) -> Void) {
        var value = settings
        change(&value)
        session.updateFilter(value, preview: session.filterEdit?.preview ?? true)
    }
}

struct CameraRawOpticsControls: View {
    @Bindable var session: EditorSession
    private var settings: FilterSettings { session.filterEdit?.settings ?? FilterSettings() }
    private var raw: CameraRawSettings { settings.cameraRaw }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("校正色差", isOn: binding(\.removeChromaticAberration))
                .accessibilityIdentifier("camera-raw-optics-chromatic-aberration")
                .help("调整红、蓝通道，减轻边缘的色边。")
            Toggle("启用镜头配置校正", isOn: binding(\.enableLensProfile))
                .accessibilityIdentifier("camera-raw-optics-lens-profile")
                .help("没有镜头信息时使用通用校正。")
            if raw.optics.enableLensProfile {
                Text("当前图层使用通用镜头校正。可调节下方滑杆。")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                opticsSlider("畸变", \.profileDistortion, id: "profileDistortion", range: CameraRawOpticsSettings.unitRange, reset: 100,
                             help: "设置镜头畸变校正的强度。")
                opticsSlider("暗角校正", \.profileVignetting, id: "profileVignetting", range: CameraRawOpticsSettings.unitRange, reset: 100,
                             help: "设置镜头暗角校正的强度。")
            }
            Text("手动校正").font(.subheadline)
            opticsSlider("畸变", \.distortion, id: "distortion", range: CameraRawOpticsSettings.toneRange, reset: 0,
                         help: "校正向外凸起或向内凹陷的直线。")
            HStack(spacing: 10) {
                Text("去色边").frame(minWidth: CameraRawControls.labelWidth, alignment: .leading)
                    .help("点击紫边或绿边，按取样设置作用色相范围。")
                Button {
                    session.filterEdit?.samplesDefringe.toggle()
                    session.brushRevision += 1
                } label: {
                    Image(systemName: "eyedropper")
                }
                .buttonStyle(.borderless)
                .tint(session.filterEdit?.samplesDefringe == true ? Color.accentColor : Color.secondary)
                .help("点击紫边或绿边，按取样设置作用色相范围。")
            }
            if session.filterEdit?.samplesDefringe == true {
                Text("点击图层上的色边取样，再点一次吸管结束。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            opticsSlider("紫边去除强度", \.purpleAmount, id: "purpleAmount", range: CameraRawOpticsSettings.unitRange, reset: 0,
                         help: "减弱指定色相范围内的紫边。")
            hueRange("紫边色相", low: \.purpleHueLow, high: \.purpleHueHigh,
                     help: "受紫边校正影响的色相范围。")
            opticsSlider("绿边去除强度", \.greenAmount, id: "greenAmount", range: CameraRawOpticsSettings.unitRange, reset: 0,
                         help: "减弱指定色相范围内的绿边。")
            hueRange("绿边色相", low: \.greenHueLow, high: \.greenHueHigh,
                     help: "受绿边校正影响的色相范围。")
            opticsSlider("暗角校正", \.vignetteAmount, id: "vignetteAmount", range: CameraRawOpticsSettings.toneRange, reset: 0,
                         help: "提亮或压暗四角，修正镜头造成的亮度变化。")
            opticsSlider("中点", \.vignetteMidpoint, id: "vignetteMidpoint", range: CameraRawOpticsSettings.unitRange, reset: 50,
                         help: "调节暗角校正的起点。")
        }
    }

    private func binding(_ key: WritableKeyPath<CameraRawOpticsSettings, Bool>) -> Binding<Bool> {
        Binding(get: { raw.optics[keyPath: key] }, set: { newValue in update { $0.cameraRaw.optics[keyPath: key] = newValue } })
    }

    private func opticsSlider(_ title: String, _ key: WritableKeyPath<CameraRawOpticsSettings, Double>, id: String, range: ClosedRange<Double>,
                              reset: Double, help: String) -> some View {
        let value = raw.optics[keyPath: key]
        return HStack(spacing: 10) {
            Text(title).frame(minWidth: CameraRawControls.labelWidth, alignment: .leading).help(help)
                .scrubbable(sensitivity: 1,
                            value: Binding(get: { raw.optics[keyPath: key] },
                                           set: { newValue in update { $0.cameraRaw.optics[keyPath: key] = newValue } }), range: range)
            CameraRawSlider(value: value, range: range, track: .plain, help: help,
                            onChange: { rawValue in
                                let stepped = range.lowerBound < 0 ? rawValue : rawValue.rounded()
                                update { $0.cameraRaw.optics[keyPath: key] = stepped }
                            },
                            onReset: { update { $0.cameraRaw.optics[keyPath: key] = reset } })
                .accessibilityIdentifier("camera-raw-optics-\(id)")
            TextField(title, value: Binding(get: { raw.optics[keyPath: key] }, set: { newValue in update { $0.cameraRaw.optics[keyPath: key] = newValue } }),
                      format: .number.precision(.fractionLength(0)))
                .frame(width: 56).textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).help(help)
        }
    }

    private func hueRange(_ title: String, low: WritableKeyPath<CameraRawOpticsSettings, Double>,
                          high: WritableKeyPath<CameraRawOpticsSettings, Double>, help: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary).help(help)
            HStack(spacing: 8) {
                Text("起点").font(.caption2).help("色相范围的起始角度。")
                CameraRawSlider(value: raw.optics[keyPath: low], range: CameraRawOpticsSettings.hueRange, track: .plain,
                                help: "色相范围的起始角度。",
                                onChange: { value in update { $0.cameraRaw.optics[keyPath: low] = value.rounded() } },
                                onReset: { update { $0.cameraRaw.optics[keyPath: low] = low == \.purpleHueLow ? 270 : 60 } })
                Text("终点").font(.caption2).help("色相范围的结束角度。")
                CameraRawSlider(value: raw.optics[keyPath: high], range: CameraRawOpticsSettings.hueRange, track: .plain,
                                help: "色相范围的结束角度。",
                                onChange: { value in update { $0.cameraRaw.optics[keyPath: high] = value.rounded() } },
                                onReset: { update { $0.cameraRaw.optics[keyPath: high] = low == \.purpleHueLow ? 310 : 120 } })
            }
        }
        .padding(.leading, CameraRawControls.labelWidth + 10)
    }

    private func update(_ change: (inout FilterSettings) -> Void) {
        var value = settings
        change(&value)
        session.updateFilter(value, preview: session.filterEdit?.preview ?? true)
    }
}
