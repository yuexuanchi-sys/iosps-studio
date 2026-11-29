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

    /// Builds the preview using native layers so text and stickers remain editable after saving.
    static func assemble(_ template: BirthdayPrintTemplate, source: CGImage, documentID: UUID,
                         heading: String, message: String, includesSticker: Bool) throws -> (document: CanvasDocument, photoID: UUID) {
        let width = template.kind.pixelWidth
        let height = template.kind.pixelHeight
        let canvas = CGSize(width: width, height: height)
        let frame = resolve(template.photo, in: canvas)
        let photo = try PhotoLayoutLayers.imageLayer(PhotoLayoutLayers.cover(source, in: frame.size),
                                                     name: String(localized: "模板照片"), frame: frame)
        let border = frame.insetBy(dx: -10, dy: -10)
        var layers = [
            try PhotoLayoutLayers.solidLayer(template.paperRGB, name: "IOSPS.PrintDecoration.paper", frame: CGRect(origin: .zero, size: canvas)),
            try PhotoLayoutLayers.solidLayer(template.accentRGB, name: "IOSPS.PrintDecoration.photo-border", frame: border),
            photo,
        ]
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
    static func isDecoration(_ name: String) -> Bool {
        name.hasPrefix("IOSPS.PrintDecoration.") || name.hasPrefix("IOSPS.CollageDecoration.")
    }

    static func components(_ rgb: UInt32) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
        (CGFloat((rgb >> 16) & 255) / 255, CGFloat((rgb >> 8) & 255) / 255, CGFloat(rgb & 255) / 255)
    }

    static func solidLayer(_ rgb: UInt32, name: String, frame: CGRect) throws -> ImageLayer {
        let color = components(rgb)
        let context = try BrushRaster.context(width: 1, height: 1, mask: false)
        context.setFillColor(red: color.red, green: color.green, blue: color.blue, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        guard let image = context.makeImage() else { throw ExportError.render }
        return try imageLayer(image, name: name, frame: frame)
    }

    static func cover(_ image: CGImage, in frame: CGSize) throws -> CGImage {
        let pixels = CGSize(width: image.width, height: image.height)
        let scale = max(frame.width / pixels.width, frame.height / pixels.height)
        let width = max(1, min(pixels.width, floor(frame.width / scale)))
        let height = max(1, min(pixels.height, floor(frame.height / scale)))
        let crop = CGRect(x: floor((pixels.width - width) / 2), y: floor((pixels.height - height) / 2), width: width, height: height)
        guard let result = image.cropping(to: crop) else { throw ExportError.render }
        return result
    }

    static func imageLayer(_ image: CGImage, name: String, frame: CGRect) throws -> ImageLayer {
        let asset = ImportedImage(image: image, thumbnail: try PixelAdjust.thumbnail(of: image), name: name)
        return ImageLayer(id: UUID(), asset: asset, name: name, isVisible: true,
                          transform: LayerTransform(origin: frame.origin, size: frame.size))
    }
}
