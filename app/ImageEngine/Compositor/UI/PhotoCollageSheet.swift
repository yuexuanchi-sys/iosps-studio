import AppKit
import CoreGraphics
import SwiftUI
import TemplateKit
import UniformTypeIdentifiers

/// Multi-photo collage wizard supporting 2–9 local photos, drag-free add/remove/reorder,
/// 4 layout modes (九宫格 / 自由排版 / 竖向长图 / 横向长图), gap control, and background colors.
/// Always opens an isolated non-destructive Compositor project tab.
struct PhotoCollageSheet: View {
    let session: EditorSession
    let workspace: ProjectWorkspace
    let onClose: () -> Void

    @State private var photos: [CollagePhotoItem] = []
    @State private var mode: PhotoCollageMode = .grid
    @State private var gap: Double = 16
    @State private var backgroundRGB: UInt32 = CollageBackgroundSwatch.presets[0].rgb
    @State private var errorMessage: String?

    private var canGenerate: Bool {
        PhotoCollageLayout.photoCount.contains(photos.count)
    }

    private var previewLayout: PhotoCollageLayout? {
        guard canGenerate else { return nil }
        return try? PhotoCollageLayout.make(mode: mode, photos: photos.map(\.geometry), gap: Int(gap.rounded()))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("多图拼图向导")
                        .font(.title3.weight(.semibold))
                    Text("选择 2 至 9 张照片，生成独立可编辑拼图工程，每格照片均可在画框内无损拖动与缩放")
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
                .help("关闭拼图向导")
                .accessibilityLabel("关闭拼图向导")
            }

            HStack(alignment: .top, spacing: 16) {
                // Left column: Photo queue (add / reorder / delete)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("已选照片（\(photos.count) / 9）")
                            .font(.headline)
                        Spacer()
                        Button {
                            Task { await addPhotos() }
                        } label: {
                            Label("添加照片…", systemImage: "plus")
                        }
                        .controlSize(.small)
                        .buttonStyle(.bordered)
                        .disabled(photos.count >= 9)
                        .accessibilityIdentifier("collage-add-photos")
                    }

                    if photos.isEmpty {
                        VStack(spacing: 6) {
                            Image(systemName: "photo.stack")
                                .font(.title2)
                                .foregroundStyle(.secondary)
                            Text("请至少添加 2 张照片开始拼图")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 196)
                        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    } else {
                        ScrollView {
                            VStack(spacing: 6) {
                                ForEach(Array(photos.enumerated()), id: \.element.id) { index, item in
                                    HStack(spacing: 8) {
                                        Text("\(index + 1)")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .frame(width: 16)
                                        Image(decorative: item.image, scale: 1)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 36, height: 28)
                                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                        Text(item.name)
                                            .font(.caption)
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        Button {
                                            movePhoto(at: index, by: -1)
                                        } label: {
                                            Image(systemName: "chevron.up").font(.caption2)
                                        }
                                        .buttonStyle(.borderless)
                                        .disabled(index == 0)
                                        .help("上移")
                                        .accessibilityLabel("上移第 \(index + 1) 张")

                                        Button {
                                            movePhoto(at: index, by: 1)
                                        } label: {
                                            Image(systemName: "chevron.down").font(.caption2)
                                        }
                                        .buttonStyle(.borderless)
                                        .disabled(index == photos.count - 1)
                                        .help("下移")
                                        .accessibilityLabel("下移第 \(index + 1) 张")

                                        Button {
                                            photos.remove(at: index)
                                        } label: {
                                            Image(systemName: "trash").font(.caption2)
                                        }
                                        .buttonStyle(.borderless)
                                        .help("移除")
                                        .accessibilityLabel("移除第 \(index + 1) 张")
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                }
                            }
                        }
                        .frame(height: 196)
                    }
                }
                .frame(width: 260)

                // Right column: Layout mode, gap, background & live wireframe preview
                VStack(alignment: .leading, spacing: 12) {
                    Text("布局样式").font(.headline)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        ForEach(PhotoCollageMode.allCases) { option in
                            let selected = mode == option
                            Button(option.displayName) { mode = option }
                                .buttonStyle(.bordered)
                                .tint(selected ? .accentColor : nil)
                                .frame(maxWidth: .infinity)
                                .accessibilityAddTraits(selected ? .isSelected : [])
                                .accessibilityIdentifier(option.accessibilityID)
                        }
                    }

                    HStack(spacing: 8) {
                        Text("间距").frame(width: 34, alignment: .leading)
                        AppSlider(value: $gap, in: 0...48, step: 2)
                            .accessibilityLabel("拼图间距")
                            .accessibilityIdentifier("collage-gap-slider")
                        Text(verbatim: "\(Int(gap.rounded())) 像素")
                            .font(.caption.monospacedDigit())
                            .frame(width: 52, alignment: .trailing)
                    }

                    HStack(spacing: 8) {
                        Text("底色").frame(width: 34, alignment: .leading)
                        ForEach(CollageBackgroundSwatch.presets) { swatch in
                            let c = PhotoLayoutLayers.components(swatch.rgb)
                            let selected = backgroundRGB == swatch.rgb
                            Button {
                                backgroundRGB = swatch.rgb
                            } label: {
                                Circle()
                                    .fill(Color(.sRGB, red: c.red, green: c.green, blue: c.blue))
                                    .frame(width: 22, height: 22)
                                    .overlay(
                                        Circle().strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.25),
                                                              lineWidth: selected ? 2.5 : 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .help(swatch.title)
                            .accessibilityLabel("底色 \(swatch.title)")
                            .accessibilityIdentifier("collage-bg-\(swatch.id)")
                        }
                    }

                    // Schematic preview of the computed frames
                    ZStack {
                        let bg = PhotoLayoutLayers.components(backgroundRGB)
                        let luma = 0.299 * bg.red + 0.587 * bg.green + 0.114 * bg.blue
                        let inkColor = luma > 0.55 ? Color.black.opacity(0.68) : Color.white.opacity(0.84)
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(.sRGB, red: bg.red, green: bg.green, blue: bg.blue))
                        if let layout = previewLayout {
                            GeometryReader { proxy in
                                let scale = min((proxy.size.width - 12) / max(1, CGFloat(layout.width)),
                                                (proxy.size.height - 12) / max(1, CGFloat(layout.height)))
                                let drawW = CGFloat(layout.width) * scale
                                let drawH = CGFloat(layout.height) * scale
                                let ox = (proxy.size.width - drawW) / 2
                                let oy = (proxy.size.height - drawH) / 2
                                ForEach(Array(layout.frames.enumerated()), id: \.offset) { idx, f in
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(Color.accentColor.opacity(0.32))
                                        .overlay(
                                            Text("\(idx + 1)")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(inkColor)
                                        )
                                        .frame(width: max(4, CGFloat(f.width) * scale),
                                               height: max(4, CGFloat(f.height) * scale))
                                        .position(x: ox + (CGFloat(f.x) + CGFloat(f.width) / 2) * scale,
                                                  y: oy + (CGFloat(f.y) + CGFloat(f.height) / 2) * scale)
                                }
                            }
                        } else {
                            Text("添加 2–9 张照片后预览版式")
                                .font(.caption)
                                .foregroundStyle(inkColor)
                        }
                    }
                    .frame(height: 104)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
                    )
                }
                .frame(maxWidth: .infinity)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            HStack {
                if !canGenerate {
                    Text("至少需要 2 张照片才能生成拼图。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("取消") { onClose() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("collage-cancel-button")
                Button("生成独立拼图工程") { generate() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canGenerate)
                    .accessibilityIdentifier("collage-generate-button")
            }
        }
        .padding(22)
        .frame(width: 600)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("photo-collage-sheet")
        .onAppear {
            if photos.isEmpty, let base = session.cutoutBaseLayer, let asset = base.asset {
                photos.append(CollagePhotoItem(name: base.name, image: asset.image))
            }
        }
    }

    private func movePhoto(at index: Int, by offset: Int) {
        let target = index + offset
        guard photos.indices.contains(index), photos.indices.contains(target) else { return }
        photos.swapAt(index, target)
    }

    private func addPhotos() async {
        let panel = NSOpenPanel()
        panel.title = "添加拼图照片"
        panel.prompt = "添加"
        panel.allowedContentTypes = UTType.importableImages
        panel.allowsMultipleSelection = true
        let response = await panel.begin()
        guard response == .OK else { return }
        errorMessage = nil
        for url in panel.urls {
            guard photos.count < 9 else { break }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            if let decoded = try? await ImageImporter.shared.decode(url, flattenedPhotoshop: true) {
                photos.append(CollagePhotoItem(name: decoded.name, image: decoded.image))
            }
        }
    }

    private func generate() {
        guard canGenerate else { return }
        do {
            _ = try workspace.openCollageProject(
                photos, mode: mode, gap: Int(gap.rounded()), backgroundRGB: backgroundRGB
            )
            onClose()
        } catch {
            errorMessage = "无法生成拼图工程：\(error.localizedDescription)"
        }
    }
}
