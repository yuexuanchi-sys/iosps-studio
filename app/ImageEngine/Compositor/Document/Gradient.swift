import AppKit

nonisolated enum GradientStyle: String, CaseIterable, Codable, Sendable {
    case foregroundToBackground = "Foreground to Background"
    case foregroundToTransparent = "Foreground to Transparent"
}

/// Linear runs from start to end; radial is centered on the start with the end on its rim.
nonisolated enum GradientShape: String, CaseIterable, Codable, Sendable {
    case linear = "Linear"
    case radial = "Radial"
}

nonisolated struct GradientSettings: Codable, Equatable, Sendable {
    var shape = GradientShape.linear
    var style = GradientStyle.foregroundToTransparent
    var reversed = false
    var opacity: CGFloat = 1

    func colors(foreground: PaletteColor, background: PaletteColor, mask: Bool) -> [CGColor] {
        let space = mask ? CGColorSpaceCreateDeviceGray() : CGColorSpace(name: CGColorSpace.sRGB)!
        func color(_ value: PaletteColor, alpha: CGFloat) -> CGColor {
            CGColor(colorSpace: space, components: mask ? [value.red, alpha] : [value.red, value.green, value.blue, alpha])!
        }
        let colors = style == .foregroundToBackground
            ? [color(foreground, alpha: 1), color(background, alpha: 1)]
            : [color(foreground, alpha: 1), color(foreground, alpha: 0)]
        return reversed ? colors.reversed() : colors
    }
}

/// Endpoints are relative to the layer's source grid, so they follow layer transforms and remain editable after reopening.
nonisolated struct LayerGradientStyle: Codable, Equatable, Sendable {
    var start: CGPoint
    var end: CGPoint
    var settings: GradientSettings
    var foreground: PaletteColor
    var background: PaletteColor

    var isValid: Bool {
        start != end && [start.x, start.y, end.x, end.y].allSatisfy { $0.isFinite && abs($0) <= 2_000_000 }
            && (0.01...1).contains(settings.opacity)
            && [foreground.red, foreground.green, foreground.blue, background.red, background.green, background.blue]
                .allSatisfy { (0...1).contains($0) }
    }

    func fill(in bounds: CGRect) -> GradientEdit.Fill {
        func point(_ unit: CGPoint) -> CGPoint {
            CGPoint(x: bounds.minX + bounds.width * unit.x, y: bounds.minY + bounds.height * unit.y)
        }
        return GradientEdit.Fill(shape: settings.shape, start: point(start), end: point(end),
                                 colors: settings.colors(foreground: foreground, background: background, mask: false),
                                 opacity: settings.opacity)
    }

    func asset(width: Int, height: Int, name: String) throws -> ImportedImage {
        guard isValid else { throw ProjectError.invalid }
        let context = try BrushRaster.context(width: width, height: height, mask: false)
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        context.clear(bounds)
        try fill(in: bounds).draw(in: context, mask: false)
        guard let image = context.makeImage() else { throw ExportError.render }
        return ImportedImage(image: image, thumbnail: try PixelAdjust.thumbnail(of: image), name: name)
    }
}

nonisolated struct LayerGradient: Equatable, @unchecked Sendable {
    let style: LayerGradientStyle
    let image: CGImage

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.style == rhs.style && lhs.image === rhs.image }

    static func loaded(_ style: LayerGradientStyle?, image: CGImage?) -> Self? {
        guard let style, style.isValid, let image else { return nil }
        return Self(style: style, image: image)
    }
}

extension ImageLayer {
    var liveGradient: LayerGradient? {
        guard let gradient, let image = asset?.image, image === gradient.image else { return nil }
        return gradient
    }
}

/// An uncommitted gradient. Endpoints are document pixels for its handles.
/// The fill itself is in source pixels for an editable layer, or document pixels for a raster operation.
final class GradientEdit {
    let raster: BrushStroke
    let editsLayerGradient: Bool
    var start: CGPoint
    var end: CGPoint

    init(raster: BrushStroke, start: CGPoint, editsLayerGradient: Bool = false) {
        self.raster = raster
        self.editsLayerGradient = editsLayerGradient
        self.start = start
        end = start
    }

    var hasLine: Bool { hypot(end.x - start.x, end.y - start.y) >= 0.5 }

    nonisolated struct Fill: Equatable {
        let shape: GradientShape
        let start: CGPoint
        let end: CGPoint
        let colors: [CGColor]
        let opacity: CGFloat

        func draw(in context: CGContext, mask: Bool) throws {
            let space = mask ? CGColorSpaceCreateDeviceGray() : CGColorSpace(name: CGColorSpace.sRGB)!
            guard let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 1]) else {
                throw ExportError.render
            }
            context.setAlpha(min(1, max(0, opacity)))
            let extensionOptions: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            switch shape {
            case .linear:
                context.drawLinearGradient(gradient, start: start, end: end, options: extensionOptions)
            case .radial:
                context.drawRadialGradient(gradient, startCenter: start, startRadius: 0, endCenter: start,
                                           endRadius: hypot(end.x - start.x, end.y - start.y), options: extensionOptions)
            }
        }
    }

    var fill: Fill?
    var layerStyle: LayerGradientStyle?
    /// The tiles are filled only when the Core Graphics canvas or raster commit reads them.
    private var filled: Fill?

    func applyFill() throws {
        guard let fill, fill != filled else { return }
        try raster.fillGradient(fill, replacingSource: editsLayerGradient)
        filled = fill
    }
}

extension EditorSession {
    var canEditActiveGradient: Bool {
        tool == .gradient && canPaint && !isMaskSelected && selection == nil && activeLayer?.liveGradient != nil
    }

    func beginGradient(at point: CGPoint) {
        guard point.x.isFinite, point.y.isFinite, tool == .gradient, let layer = activeLayer else { return }
        if let edit = gradientEdit, edit.raster.layer.id == layer.id, edit.raster.isMask == isMaskSelected {
            edit.start = point
            edit.end = point
            refreshGradient()
            return
        }
        guard canPaint else { brushError = paintRefusal; return }
        finishOpacityEdit()
        do {
            let editsLayerGradient = !isMaskSelected && selection == nil && layer.gifAnimation == nil
                && (layer.asset == nil || layer.liveGradient != nil)
            gradientEdit = GradientEdit(raster: try makeRasterEdit(for: layer, growsMask: true),
                                        start: point, editsLayerGradient: editsLayerGradient)
            brushRevision += 1
        } catch { brushError = error.localizedDescription }
    }

    func editActiveGradient() {
        guard canEditActiveGradient, let layer = activeLayer, let style = layer.liveGradient?.style else { return }
        let map = layer.transform.unitToDocument
        gradientSettings = style.settings
        setPaletteColor(style.foreground, background: false)
        setPaletteColor(style.background, background: true)
        beginGradient(at: style.start.applying(map))
        moveGradient(end: style.end.applying(map))
    }

    func moveGradient(start: CGPoint? = nil, end: CGPoint? = nil) {
        guard let edit = gradientEdit else { return }
        if let start, start.x.isFinite, start.y.isFinite { edit.start = start }
        if let end, end.x.isFinite, end.y.isFinite { edit.end = end }
        refreshGradient()
    }

    /// Re-renders the pending gradient from the current endpoints, settings, and palette.
    func refreshGradient() {
        guard let edit = gradientEdit else { return }
        if !edit.hasLine {
            edit.fill = nil
            edit.layerStyle = nil
        } else if edit.editsLayerGradient {
            let inverse = edit.raster.layer.transform.unitToDocument.inverted()
            let style = LayerGradientStyle(start: edit.start.applying(inverse), end: edit.end.applying(inverse),
                                           settings: gradientSettings, foreground: foregroundColor, background: backgroundColor)
            edit.layerStyle = style
            edit.fill = style.isValid ? style.fill(in: edit.raster.sourceRect) : nil
        } else {
            edit.fill = GradientEdit.Fill(shape: gradientSettings.shape, start: edit.start, end: edit.end,
                                          colors: gradientColors(mask: edit.raster.isMask), opacity: gradientSettings.opacity)
        }
        brushRevision += 1
    }

    func gradientColors(mask: Bool) -> [CGColor] {
        gradientSettings.colors(foreground: paletteColor(background: false),
                                background: paletteColor(background: true), mask: mask)
    }

    /// Ends a drag; a click without a line leaves nothing pending.
    func endGradientDrag() {
        if gradientEdit?.hasLine == false { cancelGradient() }
    }

    func cancelGradient() {
        guard gradientEdit != nil else { return }
        gradientEdit = nil
        brushRevision += 1
    }

    func commitGradient() async {
        guard let edit = gradientEdit, !isProjectBusy else { return }
        guard edit.hasLine else { cancelGradient(); return }
        do {
            if let style = edit.layerStyle {
                try await commitEditableGradient(style, edit: edit)
            } else {
                try edit.applyFill()
                try await commitRasterEdit(edit.raster, name: edit.raster.isMask ? "Gradient Mask" : "Gradient")
            }
        } catch { brushError = error.localizedDescription }
        if gradientEdit === edit { cancelGradient() }
    }

    private func commitEditableGradient(_ style: LayerGradientStyle, edit: GradientEdit) async throws {
        let original = edit.raster.layer
        guard original.liveGradient?.style != style else { return }
        let width = Int(edit.raster.sourceRect.width)
        let height = Int(edit.raster.sourceRect.height)
        guard width * height <= min(DocumentLimits.maxSurfacePixels, edit.raster.pixelLimit) else { throw ProjectError.tooLarge }

        isProjectBusy = true
        defer { isProjectBusy = false }
        let name = original.name
        let asset = try await Task.detached(priority: .userInitiated) {
            try style.asset(width: width, height: height, name: name)
        }.value
        guard gradientEdit === edit,
              let index = document?.layers.firstIndex(where: { $0.id == original.id }),
              var layer = document?.layers[index],
              pixelEditTargetMatches(layer, original: original) else { return }
        layer.asset = asset
        layer.gradient = LayerGradient(style: style, image: asset.image)
        beginEdit(original.liveGradient == nil ? "Gradient Layer" : "Edit Gradient")
        document?.layers[index] = layer
        endEdit()
    }

    /// Switching tools, layers, or targets applies the pending gradient, as in the upstream workspace.
    func resolveGradient() {
        guard gradientEdit != nil else { return }
        Task { await commitGradient() }
    }
}
