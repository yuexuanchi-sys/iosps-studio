import AppKit
import CoreGraphics
import Foundation
import TemplateKit

extension EditorSession {
    /// Inserts any validated local PNG sticker (Fluent 3D, Noto Emoji, or user-imported) as a
    /// standard Compositor native image layer (`贴纸 · <名称>`) centered on the canvas.
    @discardableResult
    func insertExternalSticker(at url: URL, displayName: String) -> UUID? {
        guard canEditLayers, let document, document.layers.count < 10_000 else { return nil }
        do {
            let image = try PhotoStickerCache.image(at: url, name: displayName)
            let thumbnail = try PixelInvert.thumbnail(of: image)
            let cleanName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            let label = cleanName.isEmpty ? url.deletingPathExtension().lastPathComponent : cleanName
            let layerName = "\(PhotoSticker.layerNamePrefix)\(label)"
            let asset = ImportedImage(image: image, thumbnail: thumbnail, name: layerName)
            let shortSide = min(document.size.width, document.size.height)
            let targetSide = max(48, min(shortSide * 0.34, CGFloat(max(image.width, image.height))))
            let aspect = CGFloat(max(1, image.width)) / CGFloat(max(1, image.height))
            let size = aspect >= 1
                ? CGSize(width: targetSide.rounded(), height: max(24, (targetSide / aspect).rounded()))
                : CGSize(width: max(24, (targetSide * aspect).rounded()), height: targetSide.rounded())
            let origin = CGPoint(
                x: ((document.size.width - size.width) / 2).rounded(),
                y: ((document.size.height - size.height) / 2).rounded()
            )
            var layer = ImageLayer(asset: asset, origin: origin)
            layer.transform.size = size
            layer.parentID = activeLayer?.isGroup == true ? activeLayerID : activeLayer?.parentID
            let insertion = newLayerIndex(in: document.layers)
            var layers = document.layers
            layers.insert(layer, at: insertion)
            Self.adoptClipping(layer.id, in: &layers)
            finishOpacityEdit()
            commitTransform()
            beginEdit("添加贴纸 · \(label)")
            self.document?.layers = layers
            if let parent = layer.parentID { collapsedGroupIDs.remove(parent) }
            activeLayerID = layer.id
            isMaskSelected = false
            endEdit()
            selectTool(.move)
            showsTransformControls = true
            canvasFocusRequest += 1
            return layer.id
        } catch {
            brushError = error.localizedDescription
            return nil
        }
    }

    /// Commits a bundled, external, or user-imported `.cube` LUT directly as a non-destructive adjustment layer.
    @discardableResult
    func applyLUTAsset(id: String, name: String, url: URL?, intensity: Double = 1.0) -> UUID? {
        guard canBeginLUTFilterLayer, let document else { return nil }
        let settings: PhotoLUTFilterSettings
        if let builtIn = PhotoFilterPreset(rawValue: id) {
            settings = PhotoLUTFilterSettings(preset: builtIn, intensity: intensity).normalized
        } else if let url {
            StudioLUTRegistry.register(id: id, url: url)
            settings = PhotoLUTFilterSettings(
                preset: nil,
                intensity: intensity,
                externalLUTID: id,
                externalLUTName: name,
                externalLUTPath: url.path
            ).normalized
        } else {
            return nil
        }
        guard !settings.isIdentity else { return nil }
        var layer = ImageLayer(name: "滤镜 · \(name)", blankSize: document.size)
        var adjustment = LayerAdjustment(kind: .lutFilter)
        adjustment.lutFilter = settings
        layer.adjustment = adjustment
        layer.parentID = activeLayer?.isGroup == true ? activeLayerID : activeLayer?.parentID
        let insertion = newLayerIndex(in: document.layers)
        finishOpacityEdit()
        commitTransform()
        beginEdit("应用滤镜 · \(name)")
        self.document?.layers.insert(layer, at: insertion)
        if let parent = layer.parentID { collapsedGroupIDs.remove(parent) }
        activeLayerID = layer.id
        isMaskSelected = false
        endEdit()
        recordedPhotoEdit = .adjustment(adjustment)
        brushRevision += 1
        canvasFocusRequest += 1
        return layer.id
    }

    /// Applies a versioned `StudioEffectPreset` to the current photo document as clean, undoable adjustment layers.
    @discardableResult
    func applyPhotoEffectPreset(
        _ preset: StudioEffectPreset,
        lutResolver: (String) -> (name: String, url: URL)?
    ) -> Bool {
        guard canEditLayers, canAdjustColors, let document, let params = preset.photo, params.isValid else {
            return false
        }
        var newLayers: [ImageLayer] = []
        let parentID = activeLayer?.isGroup == true ? activeLayerID : activeLayer?.parentID

        if params.hasBasicAdjustments {
            let basic = PhotoBasicAdjustments(
                brightness: params.brightness,
                contrast: params.contrast,
                saturation: params.saturation,
                exposure: params.exposure,
                temperature: params.temperature,
                highlights: params.highlights,
                shadows: params.shadows,
                sharpen: params.sharpen,
                vignette: params.vignette
            ).normalized
            if !basic.isIdentity {
                var layer = ImageLayer(name: "特效调色 · \(preset.name)", blankSize: document.size)
                var adj = LayerAdjustment(kind: .basicAdjustments)
                adj.basicAdjustments = basic
                layer.adjustment = adj
                layer.parentID = parentID
                newLayers.append(layer)
            }
        }

        if let lutID = params.lutID, !lutID.isEmpty, params.lutIntensity > 0 {
            let settings: PhotoLUTFilterSettings?
            if let builtIn = PhotoFilterPreset(rawValue: lutID) {
                settings = PhotoLUTFilterSettings(preset: builtIn, intensity: params.lutIntensity).normalized
            } else if let resolved = lutResolver(lutID) {
                StudioLUTRegistry.register(id: lutID, url: resolved.url)
                settings = PhotoLUTFilterSettings(
                    preset: nil,
                    intensity: params.lutIntensity,
                    externalLUTID: lutID,
                    externalLUTName: resolved.name,
                    externalLUTPath: resolved.url.path
                ).normalized
            } else {
                settings = nil
            }
            if let settings, !settings.isIdentity {
                var layer = ImageLayer(name: "滤镜 · \(settings.resolvedDisplayName ?? preset.name)", blankSize: document.size)
                var adj = LayerAdjustment(kind: .lutFilter)
                adj.lutFilter = settings
                layer.adjustment = adj
                layer.parentID = parentID
                newLayers.append(layer)
            }
        }

        if params.hasBloom {
            var layer = ImageLayer(name: "辉光 · \(preset.name)", blankSize: document.size)
            var adj = LayerAdjustment(kind: .bloomGlow)
            adj.filterLayer.bloomAmount = params.bloomAmount
            adj.filterLayer.bloomRadius = params.bloomRadius
            layer.adjustment = adj
            layer.parentID = parentID
            newLayers.append(layer)
        }

        guard !newLayers.isEmpty, document.layers.count + newLayers.count <= 10_000 else {
            return false
        }

        let insertion = newLayerIndex(in: document.layers)
        finishOpacityEdit()
        commitTransform()
        beginEdit("应用特效预设 · \(preset.name)")
        self.document?.layers.insert(contentsOf: newLayers, at: insertion)
        if let parentID { collapsedGroupIDs.remove(parentID) }
        if let last = newLayers.last {
            activeLayerID = last.id
        }
        isMaskSelected = false
        endEdit()
        brushRevision += 1
        canvasFocusRequest += 1
        return true
    }

    /// Captures the current document's active grading layers as a reusable `StudioEffectPreset`.
    func capturePhotoEffectPreset(name: String, subtitle: String = "从当前修图效果保存") -> StudioEffectPreset? {
        guard let document else { return nil }
        var params = StudioPhotoEffectParameters()
        var foundAny = false
        for layer in document.layers where layer.isVisible {
            guard let adj = layer.adjustment else { continue }
            switch adj.kind {
            case .basicAdjustments:
                let b = adj.basicAdjustments
                if !b.isIdentity {
                    params.brightness = b.brightness
                    params.contrast = b.contrast
                    params.saturation = b.saturation
                    params.exposure = b.exposure
                    params.temperature = b.temperature
                    params.highlights = b.highlights
                    params.shadows = b.shadows
                    params.sharpen = b.sharpen
                    params.vignette = b.vignette
                    foundAny = true
                }
            case .lutFilter:
                let l = adj.lutFilter
                if !l.isIdentity {
                    params.lutID = l.preset?.rawValue ?? l.externalLUTID
                    params.lutIntensity = l.intensity
                    foundAny = true
                }
            case .bloomGlow:
                params.bloomAmount = adj.filterLayer.bloomAmount
                params.bloomRadius = adj.filterLayer.bloomRadius
                foundAny = true
            default:
                break
            }
        }
        guard foundAny, params.isValid else { return nil }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return nil }
        return StudioEffectPreset(
            id: "user-photo-fx-\(UUID().uuidString.prefix(8).lowercased())",
            name: cleanName,
            subtitle: subtitle,
            target: .photo,
            sourceID: StudioAssetSourceID.userImported.rawValue,
            license: "用户自备",
            photo: params,
            createdAt: Date()
        )
    }

    /// Captures the current Compositor layout, palette, text placeholders, sticker placement, and grading
    /// into a privacy-safe reusable `StudioPhotoTemplateDefinition` (never embeds user photo pixels).
    func captureStudioPhotoTemplate(
        name: String,
        subtitle: String = "从当前修图作品保存",
        stickerIDResolver: (String) -> String? = { PhotoSticker.matching(layerName: $0)?.rawValue }
    ) -> StudioPhotoTemplateDefinition? {
        guard let document else { return nil }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return nil }

        let canvasW = Double(max(64, document.width))
        let canvasH = Double(max(64, document.height))

        func normalizedFrame(_ rect: CGRect) -> BirthdayPrintFrame {
            let x = min(0.95, max(0.0, Double(rect.minX) / canvasW))
            let y = min(0.95, max(0.0, Double(rect.minY) / canvasH))
            let maxW = max(0.05, 1.0 - x)
            let maxH = max(0.05, 1.0 - y)
            let w = min(maxW, max(0.05, Double(rect.width) / canvasW))
            let h = min(maxH, max(0.05, Double(rect.height) / canvasH))
            return BirthdayPrintFrame(x: x, y: y, width: w, height: h)
        }

        func rgbFromShape(_ style: LayerShapeStyle) -> UInt32 {
            let r = UInt32(min(255, max(0, Int((style.red * 255).rounded()))))
            let g = UInt32(min(255, max(0, Int((style.green * 255).rounded()))))
            let b = UInt32(min(255, max(0, Int((style.blue * 255).rounded()))))
            return (r << 16) | (g << 8) | b
        }

        let paperRGB: UInt32 = document.layers
            .first(where: { $0.name == "相纸底色" && $0.liveShape != nil })
            .flatMap { $0.liveShape.map { rgbFromShape($0.style) } } ?? 0xFAF3E8
        let accentRGB: UInt32 = document.layers
            .first(where: { $0.name == "相框装饰" && $0.liveShape != nil })
            .flatMap { $0.liveShape.map { rgbFromShape($0.style) } } ?? 0xC97A57
        let photoFrameLayer = document.layers.first(where: { $0.name == "照片画框" })
        let photoFrame: BirthdayPrintFrame = photoFrameLayer.map {
            normalizedFrame(CGRect(origin: $0.transform.origin, size: $0.transform.size))
        } ?? BirthdayPrintFrame(x: 0.08, y: 0.18, width: 0.84, height: 0.62)

        let textLayers = document.layers.filter { $0.liveText != nil && $0.isVisible }
        let headingLayer = textLayers.first
        let messageLayer = textLayers.dropFirst().first
        let inkRGB: UInt32 = {
            if let style = headingLayer?.liveText?.style {
                let r = UInt32(min(255, max(0, Int((style.red * 255).rounded()))))
                let g = UInt32(min(255, max(0, Int((style.green * 255).rounded()))))
                let b = UInt32(min(255, max(0, Int((style.blue * 255).rounded()))))
                return (r << 16) | (g << 8) | b
            }
            return 0x35241F
        }()

        let headingFrame = headingLayer.map {
            normalizedFrame(CGRect(origin: $0.transform.origin, size: $0.transform.size))
        } ?? BirthdayPrintFrame(x: 0.09, y: 0.06, width: 0.72, height: 0.10)
        let messageFrame = messageLayer.map {
            normalizedFrame(CGRect(origin: $0.transform.origin, size: $0.transform.size))
        } ?? BirthdayPrintFrame(x: 0.10, y: 0.83, width: 0.80, height: 0.11)

        let stickerLayer = document.layers.first(where: { PhotoSticker.isStickerLayerName($0.name) && $0.isVisible })
        let stickerFrame = stickerLayer.map { normalizedFrame(CGRect(origin: $0.transform.origin, size: $0.transform.size)) }
        let stickerID = stickerLayer.flatMap { stickerIDResolver($0.name) }

        let effect = capturePhotoEffectPreset(name: cleanName)?.photo

        return StudioPhotoTemplateDefinition(
            id: "user-photo-tpl-\(UUID().uuidString.prefix(8).lowercased())",
            name: cleanName,
            subtitle: subtitle,
            sourceID: StudioAssetSourceID.userImported.rawValue,
            license: "用户自备",
            canvasWidth: min(8192, max(64, document.width)),
            canvasHeight: min(8192, max(64, document.height)),
            paperRGB: paperRGB,
            inkRGB: inkRGB,
            accentRGB: accentRGB,
            photoFrame: photoFrame,
            headingFrame: headingFrame,
            messageFrame: messageFrame,
            defaultHeading: headingLayer?.liveText?.style.content ?? "拾光留念",
            defaultMessage: messageLayer?.liveText?.style.content ?? "把值得纪念的瞬间留在这页",
            stickerFrame: stickerFrame,
            stickerAssetID: stickerID,
            effect: effect,
            usesPlaceholderMedia: true,
            createdAt: Date()
        )
    }
}

extension ProjectWorkspace {
    /// Generates an isolated, fully editable Compositor project from a `StudioPhotoTemplateDefinition`.
    /// When `source` is nil, creates a clean warm placeholder card so the template can still be previewed
    /// and filled later via "更换槽位照片".
    @discardableResult
    func openStudioPhotoTemplate(
        _ template: StudioPhotoTemplateDefinition,
        source: CGImage?,
        heading: String? = nil,
        message: String? = nil,
        stickerResolver: (String) -> URL? = { PhotoSticker(rawValue: $0)?.bundledURL() },
        lutResolver: (String) -> (name: String, url: URL)? = { _ in nil }
    ) throws -> ProjectTab {
        let valid = try template.validated()
        let width = valid.canvasWidth
        let height = valid.canvasHeight
        let canvas = CGSize(width: width, height: height)

        func resolve(_ frame: BirthdayPrintFrame) -> CGRect {
            CGRect(x: frame.x * canvas.width, y: frame.y * canvas.height,
                   width: frame.width * canvas.width, height: frame.height * canvas.height)
        }

        let photoRect = resolve(valid.photoFrame)
        let border = photoRect.insetBy(dx: -10, dy: -10)
        let paper = try PhotoLayoutLayers.vectorRectLayer(valid.paperRGB, name: "相纸底色", frame: CGRect(origin: .zero, size: canvas))
        let accent = try PhotoLayoutLayers.vectorRectLayer(valid.accentRGB, name: "相框装饰", frame: border, cornerRadius: 8)
        let photoFrame = try PhotoLayoutLayers.vectorRectLayer(valid.paperRGB, name: "照片画框", frame: photoRect, cornerRadius: 4)

        let effectiveSource: CGImage
        if let source {
            effectiveSource = source
        } else {
            effectiveSource = try Self.makePlaceholderPhoto(width: max(200, Int(photoRect.width.rounded())), height: max(200, Int(photoRect.height.rounded())))
        }
        let photoLayer = try PhotoLayoutLayers.framedPhotoLayer(effectiveSource, name: source == nil ? "照片占位槽" : "模板照片", frame: photoRect, maskSourceID: photoFrame.id)

        var layers: [ImageLayer] = [paper, accent, photoFrame, photoLayer]

        let resolvedHeading = (heading ?? valid.defaultHeading).trimmingCharacters(in: .whitespacesAndNewlines)
        if !resolvedHeading.isEmpty {
            let color = PhotoLayoutLayers.components(valid.inkRGB)
            let frame = resolve(valid.headingFrame)
            let boxSize = CGSize(width: max(16, frame.width), height: max(16, frame.height))
            var cfg = PhotoTextConfiguration()
            cfg.content = resolvedHeading
            cfg.font = .pingFangSemibold
            cfg.fontSize = max(8, min(boxSize.height * 0.56, max(8, (boxSize.width - 2 * LayerTextStyle.padding) / CGFloat(max(1, resolvedHeading.count)))))
            cfg.red = Double(color.red)
            cfg.green = Double(color.green)
            cfg.blue = Double(color.blue)
            var style = cfg.makeLayerTextStyle()
            style.boxSize = boxSize
            let image = try EditorSession.textImage(style)
            var textLayer = try PhotoLayoutLayers.imageLayer(image, name: EditorSession.layerName(for: resolvedHeading),
                                                             frame: CGRect(origin: frame.origin, size: CGSize(width: image.width, height: image.height)))
            textLayer.text = LayerText(style: style, image: image)
            layers.append(textLayer)
        }

        let resolvedMessage = (message ?? valid.defaultMessage).trimmingCharacters(in: .whitespacesAndNewlines)
        if !resolvedMessage.isEmpty {
            let color = PhotoLayoutLayers.components(valid.inkRGB)
            let frame = resolve(valid.messageFrame)
            let boxSize = CGSize(width: max(16, frame.width), height: max(16, frame.height))
            var cfg = PhotoTextConfiguration()
            cfg.content = resolvedMessage
            cfg.font = .pingFangRegular
            cfg.fontSize = max(6, min(boxSize.height * 0.30, max(6, (boxSize.width - 2 * LayerTextStyle.padding) / 11.0)))
            cfg.red = Double(color.red)
            cfg.green = Double(color.green)
            cfg.blue = Double(color.blue)
            var style = cfg.makeLayerTextStyle()
            style.boxSize = boxSize
            let image = try EditorSession.textImage(style)
            var textLayer = try PhotoLayoutLayers.imageLayer(image, name: EditorSession.layerName(for: resolvedMessage),
                                                             frame: CGRect(origin: frame.origin, size: CGSize(width: image.width, height: image.height)))
            textLayer.text = LayerText(style: style, image: image)
            layers.append(textLayer)
        }

        if let stickerID = valid.stickerAssetID, let stickerFrame = valid.stickerFrame,
           let stickerURL = stickerResolver(stickerID),
           let stickerImage = try? PhotoStickerCache.image(at: stickerURL, name: stickerID) {
            let bounds = resolve(stickerFrame)
            let side = min(bounds.width, bounds.height)
            let rect = CGRect(x: bounds.midX - side / 2, y: bounds.midY - side / 2, width: side, height: side)
            let displayName = PhotoSticker(rawValue: stickerID)?.layerName ?? "\(PhotoSticker.layerNamePrefix)\(stickerID)"
            layers.append(try PhotoLayoutLayers.imageLayer(stickerImage, name: displayName, frame: rect))
        }

        let tab: ProjectTab
        if tabs.count == 1, current.session.document == nil, !current.session.isModified {
            tab = current
        } else {
            tab = addTab(reuseEmpty: false)
        }
        tab.defaultName = valid.name
        let doc = CanvasDocument(id: UUID(), width: width, height: height, layers: layers)
        tab.session.loadGeneratedDocument(doc, activeLayerID: photoLayer.id, baselineOriginal: effectiveSource)
        if let effect = valid.effect {
            let preset = StudioEffectPreset(id: valid.id, name: valid.name, subtitle: valid.subtitle, target: .photo, photo: effect)
            _ = tab.session.applyPhotoEffectPreset(preset, lutResolver: lutResolver)
        }
        tab.session.selectTool(.move)
        tab.session.showsTransformControls = true
        return tab
    }

    private static func makePlaceholderPhoto(width: Int, height: Int) throws -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ProjectError.invalid
        }
        ctx.setFillColor(red: 0.87, green: 0.82, blue: 0.76, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.setStrokeColor(red: 0.65, green: 0.56, blue: 0.49, alpha: 0.55)
        ctx.setLineWidth(4)
        ctx.stroke(CGRect(x: 16, y: 16, width: max(1, width - 32), height: max(1, height - 32)))
        guard let image = ctx.makeImage() else { throw ProjectError.invalid }
        return image
    }
}
