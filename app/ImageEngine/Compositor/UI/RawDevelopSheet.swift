import SwiftUI

/// Develops a screen-sized preview while the sliders move and a full frame on import.
struct RawDevelopSheet: View {
    let session: EditorSession
    let url: URL
    let asShot: RawDevelopSettings
    @State private var settings: RawDevelopSettings
    @State private var preview: CGImage?
    @State private var working = true
    @State private var failed = false

    init(session: EditorSession, url: URL, settings: RawDevelopSettings) {
        self.session = session
        self.url = url
        self.asShot = settings
        _settings = State(initialValue: settings)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("RAW 显影").font(.title2.bold())
                Text(url.lastPathComponent).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Spacer()
                Text("每通道 16 位").font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Text("显影预设")
                ForEach(RawScenePreset.allCases, id: \.self) { preset in
                    Button(preset.displayName) { settings = preset.develop(from: asShot) }
                        .accessibilityIdentifier("raw-develop-preset-\(preset.rawValue)")
                }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.20))
                if let preview {
                    Image(decorative: preview, scale: 1).resizable().aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                if session.rawImporting || working {
                    VStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(session.rawImporting ? "正在显影原尺寸照片…" : "正在生成预览…")
                            .foregroundStyle(.secondary)
                    }
                    .padding(12).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                } else if failed {
                    Text("无法显影这张照片。请检查文件是否完整、相机型号是否受系统支持。")
                        .padding(16).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                        .accessibilityIdentifier("raw-develop-error")
                }
            }
            .frame(height: 204)
            Group {
                slider("曝光", id: "exposure", value: $settings.exposure, range: -3...3, unit: " 档", precision: 2)
                slider("色温", id: "temperature", value: $settings.temperature, range: 2000...12000, unit: " K", precision: 0)
                slider("色调", id: "tint", value: $settings.tint, range: -150...150, unit: "", precision: 0)
                slider("色调曲线强度", id: "boost", value: $settings.boost, range: 0...1, unit: "", precision: 2)
                slider("明暗降噪", id: "noise", value: $settings.noiseReduction, range: 0...1, unit: "", precision: 2)
                    .disabled(!settings.supportsNoiseReduction)
                    .help(settings.supportsNoiseReduction ? "减弱亮度噪点，强度过高会抹去细节。" : "此相机的文件不支持明暗降噪。")
                HStack(spacing: 20) {
                    Toggle("校正镜头", isOn: $settings.lensCorrection)
                        .accessibilityIdentifier("raw-develop-lens")
                        .disabled(!settings.supportsLensCorrection)
                        .help(settings.supportsLensCorrection ? "减少镜头造成的畸变和暗角。" : "此文件缺少可用的镜头配置。")
                    Toggle("恢复高光", isOn: $settings.highlightRecovery)
                        .accessibilityIdentifier("raw-develop-highlights")
                        .disabled(!settings.supportsHighlightRecovery)
                        .help(settings.supportsHighlightRecovery ? "恢复部分过亮区域的细节。" : "此相机的文件不支持恢复高光。")
                }
                HStack {
                    Button("恢复相机设置") { settings.reset() }.disabled(settings.isAsShot)
                        .accessibilityIdentifier("raw-develop-reset")
                    Spacer()
                    Button("取消") { session.finishRawDevelop(nil) }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("raw-develop-cancel")
                    Button("导入并继续调色") { session.finishRawDevelop(settings, openingCameraRaw: true) }
                        .disabled(preview == nil || failed)
                        .accessibilityIdentifier("raw-develop-grade")
                    Button("导入") { session.finishRawDevelop(settings) }.keyboardShortcut(.defaultAction)
                        .disabled(preview == nil || failed)
                        .accessibilityIdentifier("raw-develop-import")
                }
            }
            .disabled(session.rawImporting)
        }
        .padding(20)
        .frame(width: 580)
        .accessibilityIdentifier("raw-develop-sheet")
        .interactiveDismissDisabled(session.rawImporting)
        .task(id: settings) { await refreshPreview() }
    }

    private func refreshPreview() async {
        let current = settings
        if preview != nil { try? await Task.sleep(for: .milliseconds(60)) }
        guard !Task.isCancelled else { return }
        working = true
        let image = await RawImporter.Queue.shared.develop(url, settings: current, limit: 800)
        guard !Task.isCancelled else { return }
        preview = image
        failed = image == nil
        working = false
    }

    private func slider(_ title: String, id: String, value: Binding<Float>, range: ClosedRange<Float>,
                        unit: String, precision: Int) -> some View {
        HStack(spacing: 10) {
            Text(title).frame(width: 104, alignment: .leading)
            AppSlider(value: value, in: range)
                .accessibilityLabel(title)
                .accessibilityIdentifier("raw-develop-slider-\(id)")
            Text(String(format: "%.\(precision)f%@", value.wrappedValue, unit))
                .monospacedDigit().foregroundStyle(.secondary)
                .frame(width: 72, alignment: .trailing)
                .accessibilityIdentifier("raw-develop-value-\(id)")
        }
    }
}

extension View {
    func rawDevelopSheet(_ session: EditorSession) -> some View {
        sheet(isPresented: Binding(
            get: { session.showsRawDevelop },
            set: { if !$0 { session.finishRawDevelop(nil) } }
        )) {
            if let develop = session.rawDevelop {
                RawDevelopSheet(session: session, url: develop.url, settings: develop.settings)
            }
        }
    }
}
