import Foundation
import CoreGraphics

/// The rendered layer stays compatible with older readers. This record retains the matching unfiltered pixels.
nonisolated struct EditableRasterFilterSettings: Codable, Equatable, Sendable {
    enum Parameters: Codable, Equatable, Sendable {
        case cameraRaw(CameraRawSettings)
        case volumetricLight(VolumetricLightSettings)
        case portraitBeauty(PhotoBeautySettings)

        var kind: FilterKind {
            switch self {
            case .cameraRaw: .cameraRaw
            case .volumetricLight: .volumetricLight
            case .portraitBeauty: .portraitBeauty
            }
        }
    }

    let sourceFile: String
    let seed: UInt32
    let parameters: Parameters

    func isValid(layerID: UUID) -> Bool {
        let stem = "\(layerID.uuidString).filter-source."
        guard sourceFile == stem + "png" || sourceFile == stem + "exr" else { return false }
        switch parameters {
        case .cameraRaw(let value): return value.isValid && value == value.normalized
        case .volumetricLight(let value): return value == value.normalized
        case .portraitBeauty(let value): return value == value.normalized
        }
    }
}

nonisolated struct EditableRasterFilter: Equatable, Sendable {
    let settings: EditableRasterFilterSettings
    let source: ImportedImage

    func copied(to layerID: UUID) -> Self {
        let extensionName = source.isHDR ? "exr" : "png"
        let file = "\(layerID.uuidString).filter-source.\(extensionName)"
        return Self(settings: EditableRasterFilterSettings(sourceFile: file, seed: settings.seed, parameters: settings.parameters),
                    source: source)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.settings == rhs.settings && lhs.source.image === rhs.source.image
    }
}

extension FilterEdit {
    func editableRasterFilter(for layer: ImageLayer) -> EditableRasterFilter? {
        guard selection == nil, layer.gifAnimation == nil, !startedEmpty else { return nil }
        let value = renderSettings()
        let parameters: EditableRasterFilterSettings.Parameters
        switch kind {
        case .cameraRaw:
            parameters = .cameraRaw(value.cameraRaw)
        case .volumetricLight:
            var light = value.volumetric
            // Keep the position attached to the source pixels across layer transforms.
            light.center = light.center.map { $0.applying(mapping.inverted()) }
            parameters = .volumetricLight(light)
        case .portraitBeauty:
            parameters = .portraitBeauty(value.portraitBeauty.normalized)
        default:
            return nil
        }
        let extensionName = original.isHDR ? "exr" : "png"
        let filename = "\(layer.id.uuidString).filter-source.\(extensionName)"
        return EditableRasterFilter(settings: EditableRasterFilterSettings(sourceFile: filename, seed: seed, parameters: parameters),
                                    source: original)
    }
}
