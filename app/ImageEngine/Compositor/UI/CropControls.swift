import SwiftUI

/// The Crop tool's header. A view of its own because dragging the crop frame changes `cropRect` on
/// every mouse move: read here, only this bar re-renders, not the whole editor and its Layers panel.
struct CropControls: View {
    @Environment(\.hostColorScheme) private var hostColorScheme
    @Bindable var session: EditorSession
    @State private var showsCustomRatio = false
    @State private var customRatio = "4:5"
    private let ratioGroups = [["Free", "Canvas"], ["1:1"], ["4:3", "3:2", "16:9", "2:1", "2.39:1"], ["3:4", "9:16"]]
    private var ratios: [String] { ratioGroups.flatMap { $0 } }

    private func displayRatio(_ ratio: String) -> String {
        switch ratio {
        case "Free": "自由比例"
        case "Canvas": "原图比例"
        default: ratio
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            Text("裁剪").font(ToolHeaderStyle.titleFont)
            Picker("比例", selection: ratioSelection) {
                // Grouped by shape: free and the canvas's own proportions, square, wide, tall.
                ForEach(ratioGroups.indices, id: \.self) { index in
                    if index > 0 { Divider() }
                    ForEach(ratioGroups[index], id: \.self) { ratio in
                        Text(displayRatio(ratio)).tag(ratio)
                    }
                }
                if !ratios.contains(session.cropRatioChoice) {
                    Text(session.cropRatioChoice).tag(session.cropRatioChoice)
                }
                Divider()
                Text("自定义…").tag("Custom")
            }.frame(width: 170)
                .accessibilityIdentifier("cropRatioPicker")
                .popover(isPresented: $showsCustomRatio) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("自定义比例").font(.headline)
                        TextField("宽:高", text: $customRatio)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("cropCustomRatioField")
                            .onSubmit { applyCustomRatio() }
                        Text("输入宽:高格式，例如 4:5 或 3:2")
                            .font(.caption).foregroundStyle(.secondary)
                        if PhotoCropAspect.normalizedCustomRatio(customRatio) == nil {
                            Text("请输入正数比例，且在文档尺寸允许范围内。")
                                .font(.caption).foregroundStyle(.orange)
                                .accessibilityIdentifier("cropCustomRatioError")
                        }
                        HStack {
                            Button("取消") { showsCustomRatio = false }
                                .accessibilityIdentifier("cropCustomRatioCancel")
                            Spacer()
                            Button("应用") { applyCustomRatio() }
                                .accessibilityIdentifier("cropCustomRatioApply")
                                .disabled(PhotoCropAspect.normalizedCustomRatio(customRatio) == nil)
                        }
                    }
                    .padding(16).frame(width: 280)
                    .environment(\.colorScheme, hostColorScheme)
                }
            if let rect = session.cropRect {
                Text(verbatim: "\(Int(rect.width)) × \(Int(rect.height)) 像素").monospacedDigit()
                    .accessibilityIdentifier("cropDimensions")
            }
            Spacer()
            Button("重置") { session.resetCrop() }
                .accessibilityIdentifier("cropReset")
                .disabled(session.cropRect == nil && session.cropRatioChoice == PhotoCropAspect.free.compositorChoice)
            Button("取消") { session.cancelCrop() }
                .accessibilityIdentifier("cropCancel")
                .disabled(session.cropRect == nil)
            Button("应用裁剪") { Task { await session.commitCrop() } }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("cropApply")
                .disabled(session.cropRect == nil)
        }.padding(.horizontal, 18).toolHeaderBar().disabled(session.showsBusy || session.document == nil)
    }

    private var ratioSelection: Binding<String> {
        Binding(get: { session.cropRatioChoice }, set: { choice in
            if choice == "Custom" {
                if CropGeometry.ratio(session.cropRatioChoice) != nil { customRatio = session.cropRatioChoice }
                showsCustomRatio = true
            } else {
                session.cropRatioChoice = choice
                session.changeCropRatio()
            }
        })
    }

    private func applyCustomRatio() {
        if session.setCustomCropRatio(customRatio) { showsCustomRatio = false }
    }
}
