import SwiftUI

/// Select > Color Range's panel: the eyedroppers, Fuzziness and Invert, with the selection updating on the canvas.
struct ColorRangeSheet: View {
    @Bindable var session: EditorSession
    private var edit: ColorRangeEdit? { session.colorRange }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 6) {
                ForEach(HueSampleMode.allCases, id: \.self) { mode in
                    Button { edit?.sampleMode = mode } label: { eyedropper(mode) }
                        .buttonStyle(.plain)
                        // Holding Shift or Option lights up the eyedropper a click will use.
                        .background(edit?.effectiveMode == mode ? Color.accentColor.opacity(0.25) : .clear,
                                    in: RoundedRectangle(cornerRadius: 4))
                        .help(help(mode))
                        .accessibilityLabel(mode.displayName)
                }
                Spacer()
            }
            preview
            Text(edit?.hasColors == true ? "可点上方加减吸管，或按住 Shift 添加颜色、Option 移除颜色。"
                                         : "请点击画面选取要选中的颜色。")
                .font(.callout).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Text("颜色容差").fixedSize()
                    .scrubbable(sensitivity: 1, value: fuzziness, range: ColorRangeEdit.fuzzinessRange)
                AppSlider(value: fuzziness, in: ColorRangeEdit.fuzzinessRange)
                TextField("颜色容差", value: fuzziness, format: .number.precision(.fractionLength(0)))
                    .frame(width: 48).textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("colorRangeFuzziness")
            }
            .help("颜色与取样色相差在此范围内时都会被选中")
            Toggle("反选", isOn: Binding(get: { edit?.invert ?? false }, set: { edit?.invert = $0; session.updateColorRange() }))
                .accessibilityIdentifier("colorRangeInvert")
                .help("选中除取样颜色外的其余区域（例如去除纯色背景）")
            if let error = edit?.error {
                Text(error).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack {
                Button("取消") { session.cancelColorRange() }
                    .accessibilityIdentifier("colorRangeCancel")
                    .configuredNativeShortcut(.escape)
                Spacer()
                Button("确定") { session.commitColorRange() }
                    .accessibilityIdentifier("colorRangeOK")
                    .configuredNativeShortcut(.return).buttonStyle(.borderedProminent)
            }
        }
        .padding(24).frame(width: 340).fixedSize()
    }

    /// The selection in black and white, white where selected, shaped like the canvas: black until a color is picked.
    private var preview: some View {
        let image = edit?.image
        let size = image.map { CGSize(width: $0.width, height: $0.height) } ?? ColorRangeEdit.previewSize
        let scale = min(ColorRangeEdit.previewSize.width / size.width, ColorRangeEdit.previewSize.height / size.height)
        return ZStack {
            Color.black
            if let picture = edit?.preview { Image(decorative: picture, scale: 2).resizable() }
        }
        .frame(width: size.width * scale, height: size.height * scale)
        .overlay { Rectangle().strokeBorder(.white.opacity(0.2)) }
        .frame(maxWidth: .infinity)
    }

    private var fuzziness: Binding<Double> {
        Binding(get: { edit?.fuzziness ?? 40 }, set: { value in
            let clamped = min(ColorRangeEdit.fuzzinessRange.upperBound, max(ColorRangeEdit.fuzzinessRange.lowerBound, value.rounded()))
            guard let edit, edit.fuzziness != clamped else { return }
            edit.fuzziness = clamped
            session.updateColorRange()
        })
    }

    private func help(_ mode: HueSampleMode) -> String {
        switch mode {
        case .replace: "点击画面选取该颜色"
        case .add: "点击画面将该颜色加入选区"
        case .remove: "点击画面将该颜色移出选区"
        }
    }

    /// The eyedropper, with a plus or minus badge for Add and Remove, as Hue/Saturation's.
    private func eyedropper(_ mode: HueSampleMode) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Image(systemName: mode.symbol)
            if let badge = mode.badge {
                Image(systemName: badge).font(.system(size: 8, weight: .semibold)).offset(x: 3, y: 1)
            }
        }
        .frame(width: 24, height: 20)
    }
}
