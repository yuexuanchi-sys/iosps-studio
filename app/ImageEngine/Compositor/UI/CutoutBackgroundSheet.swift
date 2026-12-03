import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Modal sheet for offline one-click cutout (using native `LayerMask`) and native background
/// replacement (transparent, solid vector rectangle, live gradient, or local photo).
/// Mounted outside `.dark` chrome on `ContentView.activeSheet` so light & dark modes stay crisp.
struct CutoutBackgroundSheet: View {
    @Bindable var session: EditorSession
    let onClose: () -> Void

    @State private var quality: BackgroundQuality = .basic
    @State private var isWorking = false
    @State private var localNotice: String?

    private var hasCutoutMask: Bool { session.cutoutBaseLayer?.mask != nil }
    private var currentBackground: PhotoBackgroundChoice { session.currentBackgroundChoice }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("一键抠图与换底")
                        .font(.title3.weight(.semibold))
                    Text("离线智能分离主体并生成可逆图层蒙版，可随时画笔修边或更换背景")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("关闭抠图换底面板")
                .accessibilityLabel("关闭抠图换底面板")
            }

            // Section 1: One-click cutout
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("第一步：智能抠出主体").font(.headline)
                    Spacer()
                    Picker("抠图精度", selection: $quality) {
                        Text("快速").tag(BackgroundQuality.basic)
                        Text("精细发丝").tag(BackgroundQuality.advanced)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 148)
                    .accessibilityIdentifier("cutout-quality-picker")
                }

                HStack(spacing: 10) {
                    Button {
                        Task { await runCutout() }
                    } label: {
                        HStack(spacing: 6) {
                            if isWorking {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "person.crop.rectangle")
                            }
                            Text(hasCutoutMask ? "重新一键抠图" : "一键抠出主体")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isWorking || session.cutoutBaseLayer == nil)
                    .accessibilityIdentifier("cutout-run-button")

                    if hasCutoutMask {
                        Button("画笔微调边缘") {
                            session.showsCutoutEdgeRefineBar = true
                            if let baseID = session.cutoutBaseLayer?.id {
                                session.selectLayerTarget(baseID, mask: true)
                            }
                            session.selectTool(.brush)
                            session.brushMode = .paint
                            onClose()
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("cutout-open-refine")

                        Button("恢复完整背景") {
                            session.restoreCutoutBackground()
                            localNotice = "已移除抠图蒙版并恢复原始背景。"
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("cutout-restore-background")
                    }
                }

                if hasCutoutMask {
                    Label("主体蒙版已就绪：可直接在下方切换纯色、渐变或照片背景。", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else {
                    Text("抠图仅作用于底图照片层，上方的花字、贴纸与调色层将保持完整不受影响。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            // Section 2: Replace background
            VStack(alignment: .leading, spacing: 10) {
                Text("第二步：更换背景（原生可编辑图层）").font(.headline)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(PhotoBackgroundChoice.paletteChoices) { choice in
                        let selected = currentBackground == choice
                        Button {
                            Task { await applyBackground(choice) }
                        } label: {
                            HStack(spacing: 8) {
                                backgroundSwatch(choice)
                                    .frame(width: 28, height: 22)
                                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .strokeBorder(Color.primary.opacity(0.2), lineWidth: 1)
                                    )
                                Text(choice.title)
                                    .font(.callout)
                                    .foregroundStyle(.primary)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.04),
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.12),
                                                  lineWidth: selected ? 2 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(isWorking)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("cutout-bg-\(choice.rawValue)")
                    }
                }

                HStack {
                    Button {
                        Task { await pickPhotoBackground() }
                    } label: {
                        Label("选取本地照片作背景…", systemImage: "photo.on.rectangle")
                    }
                    .buttonStyle(.bordered)
                    .disabled(isWorking)
                    .accessibilityIdentifier("cutout-bg-photo")

                    Spacer()
                }
            }

            if let localNotice {
                Text(localNotice)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Spacer()
                Button("完成") { onClose() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("cutout-sheet-done")
            }
        }
        .padding(22)
        .frame(width: 520)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cutout-background-sheet")
    }

    @ViewBuilder
    private func backgroundSwatch(_ choice: PhotoBackgroundChoice) -> some View {
        switch choice {
        case .transparent:
            Canvas { ctx, size in
                let step: CGFloat = 5
                for y in stride(from: CGFloat(0), to: size.height, by: step) {
                    for x in stride(from: CGFloat(0), to: size.width, by: step) {
                        let odd = (Int(x / step) + Int(y / step)).isMultiple(of: 2)
                        ctx.fill(Path(CGRect(x: x, y: y, width: step, height: step)),
                                 with: .color(odd ? .gray.opacity(0.2) : .gray.opacity(0.45)))
                    }
                }
            }
        case .ivory, .rose, .sky:
            if let rgb = choice.solidRGB {
                Color(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue)
            }
        case .warmGradient, .freshGradient:
            if let pair = choice.gradientColors {
                LinearGradient(
                    colors: [
                        Color(.sRGB, red: pair.start.red, green: pair.start.green, blue: pair.start.blue),
                        Color(.sRGB, red: pair.end.red, green: pair.end.green, blue: pair.end.blue),
                    ],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            }
        case .photo:
            Color.secondary.opacity(0.3)
        }
    }

    private func runCutout() async {
        isWorking = true
        localNotice = nil
        let ok = await session.runOneClickCutout(quality: quality)
        isWorking = false
        if ok {
            localNotice = "已完成智能抠图！可继续在下方换底，或点「画笔微调边缘」。"
        } else if let err = session.brushError {
            localNotice = err
            session.brushError = nil
        }
    }

    private func applyBackground(_ choice: PhotoBackgroundChoice) async {
        isWorking = true
        localNotice = nil
        let ok = await session.applyBackgroundChoice(choice)
        isWorking = false
        if ok {
            localNotice = choice == .transparent ? "已切换为透明背景。" : "已应用「\(choice.title)」原生背景图层。"
        } else if let err = session.brushError {
            localNotice = err
            session.brushError = nil
        }
    }

    private func pickPhotoBackground() async {
        let panel = NSOpenPanel()
        panel.title = "选择背景照片"
        panel.prompt = "设为背景"
        panel.allowedContentTypes = UTType.importableImages
        panel.allowsMultipleSelection = false
        let response = await panel.begin()
        guard response == .OK, let url = panel.url else { return }
        isWorking = true
        let ok = await session.applyBackgroundChoice(.photo, photoURL: url)
        isWorking = false
        if ok {
            localNotice = "已将「\(url.lastPathComponent)」设为底层背景照片。"
        } else if let err = session.brushError {
            localNotice = err
            session.brushError = nil
        }
    }
}
