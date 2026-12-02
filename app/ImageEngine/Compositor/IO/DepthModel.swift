import CoreGraphics
import CoreImage
import Foundation

/// Monocular depth estimate for lighting, in relative units with 1 nearest and 0 farthest.
nonisolated enum DepthModel {
    private static let cache = Cache()

    private final class Cache: @unchecked Sendable {
        let lock = NSLock()
        var entry: (image: CGImage, depth: DepthMap)?
    }

    static func depth(for image: CGImage) -> DepthMap? {
        if let cached = cache.lock.withLock({ cache.entry }), cached.image === image { return cached.depth }
        let scale = min(1, 512 / Double(max(image.width, image.height)))
        let width = max(1, Int((Double(image.width) * scale).rounded()))
        let height = max(1, Int((Double(image.height) * scale).rounded()))
        guard let guide = luminance(image, width: width, height: height) else { return nil }
        let foreground = VolumetricLighting.outline(image)
            .flatMap { luminance($0, width: width, height: height) }
        let depth = estimate(luminance: guide, foreground: foreground, width: width, height: height)
        cache.lock.withLock { cache.entry = (image, depth) }
        return depth
    }

    /// Add a smooth luminance and vertical perspective prior, then lift the foreground using the
    /// distance to its boundary. The guided pass aligns depth transitions with the original edges.
    static func estimate(luminance: [Float], foreground: [Float]?, width: Int, height: Int) -> DepthMap {
        let side = max(width, height)
        let reach = max(2, Float(side) * 0.12)
        let isSubject = foreground?.map { $0 > 0.5 }
        var distance = isSubject?.map { $0 ? reach : 0 }
        if var field = distance {
            for y in 0..<height {
                for x in 0..<width {
                    let i = y * width + x
                    if x > 0 { field[i] = min(field[i], field[i - 1] + 1) }
                    if y > 0 { field[i] = min(field[i], field[i - width] + 1) }
                }
            }
            for y in (0..<height).reversed() {
                for x in (0..<width).reversed() {
                    let i = y * width + x
                    if x + 1 < width { field[i] = min(field[i], field[i + 1] + 1) }
                    if y + 1 < height { field[i] = min(field[i], field[i + width] + 1) }
                }
            }
            distance = field
        }
        let flat = [Float](repeating: 0.5, count: luminance.count)
        let smooth = GuidedMatte.filter(mask: luminance, guide: flat, width: width, height: height,
                                        radius: max(2, side / 24), epsilon: 0.001)
        let provisional = luminance.indices.map { i -> Float in
            let nearGround = Float(i / width) / Float(max(1, height - 1))
            let background = 0.12 + 0.32 * nearGround + 0.16 * (1 - smooth[i])
            let coverage = foreground?[i] ?? 0
            let solid = (distance?[i] ?? 0) / reach
            return background * (1 - coverage) + coverage * (0.74 + 0.24 * solid)
        }
        let refined = GuidedMatte.filter(mask: provisional, guide: luminance, width: width, height: height,
                                         radius: max(1, side / 95), epsilon: 0.001)
        return DepthMap(values: refined.map { min(1, max(0, $0)) }, width: width, height: height)
    }

    private static func luminance(_ image: CGImage, width: Int, height: Int) -> [Float]? {
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = context.data else { return nil }
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        return (0..<(width * height)).map { index -> Float in
            let offset = index / width * context.bytesPerRow + index % width * 4
            return (0.2126 * Float(bytes[offset]) + 0.7152 * Float(bytes[offset + 1]) + 0.0722 * Float(bytes[offset + 2])) / 255
        }
    }

    /// `depth` as an image over `extent` (Core Image's coordinates), smoothly enlarged: 16-bit gray, read as it is
    /// (Core Image makes nothing of float pixels handed to it directly).
    static func image(_ depth: DepthMap, over extent: CGRect) -> CIImage {
        let levels = depth.values.map { UInt16(max(0, min(1, $0)) * 65535) }
        guard let provider = CGDataProvider(data: levels.withUnsafeBytes { Data($0) } as CFData),
              let gray = CGImage(width: depth.width, height: depth.height, bitsPerComponent: 16, bitsPerPixel: 16, bytesPerRow: depth.width * 2,
                                 space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder16Little.rawValue),
                                 provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
            return CIImage.black.cropped(to: extent)
        }
        return CIImage(cgImage: gray, options: [.colorSpace: NSNull()]).samplingLinear()
            .transformed(by: CGAffineTransform(translationX: extent.minX, y: extent.minY)
                .scaledBy(x: extent.width / CGFloat(depth.width), y: extent.height / CGFloat(depth.height)))
            .cropped(to: extent)
    }
}

/// A photo's depth from `DepthModel`: `width` × `height` values, rows top-down, 1 nearest and 0 farthest.
nonisolated struct DepthMap: Sendable {
    let values: [Float]
    let width: Int
    let height: Int

    /// The map with its depths spread out, `amount` of the way (0–1) to equalized, as Equalize spreads a photo's tones:
    /// each value moves toward its rank among them all, so depths the model bunched together (a distant city, everything
    /// past a near subject) come apart into steps, while their order stays the same.
    func equalized(_ amount: Float) -> DepthMap {
        guard amount > 0, values.count > 1 else { return self }
        let order = values.indices.sorted { values[$0] < values[$1] }
        var spread = values
        let last = Float(values.count - 1)
        var start = 0
        while start < order.count {
            var end = start + 1
            let value = values[order[start]]
            while end < order.count && values[order[end]] == value { end += 1 }
            let rank = Float(start + end - 1) / (2 * last)
            for position in start..<end { spread[order[position]] += (rank - value) * amount }
            start = end
        }
        return DepthMap(values: spread, width: width, height: height)
    }
}
