import CoreGraphics
import Foundation
import UniformTypeIdentifiers

nonisolated enum PSDError: LocalizedError, Equatable {
    case truncated, unsupportedVersion, unsupportedColorMode, unsupportedDepth, unsupportedCompression
    var errorDescription: String? {
        switch self {
        case .truncated: "无法读取 Photoshop 文件。文件可能损坏或没有写完。"
        case .unsupportedVersion: "无法识别此 Photoshop 文件的版本。"
        case .unsupportedColorMode: "此 Photoshop 文件需要使用 RGB 或 CMYK 色彩模式。"
        case .unsupportedDepth: "可导入每通道 8 位或 16 位的 RGB，以及每通道 8 位的 CMYK Photoshop 文件。"
        case .unsupportedCompression: "此 Photoshop 文件的图层采用暂不支持的压缩方式。"
        }
    }
}

nonisolated struct PSDConversion: Identifiable, Equatable, Sendable {
    let id: UUID
    let layerName: String
    let message: String
    init(id: UUID = UUID(), layerName: String, message: String) {
        self.id = id
        self.layerName = layerName
        self.message = message
    }
}

nonisolated struct PSDDocument: @unchecked Sendable {
    var width: Int
    var height: Int
    var resolution: Double
    /// A CMYK file's profile, which its layers were converted to RGB through; nil for an RGB file.
    var cmykProfile: CMYKProfile?
    /// Bottom to top, including folders. Hidden section dividers are not stored.
    var layers: [PSDRecord]
}

nonisolated struct PSDRecord: @unchecked Sendable {
    var id: UUID
    var parentID: UUID?
    var name: String
    var isGroup = false
    var isVisible = true
    var opacity: Double = 1
    var blendKey = "norm"
    var clipping = false
    var croppedToCanvas = false
    var bounds = CGRect.zero
    var image: CGImage?
    var mask: CGImage?
    /// Where `mask` sits on the document, and the value everywhere outside it: Photoshop stores only the part of a
    /// mask that isn't that default.
    var maskBounds = CGRect.zero
    var maskDefault: UInt8 = 255
    var maskEnabled = true
    var maskLinked = true
    var adjustment: LayerAdjustment?
    var kind = PSDLayerKind.raster
    var shape: LayerShapeStyle?
    var shapeNotes: [String] = []
    /// Parsed Photoshop type, when the `TySh` block maps onto an editable text layer.
    var text: PSDText.Source?
    /// An artboard folder's rectangle on the canvas.
    var artboard: CGRect?
    var roundTripMetadata: PSDLayerMetadata?
    var omittedAdditionalBlocks = 0
}

extension PSDDocument {
    /// A file with artboards as one document per artboard, in the file's order (the bottom of Photoshop's Layers panel
    /// first, which is usually the first artboard made): each the artboard's size, with its layers moved
    /// so the artboard's corner is the canvas's and no artboard folder around them. Nil for a file without artboards.
    /// Layers outside every artboard belong to none, so none of the documents has them.
    nonisolated func artboards() -> [(name: String, document: PSDDocument)]? {
        let boards = layers.filter { $0.isGroup && $0.artboard != nil }
        guard !boards.isEmpty else { return nil }
        let ids = Set(boards.map(\.id))
        let parents = Dictionary(uniqueKeysWithValues: layers.map { ($0.id, $0.parentID) })
        func board(of id: UUID) -> UUID? {
            var next = parents[id] ?? nil
            while let parent = next {
                if ids.contains(parent) { return parent }
                next = parents[parent] ?? nil
            }
            return nil
        }
        return boards.compactMap { artboard in
            guard let rect = artboard.artboard?.integral else { return nil }
            let width = Int(rect.width), height = Int(rect.height)
            guard (1...DocumentLimits.maxSide).contains(width), (1...DocumentLimits.maxSide).contains(height),
                  width * height <= DocumentLimits.maxSurfacePixels else { return nil }
            let shift = CGAffineTransform(translationX: -rect.minX, y: -rect.minY)
            let inside = layers.filter { board(of: $0.id) == artboard.id }.map { record -> PSDRecord in
                var moved = record
                if moved.parentID == artboard.id { moved.parentID = nil }
                moved.bounds = moved.isGroup ? CGRect(x: 0, y: 0, width: width, height: height) : moved.bounds.applying(shift)
                moved.maskBounds = moved.maskBounds.applying(shift)
                if let anchor = moved.text?.documentAnchor { moved.text?.documentAnchor = anchor.applying(shift) }
                return moved
            }
            return (artboard.name, PSDDocument(width: width, height: height, resolution: resolution, cmykProfile: cmykProfile,
                                               layers: inside))
        }
    }
}

/// A Photoshop layer's color label is independent of its geometry, pixels, and layer IDs.
nonisolated struct PSDLayerMetadata: Codable, Equatable, Sendable {
    let colorLabel: Data

    init?(_ blocks: [String: Data]) {
        guard let label = blocks["lclr"], Self.validLabel(label) else { return nil }
        colorLabel = label
    }

    var isValid: Bool { Self.validLabel(colorLabel) }

    private static func validLabel(_ data: Data) -> Bool {
        data.count == 8 && data[data.startIndex] == 0 && data[data.startIndex + 1] <= 7
    }
}

nonisolated enum PSDLayerKind: Equatable, Sendable {
    case raster, group, adjustment, text, smartObject, effects, vector, other
}

extension LayerBlendMode {
    nonisolated static func fromPSD(_ key: String) -> LayerBlendMode? {
        switch key {
        case "norm": .normal
        case "mul ": .multiply
        case "scrn": .screen
        case "over": .overlay
        case "sLit": .softLight
        case "dark": .darken
        case "lite": .lighten
        case "diff": .difference
        case "div ": .colorDodge
        case "idiv": .colorBurn
        case "hue ": .hue
        case "sat ": .saturation
        case "colr": .color
        case "lum ": .luminosity
        case "lbrn": .linearBurn
        case "lddg": .linearDodge
        case "hLit": .hardLight
        case "vLit": .vividLight
        case "lLit": .linearLight
        case "pLit": .pinLight
        case "hMix": .hardMix
        case "smud": .exclusion
        case "fsub": .subtract
        case "fdiv": .divide
        // Dissolve, Darker Color and Lighter Color are deliberately absent: Compositor has no
        // equivalent, so they fall through to Normal and say so in the conversion report.
        default: nil
        }
    }
}

extension PSDRecord {
    nonisolated var blendMode: LayerBlendMode? { LayerBlendMode.fromPSD(blendKey) }
}
