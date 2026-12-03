import CoreGraphics
import Foundation

nonisolated enum PhotoOutputColor: String, CaseIterable, Codable, Sendable {
    case sRGB
    case displayP3
    case grayscale

    var title: String {
        switch self {
        case .sRGB: "sRGB"
        case .displayP3: "Display P3"
        case .grayscale: "灰度"
        }
    }

    var scenario: String {
        switch self {
        case .sRGB: "日常屏幕浏览 · sRGB"
        case .displayP3: "苹果广色域 · Display P3"
        case .grayscale: "黑白照片和灰度印刷"
        }
    }

    var rgbSpace: CGColorSpace {
        CGColorSpace(name: self == .displayP3 ? CGColorSpace.displayP3 : CGColorSpace.sRGB)!
    }
}

nonisolated enum PhotoColor {
    static func compatibleRGB(_ space: CGColorSpace?) -> CGColorSpace {
        guard let space, space.model == .rgb, space.supportsOutput, space != DeepLayer.hdrSpace else {
            return PhotoOutputColor.sRGB.rgbSpace
        }
        return space
    }

    static func grayscale(_ image: CGImage, over matte: CGColor) throws -> CGImage {
        let width = image.width, height = image.height
        let bits = image.bitsPerComponent > 8 ? 16 : 8
        guard let space = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: bits,
                  bytesPerRow: width * (bits / 8), space: space,
                  bitmapInfo: CGImageAlphaInfo.none.rawValue | (bits == 16 ? CGBitmapInfo.byteOrder16Little.rawValue : 0)) else {
            throw ExportError.render
        }
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        context.setFillColor(matte)
        context.fill(bounds)
        context.setRenderingIntent(.relativeColorimetric)
        context.draw(image, in: bounds)
        guard let grayscale = context.makeImage() else { throw ExportError.render }
        return grayscale
    }
}

extension EditorSession {
    var outputColor: PhotoOutputColor { document?.outputColor ?? .sRGB }

    func chooseOutputColor(_ color: PhotoOutputColor) {
        guard canEditLayers, document != nil, outputColor != color else { return }
        finishOpacityEdit()
        beginEdit("更改导出色彩配置")
        document?.outputColor = color
        endEdit()
    }
}
