import AppKit
import SwiftUI

struct CameraRawGeometryControls: View {
    @Bindable var session: EditorSession
    private var settings: FilterSettings { session.filterEdit?.settings ?? FilterSettings() }
    private var raw: CameraRawSettings { settings.cameraRaw }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("拉直").font(.subheadline)
            Picker("拉直", selection: uprightBinding) {
                ForEach(CameraRawUprightMode.allCases, id: \.self) { Text(CameraRawDisplay.name($0.rawValue)).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .help("关闭时保留原样。参考线模式按画面上画出的线条拉直。")
            .accessibilityIdentifier("camera-raw-geometry-upright")
            if raw.geometry.upright == .guided {
                Button {
                    session.filterEdit?.drawingCameraRawGeometryGuide.toggle()
                    session.brushRevision += 1
                } label: {
                    Label("绘制参考线", systemImage: "line.diagonal")
                }
                .help("在预览上沿应当水平或垂直的边画至少两条参考线。")
                .tint(session.filterEdit?.drawingCameraRawGeometryGuide == true ? Color.accentColor : Color.secondary)
                if session.filterEdit?.drawingCameraRawGeometryGuide == true {
                    Text("在图层上拖动绘制参考线，至少绘制两条。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if !raw.geometry.guides.isEmpty {
                    Button("清除参考线") {
                        update { $0.cameraRaw.geometry.guides = [] }
                    }
                    .help("删除全部参考线。")
                }
            }
            Picker("投影方式", selection: binding(\.projection)) {
                ForEach(CameraRawProjection.allCases, id: \.self) { Text(CameraRawDisplay.name($0.rawValue)).tag($0) }
            }
            .help("透视模式校正幅度较大，直线模式校正更柔和。")
            .accessibilityIdentifier("camera-raw-geometry-projection")
            geometrySlider("垂直", \.vertical, id: "vertical", help: "朝画面中心校正竖线。")
            geometrySlider("水平", \.horizontal, id: "horizontal", help: "朝画面中心校正横线。")
            geometrySlider("旋转", \.rotate, id: "rotate", range: CameraRawGeometrySettings.rotateRange, help: "绕画面中心旋转。")
            geometrySlider("宽高比", \.aspect, id: "aspect", help: "改变画面的宽高比例。")
            geometrySlider("缩放", \.scale, id: "scale", help: "在画布内缩放变换后的照片。")
            geometrySlider("水平偏移", \.offsetX, id: "offsetX", help: "向左或向右移动照片。")
            geometrySlider("垂直偏移", \.offsetY, id: "offsetY", help: "向上或向下移动照片。")
            Toggle("限制裁剪", isOn: binding(\.constrainCrop))
                .help("裁除变换后的空白边缘，再适应画布。")
            .accessibilityIdentifier("camera-raw-geometry-constrain-crop")
        }
    }

    private var uprightBinding: Binding<CameraRawUprightMode> {
        Binding(get: { raw.geometry.upright }, set: { mode in
            update { $0.cameraRaw.geometry.upright = mode }
            if mode != .guided { session.filterEdit?.drawingCameraRawGeometryGuide = false }
        })
    }

    private func binding<T>(_ key: WritableKeyPath<CameraRawGeometrySettings, T>) -> Binding<T> {
        Binding(get: { raw.geometry[keyPath: key] }, set: { value in update { $0.cameraRaw.geometry[keyPath: key] = value } })
    }

    private func geometrySlider(_ title: String, _ key: WritableKeyPath<CameraRawGeometrySettings, Double>, id: String,
                                range: ClosedRange<Double> = CameraRawGeometrySettings.toneRange, help: String) -> some View {
        let value = raw.geometry[keyPath: key]
        return HStack(spacing: 10) {
            Text(title).frame(minWidth: CameraRawControls.labelWidth, alignment: .leading).help(help)
                .scrubbable(sensitivity: 1,
                            value: Binding(get: { raw.geometry[keyPath: key] },
                                           set: { newValue in update { $0.cameraRaw.geometry[keyPath: key] = newValue } }), range: range)
            CameraRawSlider(value: value, range: range, track: .plain, help: help,
                            onChange: { rawValue in update { $0.cameraRaw.geometry[keyPath: key] = rawValue.rounded() } },
                            onReset: { update { $0.cameraRaw.geometry[keyPath: key] = 0 } })
                .accessibilityIdentifier("camera-raw-geometry-\(id)")
            TextField(title, value: Binding(get: { raw.geometry[keyPath: key] },
                                            set: { newValue in update { $0.cameraRaw.geometry[keyPath: key] = newValue } }),
                      format: .number.precision(.fractionLength(0)))
                .frame(width: 56).textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).help(help)
        }
    }

    private func update(_ change: (inout FilterSettings) -> Void) {
        var value = settings
        change(&value)
        session.updateFilter(value, preview: session.filterEdit?.preview ?? true)
    }
}

struct CameraRawCalibrationControls: View {
    @Bindable var session: EditorSession
    private var settings: FilterSettings { session.filterEdit?.settings ?? FilterSettings() }
    private var raw: CameraRawSettings { settings.cameraRaw }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("校准版本", selection: binding(\.process)) {
                ForEach(CameraRawProcessVersion.allCases, id: \.self) { Text(CameraRawDisplay.name($0.rawValue)).tag($0) }
            }
            .help("选择校准强度。第 6 版为默认。")
            .accessibilityIdentifier("camera-raw-calibration-process")
            Text(raw.calibration.process.summary)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .help(raw.calibration.process.summary)
            Text("阴影").font(.subheadline)
            calibrationSlider("色调", \.shadowTint, id: "shadowTint", help: "为最暗区域添加绿色或品红色。")
            Text("红原色").font(.subheadline)
            calibrationSlider("色相", \.redHue, id: "redHue", help: "改变红原色的色相。")
            calibrationSlider("饱和度", \.redSaturation, id: "redSaturation", help: "增强或减弱红原色的浓度。")
            Text("绿原色").font(.subheadline)
            calibrationSlider("色相", \.greenHue, id: "greenHue", help: "改变绿原色的色相。")
            calibrationSlider("饱和度", \.greenSaturation, id: "greenSaturation", help: "增强或减弱绿原色的浓度。")
            Text("蓝原色").font(.subheadline)
            calibrationSlider("色相", \.blueHue, id: "blueHue", help: "改变蓝原色的色相。")
            calibrationSlider("饱和度", \.blueSaturation, id: "blueSaturation", help: "增强或减弱蓝原色的浓度。")
        }
    }

    private func binding<T>(_ key: WritableKeyPath<CameraRawCalibrationSettings, T>) -> Binding<T> {
        Binding(get: { raw.calibration[keyPath: key] }, set: { value in update { $0.cameraRaw.calibration[keyPath: key] = value } })
    }

    private func calibrationSlider(_ title: String, _ key: WritableKeyPath<CameraRawCalibrationSettings, Double>, id: String, help: String) -> some View {
        let value = raw.calibration[keyPath: key]
        return HStack(spacing: 10) {
            Text(title).frame(minWidth: CameraRawControls.labelWidth, alignment: .leading).help(help)
                .scrubbable(sensitivity: 1,
                            value: Binding(get: { raw.calibration[keyPath: key] },
                                           set: { newValue in update { $0.cameraRaw.calibration[keyPath: key] = newValue } }),
                            range: CameraRawCalibrationSettings.toneRange)
            CameraRawSlider(value: value, range: CameraRawCalibrationSettings.toneRange, track: .plain, help: help,
                            onChange: { rawValue in update { $0.cameraRaw.calibration[keyPath: key] = rawValue.rounded() } },
                            onReset: { update { $0.cameraRaw.calibration[keyPath: key] = 0 } })
                .accessibilityIdentifier("camera-raw-calibration-\(id)")
            TextField(title, value: Binding(get: { raw.calibration[keyPath: key] },
                                            set: { newValue in update { $0.cameraRaw.calibration[keyPath: key] = newValue } }),
                      format: .number.precision(.fractionLength(0)))
                .frame(width: 56).textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).help(help)
        }
    }

    private func update(_ change: (inout FilterSettings) -> Void) {
        var value = settings
        change(&value)
        session.updateFilter(value, preview: session.filterEdit?.preview ?? true)
    }
}
