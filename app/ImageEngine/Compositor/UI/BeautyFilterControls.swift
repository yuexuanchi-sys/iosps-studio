import SwiftUI

/// Offline portrait beauty controls rendered inside `FilterSheet` for `.portraitBeauty`.
/// Offers 3 curated presets (`自然` / `清透` / `柔和`), independent smoothing & brightening sliders,
/// original comparison, and one-click reset while preserving eye/eyebrow/lip detail.
struct BeautyFilterControls: View {
    @Binding var settings: PhotoBeautySettings
    @Binding var previews: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: "face.smiling")
                    .foregroundStyle(Color.accentColor)
                Text(settings.faces.isEmpty
                     ? "未检测到人脸区域"
                     : "已离线识别 \(settings.faces.count) 张人脸，自动保护眼、眉、唇细节")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Text("美颜档位")
                    .frame(width: 60, alignment: .leading)
                ForEach(PhotoBeautyPreset.allCases) { preset in
                    let selected = preset.matches(settings)
                    Button(preset.displayName) {
                        settings.smoothing = preset.smoothing
                        settings.brightening = preset.brightening
                        previews = true
                    }
                    .buttonStyle(.bordered)
                    .tint(selected ? .accentColor : nil)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("beauty-preset-\(preset.rawValue)")
                }
            }

            Divider()

            sliderRow(title: "磨皮柔肤", id: "beauty-smoothing", value: $settings.smoothing)
            sliderRow(title: "自然美白", id: "beauty-brightening", value: $settings.brightening)

            HStack {
                Button(previews ? "对比原图" : "返回美颜效果") { previews.toggle() }
                    .configuredNativeShortcut("p", modifiers: .option)
                    .accessibilityIdentifier("beauty-compare")
                    .accessibilityValue(previews ? "正在显示美颜效果" : "正在显示原图")
                Spacer()
                Button("一键重置") {
                    settings.smoothing = 0
                    settings.brightening = 0
                    previews = true
                }
                .accessibilityIdentifier("beauty-reset")
            }
        }
    }

    private func sliderRow(title: String, id: String, value: Binding<Double>) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .frame(width: 60, alignment: .leading)
            AppSlider(value: Binding(get: { value.wrappedValue * 100 },
                                     set: { value.wrappedValue = min(1, max(0, $0 / 100)) }),
                      in: 0...100, step: 1)
                .accessibilityLabel(title)
                .accessibilityIdentifier("\(id)-slider")
            Text("\(Int((value.wrappedValue * 100).rounded()))%")
                .font(.callout.monospacedDigit())
                .frame(width: 42, alignment: .trailing)
                .accessibilityIdentifier("\(id)-value")
        }
    }
}
