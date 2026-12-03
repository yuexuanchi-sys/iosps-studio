import SwiftUI

struct BrushPresetControls: View {
    @Environment(\.hostColorScheme) private var hostColorScheme
    @Bindable var session: EditorSession
    @AppStorage("compositor.brushTips") private var saved = Data()
    @State private var managing = false
    @State private var name = ""

    var body: some View {
        Menu("笔刷预设") {
            ForEach(Array(BrushTipPreset.supplied.enumerated()), id: \.offset) { index, preset in
                Button(preset.name) { apply(preset) }
                    .accessibilityIdentifier("brush-preset-default-\(index)")
            }
            if !presets.isEmpty {
                Divider()
                ForEach(presets) { preset in
                    Button(preset.name) { apply(preset) }
                        .accessibilityIdentifier("brush-preset-" + preset.id.uuidString)
                }
            }
            Divider()
            Button("管理我的预设…") { managing = true }
                .accessibilityIdentifier("brush-preset-manage")
        }
        .fixedSize()
        .accessibilityIdentifier("brush-presets")
        .popover(isPresented: $managing) {
            VStack(alignment: .leading, spacing: 9) {
                Text("我的笔刷预设").font(.headline)
                HStack {
                    TextField("预设名称", text: $name)
                        .accessibilityIdentifier("brush-preset-name")
                    Button("保存当前笔刷") { addCurrent() }
                        .disabled(!canSave)
                        .accessibilityIdentifier("brush-preset-save")
                }
                if !presets.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(presets) { preset in
                                HStack {
                                    Button(preset.name) { apply(preset); managing = false }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("brush-preset-use-" + preset.id.uuidString)
                                    Spacer()
                                    Button("删除") { store(presets.filter { $0.id != preset.id }) }
                                        .accessibilityIdentifier("brush-preset-remove-" + preset.id.uuidString)
                                        .accessibilityLabel("删除 \(preset.name)")
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 170)
                }
                Button("完成") { managing = false }.keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("brush-preset-close")
            }
            .padding(14).frame(width: 328)
            .environment(\.colorScheme, hostColorScheme)
        }
    }

    private var presets: [BrushTipPreset] { BrushTipPreset.decode(saved) }
    private var draft: BrushTipPreset {
        BrushTipPreset(name: name.trimmingCharacters(in: .whitespacesAndNewlines), settings: session.brushSettings)
    }
    private var canSave: Bool { draft.isValid && presets.count < 32 && !presets.contains { $0.name == draft.name } }

    private func apply(_ preset: BrushTipPreset) {
        preset.apply(to: &session.brushSettings)
    }

    private func addCurrent() {
        guard canSave else { return }
        store(presets + [draft])
        name = ""
    }

    private func store(_ presets: [BrushTipPreset]) {
        if let data = try? JSONEncoder().encode(presets) { saved = data }
    }
}
