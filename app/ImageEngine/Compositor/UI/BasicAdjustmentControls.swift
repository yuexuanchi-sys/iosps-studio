import SwiftUI

struct BasicAdjustmentControls: View {
    @Binding var settings: PhotoBasicAdjustments
    @Binding var previews: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                ForEach(BasicAdjustmentPreset.allCases, id: \.self) { preset in
                    Button(preset.displayName) {
                        settings = preset.adjustments
                        previews = true
                    }
                    .buttonStyle(.bordered)
                    .tint(settings == preset.adjustments ? .accentColor : nil)
                    .accessibilityAddTraits(settings == preset.adjustments ? .isSelected : [])
                    .accessibilityIdentifier("basic-preset-" + preset.rawValue)
                }
            }
            Divider()
            control("亮度", id: "brightness", value: $settings.brightness)
            control("对比度", id: "contrast", value: $settings.contrast)
            control("饱和度", id: "saturation", value: $settings.saturation)
            control("曝光", id: "exposure", value: $settings.exposure, range: PhotoBasicAdjustments.exposureRange,
                    step: 0.05, decimals: 2, unit: "挡")
            control("色温", id: "temperature", value: $settings.temperature)
            control("高光", id: "highlights", value: $settings.highlights)
            control("阴影", id: "shadows", value: $settings.shadows)
            control("锐化", id: "sharpen", value: $settings.sharpen, range: PhotoBasicAdjustments.positiveRange)
            control("暗角", id: "vignette", value: $settings.vignette, range: PhotoBasicAdjustments.positiveRange)
            HStack {
                Button(previews ? "对比原图" : "返回调色效果") { previews.toggle() }
                    .configuredNativeShortcut("p", modifiers: .option)
                    .accessibilityIdentifier("basic-compare")
                    .accessibilityValue(previews ? "正在显示调色效果" : "正在显示原图")
                Spacer()
                Button("一键重置") {
                    settings = PhotoBasicAdjustments()
                    previews = true
                }
                .accessibilityIdentifier("basic-reset")
            }
        }
    }

    private func control(_ title: String, id: String, value: Binding<Double>,
                         range: ClosedRange<Double> = PhotoBasicAdjustments.signedRange,
                         step: Double = 1, decimals: Int = 0, unit: String = "") -> some View {
        HStack(spacing: 10) {
            Text(title).frame(width: 52, alignment: .leading)
            Slider(value: value, in: range, step: step) { Text(title) }
                .labelsHidden()
                .accessibilityIdentifier("basic-" + id + "-slider")
            TextField(title, value: value, format: .number.precision(.fractionLength(0...decimals)))
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .frame(width: 62)
                .accessibilityIdentifier("basic-" + id)
            Text(unit).foregroundStyle(.secondary).frame(width: 18, alignment: .leading)
        }
    }
}

struct ColorPresetPicker<Value: Equatable>: View {
    let id: String
    let current: Value
    let values: KeyPath<BasicAdjustmentPreset, Value>
    let apply: (Value) -> Void

    var body: some View {
        Picker("场景预设", selection: Binding<BasicAdjustmentPreset?>(get: {
            BasicAdjustmentPreset.allCases.first { $0[keyPath: values] == current }
        }, set: { preset in
            if let preset { apply(preset[keyPath: values]) }
        })) {
            Text("自定").tag(nil as BasicAdjustmentPreset?)
            ForEach(BasicAdjustmentPreset.allCases, id: \.self) { preset in
                Text(preset.displayName).tag(Optional(preset))
                    .accessibilityIdentifier(id + "-" + preset.rawValue)
            }
        }
        .pickerStyle(.menu)
        .accessibilityIdentifier(id)
    }
}
