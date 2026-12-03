import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct BatchPhotoPanel: View {
    let recent: RecordedPhotoEdit?
    let close: () -> Void
    @State private var queue = BatchPhotoQueue()
    @State private var choice = OperationChoice.original
    @State private var requiresSize = false
    @State private var width = "1600"
    @State private var height = "1200"
    @State private var format = BatchPhotoFormat.png
    @State private var task: Task<Void, Never>?
    @State private var selectionError: String?

    private enum OperationChoice: String, Hashable {
        case original, clarity, backlit, portrait, warmFilm, recent

        var preset: BasicAdjustmentPreset? { BasicAdjustmentPreset(rawValue: rawValue) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("批量处理照片").font(.title2.bold())
                .accessibilityIdentifier("batch-photo-panel")
            photosSection
            processingSection
            destinationSection
            if let selectionError {
                Text(selectionError).foregroundStyle(.red)
                    .accessibilityIdentifier("batch-photo-selection-error")
            }
            footer
        }
        .padding(20)
        .frame(width: 540)
        .interactiveDismissDisabled(task != nil)
        .onDisappear { task?.cancel() }
    }

    private var photosSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("1  选取或拖入照片").font(.headline)
                Spacer()
                Button("选取照片…") { Task { await choosePhotos() } }
                    .accessibilityIdentifier("batch-photo-input")
                    .disabled(task != nil)
            }
            Group {
                if queue.items.isEmpty {
                    VStack {
                        Image(systemName: "photo.on.rectangle")
                        Text("把照片拖到这里")
                    }
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 104)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(queue.items) { item in row(item) }
                        }
                    }
                    .frame(height: 124)
                }
            }
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 7))
            .dropDestination(for: URL.self) { urls, _ in
                guard task == nil else { return false }
                queue.add(urls)
                return urls.contains(where: \.isFileURL)
            }
            .accessibilityIdentifier("batch-photo-list")
        }
    }

    private func row(_ item: BatchPhotoItem) -> some View {
        HStack(spacing: 8) {
            Image(systemName: item.state.isExported ? "checkmark.circle.fill"
                  : item.state.isFailure ? "exclamationmark.circle" : "photo")
                .foregroundStyle(item.state.isFailure ? Color.orange : Color.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.input.lastPathComponent).lineLimit(1)
                Text(item.state.label).font(.caption).foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(item.state.label)
                    .accessibilityIdentifier("batch-photo-item-status")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !item.state.isExported && task == nil {
                Button { queue.remove(item.id) } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("移除 \(item.input.lastPathComponent)")
                    .accessibilityIdentifier("batch-photo-remove")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("batch-photo-item")
    }

    private var processingSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("2  选择处理方式").font(.headline)
            HStack {
                Picker("调色", selection: $choice) {
                    Text("保留原色").tag(OperationChoice.original)
                    ForEach([OperationChoice.clarity, .backlit, .portrait, .warmFilm], id: \.self) { option in
                        Text(option.preset?.displayName ?? "").tag(option)
                    }
                    if let recent { Text("上次操作 · \(recent.title)").tag(OperationChoice.recent) }
                }
                .accessibilityIdentifier("batch-photo-operation")
                Picker("格式", selection: $format) {
                    ForEach(BatchPhotoFormat.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .accessibilityIdentifier("batch-photo-format")
                .frame(width: 125)
            }
            HStack {
                Toggle("统一像素尺寸", isOn: $requiresSize)
                    .accessibilityIdentifier("batch-photo-resize")
                if requiresSize {
                    TextField("宽", text: $width)
                        .frame(width: 64)
                        .accessibilityIdentifier("batch-photo-width")
                    Text("×")
                    TextField("高", text: $height)
                        .frame(width: 64)
                        .accessibilityIdentifier("batch-photo-height")
                    Text("像素")
                    if dimensions == nil {
                        Text("请输入有效尺寸").foregroundStyle(.red)
                    }
                }
            }
        }
        .disabled(task != nil)
    }

    private var destinationSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("3  选取输出文件夹").font(.headline)
                Spacer()
                Button("选取文件夹…") { Task { await chooseOutputFolder() } }
                    .accessibilityIdentifier("batch-photo-output")
                    .disabled(task != nil)
            }
            if let folder = queue.outputFolder {
                Text(folder.lastPathComponent)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .accessibilityIdentifier("batch-photo-folder")
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !queue.items.isEmpty {
                Text("共 \(queue.items.count) 张 · 已导出 \(queue.successCount) 张 · 跳过 \(queue.failureCount) 张")
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("batch-photo-summary")
                if queue.wasCancelled {
                    Text("已停止。已导出的照片已保留，可继续处理其余照片。")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("batch-photo-cancelled")
                }
            }
            HStack {
                if queue.isRunning { ProgressView().controlSize(.small) }
                Spacer()
                if let task {
                    Button("停止处理") { task.cancel() }
                        .accessibilityIdentifier("batch-photo-stop")
                } else {
                    Button("关闭", action: close)
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("batch-photo-close")
                    Button(queue.attempted > 0 ? "重试未完成项" : "开始处理") { start() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!queue.canStart || requiresSize && dimensions == nil)
                        .accessibilityIdentifier("batch-photo-start")
                }
            }
        }
    }

    private var dimensions: BatchPhotoOptions.PixelSize? {
        guard let width = Int(width.trimmingCharacters(in: .whitespaces)),
              let height = Int(height.trimmingCharacters(in: .whitespaces)) else { return nil }
        let size = BatchPhotoOptions.PixelSize(width: width, height: height)
        return size.isValid ? size : nil
    }

    private func choosePhotos() async {
        guard task == nil else { return }
        let panel = NSOpenPanel()
        panel.title = "选取照片或文件夹"
        panel.prompt = "选取"
        panel.allowedContentTypes = UTType.importableImages + [.folder]
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        let response = if let host = NSApp.keyWindow ?? NSApp.mainWindow {
            await panel.beginSheetModal(for: host)
        } else {
            await panel.begin()
        }
        guard response == .OK else { return }
        queue.add(panel.urls)
        selectionError = nil
    }

    private func chooseOutputFolder() async {
        guard task == nil else { return }
        let panel = NSOpenPanel()
        panel.title = "选取输出文件夹"
        panel.prompt = "选取"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        let response = if let host = NSApp.keyWindow ?? NSApp.mainWindow {
            await panel.beginSheetModal(for: host)
        } else {
            await panel.begin()
        }
        guard response == .OK, let url = panel.url else { return }
        queue.outputFolder = url
        selectionError = nil
    }

    private func start() {
        let operation: BatchPhotoOptions.Operation
        if choice == .recent, let recent { operation = .repeatEdit(recent) }
        else if let value = choice.preset, value != .original { operation = .preset(value) }
        else { operation = .unchanged }
        let options = BatchPhotoOptions(operation: operation, size: requiresSize ? dimensions : nil, format: format)
        task = Task {
            await queue.run(options)
            task = nil
        }
    }
}
