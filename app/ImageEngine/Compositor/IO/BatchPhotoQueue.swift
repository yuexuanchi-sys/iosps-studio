import AppKit
import Foundation
import Observation
import UniformTypeIdentifiers

nonisolated struct RecordedPhotoFilter: Sendable {
    let kind: FilterKind
    let settings: FilterSettings
    let seed: UInt32?
}

nonisolated enum RecordedPhotoEdit: Sendable {
    case filter(RecordedPhotoFilter)
    case levels(LevelsSettings)
    case hueSaturation(HueSaturationSettings)
    case adjustment(LayerAdjustment)

    var title: String {
        switch self {
        case .filter(let filter): filter.kind.displayName
        case .levels: AdjustmentKind.levels.displayName
        case .hueSaturation: AdjustmentKind.hsv.displayName
        case .adjustment(let value): value.kind.displayName
        }
    }

    @MainActor
    func apply(to editor: EditorSession) async throws {
        switch self {
        case .filter(let filter):
            editor.lastFilter = filter.kind
            editor.lastFilterSettings = filter.settings
            editor.lastFilterSeed = filter.seed
            guard editor.canRepeatLastFilter else { throw BatchPhotoFailure.adjust }
            await editor.repeatLastFilter()
        case .levels(let settings):
            editor.beginLevels()
            guard editor.levels != nil else { throw BatchPhotoFailure.adjust }
            editor.updateLevels(settings, preview: false)
            await editor.commitLevels()
        case .hueSaturation(let settings):
            editor.beginHueSaturation()
            guard editor.hueSaturation != nil else { throw BatchPhotoFailure.adjust }
            editor.updateHueSaturation(settings, preview: false)
            await editor.commitHueSaturation()
        case .adjustment(let value):
            guard let size = editor.document?.size, value.isValid else { throw BatchPhotoFailure.adjust }
            var layer = ImageLayer(name: value.kind.displayName, blankSize: size)
            layer.adjustment = value
            editor.document?.layers.append(layer)
        }
    }
}

nonisolated enum BatchPhotoFormat: String, CaseIterable, Sendable {
    case png, jpeg, tiff

    var title: String { rawValue.uppercased() }
    var fileExtension: String { self == .jpeg ? "jpg" : rawValue }
}

nonisolated struct BatchPhotoOptions: Sendable {
    enum Operation: Sendable {
        case unchanged
        case preset(BasicAdjustmentPreset)
        case repeatEdit(RecordedPhotoEdit)
    }

    var operation: Operation = .unchanged
    var size: PixelSize? = nil
    var format: BatchPhotoFormat = .png
    var jpegQuality: Double = 0.9

    struct PixelSize: Sendable {
        let width: Int
        let height: Int
        var isValid: Bool {
            (1...DocumentLimits.maxSide).contains(width) && (1...DocumentLimits.maxSide).contains(height)
                && width * height <= DocumentLimits.maxSurfacePixels
        }
    }
}

nonisolated enum BatchPhotoFailure: LocalizedError {
    case unsupported, unreadable, adjust, destination, full

    var errorDescription: String? {
        switch self {
        case .unsupported: "请选择本地照片文件。"
        case .unreadable: "无法读取照片，文件可能损坏或暂时不可用。"
        case .adjust: "无法应用本次调色或滤镜。"
        case .destination: "无法写入目标文件夹，请检查权限与可用空间。"
        case .full: "同名文件过多，请选用其他文件夹。"
        }
    }
}

nonisolated struct BatchPhotoItem: Identifiable, Sendable {
    enum State: Equatable, Sendable {
        case pending, processing, exported(URL), failed(String), cancelled

        var isExported: Bool {
            if case .exported = self { return true }
            return false
        }

        var isFailure: Bool {
            if case .failed = self { return true }
            return false
        }

        var label: String {
            switch self {
            case .pending: "待处理"
            case .processing: "正在处理"
            case .exported(let url): "已导出 · \(url.lastPathComponent)"
            case .failed(let cause): "已跳过 · \(cause)"
            case .cancelled: "已取消，可重试"
            }
        }
    }

    let id = UUID()
    let input: URL
    var sourceFolder: URL? = nil
    var state: State = .pending
}

@MainActor @Observable
final class BatchPhotoQueue {
    private(set) var items: [BatchPhotoItem] = []
    private(set) var isRunning = false
    private(set) var attempted = 0
    private(set) var wasCancelled = false
    var outputFolder: URL?

    var successCount: Int { items.filter { $0.state.isExported }.count }
    var failureCount: Int { items.filter { $0.state.isFailure }.count }
    var canStart: Bool { !isRunning && outputFolder != nil && items.contains { !$0.state.isExported } }

    func add(_ urls: [URL]) {
        guard !isRunning else { return }
        var known = Set(items.map { $0.input.standardizedFileURL })
        for url in urls where url.isFileURL && items.count < 1_000 {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let isFolder = ImageFolder.matches(url)
            let sources = isFolder ? ImageFolder.images(in: url) : [url]
            for input in sources where items.count < 1_000 {
                guard known.insert(input.standardizedFileURL).inserted else { continue }
                items.append(BatchPhotoItem(input: input, sourceFolder: isFolder ? url : nil))
            }
        }
    }

    func remove(_ id: UUID) {
        guard !isRunning else { return }
        items.removeAll { $0.id == id && !$0.state.isExported }
    }

    func run(_ options: BatchPhotoOptions, afterItem: (@MainActor (BatchPhotoItem) async -> Void)? = nil) async {
        guard canStart, let outputFolder else { return }
        let scoped = outputFolder.startAccessingSecurityScopedResource()
        defer { if scoped { outputFolder.stopAccessingSecurityScopedResource() } }
        isRunning = true
        wasCancelled = false
        defer { isRunning = false }
        for index in items.indices where !items[index].state.isExported {
            if Task.isCancelled { wasCancelled = true; break }
            items[index].state = .processing
            attempted += 1
            do {
                let output = try await process(items[index], options: options, outputFolder: outputFolder)
                items[index].state = .exported(output)
            } catch is CancellationError {
                items[index].state = .cancelled
                wasCancelled = true
                break
            } catch let error as BatchPhotoFailure {
                items[index].state = .failed(error.localizedDescription)
            } catch let error as ImageImportError {
                items[index].state = .failed(error.localizedDescription)
            } catch let error as ExportError {
                items[index].state = .failed(error.localizedDescription)
            } catch {
                items[index].state = .failed(BatchPhotoFailure.unreadable.localizedDescription)
            }
            await afterItem?(items[index])
        }
        if Task.isCancelled { wasCancelled = true }
    }

    private func process(_ item: BatchPhotoItem, options: BatchPhotoOptions, outputFolder: URL) async throws -> URL {
        guard options.size?.isValid ?? true else { throw ExportError.tooLarge }
        let input = item.input
        let access = item.sourceFolder ?? input
        let scoped = access.startAccessingSecurityScopedResource()
        defer { if scoped { access.stopAccessingSecurityScopedResource() } }
        let values = try input.resourceValues(forKeys: [.isRegularFileKey, .contentTypeKey])
        guard values.isRegularFile == true, let type = values.contentType else { throw BatchPhotoFailure.unsupported }
        let asset: ImportedImage
        if type.conforms(to: .rawImage) {
            guard let settings = RawImporter.asShot(input),
                  let developed = await RawImporter.Queue.shared.develop(input, settings: settings, limit: nil, sixteenBit: true)
            else { throw BatchPhotoFailure.unreadable }
            asset = try DeepLayer.asset(developed, name: input.deletingPathExtension().lastPathComponent)
        } else if type.conforms(to: .svg) {
            asset = try await ImageImporter.shared.decodeSVG(input, fitting: nil)
        } else if type.conforms(to: .pdf) {
            guard let page = try await ImageImporter.shared.decodePDF(input, fitting: nil).first else { throw BatchPhotoFailure.unreadable }
            asset = page
        } else {
            asset = try await ImageImporter.shared.decode(input, flattenedPhotoshop: true)
        }
        try Task.checkCancellation()
        let editor = EditorSession()
        editor.insert(asset)
        switch options.operation {
        case .unchanged:
            break
        case .preset(let preset):
            if preset != .original {
                var parameters = FilterSettings()
                parameters.basicAdjustments = preset.adjustments
                editor.beginFilter(.basicAdjustments, repeating: true, initialSettings: parameters)
                guard editor.filterEdit != nil else { throw BatchPhotoFailure.adjust }
                await editor.commitFilter()
            }
        case .repeatEdit(let edit):
            try await edit.apply(to: editor)
        }
        try Task.checkCancellation()
        guard editor.brushError == nil, let snapshot = editor.projectSnapshot() else { throw BatchPhotoFailure.adjust }
        let color = snapshot.manifest.outputColor ?? .sRGB
        let exporter = ImageExporter.shared
        let keepDepth = options.format != .jpeg && snapshot.images.values.contains { $0.deep != nil }
        var raster = try await exporter.render(snapshot, sixteenBit: keepDepth, rgbSpace: color.rgbSpace)
        if let size = options.size { raster = try await exporter.resized(raster, width: size.width, height: size.height) }
        try Task.checkCancellation()
        let data: Data
        switch options.format {
        case .png:
            data = try await exporter.pngData(raster, grayscale: color == .grayscale)
        case .tiff:
            if color == .grayscale {
                raster = try ExportRaster(image: PhotoColor.grayscale(raster.image, over: CGColor(gray: 1, alpha: 1)),
                                          resolution: raster.resolution)
            }
            data = try await exporter.tiffData(raster).data
        case .jpeg:
            var jpeg = JPEGOptions()
            jpeg.quality = options.jpegQuality
            data = try await exporter.jpeg(raster, options: jpeg).data
        }
        let chosenName = ProjectController.fileName(input.deletingPathExtension().lastPathComponent)
        for position in 1...1_000 {
            try Task.checkCancellation()
            let stem = chosenName + "-批处理" + (position == 1 ? "" : "-\(position)")
            let destination = outputFolder.appendingPathComponent(stem).appendingPathExtension(options.format.fileExtension)
            do {
                try await exporter.writeNew(data, to: destination)
                return destination
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                let failure = error as NSError
                guard failure.domain == NSCocoaErrorDomain, failure.code == NSFileWriteFileExistsError else {
                    throw BatchPhotoFailure.destination
                }
            }
        }
        throw BatchPhotoFailure.full
    }
}
