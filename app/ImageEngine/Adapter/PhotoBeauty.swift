import CoreGraphics
import CoreImage
import Foundation
import Vision

nonisolated struct PhotoBeautySettings: Equatable, Sendable {
    struct Face: Equatable, Sendable {
        let bounds: CGRect
        let protectedRegions: [CGRect]
    }

    var smoothing: Double = 0.3
    var brightening: Double = 0.15
    var faces: [Face] = []

    var normalized: Self {
        var result = self
        result.smoothing = smoothing.isFinite ? min(1, max(0, smoothing)) : 0
        result.brightening = brightening.isFinite ? min(1, max(0, brightening)) : 0
        return result
    }

    var isIdentity: Bool { faces.isEmpty || (smoothing == 0 && brightening == 0) }

    /// Keeps Vision geometry normalized so proxy and full-resolution renders use the same face coverage.
    static func detectFaces(in image: CGImage) throws -> [Face] {
        let request = VNDetectFaceLandmarksRequest()
        try VNImageRequestHandler(cgImage: image, orientation: .up).perform([request])
        return (request.results ?? []).compactMap { observation in
            let bounds = observation.boundingBox
            guard !bounds.isEmpty, let landmarks = observation.landmarks else { return nil }
            let regions = [landmarks.leftEye, landmarks.rightEye, landmarks.leftEyebrow,
                           landmarks.rightEyebrow, landmarks.outerLips]
            let protected = regions.compactMap { region -> CGRect? in
                guard let region else { return nil }
                let points = region.normalizedPoints
                guard let minX = points.map(\.x).min(), let minY = points.map(\.y).min(),
                      let maxX = points.map(\.x).max(), let maxY = points.map(\.y).max() else { return nil }
                return CGRect(x: bounds.minX + minX * bounds.width, y: bounds.minY + minY * bounds.height,
                              width: (maxX - minX) * bounds.width, height: (maxY - minY) * bounds.height)
                    .insetBy(dx: -bounds.width * 0.05, dy: -bounds.height * 0.05)
            }
            return Face(bounds: bounds, protectedRegions: protected)
        }
    }

    func applying(to source: CIImage) throws -> CIImage {
        let settings = normalized
        guard !settings.isIdentity else { return source }
        let extent = source.extent
        var corrected = source
        if settings.smoothing > 0 {
            corrected = corrected.clampedToExtent().applyingFilter("CINoiseReduction", parameters: [
                "inputNoiseLevel": 0.005 + settings.smoothing * 0.09,
                "inputSharpness": 0.55,
            ]).cropped(to: extent)
        }
        if settings.brightening > 0 {
            corrected = corrected.applyingFilter("CIExposureAdjust", parameters: ["inputEV": settings.brightening * 0.3])
        }
        // Keep the alpha of cutouts or erased pixels exactly where it was before retouching.
        let withOriginalAlpha = corrected.unpremultiplyingAlpha().settingAlphaOne(in: extent)
            .applyingFilter("CIBlendWithAlphaMask", parameters: [
                kCIInputBackgroundImageKey: CIImage.empty(), kCIInputMaskImageKey: source,
            ])
        return withOriginalAlpha.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: source, kCIInputMaskImageKey: try skinMask(for: extent),
        ]).cropped(to: extent)
    }

    private func skinMask(for extent: CGRect) throws -> CIImage {
        let factor = min(1, 768 / max(extent.width, extent.height))
        let width = max(1, Int((extent.width * factor).rounded()))
        let height = max(1, Int((extent.height * factor).rounded()))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { throw ExportError.render }
        context.setFillColor(gray: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let imageScale = CGAffineTransform(scaleX: CGFloat(width), y: CGFloat(height))
        context.setFillColor(gray: 1, alpha: 1)
        for face in faces {
            let oval = face.bounds.insetBy(dx: face.bounds.width * 0.08, dy: face.bounds.height * 0.06)
            context.fillEllipse(in: oval.applying(imageScale))
        }
        context.setFillColor(gray: 0, alpha: 1)
        for face in faces {
            for protected in face.protectedRegions { context.fillEllipse(in: protected.applying(imageScale)) }
        }
        guard let mask = context.makeImage() else { throw ExportError.render }
        return CIImage(cgImage: mask).applyingGaussianBlur(sigma: 1.5)
            .cropped(to: CGRect(x: 0, y: 0, width: width, height: height))
            .transformed(by: CGAffineTransform(scaleX: extent.width / CGFloat(width), y: extent.height / CGFloat(height)))
    }
}
