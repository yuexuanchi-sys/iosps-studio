import CoreGraphics
import CoreImage
import Foundation

nonisolated struct SelectionRefinement: Equatable, Sendable {
    var radius: Double = 2
    var smoothness: Double = 0
    var feather: Double = 1
    var shift: Double = 0
    var decontaminates = false

    var isValid: Bool {
        (0...32).contains(radius) && (0...20).contains(smoothness)
            && (0...32).contains(feather) && (-32...32).contains(shift)
    }
}

nonisolated enum RefinementBackdrop: String, CaseIterable, Sendable {
    case white, black, overlay

    var displayName: String {
        switch self {
        case .white: "白底"
        case .black: "黑底"
        case .overlay: "红色叠加"
        }
    }
}

nonisolated struct SelectionRefinementJob: @unchecked Sendable {
    let documentID: UUID
    let revision: UUID
    let layerID: UUID
    let source: ImportedImage
    let transform: LayerTransform
    let selection: DocumentSelection
}

nonisolated struct RefinedSelection: @unchecked Sendable {
    let mask: LayerMask
    let cleaned: ImportedImage?
}

actor SelectionRefiner {
    static let shared = SelectionRefiner()

    func preview(_ job: SelectionRefinementJob, options: SelectionRefinement, backdrop: RefinementBackdrop) throws -> CGImage {
        let result = try render(job, options: options, limit: 500)
        let mask = result.mask
        let bounds = result.source.extent
        let base: CIImage
        let outside: CIImage
        if backdrop == .overlay {
            base = result.source
            outside = CIImage(color: CIColor(red: 0.87, green: 0.07, blue: 0.13, alpha: 0.56))
                .cropped(to: bounds).composited(over: base)
        } else {
            let gray: CGFloat = backdrop == .black ? 0 : 1
            outside = CIImage(color: CIColor(red: gray, green: gray, blue: gray)).cropped(to: bounds)
            base = result.source.composited(over: outside)
        }
        let preview = base.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: outside, kCIInputMaskImageKey: mask
        ])
        return try PixelAdjust.render(preview, width: Int(bounds.width), height: Int(bounds.height), isMask: false)
    }

    func prepare(_ job: SelectionRefinementJob, options: SelectionRefinement) throws -> RefinedSelection {
        let result = try render(job, options: options, limit: nil)
        let width = Int(result.source.extent.width)
        let height = Int(result.source.extent.height)
        let pixels = try PixelAdjust.render(result.mask, width: width, height: height, isMask: true)
        let mask = LayerMask(asset: try LayerMask.asset(from: pixels))
        let cleaned: ImportedImage?
        if options.decontaminates {
            let name = job.source.name + "（修边）"
            if job.source.deep != nil {
                let image = try DeepLayer.render(result.source, width: width, height: height, hdr: job.source.isHDR)
                cleaned = try DeepLayer.asset(image, name: name)
            } else {
                let image = try PixelAdjust.render(result.source, width: width, height: height, isMask: false)
                cleaned = ImportedImage(image: image, thumbnail: try PixelAdjust.thumbnail(of: image), name: name)
            }
        } else {
            cleaned = nil
        }
        try Task.checkCancellation()
        return RefinedSelection(mask: mask, cleaned: cleaned)
    }

    private func render(_ job: SelectionRefinementJob, options: SelectionRefinement, limit: Int?) throws
        -> (source: CIImage, mask: CIImage) {
        try Task.checkCancellation()
        guard options.isValid, job.transform.isValid else { throw ProjectError.invalid }
        let original: CGImage
        if limit == nil, options.decontaminates {
            original = try DeepLayer.flattened(job.source) ?? job.source.image
        } else {
            original = job.source.image
        }
        let scale = limit.map { min(1, Double($0) / Double(max(original.width, original.height))) } ?? 1
        let width = max(1, Int((Double(original.width) * scale).rounded()))
        let height = max(1, Int((Double(original.height) * scale).rounded()))
        guard width * height <= DocumentLimits.maxSurfacePixels else { throw ProjectError.tooLarge }
        let area = CGRect(x: 0, y: 0, width: width, height: height)
        let local = BrushRaster.pixelToDocument(job.transform, width: width, height: height).inverted()
        let localScale = (abs(local.a * local.d - local.b * local.c)).squareRoot()
        let clip = try BrushRaster.context(width: width, height: height, mask: true)
        clip.setFillColor(gray: 0, alpha: 1)
        clip.fill(area)
        clip.concatenate(local)
        clip.setShouldAntialias(job.selection.antialiased || options.feather > 0)
        clip.setFillColor(gray: 1, alpha: 1)
        clip.addPath(job.selection.path)
        clip.fillPath(using: .winding)
        guard let coverage = clip.makeImage() else { throw ExportError.render }

        var mask = CIImage(cgImage: coverage)
        if options.radius > 0 {
            let radius = min(32, options.radius * localScale)
            mask = morphology(morphology(mask, expanding: true, radius: radius, area: area),
                              expanding: false, radius: radius, area: area)
        }
        if options.smoothness > 0 {
            let radius = min(24, options.smoothness * localScale)
            mask = mask.clampedToExtent().applyingGaussianBlur(sigma: radius)
                .applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 2.4]).cropped(to: area)
        }
        if options.shift != 0 {
            mask = morphology(mask, expanding: options.shift > 0, radius: min(64, abs(options.shift) * localScale), area: area)
        }
        let feather = min(96, (options.feather + job.selection.feather) * localScale)
        if feather > 0 { mask = mask.clampedToExtent().applyingGaussianBlur(sigma: feather / 2).cropped(to: area) }

        let source = CIImage(cgImage: original).transformed(by: CGAffineTransform(
            scaleX: CGFloat(width) / CGFloat(original.width), y: CGFloat(height) / CGFloat(original.height))).cropped(to: area)
        guard options.decontaminates else { return (source, mask) }
        let edgeRadius = min(18, max(1, (options.radius + 2) * localScale))
        let interior = morphology(mask, expanding: false, radius: edgeRadius, area: area)
        return (removingColorFringe(from: source, mask: mask, interior: interior, radius: edgeRadius, area: area), mask)
    }

    private func morphology(_ image: CIImage, expanding: Bool, radius: Double, area: CGRect) -> CIImage {
        image.clampedToExtent().applyingFilter(expanding ? "CIMorphologyMaximum" : "CIMorphologyMinimum",
                                              parameters: [kCIInputRadiusKey: radius]).cropped(to: area)
    }

    /// Replace only the edge colors with a weighted sample of the adjacent protected interior.
    private func removingColorFringe(from source: CIImage, mask: CIImage, interior: CIImage,
                                     radius: Double, area: CGRect) -> CIImage {
        let weighted = source.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: CIImage.empty(), kCIInputMaskImageKey: interior
        ])
        let sampled = weighted.clampedToExtent().applyingGaussianBlur(sigma: radius).cropped(to: area)
        let opaque: [String: Any] = [
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 1)
        ]
        let sampledColor = sampled.applyingFilter("CIColorMatrix", parameters: opaque)
        let originalColor = source.applyingFilter("CIColorMatrix", parameters: opaque)
        let band = mask.applyingFilter("CIDifferenceBlendMode", parameters: [kCIInputBackgroundImageKey: interior])
        let confidence = sampled.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 1)
        ])
        let edge = band.applyingFilter("CIMultiplyCompositing", parameters: [kCIInputBackgroundImageKey: confidence])
        let cleaned = sampledColor.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: originalColor, kCIInputMaskImageKey: edge
        ])
        return cleaned.applyingFilter("CIBlendWithAlphaMask", parameters: [
            kCIInputBackgroundImageKey: CIImage.empty(), kCIInputMaskImageKey: source
        ]).cropped(to: area)
    }
}

extension EditorSession {
    func selectionRefinementJob() -> SelectionRefinementJob? {
        guard canEditMask, let document, let layer = activeLayer, let image = layer.asset,
              layer.mask == nil, let selection, !selection.isEmpty else { return nil }
        return SelectionRefinementJob(documentID: document.id, revision: history.currentRevision,
                                      layerID: layer.id, source: image, transform: layer.transform, selection: selection)
    }

    var canDecontaminateSelection: Bool {
        guard let layer = activeLayer else { return false }
        return layer.gifAnimation == nil && layer.adjustment == nil && layer.smartSource == nil && !layer.isGroup && layer.liveShape == nil
            && layer.liveGradient == nil && layer.liveText == nil
    }

    func applyRefinedSelection(_ job: SelectionRefinementJob, result: RefinedSelection) -> Bool {
        guard !Task.isCancelled, let document, document.id == job.documentID, history.currentRevision == job.revision,
              canEditMask, activeLayerID == job.layerID,
              let index = document.layers.firstIndex(where: { $0.id == job.layerID }),
              document.layers[index].mask == nil else { return false }
        var layers = document.layers
        var target = job.layerID
        if let asset = result.cleaned {
            guard canDecontaminateSelection, layers.count < 10_000 else { return false }
            let original = layers[index]
            let usedPixels = layers.reduce(0) { used, layer in
                used + (layer.asset.map { $0.image.width * $0.image.height } ?? 0)
                     + (layer.retainedSource.map { $0.image.width * $0.image.height } ?? 0)
            }
            guard asset.image.width * asset.image.height <= DocumentLimits.documentPixelBudget - usedPixels else { return false }
            var cleaned = ImageLayer(asset: asset, origin: original.origin)
            cleaned.transform = original.transform
            cleaned.parentID = original.parentID
            cleaned.opacity = original.opacity
            cleaned.blendMode = original.blendMode
            cleaned.maskSourceID = original.maskSourceID
            cleaned.effects = original.effects
            cleaned.mask = result.mask
            layers[index].isVisible = false
            layers.insert(cleaned, at: index + 1)
            for index in layers.indices where layers[index].maskSourceID == job.layerID {
                layers[index].maskSourceID = cleaned.id
            }
            guard (try? LayerHierarchy.validate(layers.map(\.hierarchyRecord))) != nil else { return false }
            target = cleaned.id
        } else {
            layers[index].mask = result.mask
        }
        finishOpacityEdit()
        beginEdit("选择并修边")
        self.document?.layers = layers
        self.document?.selection = nil
        activeLayerID = target
        isMaskSelected = true
        endEdit()
        return true
    }
}
