import AppKit
import CoreGraphics
import SwiftUI
import TemplateKit
import UniformTypeIdentifiers

/// Birthday template card & poster wizard. Generates an isolated non-destructive Compositor project
/// in a fresh tab so the currently open source photo tab is never overwritten.
struct BirthdayTemplateSheet: View {
    let session: EditorSession
    let workspace: ProjectWorkspace
    let onClose: () -> Void

    @State private var templates: [BirthdayPrintTemplate] = []
    @State private var selectedID: String?
    @State private var sourceImage: CGImage?
    @State private var sourceName: String = ""
    @State private var heading: String = "生日快乐"
    @State private var message: String = "愿你岁岁常欢愉，万事皆胜意"
    @State private var includesSticker = true
    @State private var errorMessage: String?

    private var selectedTemplate: BirthdayPrintTemplate? {
        templates.first { $0.id == selectedID } ?? templates.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("生日纪念模板")
                        .font(.title3.weight(.semibold))
                    Text("自动新建独立模板工程，照片在画框内可无损拖拽缩放，文字与贴纸均可二次编辑")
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
                .help("关闭模板向导")
                .accessibilityLabel("关闭模板向导")
            }

            if templates.isEmpty {
                Text("未能加载内置生日模板列表。")
                    .foregroundStyle(.orange)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(templates) { template in
                            let selected = selectedTemplate?.id == template.id
                            Button {
                                selectedID = template.id
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    templateThumbnail(template)
                                        .frame(width: 112, height: 84)
                                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.15),
                                                              lineWidth: selected ? 2.5 : 1)
                                        )
                                    Text(template.title)
                                        .font(.caption.weight(selected ? .semibold : .regular))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(template.kind == .poster ? "竖版海报 1200×1500" : "横版贺卡 1500×1000")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(6)
                                .background(selected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.03),
                                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .accessibilityIdentifier("template-card-\(template.id)")
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            Divider()

            HStack(spacing: 12) {
                if let sourceImage {
                    Image(decorative: sourceImage, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 64, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.secondary.opacity(0.15))
                        .frame(width: 64, height: 48)
                        .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(sourceImage == nil ? "尚未选择模板照片" : "当前模板照片：\(sourceName)")
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                    Text("保留完整原图像素，生成后可直接拖动重调画框内构图。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(sourceImage == nil ? "选取照片…" : "更换照片…") {
                    Task { await pickPhoto() }
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("template-pick-photo")
            }

            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    Text("主标题").frame(width: 56, alignment: .leading)
                    TextField("例如：生日快乐", text: $heading)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("template-heading-field")
                }
                GridRow {
                    Text("祝福语").frame(width: 56, alignment: .leading)
                    TextField("写下一句送给朋友的祝福", text: $message)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("template-message-field")
                }
            }

            Toggle("附加生日主题贴纸（可自由移动或删除）", isOn: $includesSticker)
                .accessibilityIdentifier("template-sticker-toggle")

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            HStack {
                Spacer()
                Button("取消") { onClose() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("template-cancel-button")
                Button("生成独立模板工程") { generate() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(selectedTemplate == nil || sourceImage == nil)
                    .accessibilityIdentifier("template-generate-button")
            }
        }
        .padding(22)
        .frame(width: 560)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("birthday-template-sheet")
        .onAppear {
            loadInitialState()
        }
    }

    private func templateThumbnail(_ template: BirthdayPrintTemplate) -> some View {
        let paper = PhotoLayoutLayers.components(template.paperRGB)
        let accent = PhotoLayoutLayers.components(template.accentRGB)
        let ink = PhotoLayoutLayers.components(template.inkRGB)
        return GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack(alignment: .topLeading) {
                Color(.sRGB, red: paper.red, green: paper.green, blue: paper.blue)
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(.sRGB, red: accent.red, green: accent.green, blue: accent.blue))
                    .frame(width: max(8, template.photo.width * w + 4), height: max(8, template.photo.height * h + 4))
                    .offset(x: max(0, template.photo.x * w - 2), y: max(0, template.photo.y * h - 2))
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.black.opacity(0.18))
                    .frame(width: max(6, template.photo.width * w), height: max(6, template.photo.height * h))
                    .offset(x: template.photo.x * w, y: template.photo.y * h)
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color(.sRGB, red: ink.red, green: ink.green, blue: ink.blue).opacity(0.75))
                    .frame(width: max(12, template.heading.width * w * 0.7), height: 4)
                    .offset(x: template.heading.x * w, y: template.heading.y * h)
            }
        }
    }

    private func loadInitialState() {
        if templates.isEmpty {
            templates = (try? PhotoPrintTemplate.load()) ?? []
            selectedID = templates.first?.id
        }
        if sourceImage == nil, let base = session.cutoutBaseLayer, let asset = base.asset {
            sourceImage = asset.image
            sourceName = base.name
        }
    }

    private func pickPhoto() async {
        let panel = NSOpenPanel()
        panel.title = "选择模板照片"
        panel.prompt = "选用"
        panel.allowedContentTypes = UTType.importableImages
        panel.allowsMultipleSelection = false
        let response = await panel.begin()
        guard response == .OK, let url = panel.url else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let decoded = try await ImageImporter.shared.decode(url, flattenedPhotoshop: true)
            sourceImage = decoded.image
            sourceName = decoded.name
            errorMessage = nil
        } catch {
            errorMessage = "无法读取所选照片：\(error.localizedDescription)"
        }
    }

    private func generate() {
        guard let template = selectedTemplate, let sourceImage else { return }
        do {
            _ = try workspace.openTemplateProject(
                template, source: sourceImage,
                heading: heading, message: message, includesSticker: includesSticker
            )
            onClose()
        } catch {
            errorMessage = "无法生成模板工程：\(error.localizedDescription)"
        }
    }
}
