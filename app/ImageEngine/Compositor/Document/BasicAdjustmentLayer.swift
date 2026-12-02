import AppKit

nonisolated enum BasicAdjustmentPreset: String, CaseIterable, Sendable {
    case original, clarity, backlit, portrait, warmFilm

    var displayName: String {
        switch self {
        case .original: "原图默认"
        case .clarity: "一键通透"
        case .backlit: "逆光提亮"
        case .portrait: "柔和人像"
        case .warmFilm: "暖调胶片"
        }
    }

    var adjustments: PhotoBasicAdjustments {
        switch self {
        case .original: .init()
        case .clarity: .init(contrast: 14, saturation: 9, exposure: 0.15, highlights: -10, shadows: 12, sharpen: 15)
        case .backlit: .init(brightness: 8, exposure: 0.25, highlights: -22, shadows: 45)
        case .portrait: .init(contrast: -12, saturation: -5, temperature: 6, highlights: -12, shadows: 18)
        case .warmFilm: .init(contrast: 10, saturation: -9, temperature: 28, highlights: -12, shadows: 10, vignette: 22)
        }
    }
}

struct BasicAdjustmentInsertion {
    let layerID: UUID
    let previousLayerID: UUID?
}

extension EditorSession {
    var canBeginBasicAdjustmentLayer: Bool {
        canEditLayers && canAdjustColors && (document?.layers.count ?? 10_000) < 10_000
    }

    /// Opens a live adjustment layer. Closing without applying restores the document and history.
    func beginBasicAdjustmentLayer() {
        guard canBeginBasicAdjustmentLayer, let document, let source = activeLayer else { return }
        do {
            var layer = ImageLayer(name: AdjustmentKind.basicAdjustments.displayName, blankSize: document.size)
            layer.parentID = source.parentID
            let value = LayerAdjustment(kind: .basicAdjustments)
            layer.adjustment = value
            if let selection {
                let coverage = try PixelAdjust.coverage(selection.clip(canvas: document.size),
                    width: document.width, height: document.height,
                    pixelToDocument: BrushRaster.pixelToDocument(layer.transform, width: document.width, height: document.height))
                layer.mask = LayerMask(asset: try LayerMask.asset(from: coverage))
            }
            let edit = try FilterEdit(kind: .basicAdjustments, layer: source, selection: nil, settings: FilterSettings())
            let index = newLayerIndex(in: document.layers)
            finishOpacityEdit()
            beginEdit("基础调色")
            basicAdjustmentInsertion = BasicAdjustmentInsertion(layerID: layer.id, previousLayerID: activeLayerID)
            self.document?.layers.insert(layer, at: index)
            activeLayerID = layer.id
            adjustmentOriginal = value
            adjustmentEditingID = layer.id
            filterEdit = edit
            brushRevision += 1
        } catch {
            brushError = "无法打开基础调色。请确认照片可正常显示后重试。"
        }
    }
}
