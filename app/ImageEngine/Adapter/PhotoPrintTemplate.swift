import AppKit
import CoreGraphics
import CoreImage
import Foundation
import TemplateKit

@MainActor enum PhotoPrintTemplate {
    static func load(bundle: Bundle = .main) throws -> [BirthdayPrintTemplate] {
        guard let url = bundle.url(forResource: "birthday-print-templates", withExtension: "json", subdirectory: "PrintTemplates") else {
            throw ProjectError.invalid
        }
        let templates = try BirthdayPrintTemplateCatalog.decode(Data(contentsOf: url))
        guard templates.allSatisfy({ PhotoSticker(rawValue: $0.stickerID) != nil }) else { throw ProjectError.invalid }
        return templates
    }

    /// Builds an editable, non-destructive birthday template document using native Compositor
    /// vector rectangle shapes (`相纸底色`, `相框装饰`, `照片画框`), a full uncropped photo clipped
    /// to `照片画框` via `maskSourceID` (so the user can freely pan/zoom inside the frame),
    /// editable Chinese live text layers, and an optional native sticker layer.
    static func assemble(_ template: BirthdayPrintTemplate, source: CGImage, documentID: UUID = UUID(),
                         heading: String, message: String, includesSticker: Bool) throws -> (document: CanvasDocument, photoID: UUID) {
        let width = template.kind.pixelWidth
        let height = template.kind.pixelHeight
        let canvas = CGSize(width: width, height: height)
        let frame = resolve(template.photo, in: canvas)
        let border = frame.insetBy(dx: -10, dy: -10)

        let paper = try PhotoLayoutLayers.vectorRectLayer(template.paperRGB, name: "相纸底色",
                                                          frame: CGRect(origin: .zero, size: canvas))
        let accent = try PhotoLayoutLayers.vectorRectLayer(template.accentRGB, name: "相框装饰",
                                                           frame: border, cornerRadius: 8)
        let photoFrame = try PhotoLayoutLayers.vectorRectLayer(template.paperRGB, name: "照片画框",
                                                               frame: frame, cornerRadius: 4)
        let photo = try PhotoLayoutLayers.framedPhotoLayer(source, name: "模板照片",
                                                           frame: frame, maskSourceID: photoFrame.id)

        var layers: [ImageLayer] = [paper, accent, photoFrame, photo]
        if let title = try textLayer(heading, rgb: template.inkRGB, frame: resolve(template.heading, in: canvas), isHeading: true) {
            layers.append(title)
        }
        if let note = try textLayer(message, rgb: template.inkRGB, frame: resolve(template.message, in: canvas), isHeading: false) {
            layers.append(note)
        }
        if includesSticker, let sticker = PhotoSticker(rawValue: template.stickerID) {
            let image = try PhotoStickerCache.image(for: sticker)
            let bounds = resolve(template.sticker, in: canvas)
            let side = min(bounds.width, bounds.height)
            let rect = CGRect(x: bounds.midX - side / 2, y: bounds.midY - side / 2, width: side, height: side)
            layers.append(try PhotoLayoutLayers.imageLayer(image, name: sticker.layerName, frame: rect))
        }
        return (CanvasDocument(id: documentID, width: width, height: height, layers: layers), photo.id)
    }

    private static func resolve(_ frame: BirthdayPrintFrame, in canvas: CGSize) -> CGRect {
        CGRect(x: frame.x * canvas.width, y: frame.y * canvas.height,
               width: frame.width * canvas.width, height: frame.height * canvas.height)
    }

    private static func textLayer(_ content: String, rgb: UInt32, frame: CGRect, isHeading: Bool) throws -> ImageLayer? {
        let clean = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let color = PhotoLayoutLayers.components(rgb)
        var configuration = PhotoTextConfiguration()
        configuration.content = clean
        configuration.font = isHeading ? .pingFangSemibold : .pingFangRegular
        configuration.fontSize = min(isHeading ? frame.height * 0.56 : frame.height * 0.30,
                                     (frame.width - 2 * LayerTextStyle.padding) / CGFloat(isHeading ? max(1, clean.count) : 11))
        configuration.red = Double(color.red)
        configuration.green = Double(color.green)
        configuration.blue = Double(color.blue)
        var style = configuration.makeLayerTextStyle()
        style.boxSize = frame.size
        let image = try EditorSession.textImage(style)
        var layer = try PhotoLayoutLayers.imageLayer(image, name: EditorSession.layerName(for: clean),
                                                     frame: CGRect(origin: frame.origin, size: CGSize(width: image.width, height: image.height)))
        layer.text = LayerText(style: style, image: image)
        return layer
    }
}

@MainActor enum PhotoLayoutLayers {
    private static let cleanDecorationNames: Set<String> = ["相纸底色", "相框装饰", "拼图底色", "照片画框"]

    static func isDecoration(_ name: String) -> Bool {
        name.hasPrefix("IOSPS.PrintDecoration.")
            || name.hasPrefix("IOSPS.CollageDecoration.")
            || cleanDecorationNames.contains(name)
            || name.hasPrefix("拼图画框")
    }

    static func components(_ rgb: UInt32) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
        (CGFloat((rgb >> 16) & 255) / 255, CGFloat((rgb >> 8) & 255) / 255, CGFloat(rgb & 255) / 255)
    }

    /// Creates a native editable Compositor vector rectangle layer (zero 1×1 bitmap hacks).
    static func vectorRectLayer(_ rgb: UInt32, name: String, frame: CGRect, cornerRadius: CGFloat = 0) throws -> ImageLayer {
        let color = components(rgb)
        let style = LayerShapeStyle(kind: .rectangle, red: color.red, green: color.green, blue: color.blue, cornerRadius: cornerRadius)
        let pixelSize = CGSize(width: max(1, frame.width.rounded()), height: max(1, frame.height.rounded()))
        let image = try EditorSession.shapeImage(style, size: pixelSize)
        let thumbnail = try PixelInvert.thumbnail(of: image)
        let asset = ImportedImage(image: image, thumbnail: thumbnail, name: name)
        var layer = ImageLayer(id: UUID(), asset: asset, name: name, isVisible: true,
                               transform: LayerTransform(origin: frame.origin, size: frame.size))
        layer.shape = LayerShape(style: style, image: image)
        return layer
    }

    /// Places the complete, uncropped `source` image cover-fitted over `frame` and clips it to the
    /// underlying vector frame layer via Compositor's native `maskSourceID`, enabling lossless
    /// pan/zoom re-framing inside the slot at any time.
    static func framedPhotoLayer(_ source: CGImage, name: String, frame: CGRect, maskSourceID: UUID) throws -> ImageLayer {
        let pixels = CGSize(width: max(1, source.width), height: max(1, source.height))
        let scale = max(frame.width / pixels.width, frame.height / pixels.height)
        let placedSize = CGSize(width: pixels.width * scale, height: pixels.height * scale)
        let placedOrigin = CGPoint(x: frame.midX - placedSize.width / 2, y: frame.midY - placedSize.height / 2)
        let asset = ImportedImage(image: source, thumbnail: try PixelAdjust.thumbnail(of: source), name: name)
        var layer = ImageLayer(id: UUID(), asset: asset, name: name, isVisible: true,
                               transform: LayerTransform(origin: placedOrigin, size: placedSize))
        layer.maskSourceID = maskSourceID
        return layer
    }

    static func imageLayer(_ image: CGImage, name: String, frame: CGRect) throws -> ImageLayer {
        let asset = ImportedImage(image: image, thumbnail: try PixelAdjust.thumbnail(of: image), name: name)
        return ImageLayer(id: UUID(), asset: asset, name: name, isVisible: true,
                          transform: LayerTransform(origin: frame.origin, size: frame.size))
    }
}

extension ProjectWorkspace {
    /// Generates a birthday template card/poster in an isolated tab with a brand-new document ID,
    /// leaving the currently open source photo tab completely untouched.
    @discardableResult
    func openTemplateProject(_ template: BirthdayPrintTemplate, source: CGImage,
                             heading: String, message: String, includesSticker: Bool) throws -> ProjectTab {
        let built = try PhotoPrintTemplate.assemble(
            template, source: source, documentID: UUID(),
            heading: heading, message: message, includesSticker: includesSticker
        )
        let tab: ProjectTab
        if tabs.count == 1, current.session.document == nil, !current.session.isModified {
            tab = current
        } else {
            tab = addTab(reuseEmpty: false)
        }
        tab.defaultName = template.title
        tab.session.loadGeneratedDocument(built.document, activeLayerID: built.photoID, baselineOriginal: source)
        tab.session.selectTool(.move)
        tab.session.showsTransformControls = true
        return tab
    }
}

extension EditorSession {
    /// True when the active layer is a framed template/collage photo clipped to a slot shape layer.
    var canReplaceFramedPhoto: Bool {
        guard canEditLayers, let layer = activeLayer, let frameID = layer.maskSourceID,
              !layer.isGroup, layer.liveText == nil, layer.liveShape == nil,
              document?.layers.contains(where: { $0.id == frameID }) == true else { return false }
        return true
    }

    /// Replaces the photo inside a template or collage slot non-destructively, keeping its clipping
    /// frame (`maskSourceID`) and re-fitting cover over the slot bounds in a single undoable step.
    @discardableResult
    func replaceActiveFramedPhoto(with url: URL) async -> Bool {
        guard canReplaceFramedPhoto, let document, let activeID = activeLayerID,
              let layerIndex = document.layers.firstIndex(where: { $0.id == activeID }),
              let frameID = document.layers[layerIndex].maskSourceID,
              let frameLayer = document.layers.first(where: { $0.id == frameID }) else { return false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let decoded = try await ImageImporter.shared.decode(url, flattenedPhotoshop: true)
            let frameRect = CGRect(origin: frameLayer.transform.origin, size: frameLayer.transform.size)
            let pixels = CGSize(width: max(1, decoded.image.width), height: max(1, decoded.image.height))
            let scale = max(frameRect.width / pixels.width, frameRect.height / pixels.height)
            let placedSize = CGSize(width: pixels.width * scale, height: pixels.height * scale)
            let placedOrigin = CGPoint(x: frameRect.midX - placedSize.width / 2, y: frameRect.midY - placedSize.height / 2)
            let transform = LayerTransform(origin: placedOrigin, size: placedSize)
            guard transform.isValid,
                  let liveIndex = self.document?.layers.firstIndex(where: { $0.id == activeID }) else { return false }
            finishOpacityEdit()
            commitTransform()
            beginEdit("更换槽位照片")
            self.document?.layers[liveIndex].asset = decoded
            self.document?.layers[liveIndex].transform = transform
            self.document?.layers[liveIndex].name = decoded.name
            endEdit()
            brushRevision += 1
            return true
        } catch {
            brushError = "无法更换槽位照片：\(error.localizedDescription)"
            return false
        }
    }
}
