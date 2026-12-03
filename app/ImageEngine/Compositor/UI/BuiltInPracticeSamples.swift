import AppKit
import CoreGraphics

/// Three self-contained offline practice projects generated purely with Core Graphics so users
/// can try one-click cutout & edge refining, object/blemish removal, and two-layer mask blending
/// immediately without hunting for sample files or touching their own photos.
enum BuiltInPracticeSample: String, CaseIterable, Identifiable {
    case cutout = "cutout"
    case retouch = "retouch"
    case blend = "blend"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cutout: "体验一键抠图与修边"
        case .retouch: "体验去路人杂物"
        case .blend: "体验双图蒙版融合"
        }
    }

    var shortTitle: String {
        switch self {
        case .cutout: "一键抠图示例"
        case .retouch: "去杂物示例"
        case .blend: "双图蒙版示例"
        }
    }

    var summary: String {
        switch self {
        case .cutout: "高对比主体示范：一键抠出主角、画笔修边并更换纯色或渐变底"
        case .retouch: "清爽海边风景示范：用污点修复画笔或仿制图章轻松抹除杂物"
        case .blend: "双层晴空与星夜示范：直接在蒙版上涂黑隐藏，柔和融出晚霞"
        }
    }

    var systemImage: String {
        switch self {
        case .cutout: "person.crop.rectangle"
        case .retouch: "bandage"
        case .blend: "circle.lefthalf.filled"
        }
    }

    var accessibilityIdentifier: String { "sample-\(rawValue)" }

    var guideTip: String {
        switch self {
        case .cutout:
            "示例引导：点顶部「抠图换底」→「一键抠图」，再用下方修边条的「涂白保留 / 涂黑擦除」修边，最后换一个纯色或渐变背景。"
        case .retouch:
            "示例引导：已为你切到「污点修复画笔」，直接涂抹画面右侧的小黑点杂物即可抹除；也可切到「仿制图章」先点画布取样再覆盖。"
        case .blend:
            "示例引导：已选中上层星夜蒙版与画笔，点顶部「涂黑隐藏」并在画布下半部分涂抹，即可把下层晚霞柔和透出来。"
        }
    }

    private static func makeAsset(name: String, image: CGImage) -> ImportedImage {
        let thumbnail = (try? PixelAdjust.thumbnail(of: image)) ?? image
        return ImportedImage(image: image, thumbnail: thumbnail, name: name)
    }

    @MainActor
    func buildDocument() -> (document: CanvasDocument, activeLayerID: UUID?, selectMask: Bool, initialTool: NavigationTool, baseline: CGImage?) {
        let size = CGSize(width: 800, height: 600)
        switch self {
        case .cutout:
            let image = Self.renderCutoutScene(size: size)
            let asset = Self.makeAsset(name: "主体照片", image: image)
            let layer = ImageLayer(asset: asset, origin: .zero)
            let document = CanvasDocument(width: Int(size.width), height: Int(size.height), layers: [layer])
            return (document, layer.id, false, .move, image)

        case .retouch:
            let image = Self.renderRetouchScene(size: size)
            let asset = Self.makeAsset(name: "海边风景", image: image)
            let layer = ImageLayer(asset: asset, origin: .zero)
            let document = CanvasDocument(width: Int(size.width), height: Int(size.height), layers: [layer])
            return (document, layer.id, false, .spotHealing, image)

        case .blend:
            let sunset = Self.renderSunsetBackdrop(size: size)
            let starry = Self.renderStarryOverlay(size: size)
            let baseLayer = ImageLayer(asset: Self.makeAsset(name: "晚霞底图", image: sunset), origin: .zero)
            var topLayer = ImageLayer(asset: Self.makeAsset(name: "星光前景", image: starry), origin: .zero)
            topLayer.mask = LayerMask.solid(revealing: true)
            let document = CanvasDocument(width: Int(size.width), height: Int(size.height), layers: [baseLayer, topLayer])
            return (document, topLayer.id, true, .brush, sunset)
        }
    }

    // MARK: - Procedural Core Graphics Scenes (100% Offline)

    private static func makeCanvas(size: CGSize, draw: (CGContext, CGRect) -> Void) -> CGImage {
        let width = Int(size.width), height = Int(size.height)
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let bounds = CGRect(origin: .zero, size: size)
        draw(context, bounds)
        return context.makeImage()!
    }

    private static func renderCutoutScene(size: CGSize) -> CGImage {
        makeCanvas(size: size) { ctx, rect in
            // Clean sky-blue studio backdrop so foreground subject stands out sharply.
            let colors = [CGColor(srgbRed: 0.72, green: 0.85, blue: 0.96, alpha: 1),
                          CGColor(srgbRed: 0.88, green: 0.94, blue: 0.99, alpha: 1)] as CFArray
            if let gradient = CGGradient(colorsSpace: ctx.colorSpace, colors: colors, locations: [0, 1]) {
                ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: 0), options: [])
            }
            // Soft tabletop shadow
            ctx.setFillColor(CGColor(srgbRed: 0.25, green: 0.35, blue: 0.48, alpha: 0.20))
            ctx.fillEllipse(in: CGRect(x: 245, y: 112, width: 310, height: 42))

            // Celebratory gift box / birthday cake hero subject in warm coral & cream.
            let plate = CGRect(x: 250, y: 132, width: 300, height: 34)
            ctx.setFillColor(CGColor(srgbRed: 0.97, green: 0.95, blue: 0.92, alpha: 1))
            ctx.fillEllipse(in: plate)

            let body = CGRect(x: 280, y: 152, width: 240, height: 185)
            ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.44, blue: 0.42, alpha: 1))
            let bodyPath = CGPath(roundedRect: body, cornerWidth: 22, cornerHeight: 22, transform: nil)
            ctx.addPath(bodyPath)
            ctx.fillPath()

            // Cream icing wave across the upper cake tier.
            ctx.setFillColor(CGColor(srgbRed: 0.99, green: 0.95, blue: 0.86, alpha: 1))
            ctx.fill(CGRect(x: 280, y: 278, width: 240, height: 59))
            for i in 0..<6 {
                ctx.fillEllipse(in: CGRect(x: 280 + CGFloat(i) * 40, y: 256, width: 42, height: 42))
            }

            // Three birthday candles with golden flames.
            let candlePositions: [CGFloat] = [345, 392, 439]
            for x in candlePositions {
                ctx.setFillColor(CGColor(srgbRed: 0.98, green: 0.78, blue: 0.28, alpha: 1))
                ctx.fill(CGRect(x: x, y: 336, width: 16, height: 74))
                ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.56, blue: 0.16, alpha: 1))
                ctx.fillEllipse(in: CGRect(x: x - 2, y: 416, width: 20, height: 34))
                ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.92, blue: 0.45, alpha: 1))
                ctx.fillEllipse(in: CGRect(x: x + 3, y: 421, width: 10, height: 18))
            }
        }
    }

    private static func renderRetouchScene(size: CGSize) -> CGImage {
        makeCanvas(size: size) { ctx, rect in
            // Warm sky gradient (upper half in CG bottom-up coordinates)
            let sky = [CGColor(srgbRed: 0.99, green: 0.80, blue: 0.62, alpha: 1),
                       CGColor(srgbRed: 0.48, green: 0.76, blue: 0.96, alpha: 1)] as CFArray
            if let gradient = CGGradient(colorsSpace: ctx.colorSpace, colors: sky, locations: [0, 1]) {
                ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 260), end: CGPoint(x: 0, y: rect.maxY), options: [])
            }
            // Calm ocean band
            let sea = [CGColor(srgbRed: 0.18, green: 0.52, blue: 0.74, alpha: 1),
                       CGColor(srgbRed: 0.34, green: 0.68, blue: 0.85, alpha: 1)] as CFArray
            if let gradient = CGGradient(colorsSpace: ctx.colorSpace, colors: sea, locations: [0, 1]) {
                ctx.saveGState()
                ctx.clip(to: CGRect(x: 0, y: 120, width: rect.width, height: 140))
                ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 120), end: CGPoint(x: 0, y: 260), options: [])
                ctx.restoreGState()
            }
            // Sandy shore
            ctx.setFillColor(CGColor(srgbRed: 0.92, green: 0.84, blue: 0.70, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: rect.width, height: 120))
            // Soft setting sun on left
            ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.95, blue: 0.76, alpha: 0.95))
            ctx.fillEllipse(in: CGRect(x: 130, y: 310, width: 110, height: 110))

            // Deliberate "distraction" spots on the right to practice spot healing & clone stamp.
            ctx.setFillColor(CGColor(srgbRed: 0.16, green: 0.17, blue: 0.20, alpha: 0.9))
            ctx.fillEllipse(in: CGRect(x: 560, y: 390, width: 22, height: 22))
            ctx.fillEllipse(in: CGRect(x: 635, y: 350, width: 18, height: 18))
            ctx.fill(CGRect(x: 595, y: 115, width: 10, height: 85))
        }
    }

    private static func renderSunsetBackdrop(size: CGSize) -> CGImage {
        makeCanvas(size: size) { ctx, rect in
            let colors = [CGColor(srgbRed: 0.96, green: 0.42, blue: 0.36, alpha: 1),
                          CGColor(srgbRed: 0.99, green: 0.74, blue: 0.42, alpha: 1),
                          CGColor(srgbRed: 0.56, green: 0.44, blue: 0.78, alpha: 1)] as CFArray
            if let gradient = CGGradient(colorsSpace: ctx.colorSpace, colors: colors, locations: [0, 0.52, 1]) {
                ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: rect.maxY), options: [])
            }
            ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.93, blue: 0.74, alpha: 0.85))
            ctx.fillEllipse(in: CGRect(x: 315, y: 170, width: 170, height: 170))
        }
    }

    private static func renderStarryOverlay(size: CGSize) -> CGImage {
        makeCanvas(size: size) { ctx, rect in
            let night = [CGColor(srgbRed: 0.08, green: 0.12, blue: 0.26, alpha: 1),
                         CGColor(srgbRed: 0.16, green: 0.22, blue: 0.44, alpha: 1)] as CFArray
            if let gradient = CGGradient(colorsSpace: ctx.colorSpace, colors: night, locations: [0, 1]) {
                ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: rect.maxY), options: [])
            }
            // Deterministic starry sparkles across the night sky
            for index in 0..<48 {
                let x = CGFloat((index * 137 + 41) % 760) + 20
                let y = CGFloat((index * 89 + 67) % 540) + 30
                let radius: CGFloat = index.isMultiple(of: 5) ? 4.5 : 2.2
                ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.96, blue: 0.82, alpha: index.isMultiple(of: 3) ? 0.95 : 0.65))
                ctx.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
            }
            // Warm crescent moon in upper-right
            ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.95, blue: 0.72, alpha: 0.95))
            ctx.fillEllipse(in: CGRect(x: 590, y: 420, width: 88, height: 88))
            ctx.setFillColor(CGColor(srgbRed: 0.13, green: 0.18, blue: 0.37, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: 616, y: 432, width: 80, height: 80))
        }
    }
}

extension ProjectWorkspace {
    /// Opens one of the built-in offline practice projects in an empty tab or a fresh tab so
    /// existing user photos are never overwritten.
    func openPracticeSample(_ sample: BuiltInPracticeSample) {
        guard canSwitch else { return }
        current.session.commitTransform()
        let tab: ProjectTab
        if current.session.document == nil, !current.session.isModified {
            tab = current
            tab.defaultName = sample.shortTitle
        } else {
            tab = addTab(reuseEmpty: false)
            tab.defaultName = sample.shortTitle
        }
        let built = sample.buildDocument()
        let session = tab.session
        session.loadGeneratedDocument(built.document, activeLayerID: built.activeLayerID,
                                      baselineOriginal: built.baseline)
        session.selectTool(built.initialTool)
        if built.selectMask, let id = built.activeLayerID {
            session.selectLayerTarget(id, mask: true)
            session.foregroundColor = .black
        }
        session.sampleGuideTip = sample.guideTip
        session.showsQuickGuide = false
        current.session.showsQuickGuide = false
    }
}
