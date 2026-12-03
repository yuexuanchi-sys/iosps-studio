import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PhotoColorPanel: View {
    @Bindable var session: EditorSession
    @State private var profiles: [CMYKProfile] = []
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("色彩与印刷").font(.title2.bold())
                .accessibilityIdentifier("compositor-color-panel")
            VStack(alignment: .leading, spacing: 7) {
                Text("默认导出色彩").font(.headline)
                Picker("默认导出色彩", selection: Binding(get: { session.outputColor }, set: { session.chooseOutputColor($0) })) {
                    ForEach(PhotoOutputColor.allCases, id: \.self) { value in
                        Text(value.scenario).tag(value)
                    }
                }
                .labelsHidden()
                .accessibilityIdentifier("photo-output-color")
                Text("每次导出时都可以为文件单独选用其他色彩配置。")
                    .foregroundStyle(.secondary)
            }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                Text("印刷打样预览 · CMYK").font(.headline)
                HStack {
                    Menu(session.proofProfile?.displayName ?? "选择印刷配置") {
                        ForEach(profiles) { profile in
                            Button(profile.displayName) { session.proofProfile = profile }
                        }
                    }
                    .accessibilityIdentifier("photo-proof-profiles")
                    .disabled(profiles.isEmpty)
                    Button("载入 ICC…") { Task { await importProfile() } }
                        .accessibilityIdentifier("photo-proof-load")
                }
                Toggle("预览纸上效果", isOn: $session.proofsColors)
                    .accessibilityIdentifier("photo-proof-enabled")
                    .disabled(session.proofProfile == nil)
                Toggle("标记印不出的颜色", isOn: $session.showsGamutWarning)
                    .accessibilityIdentifier("photo-proof-warning")
                    .disabled(session.proofProfile == nil)
                Text("打样模拟白纸上的油墨效果。灰色标记表示印刷难以还原的颜色。")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let error {
                    Text(error).foregroundStyle(.red)
                        .accessibilityIdentifier("photo-proof-error")
                }
            }
            HStack {
                Spacer()
                Button("完成") { session.showsPhotoColorPanel = false }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("photo-color-close")
            }
        }
        .padding(24)
        .frame(width: 440)
        .task {
            profiles = CMYK.installed()
            if session.proofProfile == nil { session.proofProfile = CMYK.chosen }
        }
    }

    private func importProfile() async {
        let panel = NSOpenPanel()
        panel.title = "载入印刷色彩配置"
        panel.prompt = "载入"
        panel.allowedContentTypes = [UTType(filenameExtension: "icc") ?? .data, UTType(filenameExtension: "icm") ?? .data]
        guard await panel.begin() == .OK, let url = panel.url else { return }
        do {
            session.proofProfile = try CMYK.load(url)
            profiles = CMYK.installed()
            error = nil
        } catch {
            self.error = "无法载入色彩配置。请选择有效的 CMYK ICC 文件。"
        }
    }
}
