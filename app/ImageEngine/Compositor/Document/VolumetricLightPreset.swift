import CoreGraphics

nonisolated enum VolumetricLightPreset: String, CaseIterable, Sendable {
    case morning, backlit, sunset

    var displayName: String {
        switch self {
        case .morning: "柔和晨光"
        case .backlit: "逆光光束"
        case .sunset: "暖色夕照"
        }
    }

    func settings(center: CGPoint?) -> VolumetricLightSettings {
        switch self {
        case .morning:
            VolumetricLightSettings(center: center, color: AdjustmentColor(red: 1, green: 0.94, blue: 0.82),
                                    intensity: 24, length: 28, haze: 40, size: 30, shafts: 15, distance: 28)
        case .backlit:
            VolumetricLightSettings(center: center, color: AdjustmentColor(red: 0.91, green: 0.96, blue: 1),
                                    intensity: 58, length: 72, haze: 48, size: 21, shafts: 72, distance: 45, depthContrast: 20)
        case .sunset:
            VolumetricLightSettings(center: center, color: AdjustmentColor(red: 1, green: 0.72, blue: 0.45),
                                    intensity: 44, length: 54, haze: 52, size: 27, shafts: 36, distance: 32)
        }
    }
}
