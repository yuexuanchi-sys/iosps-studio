import CoreGraphics
import CoreImage
import Foundation

nonisolated enum PhotoBackgroundChoice: String, CaseIterable, Equatable, Identifiable, Sendable {
    case transparent, ivory, rose, sky, photo

    var id: String { rawValue }

    var title: String {
        switch self {
        case .transparent: String(localized: "透明")
        case .ivory: String(localized: "暖白")
        case .rose: String(localized: "浅粉")
        case .sky: String(localized: "浅蓝")
        case .photo: String(localized: "照片背景")
        }
    }

    var color: CGColor? {
        switch self {
        case .ivory: CGColor(srgbRed: 0.98, green: 0.95, blue: 0.89, alpha: 1)
        case .rose: CGColor(srgbRed: 0.98, green: 0.83, blue: 0.87, alpha: 1)
        case .sky: CGColor(srgbRed: 0.77, green: 0.87, blue: 0.98, alpha: 1)
        case .transparent, .photo: nil
        }
    }
}

@MainActor enum PhotoBackground {
    private static let prefix = "IOSPS.Background."

    static func choice(for layer: ImageLayer) -> PhotoBackgroundChoice? {
        guard layer.name.hasPrefix(prefix) else { return nil }
        return PhotoBackgroundChoice(rawValue: String(layer.name.dropFirst(prefix.count)))
    }

    static func baseIndex(in layers: [ImageLayer]) -> Int? {
        layers.firstIndex { layer in
            layer.asset != nil && layer.liveText == nil && !PhotoSticker.isStickerLayerName(layer.name)
                && choice(for: layer) == nil && !PhotoPrintTemplate.isDecoration(layer.name)
        }
    }

    /// Produces a solid one-pixel image with the same transform and storage path as a photo backdrop.
    static func solidLayer(for choice: PhotoBackgroundChoice, canvas: CGSize, id: UUID) throws -> ImageLayer {
        guard let color = choice.color else { throw ExportError.render }
        let context = try BrushRaster.context(width: 1, height: 1, mask: false)
        context.setFillColor(color)
        context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        guard let image = context.makeImage() else { throw ExportError.render }
        let asset = ImportedImage(image: image, thumbnail: image, name: choice.title)
        return ImageLayer(id: id, asset: asset, name: prefix + choice.rawValue, isVisible: true,
                          transform: LayerTransform(origin: .zero, size: canvas))
    }

    /// Centers the photo and covers the canvas while keeping its original aspect ratio.
    static func photoLayer(asset: ImportedImage, canvas: CGSize, id: UUID) throws -> ImageLayer {
        let imageSize = CGSize(width: asset.image.width, height: asset.image.height)
        let scale = max(canvas.width / imageSize.width, canvas.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let origin = CGPoint(x: (canvas.width - size.width) / 2, y: (canvas.height - size.height) / 2)
        let transform = LayerTransform(origin: origin, size: size)
        guard transform.isValid else { throw ImageImportError.tooLarge }
        return ImageLayer(id: id, asset: asset, name: prefix + PhotoBackgroundChoice.photo.rawValue,
                          isVisible: true, transform: transform)
    }
}
