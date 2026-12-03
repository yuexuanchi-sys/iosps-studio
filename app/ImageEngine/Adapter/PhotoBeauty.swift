import CoreGraphics
import CoreImage
import Foundation
import Vision

nonisolated enum PhotoBeautyPreset: String, CaseIterable, Identifiable, Codable, Equatable, Sendable {
    case natural
    case fresh
    case soft

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .natural: "自然"
        case .fresh: "清透"
        case .soft: "柔和"
        }
    }

    var smoothing: Double {
        switch self {
        case .natural: 0.25
        case .fresh: 0.42
        case .soft: 0.65
        }
    }

    var brightening: Double {
        switch self {
        case .natural: 0.12
        case .fresh: 0.28
        case .soft: 0.22
        }
    }

    func matches(_ settings: PhotoBeautySettings) -> Bool {
        abs(settings.smoothing - smoothing) < 0.02 && abs(settings.brightening - brightening) < 0.02
    }
}

nonisolated struct PhotoBeautySettings: Codable, Equatable, Sendable {
    struct Face: Codable, Equatable, Sendable {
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

extension EditorSession {
    /// Launches offline Vision face detection and opens the non-destructive re-editable Portrait
    /// Beauty filter sheet. If no face is detected, reports a gentle Chinese notice without
    /// mutating the document or undo stack.
    @discardableResult
    func beginPortraitBeauty(initialPreset: PhotoBeautyPreset = .natural) async -> Bool {
        guard canEditLayers, let document else { return false }
        let targetLayer: ImageLayer
        if let active = activeLayer, !active.isGroup, active.adjustment == nil,
           active.asset != nil, active.liveText == nil, active.liveShape == nil,
           !PhotoSticker.isStickerLayerName(active.name) {
            targetLayer = active
        } else if let idx = PhotoBackground.baseIndex(in: document.layers) {
            targetLayer = document.layers[idx]
            selectLayerTarget(targetLayer.id, mask: false)
        } else {
            brushError = "当前工程没有可美颜的照片图层。请先打开一张人像照片。"
            return false
        }

        if let saved = targetLayer.editableFilter,
           case .portraitBeauty = saved.settings.parameters {
            beginFilter(.portraitBeauty)
            return filterEdit != nil
        }

        guard let sourceImage = targetLayer.asset?.image else { return false }
        isProjectBusy = true
        let detected: Result<[PhotoBeautySettings.Face], Error> = await Task.detached(priority: .userInitiated) {
            Result { try PhotoBeautySettings.detectFaces(in: sourceImage) }
        }.value
        isProjectBusy = false

        switch detected {
        case .failure:
            brushError = "无法分析当前照片中的人脸区域，请换一张人像照片重试。"
            return false
        case .success(let faces):
            guard !faces.isEmpty else {
                brushError = "当前照片未检测到清晰正脸，无法启用人像美颜。可使用「调色」或「滤镜」调整肤色与光线。"
                return false
            }
            var settings = filterSettings
            settings.portraitBeauty = PhotoBeautySettings(
                smoothing: initialPreset.smoothing,
                brightening: initialPreset.brightening,
                faces: faces
            )
            beginFilter(.portraitBeauty, initialSettings: settings)
            return filterEdit != nil
        }
    }
}
