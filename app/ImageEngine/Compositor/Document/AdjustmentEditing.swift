import AppKit

extension EditorSession {
    /// Uses the ordinary color editors, but sends their changes to layer metadata.
    /// The source is only for the histogram and sampling; it never replaces layer pixels.
    func beginAdjustmentEditing(_ id: UUID) async {
        guard adjustmentEditingID == id, adjustmentOriginal == nil,
              levels == nil, hueSaturation == nil, filterEdit == nil,
              let snapshot = projectSnapshot(),
              let index = snapshot.manifest.layers.firstIndex(where: { $0.id == id }),
              let original = snapshot.manifest.layers[index].adjustment else { return }
        var manifest = snapshot.manifest
        // Keep records for live-mask references and group ancestry, but exclude the
        // adjustment itself and everything above it from the sampling image.
        let underneath = Set(LayerHierarchy.entries(manifest.layers).prefix { $0.layer.id != id }.map { $0.layer.id })
        for i in manifest.layers.indices where manifest.layers[i].isGroup != true && !underneath.contains(manifest.layers[i].id) {
            manifest.layers[i].isVisible = false
        }
        let source = ProjectSnapshot(manifest: manifest, images: snapshot.images, masks: snapshot.masks,
                                     animations: snapshot.animations)
        do {
            let raster = try await ImageExporter.shared.render(source)
            guard !Task.isCancelled, adjustmentEditingID == id, adjustmentOriginal == nil else { return }
            let asset = ImportedImage(image: raster.image, thumbnail: try PixelAdjust.thumbnail(of: raster.image), name: "Adjustment input")
            let layer = ImageLayer(asset: asset, origin: .zero)
            switch original.kind {
            case .invert: break
            case .levels:
                let edit = try LevelsEdit(layer: layer, selection: nil)
                edit.settings = original.levels
                levels = edit
                let job = edit.previewJob
                edit.histogramTask = Task { @MainActor [weak self, weak edit] in
                    let bins = await Task.detached(priority: .userInitiated) { try? LevelsFilter.histogram(job) }.value
                    guard let self, let edit, self.levels === edit, !Task.isCancelled else { return }
                    if let bins { edit.histogram = bins }
                    edit.histogramReady = true
                }
            case .hsv:
                let edit = try HueSaturationEdit(layerID: layer.id, original: asset, selection: nil, transform: layer.transform)
                edit.settings = original.resolvedHSV
                hueSaturation = edit
            case .curves, .exposure, .gradientMap, .grain, .blackWhite, .colorBalance, .gaussianBlur, .motionBlur, .addNoise,
                 .progressiveBlur, .bloomGlow, .rgbSplit, .vignette, .lensEffects, .tonalContrast, .sharpen, .reduceNoise, .basicAdjustments, .lutFilter:
                var settings = original.filterLayer.applied(to: FilterSettings())
                settings.curves = original.curves
                settings.exposure = original.exposure
                settings.gradientMap = original.gradientMap
                settings.grain = original.grain
                settings.blackWhite = original.blackWhite
                settings.colorBalance = original.colorBalance
                settings.radius = original.gaussianRadius
                settings.preserveTransparency = original.gaussianPreservesTransparency
                settings.angle = original.resolvedMotionAngle
                settings.distance = original.resolvedMotionDistance
                settings.amount = original.resolvedNoiseAmount
                settings.gaussian = original.resolvedNoiseGaussian
                settings.monochromatic = original.resolvedNoiseMonochromatic
                settings.basicAdjustments = original.basicAdjustments
                settings.lutFilter = original.lutFilter
                filterEdit = try FilterEdit(kind: original.kind.filterKind ?? .curves, layer: layer, selection: nil, settings: settings)
            }
            adjustmentOriginal = original
            beginEdit("编辑\(original.kind.displayName)")
        } catch {
            guard adjustmentEditingID == id else { return }
            adjustmentEditingID = nil
            brushError = "无法读取调整图层。请确认工程中的照片可正常显示后重试。"
        }
    }

    private var editedAdjustment: LayerAdjustment? {
        guard var value = adjustmentOriginal else { return nil }
        switch value.kind {
        // Nothing to carry back: Invert has no settings.
        case .invert: break
        case .levels:
            guard let levels else { return nil }
            value.levels = levels.settings
        case .hsv:
            guard let hueSaturation else { return nil }
            value.hsvSettings = hueSaturation.settings
        case .curves, .exposure, .gradientMap, .grain, .blackWhite, .colorBalance, .gaussianBlur, .motionBlur, .addNoise,
             .progressiveBlur, .bloomGlow, .rgbSplit, .vignette, .lensEffects, .tonalContrast, .sharpen, .reduceNoise, .basicAdjustments, .lutFilter:
            guard let filterEdit else { return nil }
            switch value.kind {
            case .exposure: value.exposure = filterEdit.settings.exposure
            case .gradientMap: value.gradientMap = filterEdit.settings.gradientMap
            case .grain: value.grain = filterEdit.settings.grain
            case .blackWhite: value.blackWhite = filterEdit.settings.blackWhite
            case .colorBalance: value.colorBalance = filterEdit.settings.colorBalance
            case .gaussianBlur:
                value.gaussianRadius = filterEdit.settings.radius
                value.gaussianPreservesTransparency = filterEdit.settings.preserveTransparency
            case .motionBlur:
                value.resolvedMotionAngle = filterEdit.settings.angle
                value.resolvedMotionDistance = filterEdit.settings.distance
            case .addNoise:
                value.resolvedNoiseAmount = filterEdit.settings.amount
                value.resolvedNoiseGaussian = filterEdit.settings.gaussian
                value.resolvedNoiseMonochromatic = filterEdit.settings.monochromatic
            case .progressiveBlur, .bloomGlow, .rgbSplit: value.filterLayer = FilterLayerSettings(filterEdit.settings)
            case .vignette: value.filterLayer.vignette = VignetteLayerSettings(filterEdit.settings)
            case .tonalContrast: value.filterLayer.tonal = TonalLayerSettings(filterEdit.settings)
            case .lensEffects: value.filterLayer.lens = filterEdit.settings.lens.normalized
            case .sharpen: value.filterLayer.sharpen = SharpenLayerSettings(filterEdit.settings)
            case .reduceNoise: value.filterLayer.reduceNoise = ReduceNoiseLayerSettings(filterEdit.settings)
            case .basicAdjustments: value.basicAdjustments = filterEdit.settings.basicAdjustments
            case .lutFilter: value.lutFilter = filterEdit.settings.lutFilter
            default: value.curves = filterEdit.settings.curves
            }
        }
        return value
    }

    @discardableResult
    func previewAdjustmentEditing(preview: Bool) -> Bool {
        guard let id = adjustmentEditingID, let original = adjustmentOriginal,
              let value = editedAdjustment else { return false }
        var comparison = original
        if comparison.kind == .basicAdjustments { comparison.basicAdjustments = .init() }
        if comparison.kind == .lutFilter { comparison.lutFilter = .init() }
        updateAdjustment(id, value: preview ? value : comparison)
        return true
    }

    /// OK keeps editable settings; Cancel (including the window close button) restores them.
    @discardableResult
    func finishAdjustmentEditing(commit: Bool) -> Bool {
        guard let id = adjustmentEditingID else { return false }
        guard let original = adjustmentOriginal else {
            if !commit { adjustmentEditingID = nil }
            return !commit
        }
        let value = editedAdjustment ?? original
        if let insertion = basicAdjustmentInsertion, insertion.layerID == id, !commit || value.basicAdjustments.isIdentity {
            document?.layers.removeAll { $0.id == id }
            activeLayerID = insertion.previousLayerID
        } else if let insertion = lutFilterInsertion, insertion.layerID == id, !commit || value.lutFilter.isIdentity {
            document?.layers.removeAll { $0.id == id }
            activeLayerID = insertion.previousLayerID
        } else {
            updateAdjustment(id, value: commit ? value : original)
            if commit, value.kind == .lutFilter, let displayName = value.lutFilter.resolvedDisplayName,
               let index = document?.layers.firstIndex(where: { $0.id == id }) {
                document?.layers[index].name = "滤镜 · \(displayName)"
            }
            if commit, value != original, value.isValid { recordedPhotoEdit = .adjustment(value) }
        }
        basicAdjustmentInsertion = nil
        lutFilterInsertion = nil
        levels?.previewTask?.cancel()
        levels?.histogramTask?.cancel()
        filterEdit?.previewTask?.cancel()
        hueSaturationTask?.cancel()
        hueSaturationPending = nil
        hueSampleMode = nil
        hueTargeting = false
        hueTargetDrag = nil
        levels = nil
        hueSaturation = nil
        filterEdit = nil
        endEdit()
        adjustmentOriginal = nil
        adjustmentEditingID = nil
        canvasFocusRequest += 1
        brushRevision += 1
        return true
    }
}
