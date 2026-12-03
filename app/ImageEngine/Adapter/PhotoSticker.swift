import AppKit
import CoreGraphics
import Foundation
import ImageIO

/// Built-in 12 original transparent RGBA PNG birthday stickers for F-11.
nonisolated enum PhotoSticker: String, CaseIterable, Identifiable, Codable, Equatable, Hashable, Sendable {
    case birthdayCake = "birthday-cake"
    case candleGlow = "candle-glow"
    case partyBalloons = "party-balloons"
    case giftBox = "gift-box"
    case goldenCrown = "golden-crown"
    case warmHeart = "warm-heart"
    case starSparkle = "star-sparkle"
    case partyHat = "party-hat"
    case cupcake = "cupcake"
    case confettiBurst = "confetti-burst"
    case flowerBlossom = "flower-blossom"
    case birthdayBadge = "birthday-badge"

    static let layerNamePrefix = "贴纸 · "

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .birthdayCake: "生日蛋糕"
        case .candleGlow: "许愿蜡烛"
        case .partyBalloons: "彩色气球"
        case .giftBox: "礼物盒"
        case .goldenCrown: "小皇冠"
        case .warmHeart: "暖心"
        case .starSparkle: "星光"
        case .partyHat: "派对帽"
        case .cupcake: "纸杯蛋糕"
        case .confettiBurst: "彩带礼花"
        case .flowerBlossom: "樱花朵"
        case .birthdayBadge: "祝福徽章"
        }
    }

    var layerName: String { "\(Self.layerNamePrefix)\(displayName)" }

    var accessibilityID: String { "photo-editor-sticker-\(rawValue)" }

    func bundledURL(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: rawValue, withExtension: "png", subdirectory: "Stickers")
    }

    static func isStickerLayerName(_ name: String) -> Bool {
        name.hasPrefix(layerNamePrefix)
    }

    static func matching(layerName: String) -> PhotoSticker? {
        guard layerName.hasPrefix(layerNamePrefix) else { return nil }
        let suffix = String(layerName.dropFirst(layerNamePrefix.count))
        return allCases.first { $0.displayName == suffix }
    }
}

nonisolated enum PhotoStickerError: Error, LocalizedError, Equatable, Sendable {
    case missingResource(String)
    case decodeFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingResource(let name): "无法找到内置贴纸资源（\(name)）。"
        case .decodeFailed(let name): "无法解码贴纸图像（\(name)）。"
        }
    }
}

/// Thread-safe in-memory cache of decoded RGBA sticker images for instant live preview.
nonisolated enum PhotoStickerCache {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var byURL: [URL: CGImage] = [:]

    static func image(for sticker: PhotoSticker, bundle: Bundle = .main) throws -> CGImage {
        guard let url = sticker.bundledURL(in: bundle) else {
            throw PhotoStickerError.missingResource("\(sticker.rawValue).png")
        }
        return try image(at: url, name: sticker.rawValue)
    }

    static func image(at url: URL, name: String) throws -> CGImage {
        let key = url.standardizedFileURL
        if let cached = lock.withLock({ byURL[key] }) {
            return cached
        }
        guard let source = CGImageSourceCreateWithURL(key as CFURL, nil),
              let decoded = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw PhotoStickerError.decodeFailed(name)
        }
        lock.withLock {
            byURL[key] = decoded
        }
        return decoded
    }
}

/// Five-position quick placement anchors for stickers inside the photo canvas.
nonisolated enum PhotoStickerAnchor: String, CaseIterable, Identifiable, Equatable, Hashable, Sendable {
    case topLeft = "top-left"
    case topRight = "top-right"
    case center = "center"
    case bottomLeft = "bottom-left"
    case bottomRight = "bottom-right"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .topLeft: "左上"
        case .topRight: "右上"
        case .center: "居中"
        case .bottomLeft: "左下"
        case .bottomRight: "右下"
        }
    }

    var accessibilityID: String { "photo-editor-sticker-anchor-\(rawValue)" }

    func origin(for size: CGSize, in canvasSize: CGSize) -> CGPoint {
        let marginX = max(10.0, min(canvasSize.width * 0.06, 40.0))
        let marginY = max(10.0, min(canvasSize.height * 0.06, 40.0))
        let x: CGFloat
        let y: CGFloat
        switch self {
        case .topLeft:
            x = marginX
            y = marginY
        case .topRight:
            x = max(0, canvasSize.width - size.width - marginX)
            y = marginY
        case .center:
            x = (canvasSize.width - size.width) / 2.0
            y = (canvasSize.height - size.height) / 2.0
        case .bottomLeft:
            x = marginX
            y = max(0, canvasSize.height - size.height - marginY)
        case .bottomRight:
            x = max(0, canvasSize.width - size.width - marginX)
            y = max(0, canvasSize.height - size.height - marginY)
        }
        return CGPoint(x: x.rounded(), y: y.rounded())
    }
}

/// Read-only summary of a sticker layer currently placed in the active photo document.
nonisolated struct PhotoStickerLayerSummary: Identifiable, Equatable, Hashable, Sendable {
    let id: UUID
    let name: String
    let sticker: PhotoSticker?
}

/// Configuration for placing or re-editing a birthday sticker layer on the photo canvas.
nonisolated struct PhotoStickerConfiguration: Codable, Equatable, Hashable, Sendable {
    static let scaleRange: ClosedRange<Double> = 0.15...1.0
    static let rotationRange: ClosedRange<Double> = -180...180
    static let opacityRange: ClosedRange<Double> = 0.2...1.0

    var sticker: PhotoSticker = .birthdayCake
    /// Fraction of the canvas shorter side (`0.15...1.0`).
    var scale: Double = 0.36
    /// Clockwise rotation in degrees (`-180...180`).
    var rotationDegrees: Double = 0
    /// Layer opacity (`0.2...1.0`).
    var opacity: Double = 1.0

    var scalePercentage: Int { Int((normalized.scale * 100).rounded()) }
    var rotationWholeDegrees: Int { Int(normalized.rotationDegrees.rounded()) }
    var opacityPercentage: Int { Int((normalized.opacity * 100).rounded()) }

    var normalized: Self {
        func clamp(_ value: Double, _ range: ClosedRange<Double>, _ fallback: Double) -> Double {
            value.isFinite ? min(range.upperBound, max(range.lowerBound, value)) : fallback
        }
        return Self(
            sticker: sticker,
            scale: clamp(scale, Self.scaleRange, 0.36),
            rotationDegrees: clamp(rotationDegrees, Self.rotationRange, 0),
            opacity: clamp(opacity, Self.opacityRange, 1.0)
        )
    }

    func resolvedSize(for canvasSize: CGSize) -> CGSize {
        let shortSide = max(32.0, Double(min(canvasSize.width, canvasSize.height)))
        let side = max(24.0, (shortSide * normalized.scale).rounded())
        return CGSize(width: side, height: side)
    }

    static func from(layerName: String, transform: LayerTransform, opacity: Double, canvasSize: CGSize) -> PhotoStickerConfiguration {
        let shortSide = max(32.0, Double(min(canvasSize.width, canvasSize.height)))
        let rawScale = Double(transform.size.width) / shortSide
        let sticker = PhotoSticker.matching(layerName: layerName) ?? .birthdayCake
        return PhotoStickerConfiguration(
            sticker: sticker,
            scale: rawScale,
            rotationDegrees: Double(transform.rotation),
            opacity: opacity
        ).normalized
    }
}

extension EditorSession {
    /// Inserts one of the 12 built-in original transparent RGBA PNG birthday stickers as a clean,
    /// standard native Compositor layer (`贴纸 · <名称>`) centered on the canvas, then selects it
    /// with the Move/Transform tool ready for direct drag, scale, and rotation.
    @discardableResult
    func insertSticker(_ sticker: PhotoSticker, bundle: Bundle = .main) -> UUID? {
        guard canEditLayers, let document, document.layers.count < 10_000 else { return nil }
        do {
            let image = try PhotoStickerCache.image(for: sticker, bundle: bundle)
            let thumbnail = try PixelInvert.thumbnail(of: image)
            let asset = ImportedImage(image: image, thumbnail: thumbnail, name: sticker.layerName)
            let shortSide = min(document.size.width, document.size.height)
            let targetSide = max(48, min(shortSide * 0.34, CGFloat(max(image.width, image.height))))
            let aspect = CGFloat(max(1, image.width)) / CGFloat(max(1, image.height))
            let size = aspect >= 1
                ? CGSize(width: targetSide.rounded(), height: max(24, (targetSide / aspect).rounded()))
                : CGSize(width: max(24, (targetSide * aspect).rounded()), height: targetSide.rounded())
            let origin = CGPoint(
                x: ((document.size.width - size.width) / 2).rounded(),
                y: ((document.size.height - size.height) / 2).rounded()
            )
            var layer = ImageLayer(asset: asset, origin: origin)
            layer.transform.size = size
            layer.parentID = activeLayer?.isGroup == true ? activeLayerID : activeLayer?.parentID
            let insertion = newLayerIndex(in: document.layers)
            var layers = document.layers
            layers.insert(layer, at: insertion)
            Self.adoptClipping(layer.id, in: &layers)
            finishOpacityEdit()
            commitTransform()
            beginEdit("添加贴纸 · \(sticker.displayName)")
            self.document?.layers = layers
            if let parent = layer.parentID { collapsedGroupIDs.remove(parent) }
            activeLayerID = layer.id
            isMaskSelected = false
            endEdit()
            selectTool(.move)
            showsTransformControls = true
            canvasFocusRequest += 1
            return layer.id
        } catch {
            brushError = error.localizedDescription
            return nil
        }
    }
}
