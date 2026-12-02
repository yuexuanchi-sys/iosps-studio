import Foundation

nonisolated enum RawScenePreset: String, CaseIterable, Sendable {
    case camera, portrait, landscape, lowLight

    var displayName: String {
        switch self {
        case .camera: "相机标准"
        case .portrait: "人像柔和"
        case .landscape: "风景通透"
        case .lowLight: "暗光提亮降噪"
        }
    }

    func develop(from asShot: RawDevelopSettings) -> RawDevelopSettings {
        var settings = asShot
        settings.reset()
        switch self {
        case .camera:
            break
        case .portrait:
            settings.exposure = 0.18
            settings.temperature = min(12000, settings.temperature + 280)
            settings.boost = 0.82
        case .landscape:
            settings.exposure = 0.08
            settings.temperature = max(2000, settings.temperature - 180)
            settings.lensCorrection = settings.supportsLensCorrection || settings.lensCorrection
            settings.highlightRecovery = settings.supportsHighlightRecovery || settings.highlightRecovery
        case .lowLight:
            settings.exposure = 0.7
            if settings.supportsNoiseReduction { settings.noiseReduction = max(settings.noiseReduction, 0.65) }
        }
        return settings
    }

    var grade: CameraRawSettings {
        var settings = CameraRawSettings()
        switch self {
        case .camera:
            break
        case .portrait:
            settings.temperature = 12
            settings.exposure = 0.20
            settings.texture = -14
            settings.highlights = -12
        case .landscape:
            settings.contrast = 14
            settings.vibrance = 21
            settings.dehaze = 12
            settings.highlights = -14
        case .lowLight:
            settings.exposure = 0.55
            settings.shadows = 26
            settings.detail.noiseLuminance = 40
            settings.detail.noiseColor = 28
        }
        return settings
    }
}
