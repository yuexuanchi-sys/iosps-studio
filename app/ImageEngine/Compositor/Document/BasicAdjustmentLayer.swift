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

    var levels: LevelsSettings {
        var settings = LevelsSettings()
        switch self {
        case .original: break
        case .clarity: settings.ranges[0] = LevelRange(black: 10, gamma: 1.06, white: 246)
        case .backlit: settings.ranges[0].gamma = 1.45
        case .portrait: settings.ranges[0] = LevelRange(gamma: 1.12, outputBlack: 8, outputWhite: 248)
        case .warmFilm:
            settings.ranges[0] = LevelRange(gamma: 1.08, outputBlack: 6, outputWhite: 248)
            settings.ranges[LevelsChannel.red.index].outputBlack = 8
            settings.ranges[LevelsChannel.blue.index].outputWhite = 237
        }
        return settings
    }

    var curves: CurvesSettings {
        var settings = CurvesSettings()
        let points: [CurvePoint]
        switch self {
        case .original: return settings
        case .clarity: points = [.init(x: 64, y: 54), .init(x: 192, y: 205)]
        case .backlit: points = [.init(x: 64, y: 99), .init(x: 192, y: 204)]
        case .portrait: points = [.init(x: 64, y: 79), .init(x: 192, y: 195)]
        case .warmFilm:
            points = [.init(x: 64, y: 72), .init(x: 192, y: 198)]
            settings.channels[LevelsChannel.red.index].insert(.init(x: 128, y: 140), at: 1)
            settings.channels[LevelsChannel.blue.index].insert(.init(x: 128, y: 116), at: 1)
        }
        settings.channels[0].insert(contentsOf: points, at: 1)
        return settings
    }

    var hueSaturation: HueSaturationSettings {
        switch self {
        case .original: .init()
        case .clarity: .init(saturation: 12, lightness: 2)
        case .backlit: .init(saturation: 6, lightness: 10)
        case .portrait: .init(saturation: -8, lightness: 5)
        case .warmFilm: .init(hue: -6, saturation: -10, lightness: 3)
        }
    }

    var exposure: ExposureSettings {
        switch self {
        case .original: .init()
        case .clarity: .init(exposure: 0.15, offset: -0.004)
        case .backlit: .init(exposure: 0.3, gamma: 1.18)
        case .portrait: .init(exposure: 0.1, offset: 0.006, gamma: 1.07)
        case .warmFilm: .init(exposure: 0.1, offset: 0.009)
        }
    }

    var colorBalance: ColorBalanceSettings {
        var settings = ColorBalanceSettings()
        switch self {
        case .original: break
        case .clarity:
            settings.highlightYellowBlue = 7
            settings.shadowCyanRed = -6
        case .backlit:
            settings.shadowCyanRed = 12
            settings.midYellowBlue = -8
        case .portrait:
            settings.midCyanRed = 8
            settings.midMagentaGreen = -4
        case .warmFilm:
            settings.midCyanRed = 20
            settings.midYellowBlue = -24
            settings.highlightYellowBlue = -14
        }
        return settings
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

    var canBeginLUTFilterLayer: Bool {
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

    /// Opens a live non-destructive 3D LUT filter adjustment layer. Closing without applying
    /// (or leaving "原图" selected) removes the inserted layer and restores history cleanly.
    func beginLUTFilterLayer() {
        guard canBeginLUTFilterLayer, let document, let source = activeLayer else { return }
        do {
            var layer = ImageLayer(name: AdjustmentKind.lutFilter.displayName, blankSize: document.size)
            layer.parentID = source.parentID
            let value = LayerAdjustment(kind: .lutFilter)
            layer.adjustment = value
            if let selection {
                let coverage = try PixelAdjust.coverage(selection.clip(canvas: document.size),
                    width: document.width, height: document.height,
                    pixelToDocument: BrushRaster.pixelToDocument(layer.transform, width: document.width, height: document.height))
                layer.mask = LayerMask(asset: try LayerMask.asset(from: coverage))
            }
            let edit = try FilterEdit(kind: .lutFilter, layer: source, selection: nil, settings: FilterSettings())
            let index = newLayerIndex(in: document.layers)
            finishOpacityEdit()
            beginEdit("LUT 滤镜")
            lutFilterInsertion = BasicAdjustmentInsertion(layerID: layer.id, previousLayerID: activeLayerID)
            self.document?.layers.insert(layer, at: index)
            activeLayerID = layer.id
            adjustmentOriginal = value
            adjustmentEditingID = layer.id
            filterEdit = edit
            brushRevision += 1
        } catch {
            brushError = "无法打开 LUT 滤镜面板。请确认照片可正常显示后重试。"
        }
    }
}
