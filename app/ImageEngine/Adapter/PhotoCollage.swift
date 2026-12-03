import CoreGraphics
import CoreImage
import Foundation
import TemplateKit

extension PhotoCollageMode {
    var displayName: String {
        switch self {
        case .grid: "九宫格"
        case .free: "自由排版"
        case .long: "竖向长图"
        case .horizontalLong: "横向长图"
        }
    }

    var accessibilityID: String { "collage-mode-\(rawValue)" }
}

nonisolated struct CollageBackgroundSwatch: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let rgb: UInt32

    static let presets: [CollageBackgroundSwatch] = [
        CollageBackgroundSwatch(id: "ivory", title: "暖米白", rgb: 0xf5_eee4),
        CollageBackgroundSwatch(id: "white", title: "纯白", rgb: 0xff_ffff),
        CollageBackgroundSwatch(id: "blush", title: "柔粉", rgb: 0xfc_e7ec),
        CollageBackgroundSwatch(id: "sky", title: "浅蓝", rgb: 0xe6_f0fa),
        CollageBackgroundSwatch(id: "charcoal", title: "炭黑", rgb: 0x1c_1c1e),
    ]
}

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
    /// Builds a non-destructive collage document where every photo slot consists of a native vector
    /// frame (`拼图画框 N`) paired with the full, uncropped source image clipped to it via
    /// `maskSourceID`. Users can drag/zoom any photo inside its slot or swap photos at any time.
    static func assemble(_ photos: [CollagePhotoItem], mode: PhotoCollageMode, gap: Int,
                         backgroundRGB: UInt32 = 0xf5_eee4,
                         documentID: UUID = UUID()) throws -> (document: CanvasDocument, selectedLayerID: UUID?) {
        let layout = try PhotoCollageLayout.make(mode: mode, photos: photos.map(\.geometry), gap: gap)
        let canvas = CGRect(x: 0, y: 0, width: layout.width, height: layout.height)
        let paper = try PhotoLayoutLayers.vectorRectLayer(backgroundRGB, name: "拼图底色", frame: canvas)

        var layers: [ImageLayer] = [paper]
        var firstPhotoID: UUID?
        for (index, pair) in zip(photos, layout.frames).enumerated() {
            let (photo, slot) = pair
            let frame = CGRect(x: slot.x, y: slot.y, width: slot.width, height: slot.height)
            let slotFrame = try PhotoLayoutLayers.vectorRectLayer(
                backgroundRGB, name: "拼图画框 \(index + 1)", frame: frame, cornerRadius: 4
            )
            let photoLayer = try PhotoLayoutLayers.framedPhotoLayer(
                photo.image, name: photo.name, frame: frame, maskSourceID: slotFrame.id
            )
            if firstPhotoID == nil { firstPhotoID = photoLayer.id }
            layers.append(slotFrame)
            layers.append(photoLayer)
        }
        let document = CanvasDocument(id: documentID, width: layout.width, height: layout.height, layers: layers)
        return (document, firstPhotoID)
    }
}

extension ProjectWorkspace {
    /// Generates a multi-photo collage in an isolated tab with a brand-new document ID so the
    /// currently open source photo tab is never overwritten.
    @discardableResult
    func openCollageProject(_ photos: [CollagePhotoItem], mode: PhotoCollageMode, gap: Int,
                            backgroundRGB: UInt32 = 0xf5_eee4) throws -> ProjectTab {
        let built = try PhotoCollage.assemble(photos, mode: mode, gap: gap,
                                              backgroundRGB: backgroundRGB, documentID: UUID())
        let tab: ProjectTab
        if tabs.count == 1, current.session.document == nil, !current.session.isModified {
            tab = current
        } else {
            tab = addTab(reuseEmpty: false)
        }
        tab.defaultName = "拼图 · \(mode.displayName)"
        tab.session.loadGeneratedDocument(built.document, activeLayerID: built.selectedLayerID,
                                          baselineOriginal: photos.first?.image)
        tab.session.selectTool(.move)
        tab.session.showsTransformControls = true
        return tab
    }
}
