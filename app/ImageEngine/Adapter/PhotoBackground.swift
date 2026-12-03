import AppKit
import CoreGraphics
import CoreImage
import Foundation

/// Curated background presets for one-click cutout replacement. Solid presets create native
/// editable Compositor vector rectangle layers; gradient presets create native gradient layers;
/// photo presets create full-resolution cover photo layers — zero code-style layer names or 1×1 hacks.
nonisolated enum PhotoBackgroundChoice: String, CaseIterable, Equatable, Identifiable, Sendable {
    case transparent
    case ivory
    case rose
    case sky
    case warmGradient = "warm-gradient"
    case freshGradient = "fresh-gradient"
    case photo

    var id: String { rawValue }

    var title: String {
        switch self {
        case .transparent: "透明"
        case .ivory: "暖白"
        case .rose: "浅粉"
        case .sky: "浅蓝"
        case .warmGradient: "暖霞渐变"
        case .freshGradient: "清新渐变"
        case .photo: "照片背景"
        }
    }

    var layerName: String {
        switch self {
        case .transparent: ""
        case .photo: "背景照片"
        default: "背景 · \(title)"
        }
    }

    var solidRGB: (red: CGFloat, green: CGFloat, blue: CGFloat)? {
        switch self {
        case .ivory: (0.98, 0.95, 0.89)
        case .rose: (0.98, 0.83, 0.87)
        case .sky: (0.77, 0.87, 0.98)
        default: nil
        }
    }

    var color: CGColor? {
        guard let rgb = solidRGB else { return nil }
        return CGColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }

    var gradientColors: (start: PaletteColor, end: PaletteColor)? {
        switch self {
        case .warmGradient:
            (PaletteColor(red: 1.0, green: 0.90, blue: 0.78), PaletteColor(red: 0.98, green: 0.67, blue: 0.73))
        case .freshGradient:
            (PaletteColor(red: 0.84, green: 0.94, blue: 1.0), PaletteColor(red: 0.82, green: 0.96, blue: 0.89))
        default:
            nil
        }
    }

    static var paletteChoices: [PhotoBackgroundChoice] {
        [.transparent, .ivory, .rose, .sky, .warmGradient, .freshGradient]
    }
}

@MainActor enum PhotoBackground {
    private static let legacyPrefix = "IOSPS.Background."
    private static let cleanPrefix = "背景 · "
    private static let photoLayerName = "背景照片"

    static func isBackgroundLayer(_ layer: ImageLayer) -> Bool {
        choice(for: layer) != nil
    }

    static func choice(for layer: ImageLayer) -> PhotoBackgroundChoice? {
        if layer.name.hasPrefix(legacyPrefix) {
            return PhotoBackgroundChoice(rawValue: String(layer.name.dropFirst(legacyPrefix.count)))
        }
        if layer.name == photoLayerName {
            return .photo
        }
        if layer.name.hasPrefix(cleanPrefix) {
            let suffix = String(layer.name.dropFirst(cleanPrefix.count))
            return PhotoBackgroundChoice.allCases.first { $0.title == suffix }
        }
        return nil
    }

    static func baseIndex(in layers: [ImageLayer]) -> Int? {
        layers.firstIndex { layer in
            !layer.isGroup && layer.adjustment == nil && layer.asset != nil
                && layer.liveText == nil && layer.liveShape == nil && layer.liveGradient == nil
                && !PhotoSticker.isStickerLayerName(layer.name)
                && choice(for: layer) == nil
                && !PhotoLayoutLayers.isDecoration(layer.name)
        }
    }

    /// Creates a native vector rectangle shape layer (for solid colors) or native live gradient layer
    /// (for gradient backgrounds) with a clean Chinese layer name.
    static func makeLayer(for choice: PhotoBackgroundChoice, canvas: CGSize, id: UUID = UUID()) throws -> ImageLayer {
        let width = max(1, Int(canvas.width.rounded()))
        let height = max(1, Int(canvas.height.rounded()))
        let size = CGSize(width: width, height: height)

        if let rgb = choice.solidRGB {
            let style = LayerShapeStyle(kind: .rectangle, red: rgb.red, green: rgb.green, blue: rgb.blue, cornerRadius: 0)
            let image = try EditorSession.shapeImage(style, size: size)
            let thumbnail = try PixelInvert.thumbnail(of: image)
            let asset = ImportedImage(image: image, thumbnail: thumbnail, name: choice.layerName)
            var layer = ImageLayer(id: id, asset: asset, name: choice.layerName, isVisible: true,
                                   transform: LayerTransform(origin: .zero, size: canvas))
            layer.shape = LayerShape(style: style, image: image)
            return layer
        }

        if let pair = choice.gradientColors {
            var settings = GradientSettings()
            settings.shape = .linear
            settings.style = .foregroundToBackground
            let style = LayerGradientStyle(
                start: CGPoint(x: 0.0, y: 0.0),
                end: CGPoint(x: 1.0, y: 1.0),
                settings: settings,
                foreground: pair.start,
                background: pair.end
            )
            let asset = try style.asset(width: width, height: height, name: choice.layerName)
            var layer = ImageLayer(id: id, asset: asset, name: choice.layerName, isVisible: true,
                                   transform: LayerTransform(origin: .zero, size: canvas))
            layer.gradient = LayerGradient(style: style, image: asset.image)
            return layer
        }

        throw ExportError.render
    }

    /// Backward-compatible alias creating a native vector solid background layer.
    static func solidLayer(for choice: PhotoBackgroundChoice, canvas: CGSize, id: UUID = UUID()) throws -> ImageLayer {
        try makeLayer(for: choice, canvas: canvas, id: id)
    }

    /// Centers a local background photo and covers the canvas while preserving its aspect ratio.
    static func photoLayer(asset: ImportedImage, canvas: CGSize, id: UUID = UUID()) throws -> ImageLayer {
        let imageSize = CGSize(width: max(1, asset.image.width), height: max(1, asset.image.height))
        let scale = max(canvas.width / imageSize.width, canvas.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let origin = CGPoint(x: (canvas.width - size.width) / 2, y: (canvas.height - size.height) / 2)
        let transform = LayerTransform(origin: origin, size: size)
        guard transform.isValid else { throw ImageImportError.tooLarge }
        return ImageLayer(id: id, asset: asset, name: PhotoBackgroundChoice.photo.layerName,
                          isVisible: true, transform: transform)
    }
}

extension EditorSession {
    /// The primary subject photo layer targeted by one-click cutout (preserves text, stickers, and
    /// background layers untouched).
    var cutoutBaseLayer: ImageLayer? {
        guard let document, let idx = PhotoBackground.baseIndex(in: document.layers) else { return nil }
        return document.layers[idx]
    }

    /// Currently active background preset at the bottom of the layer stack.
    var currentBackgroundChoice: PhotoBackgroundChoice {
        guard let layers = document?.layers else { return .transparent }
        for layer in layers {
            if let choice = PhotoBackground.choice(for: layer) {
                return choice
            }
        }
        return .transparent
    }

    /// Runs offline Vision foreground subject segmentation on the base photo layer, attaches a
    /// standard editable `LayerMask` in one undoable edit, and activates the inline edge-refine bar.
    @discardableResult
    func runOneClickCutout(quality: BackgroundQuality = .basic) async -> Bool {
        guard canEditLayers, let document,
              let baseIndex = PhotoBackground.baseIndex(in: document.layers),
              let asset = document.layers[baseIndex].asset else {
            brushError = "当前工程没有可抠图的照片图层。请先打开一张照片。"
            return false
        }
        let targetID = document.layers[baseIndex].id
        var settings = FilterSettings()
        settings.backgroundQuality = quality
        if quality == .advanced {
            settings.refineEdges = 12
            settings.matteContrast = 20
        }
        isProjectBusy = true
        defer { isProjectBusy = false }
        do {
            let maskImage = try await Task.detached(priority: .userInitiated) {
                try SubjectRemoval.subjectMask(asset.image, under: nil, settings: settings)
            }.value
            let maskAsset = try LayerMask.asset(from: maskImage)
            guard let liveIndex = self.document?.layers.firstIndex(where: { $0.id == targetID }) else { return false }
            finishOpacityEdit()
            commitTransform()
            beginEdit("一键抠图")
            self.document?.layers[liveIndex].mask = LayerMask(asset: maskAsset)
            selectLayerTarget(targetID, mask: true)
            endEdit()
            showsCutoutEdgeRefineBar = true
            selectTool(.brush)
            brushMode = .paint
            brushSettings.hardness = 0.25
            foregroundColor = .white
            brushRevision += 1
            return true
        } catch {
            brushError = error.localizedDescription
            return false
        }
    }

    /// Removes the cutout mask from the base photo layer so the original background returns cleanly.
    func restoreCutoutBackground() {
        guard canEditLayers, let document,
              let baseIndex = PhotoBackground.baseIndex(in: document.layers),
              document.layers[baseIndex].mask != nil else { return }
        let targetID = document.layers[baseIndex].id
        finishOpacityEdit()
        beginEdit("恢复原始背景")
        self.document?.layers[baseIndex].mask = nil
        selectLayerTarget(targetID, mask: false)
        endEdit()
        showsCutoutEdgeRefineBar = false
        brushRevision += 1
    }

    /// Softens the cutout layer's mask edge gently (Gaussian blur sigma) in a single undoable step.
    func softenCutoutMaskEdge(radius: Double = 2.0) {
        guard canEditLayers, let document,
              let baseIndex = PhotoBackground.baseIndex(in: document.layers),
              let mask = document.layers[baseIndex].mask else { return }
        let source = mask.asset.image
        let extent = CGRect(x: 0, y: 0, width: source.width, height: source.height)
        let blurred = CIImage(cgImage: source)
            .clampedToExtent()
            .applyingGaussianBlur(sigma: max(0.5, radius))
            .cropped(to: extent)
        do {
            let rendered = try PixelAdjust.render(blurred, width: source.width, height: source.height, isMask: true)
            let updatedAsset = try LayerMask.asset(from: rendered)
            finishOpacityEdit()
            beginEdit("柔化抠图边缘")
            self.document?.layers[baseIndex].mask = mask.replacing(updatedAsset)
            endEdit()
            brushRevision += 1
        } catch {
            brushError = "无法柔化边缘，请稍后重试。"
        }
    }

    /// Applies or replaces the bottom background layer (`transparent`, solid vector shape,
    /// live gradient, or local cover photo) in a single undoable edit without disturbing overlays.
    @discardableResult
    func applyBackgroundChoice(_ choice: PhotoBackgroundChoice, photoURL: URL? = nil) async -> Bool {
        guard canEditLayers, let document else { return false }
        let canvas = document.size
        do {
            let newLayer: ImageLayer?
            switch choice {
            case .transparent:
                newLayer = nil
            case .photo:
                guard let photoURL else { return false }
                let scoped = photoURL.startAccessingSecurityScopedResource()
                defer { if scoped { photoURL.stopAccessingSecurityScopedResource() } }
                let decoded = try await ImageImporter.shared.decode(photoURL, flattenedPhotoshop: true)
                newLayer = try PhotoBackground.photoLayer(asset: decoded, canvas: canvas)
            default:
                newLayer = try PhotoBackground.makeLayer(for: choice, canvas: canvas)
            }

            guard var layers = self.document?.layers else { return false }
            let existingIDs = Set(layers.filter { PhotoBackground.isBackgroundLayer($0) }.map(\.id))
            layers.removeAll { existingIDs.contains($0.id) }
            if let newLayer {
                layers.insert(newLayer, at: 0)
            }
            finishOpacityEdit()
            commitTransform()
            beginEdit(choice == .transparent ? "设为透明背景" : "更换背景 · \(choice.title)")
            self.document?.layers = layers
            if let activeID = activeLayerID, existingIDs.contains(activeID) {
                activeLayerID = PhotoBackground.baseIndex(in: layers).map { layers[$0].id } ?? layers.last?.id
            }
            endEdit()
            brushRevision += 1
            return true
        } catch {
            brushError = "无法更换背景：\(error.localizedDescription)"
            return false
        }
    }
}
