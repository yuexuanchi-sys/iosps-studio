import CoreGraphics
import CoreImage
import Foundation
import TemplateKit

struct CollagePhotoItem: Identifiable {
    let id = UUID()
    let name: String
    let image: CGImage
    var horizontal: Double = 0
    var vertical: Double = 0

    var geometry: PhotoCollageInput {
        PhotoCollageInput(width: image.width, height: image.height, horizontal: horizontal, vertical: vertical)
    }
}

@MainActor enum PhotoCollage {
    static func assemble(_ photos: [CollagePhotoItem], mode: PhotoCollageMode, gap: Int,
                         documentID: UUID) throws -> (document: CanvasDocument, selectedLayerID: UUID?) {
        let layout = try PhotoCollageLayout.make(mode: mode, photos: photos.map(\.geometry), gap: gap)
        let canvas = CGRect(x: 0, y: 0, width: layout.width, height: layout.height)
        let paper = try PhotoLayoutLayers.solidLayer(0xf5_eee4, name: "IOSPS.CollageDecoration.paper", frame: canvas)
        let images = try zip(photos, layout.frames).map { photo, slot in
            let frame = CGRect(x: slot.x, y: slot.y, width: slot.width, height: slot.height)
            return try PhotoLayoutLayers.imageLayer(PhotoLayoutLayers.cover(photo.image, in: frame.size), name: photo.name, frame: frame)
        }
        let document = CanvasDocument(id: documentID, width: layout.width, height: layout.height, layers: [paper] + images)
        return (document, images.first?.id)
    }
}
