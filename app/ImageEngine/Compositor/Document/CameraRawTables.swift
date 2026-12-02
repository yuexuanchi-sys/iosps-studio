import CoreGraphics
import Foundation

/// Deterministic sRGB lookup tables built from local tone and white-balance equations.
nonisolated enum CameraRawTables {
    static let size = 17
    static let grid = 33

    struct Brightness: Sendable {
        var brightest = 128.0, luminance = 128.0, logBrightest = 128.0
    }

    static func brightness(of image: CGImage) -> Brightness {
        guard let context = try? BrushRaster.context(width: image.width, height: image.height, mask: false),
              let data = context.data else { return Brightness() }
        BrushRaster.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height), mask: false, context: context)
        return brightness(data.assumingMemoryBound(to: UInt8.self), width: image.width, height: image.height, stride: context.bytesPerRow)
    }

    static func brightness(_ pixels: UnsafePointer<UInt8>, width: Int, height: Int, stride: Int) -> Brightness {
        var out = [0.0, 0.0, 0.0]
        camera_raw_statistics(pixels, width, height, stride, &out)
        return Brightness(brightest: out[0] * 255, luminance: out[1] * 255, logBrightest: out[2] * 255)
    }

    private static func linear(_ value: Double) -> Double {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    private static func encoded(_ value: Double) -> Double {
        value <= 0.0031308 ? 12.92 * value : 1.055 * pow(value, 1 / 2.4) - 0.055
    }

    private static func clamped(_ value: Double) -> Double { min(1, max(0, value)) }

    private static func gains(temperature: Double, tint: Double) -> SIMD3<Double> {
        SIMD3(exp2(temperature / 100 * 0.65 + tint / 100 * 0.12),
              exp2(-tint / 100 * 0.35),
              exp2(-temperature / 100 * 0.65 + tint / 100 * 0.12))
    }

    static func compose(_ settings: CameraRawSettings, brightness: Brightness) -> [Float]? {
        guard settings.adjustsLight || settings.adjustsColor else { return nil }
        let exposure = exp2(settings.exposure)
        let balance = gains(temperature: settings.temperature, tint: settings.tint) * exposure
        let contrast = settings.contrast / 100 * 0.65
        let pivot = min(0.66, max(0.25, brightness.brightest / 255 * 0.8))
        let highlightFloor = min(0.66, max(0.32, brightness.logBrightest / 255))
        let shadowCeiling = min(0.67, max(0.37, 0.70 - brightness.luminance / 255 * 0.30))
        let highlightAmount = settings.highlights / 100 * 0.30
        let shadowAmount = settings.shadows / 100 * 0.42
        let white = settings.whites / 100 * 0.24
        let black = settings.blacks / 100 * 0.22
        let saturation = settings.saturation / 100
        let vibrance = settings.vibrance / 100
        let ramp = (0..<grid).map { linear(Double($0) / Double(grid - 1)) }

        func tone(_ value: Double) -> Double {
            let contrasting = value + contrast * (value - pivot) * 4 * value * (1 - value)
            let high = clamped((contrasting - highlightFloor) / (1 - highlightFloor))
            let low = clamped(1 - contrasting / shadowCeiling)
            return clamped(contrasting + highlightAmount * high * high
                + shadowAmount * low * low * min(1, contrasting * 8)
                + white * pow(value, 3) + black * pow(1 - value, 3))
        }

        let red = ramp.map { tone(clamped(encoded($0 * balance.x))) }
        let green = ramp.map { tone(clamped(encoded($0 * balance.y))) }
        let blue = ramp.map { tone(clamped(encoded($0 * balance.z))) }
        var result = [Float]()
        result.reserveCapacity(grid * grid * grid * 3)
        for r in red {
            for g in green {
                for b in blue {
                    let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
                    let chroma = max(r, g, b) - min(r, g, b)
                    let factor = max(0, 1 + saturation + vibrance * (1 - chroma))
                    result.append(Float(clamped(luma + (r - luma) * factor)))
                    result.append(Float(clamped(luma + (g - luma) * factor)))
                    result.append(Float(clamped(luma + (b - luma) * factor)))
                }
            }
        }
        return result
    }

    /// Analytically solve the two channel-ratio equations of the white-balance transform.
    static func neutralize(red: Double, green: Double, blue: Double) -> (temperature: Double, tint: Double)? {
        guard [red, green, blue].allSatisfy({ $0.isFinite && $0 > 0.0001 }) else { return nil }
        let r = log2(linear(red)), g = log2(linear(green)), b = log2(linear(blue))
        let temperature = (b - r) / 1.30 * 100
        let tint = (g - (r + b) / 2) / 0.47 * 100
        return (min(100, max(-100, temperature)), min(100, max(-100, tint)))
    }

    private nonisolated final class ExposureTables: @unchecked Sendable {
        let bytes: UnsafeMutablePointer<UInt8>

        init() {
            let side = CameraRawTables.size
            bytes = .allocate(capacity: 21 * side * side * side * 3)
            var index = 0
            for step in -10...10 {
                let factor = exp2(Double(step) / 2)
                let levels = (0..<side).map { level in
                    let value = Double(level) / Double(side - 1)
                    let output = CameraRawTables.clamped(CameraRawTables.encoded(CameraRawTables.linear(value) * factor))
                    return UInt8((output * 255).rounded())
                }
                for r in levels {
                    for g in levels {
                        for b in levels {
                            (bytes + index).initialize(to: r)
                            (bytes + index + 1).initialize(to: g)
                            (bytes + index + 2).initialize(to: b)
                            index += 3
                        }
                    }
                }
            }
        }

        deinit { bytes.deallocate() }
    }

    private static let exposure = ExposureTables()
    static var exposureTables: UnsafePointer<UInt8> { UnsafePointer(exposure.bytes) }
}
