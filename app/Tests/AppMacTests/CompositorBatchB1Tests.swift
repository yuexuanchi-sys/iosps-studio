import CoreGraphics
import XCTest
@testable import IOSPS

final class CompositorBatchB1Tests: XCTestCase {
    func testLocalCameraRawGradeChangesEachColorSectionAndKeepsAlpha() throws {
        let source = try testImage()
        let baseline = try pixels(source)
        XCTAssertEqual(try pixels(CameraRawSettings().apply(source)), baseline)
        let adjustments: [(String, (inout CameraRawSettings) -> Void)] = [
            ("曝光", { $0.exposure = 0.7 }),
            ("对比度", { $0.contrast = 65 }),
            ("高光", { $0.highlights = -65 }),
            ("阴影", { $0.shadows = 65 }),
            ("白色", { $0.whites = 50 }),
            ("黑色", { $0.blacks = -50 }),
            ("色温", { $0.temperature = 60 }),
            ("色调", { $0.tint = 60 }),
            ("自然饱和度", { $0.vibrance = 70 }),
            ("饱和度", { $0.saturation = -70 }),
            ("曲线", { $0.curve.darks = 70 }),
            ("混色器", { $0.mixer.saturation[0] = -80 }),
            ("色彩分级", { $0.grading.global = CameraRawGradeWheel(hue: 180, saturation: 70) }),
            ("细节", { $0.detail.sharpenAmount = 100 }),
            ("光学", { $0.optics.vignetteAmount = 100 }),
            ("几何", { $0.geometry.rotate = 12 }),
            ("校准", { $0.calibration.redHue = 80 }),
        ]
        for (name, adjust) in adjustments {
            var settings = CameraRawSettings()
            adjust(&settings)
            let graded = try settings.apply(source)
            let result = try pixels(graded)
            XCTAssertNotEqual(result, baseline, name)
            XCTAssertEqual(graded.width, source.width, name)
            XCTAssertEqual(graded.height, source.height, name)
            if !settings.adjustsGeometry {
                for offset in stride(from: 3, to: baseline.count, by: 4) {
                    XCTAssertEqual(result[offset], baseline[offset], name)
                }
            }
        }
        let balance = try XCTUnwrap(CameraRawSettings.neutralize(straightRed: 0.63, green: 0.50, blue: 0.42))
        XCTAssertLessThan(balance.temperature, 0)
    }

    private func testImage() throws -> CGImage {
        let width = 64, height = 48
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                              bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        for y in 0..<height {
            for x in 0..<width {
                let level = CGFloat(x + y) / CGFloat(width + height)
                context.setFillColor(red: min(1, level + 0.15), green: level * 0.85,
                                     blue: level * 0.85, alpha: x > 3 ? 1 : 0.5)
                context.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        return try XCTUnwrap(context.makeImage())
    }

    private func pixels(_ image: CGImage) throws -> [UInt8] {
        let context = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                                              bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return Array(UnsafeBufferPointer(start: bytes, count: context.bytesPerRow * image.height))
    }
}
