import CoreGraphics
import CoreImage
import Foundation

nonisolated struct SmartMaskStroke: Codable, Equatable, Sendable {
    let points: [CGPoint]
    let radius: CGFloat
    let reveals: Bool

    var isValid: Bool {
        (1...512).contains(points.count) && (0.005...0.5).contains(radius)
            && points.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) }
    }
}

nonisolated struct SmartFilterMask: Codable, Equatable, Sendable {
    var strokes: [SmartMaskStroke] = []
    var isValid: Bool {
        strokes.count <= 120 && strokes.allSatisfy(\.isValid)
            && strokes.reduce(0) { $0 + $1.points.count } <= 12_000
    }

    func image(width: Int, height: Int) throws -> CGImage {
        let context = try BrushRaster.context(width: width, height: height, mask: true)
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.setShouldAntialias(true)
        for stroke in strokes {
            let points = stroke.points.map { CGPoint(x: $0.x * CGFloat(width), y: $0.y * CGFloat(height)) }
            let radius = stroke.radius * CGFloat(min(width, height))
            let value: CGFloat = stroke.reveals ? 1 : 0
            if points.count == 1, let point = points.first {
                context.setFillColor(gray: value, alpha: 1)
                context.fillEllipse(in: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
            } else {
                context.setStrokeColor(gray: value, alpha: 1)
                context.setLineWidth(radius * 2)
                context.addLines(between: points)
                context.strokePath()
            }
        }
        guard let image = context.makeImage() else { throw ExportError.render }
        return image
    }
}

nonisolated struct SmartFilterStage: Codable, Equatable, Identifiable, Sendable {
    enum Parameters: Codable, Equatable, Sendable {
        case blur(radius: Double, keepsTransparency: Bool)
        case sharpen(amount: Double, radius: Double)
        case tone(PhotoBasicAdjustments)
        case cameraRaw(CameraRawSettings)
        case volumetric(VolumetricLightSettings)

        var kind: FilterKind {
            switch self {
            case .blur: .gaussianBlur
            case .sharpen: .sharpen
            case .tone: .basicAdjustments
            case .cameraRaw: .cameraRaw
            case .volumetric: .volumetricLight
            }
        }

        func settings(width: Int, height: Int) -> FilterSettings {
            var settings = FilterSettings()
            switch self {
            case .blur(let radius, let keepsTransparency):
                settings.radius = radius
                settings.preserveTransparency = keepsTransparency
            case .sharpen(let amount, let radius):
                settings.sharpenAmount = amount
                settings.sharpenRadius = radius
            case .tone(let value):
                settings.basicAdjustments = value
            case .cameraRaw(let value):
                settings.cameraRaw = value
            case .volumetric(var value):
                value.center = value.center.map { CGPoint(x: $0.x * CGFloat(width), y: $0.y * CGFloat(height)) }
                settings.volumetric = value
            }
            return settings
        }

        var isValid: Bool {
            switch self {
            case .blur(let radius, _): (0.1...250).contains(radius)
            case .sharpen(let amount, let radius): (0...300).contains(amount) && (0.1...20).contains(radius)
            case .tone(let value): value == value.normalized
            case .cameraRaw(let value): value.isValid && value == value.normalized
            case .volumetric(let value):
                value == value.normalized && (value.center.map { (-4...5).contains($0.x) && (-4...5).contains($0.y) } ?? true)
            }
        }
    }

    var id = UUID()
    var parameters: Parameters
    var seed: UInt32 = 0
    var isEnabled = true
    var usesSharedMask = false
    var mask = SmartFilterMask()

    var isValid: Bool { parameters.isValid && mask.isValid }
}

nonisolated struct SmartSourceLink: Codable, Equatable, Sendable {
    let name: String
    let bookmark: Data

    init(url: URL) throws {
        guard url.isFileURL else { throw ImageImportError.unsupported }
        name = url.lastPathComponent
        do {
            bookmark = try url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
                                            includingResourceValuesForKeys: nil, relativeTo: nil)
        } catch {
            bookmark = try url.bookmarkData(options: [.minimalBookmark], includingResourceValuesForKeys: nil, relativeTo: nil)
        }
    }

    var isValid: Bool { !name.isEmpty && name.utf8.count <= 1_024 && (1...65_536).contains(bookmark.count) }

    func resolve() throws -> URL {
        var stale = false
        let url: URL
        do {
            url = try URL(resolvingBookmarkData: bookmark, options: [.withSecurityScope, .withoutUI],
                          relativeTo: nil, bookmarkDataIsStale: &stale)
        } catch {
            url = try URL(resolvingBookmarkData: bookmark, options: [.withoutUI],
                          relativeTo: nil, bookmarkDataIsStale: &stale)
        }
        guard url.isFileURL else { throw ImageImportError.unsupported }
        return url
    }
}

nonisolated struct SmartSourceRecord: Codable, Equatable, Sendable {
    static let maximumStages = 16
    var sourceFile: String
    var link: SmartSourceLink? = nil
    var stages: [SmartFilterStage] = []
    var sharedMask = SmartFilterMask()

    func isValid(layerID: UUID) -> Bool {
        let file = layerID.uuidString + ".smart-source."
        return (sourceFile == file + "png" || sourceFile == file + "exr")
            && (link?.isValid ?? true) && stages.count <= Self.maximumStages
            && Set(stages.map(\.id)).count == stages.count && stages.allSatisfy(\.isValid) && sharedMask.isValid
    }
}

nonisolated struct SmartSource: Equatable, Sendable {
    var record: SmartSourceRecord
    var source: ImportedImage

    mutating func refreshFilename(for id: UUID) {
        record.sourceFile = "\(id.uuidString).smart-source." + (source.isHDR ? "exr" : "png")
    }

    func copied(to id: UUID) -> Self {
        var result = self
        result.refreshFilename(for: id)
        return result
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.record == rhs.record && lhs.source.image === rhs.source.image
    }
}

actor SmartSourceRenderer {
    static let shared = SmartSourceRenderer()

    func render(_ stack: SmartSource) throws -> ImportedImage {
        guard stack.record.stages.contains(where: \.isEnabled) else { return stack.source }
        let original = try DeepLayer.flattened(stack.source) ?? stack.source.image
        let width = original.width, height = original.height
        let deep = stack.source.deep != nil
        var image = original
        for stage in stack.record.stages where stage.isEnabled {
            try Task.checkCancellation()
            let kind = stage.parameters.kind
            let settings = stage.parameters.settings(width: width, height: height)
            var job = FilterJob(kind: kind, image: image, settings: settings, scale: 1, selection: nil,
                                mapping: .identity, seed: stage.seed, sixteenBit: deep && kind.runsAtSixteenBits)
            let filtered: CGImage
            if deep && !kind.runsAtSixteenBits {
                filtered = try DeepLayer.run(image, mixesChannels: kind.mixesChannels) { component in
                    job.image = component
                    return try PixelFilter.run(job)
                }
            } else {
                filtered = try PixelFilter.run(job)
            }
            let stageMask = stage.usesSharedMask ? stack.record.sharedMask : stage.mask
            if stageMask.strokes.isEmpty {
                image = filtered
            } else {
                let mask = try stageMask.image(width: width, height: height)
                let blend = CIImage(cgImage: filtered).applyingFilter("CIBlendWithMask", parameters: [
                    kCIInputBackgroundImageKey: CIImage(cgImage: image), kCIInputMaskImageKey: CIImage(cgImage: mask)
                ])
                image = deep ? try DeepLayer.render(blend, width: width, height: height, hdr: stack.source.isHDR)
                    : try PixelAdjust.render(blend, width: width, height: height, isMask: false)
            }
        }
        if deep { return try DeepLayer.asset(image, name: stack.source.name) }
        return ImportedImage(image: image, thumbnail: try PixelAdjust.thumbnail(of: image), name: stack.source.name)
    }

    func replace(_ stack: SmartSource, with url: URL, linked: Bool) async throws -> SmartSource {
        guard url.isFileURL else { throw ImageImportError.unsupported }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { throw ImageImportError.unsupported }
        var result = stack
        result.source = try await ImageImporter.shared.decode(url)
        result.record.link = linked ? try SmartSourceLink(url: url) : nil
        return result
    }

    func linkExists(_ link: SmartSourceLink) -> Bool {
        guard let url = try? link.resolve() else { return false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return FileManager.default.isReadableFile(atPath: url.path)
            && (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    }
}

extension EditorSession {
    var canCreateSmartSource: Bool {
        guard canEditLayers, let layer = activeLayer else { return false }
        return layer.asset != nil && layer.smartSource == nil && layer.adjustment == nil
            && layer.liveShape == nil && layer.liveGradient == nil && layer.liveText == nil && layer.gifAnimation == nil
    }

    func useEmbeddedSmartSource() -> Bool {
        guard canCreateSmartSource, let layer = activeLayer, let asset = layer.asset,
              let index = document?.layers.firstIndex(where: { $0.id == layer.id }) else { return false }
        let source = layer.editableFilter?.source ?? asset
        var stack = SmartSource(record: SmartSourceRecord(sourceFile: ""), source: source)
        stack.refreshFilename(for: layer.id)
        let allocated = document?.layers.reduce(0) { count, entry in
            count + smartSourcePixelCount(entry)
        } ?? 0
        if let prior = layer.editableFilter {
            switch prior.settings.parameters {
            case .cameraRaw(let grade):
                stack.record.stages = [SmartFilterStage(parameters: .cameraRaw(grade), seed: prior.settings.seed)]
            case .volumetricLight(var settings):
                settings.center = settings.center.map { CGPoint(x: $0.x / CGFloat(source.image.width),
                                                                y: $0.y / CGFloat(source.image.height)) }
                stack.record.stages = [SmartFilterStage(parameters: .volumetric(settings), seed: prior.settings.seed)]
            case .portraitBeauty:
                // Keep the already-retouched raster as the smart source baseline.
                stack = SmartSource(record: SmartSourceRecord(sourceFile: ""), source: asset)
                stack.refreshFilename(for: layer.id)
            }
        } else if allocated + source.image.width * source.image.height > DocumentLimits.documentPixelBudget {
            return false
        }
        guard stack.record.isValid(layerID: layer.id) else { return false }
        finishOpacityEdit()
        beginEdit("转为非破坏源图层")
        document?.layers[index].smartSource = stack
        document?.layers[index].editableFilter = nil
        endEdit()
        return true
    }

    func updateSmartSource(_ proposed: SmartSource) async -> Bool {
        guard canEditLayers, let document, let original = activeLayer, original.smartSource != nil,
              let index = document.layers.firstIndex(where: { $0.id == original.id }) else { return false }
        var stack = proposed
        stack.refreshFilename(for: original.id)
        let sourcePixels = stack.source.image.width * stack.source.image.height
        let otherPixels = document.layers.reduce(0) { count, entry in
            guard entry.id != original.id else { return count }
            return count + smartSourcePixelCount(entry)
        }
        guard stack.record.isValid(layerID: original.id),
              sourcePixels * 2 <= DocumentLimits.documentPixelBudget - otherPixels else { return false }
        let revision = history.currentRevision
        isProjectBusy = true
        defer { isProjectBusy = false }
        do {
            let rendered = try await SmartSourceRenderer.shared.render(stack)
            try Task.checkCancellation()
            guard self.document?.id == document.id, history.currentRevision == revision, activeLayerID == original.id else { return false }
            finishOpacityEdit()
            beginEdit("编辑非破坏源图层")
            self.document?.layers[index].asset = rendered
            self.document?.layers[index].smartSource = stack
            endEdit()
            return true
        } catch {
            return false
        }
    }

    private func smartSourcePixelCount(_ layer: ImageLayer) -> Int {
        let rendered = layer.asset.map { $0.image.width * $0.image.height } ?? 0
        let original = layer.smartSource?.source ?? layer.editableFilter?.source
        let source = original.map { $0.image.width * $0.image.height } ?? 0
        return rendered + source
    }

    func rasterizeSmartSource() {
        guard canEditLayers, let layer = activeLayer, layer.smartSource != nil,
              let index = document?.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        beginEdit("栅格化非破坏源图层")
        document?.layers[index].smartSource = nil
        endEdit()
    }
}
