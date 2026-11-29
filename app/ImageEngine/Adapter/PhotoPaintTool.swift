import CoreGraphics
import Foundation

/// Interactive canvas painting modes for F-12 (Doodle brush & Mosaic brush).
nonisolated enum PhotoPaintMode: String, CaseIterable, Identifiable, Codable, Equatable, Hashable, Sendable {
    case doodle
    case mosaic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .doodle: "涂鸦画笔"
        case .mosaic: "马赛克"
        }
    }

    var accessibilityID: String { "photo-editor-paint-mode-\(rawValue)" }
}

/// Configuration for F-12 doodle brush and pixelate mosaic brush.
nonisolated struct PhotoPaintConfiguration: Codable, Equatable, Hashable, Sendable {
    static let brushSizeRange: ClosedRange<Double> = 4...120
    static let opacityRange: ClosedRange<Double> = 0.2...1.0
    static let hardnessRange: ClosedRange<Double> = 0.1...1.0
    static let mosaicBlockRange: ClosedRange<Double> = 6...48

    var mode: PhotoPaintMode = .doodle
    var brushSize: Double = 24
    var opacity: Double = 1.0
    var hardness: Double = 0.85
    /// Default warm rose ink from `PhotoTextSwatch.palette`.
    var red: Double = 0.86
    var green: Double = 0.24
    var blue: Double = 0.30
    var mosaicBlockSize: Double = 16

    var brushSizePixels: Int { Int(normalized.brushSize.rounded()) }
    var opacityPercentage: Int { Int((normalized.opacity * 100).rounded()) }
    var hardnessPercentage: Int { Int((normalized.hardness * 100).rounded()) }
    var mosaicBlockPixels: Int { Int(normalized.mosaicBlockSize.rounded()) }

    var normalized: Self {
        func clamp(_ value: Double, _ range: ClosedRange<Double>, _ fallback: Double) -> Double {
            value.isFinite ? min(range.upperBound, max(range.lowerBound, value)) : fallback
        }
        return Self(
            mode: mode,
            brushSize: clamp(brushSize, Self.brushSizeRange, 24),
            opacity: clamp(opacity, Self.opacityRange, 1.0),
            hardness: clamp(hardness, Self.hardnessRange, 0.85),
            red: clamp(red, 0...1, 0.86),
            green: clamp(green, 0...1, 0.24),
            blue: clamp(blue, 0...1, 0.30),
            mosaicBlockSize: clamp(mosaicBlockSize, Self.mosaicBlockRange, 16)
        )
    }

    func makeBrushSettings() -> BrushSettings {
        let s = normalized
        var settings = BrushSettings()
        settings.diameter = CGFloat(s.brushSize)
        settings.hardness = CGFloat(s.mode == .mosaic ? 0.9 : s.hardness)
        settings.opacity = CGFloat(s.mode == .mosaic ? 1.0 : s.opacity)
        settings.red = CGFloat(s.red)
        settings.green = CGFloat(s.green)
        settings.blue = CGFloat(s.blue)
        settings.mosaicBlockSize = s.mode == .mosaic ? CGFloat(s.mosaicBlockSize) : 0
        settings.erasing = false
        settings.healing = false
        settings.antialiased = true
        return settings
    }
}
