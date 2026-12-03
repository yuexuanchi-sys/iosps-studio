import SwiftUI

struct RefineSelectionSheet: View {
    let session: EditorSession
    let finish: () -> Void

    @State private var settings = SelectionRefinement()
    @State private var backdrop = RefinementBackdrop.white
    @State private var preview: CGImage?
    @State private var previewWorking = true
    @State private var applying = false
    @State private var failure: String?
    @State private var commitTask: Task<Void, Never>?

    private struct PreviewSettings: Equatable {
        let refinement: SelectionRefinement
        let backdrop: RefinementBackdrop
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("选择并修边").font(.title2.bold())
                Spacer()
                Picker("预览背景", selection: $backdrop) {
                    ForEach(RefinementBackdrop.allCases, id: \.self) { option in
                        Text(option.displayName).tag(option)
                    }
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
                .accessibilityIdentifier("selection-refinement-background")
            }
            ZStack {
                RoundedRectangle(cornerRadius: 7).fill(.quaternary)
                if let preview {
                    Image(decorative: preview, scale: 1).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .accessibilityLabel("修边预览")
                }
                if previewWorking {
                    ProgressView().controlSize(.small)
                        .padding(10).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 7))
                        .accessibilityLabel("正在生成修边预览")
                }
            }
            .frame(height: 218)
            slider("边缘半径", value: $settings.radius, bounds: 0...32, id: "radius")
            slider("平滑边缘", value: $settings.smoothness, bounds: 0...20, id: "smooth")
            slider("羽化", value: $settings.feather, bounds: 0...32, id: "feather")
            slider("移动边缘", value: $settings.shift, bounds: -32...32, id: "shift")
            Toggle("净化杂色（创建新图层）", isOn: $settings.decontaminates)
                .disabled(applying || !session.canDecontaminateSelection)
                .accessibilityIdentifier("selection-refinement-decontaminate")
                .help("以轮廓内侧的颜色修正边缘偏色。原图层仍保存在工程中。")
            if let failure { Text(failure).foregroundStyle(.orange).accessibilityIdentifier("selection-refinement-error") }
            HStack {
                Spacer()
                Button("取消") {
                    commitTask?.cancel()
                    finish()
                }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("selection-refinement-cancel")
                Button(applying ? "正在生成蒙版…" : "生成蒙版") { apply() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(applying || previewWorking || preview == nil)
                    .accessibilityIdentifier("selection-refinement-apply")
            }
        }
        .padding(22)
        .frame(width: 510)
        .task(id: PreviewSettings(refinement: settings, backdrop: backdrop)) { await refreshPreview() }
        .onDisappear { commitTask?.cancel() }
    }

    private func slider(_ label: String, value: Binding<Double>, bounds: ClosedRange<Double>, id: String) -> some View {
        HStack(spacing: 10) {
            Text(label).frame(width: 75, alignment: .leading)
            Slider(value: value, in: bounds, step: 1)
                .accessibilityLabel(label)
                .accessibilityIdentifier("selection-refinement-" + id)
            Text("\(Int(value.wrappedValue.rounded())) 像素")
                .monospacedDigit().foregroundStyle(.secondary)
                .frame(width: 69, alignment: .trailing)
        }
        .disabled(applying)
    }

    private func refreshPreview() async {
        guard let job = session.selectionRefinementJob() else {
            previewWorking = false
            failure = "请选择有像素的图层和一块选区。"
            return
        }
        let current = settings
        let background = backdrop
        previewWorking = true
        do {
            if preview != nil { try await Task.sleep(for: .milliseconds(60)) }
            let image = try await SelectionRefiner.shared.preview(job, options: current, backdrop: background)
            try Task.checkCancellation()
            preview = image
            failure = nil
            previewWorking = false
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled {
                preview = nil
                previewWorking = false
                failure = "无法生成预览。请重新选择要保留的区域。"
            }
        }
    }

    private func apply() {
        guard !applying, let job = session.selectionRefinementJob() else { return }
        let current = settings
        applying = true
        commitTask = Task {
            do {
                let result = try await SelectionRefiner.shared.prepare(job, options: current)
                try Task.checkCancellation()
                if session.applyRefinedSelection(job, result: result) {
                    finish()
                } else {
                    failure = "工程已变化或图层达到上限。请重新打开修边面板。"
                }
            } catch is CancellationError {
                return
            } catch {
                failure = "无法生成蒙版。请检查图层尺寸并重试。"
            }
            applying = false
        }
    }
}
