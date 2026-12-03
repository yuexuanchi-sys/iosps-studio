import CoreGraphics
import Foundation
import ImageIO
import XCTest
@testable import IOSPS

final class CompositorProfessionalColorTests: XCTestCase {
    @MainActor
    func testP3GradientSurvivesEditingProjectAndPrecisionExports() async throws {
        let folder = try directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let p3 = PhotoOutputColor.displayP3.rgbSpace
        let width = 512, height = 4
        let solid = try DeepLayer.context(width: width, height: height, colorSpace: p3)
        let memory = try XCTUnwrap(solid.data).assumingMemoryBound(to: UInt16.self)
        for y in 0..<height {
            for x in 0..<width {
                let offset = y * solid.bytesPerRow / 2 + x * 4
                memory[offset] = UInt16(10_000 + x * 59)
                memory[offset + 1] = 18_000
                memory[offset + 2] = 3_000
                memory[offset + 3] = UInt16.max
            }
        }
        let original = try XCTUnwrap(solid.makeImage())
        let target = folder.appendingPathComponent("广色域渐变.png")
        let raster = ExportRaster(image: original, resolution: 240)
        let png = try await ImageExporter.shared.pngData(raster)
        try png.write(to: target)
        let decoded = try await ImageImporter.shared.decode(target)
        let deep = try XCTUnwrap(decoded.deep)
        XCTAssertTrue(deep.colorSpace?.isWideGamutRGB == true)
        XCTAssertEqual(deep.bitsPerComponent, 16)
        let originalSamples = try redSamples(original)
        let inputSamples = try redSamples(deep)
        XCTAssertLessThanOrEqual(zip(originalSamples, inputSamples).map { abs(Int($0.0) - Int($0.1)) }.max() ?? .max, 4)
        let softened = try DeepLayer.run(deep) { try ExposureSettings(exposure: 0.2).apply($0) }
        let session = EditorSession()
        session.insert(try DeepLayer.asset(softened, name: "渐变"))
        session.chooseOutputColor(.displayP3)
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let project = folder.appendingPathComponent("测试.comp")
        try await ProjectStore.shared.save(snapshot, to: project)
        let reopened = try await ProjectStore.shared.load(from: project)
        XCTAssertEqual(reopened.manifest.outputColor, .displayP3)
        let reloaded = try XCTUnwrap(reopened.images.values.first?.deep)
        XCTAssertTrue(reloaded.colorSpace?.isWideGamutRGB == true)
        let output = try await ImageExporter.shared.render(reopened, sixteenBit: true, rgbSpace: p3)
        XCTAssertGreaterThan(Set(try redSamples(output.image)).count, 256)
        let pngBytes = try await ImageExporter.shared.pngData(output)
        let tiffBytes = try await ImageExporter.shared.tiffData(output).data
        for data in [pngBytes, tiffBytes] {
            let (_, image) = try metadata(data)
            XCTAssertEqual(image.bitsPerComponent, 16)
            XCTAssertTrue(image.colorSpace?.isWideGamutRGB == true)
            XCTAssertNotNil(image.colorSpace?.copyICCData())
            XCTAssertGreaterThan(Set(try redSamples(image)).count, 256)
        }
    }

    @MainActor
    func testPrintResolutionGrayscaleAndCMYKProofAreIndependentOfProjectPixels() async throws {
        let session = EditorSession()
        XCTAssertTrue(session.createNewProject(width: 300, height: 150, resolution: 150,
                                               background: CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)))
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let raster = try await ImageExporter.shared.render(snapshot)
        let original = try await ImageExporter.shared.pngData(raster)
        let gray = try await ImageExporter.shared.pngData(raster, grayscale: true)
        let (_, grayImage) = try metadata(gray)
        XCTAssertEqual(grayImage.colorSpace?.model, .monochrome)
        XCTAssertNotNil(grayImage.colorSpace?.copyICCData())

        let profile = try XCTUnwrap(CMYK.generic ?? CMYK.chosen)
        session.proofProfile = profile
        session.proofsColors = true
        session.showsGamutWarning = true
        let lookup = try XCTUnwrap(CMYK.proofLookups(profile))
        XCTAssertEqual(lookup.proof.count, CMYK.dimension * CMYK.dimension * CMYK.dimension * 4 * MemoryLayout<Float>.size)
        XCTAssertNotEqual(lookup.proof, lookup.warning)
        let tiff = try await ImageExporter.shared.tiffData(raster, cmyk: profile)
        let (properties, image) = try metadata(tiff.data)
        XCTAssertEqual(image.width, 300)
        XCTAssertEqual(image.height, 150)
        XCTAssertEqual(image.colorSpace?.model, .cmyk)
        XCTAssertNotNil(image.colorSpace?.copyICCData())
        XCTAssertEqual(properties[kCGImagePropertyDPIWidth] as? Double, 150)
        XCTAssertEqual(properties[kCGImagePropertyDPIHeight] as? Double, 150)
        let pdf = try await ImageExporter.shared.pdfData(raster, cmyk: profile)
        let consumer = try XCTUnwrap(CGDataProvider(data: pdf as CFData))
        let pdfDocument = try XCTUnwrap(CGPDFDocument(consumer))
        let page = try XCTUnwrap(pdfDocument.page(at: 1)).getBoxRect(.mediaBox)
        XCTAssertEqual(page.width, 144, accuracy: 0.01)
        XCTAssertEqual(page.height, 72, accuracy: 0.01)
        session.proofsColors = false
        session.showsGamutWarning = false
        let saved = try XCTUnwrap(session.projectSnapshot())
        let restored = try await ImageExporter.shared.pngData(saved)
        XCTAssertEqual(restored, original)
    }

    @MainActor
    func testOpenEXRRetainsHighlightsThroughProjectSave() async throws {
        let folder = try directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let surface = try DeepLayer.context(width: 4, height: 4, hdr: true)
        let data = try XCTUnwrap(surface.data).assumingMemoryBound(to: UInt16.self)
        for row in 0..<4 {
            for column in 0..<4 {
                let offset = row * surface.bytesPerRow / 2 + column * 4
                data[offset] = Float16(1.75).bitPattern
                data[offset + 1] = Float16(0.5).bitPattern
                data[offset + 2] = Float16(0.25).bitPattern
                data[offset + 3] = Float16(1).bitPattern
            }
        }
        let file = folder.appendingPathComponent("高光.exr")
        let image = try XCTUnwrap(surface.makeImage())
        let input = try await ImageExporter.shared.exrData(ExportRaster(image: image, resolution: 72))
        try input.write(to: file)
        let asset = try await ImageImporter.shared.decode(file)
        XCTAssertTrue(asset.isHDR)
        let session = EditorSession()
        session.insert(asset)
        let project = folder.appendingPathComponent("高光.comp")
        try await ProjectStore.shared.save(XCTUnwrap(session.projectSnapshot()), to: project)
        let loaded = try await ProjectStore.shared.load(from: project)
        let composed = try await ImageExporter.shared.render(loaded, sixteenBit: true, hdr: true)
        let converted = try DeepLayer.hdr(composed.image)
        let pixel = try XCTUnwrap(converted.data).assumingMemoryBound(to: UInt16.self)
        XCTAssertEqual(Double(Float16(bitPattern: pixel[0])), 1.75, accuracy: 0.02)
    }

    private func redSamples(_ image: CGImage) throws -> [UInt16] {
        let context = try DeepLayer.canonical(image)
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt16.self)
        return withExtendedLifetime(context) {
            (0..<image.width).map { pixels[$0 * 4] }
        }
    }

    private func metadata(_ data: Data) throws -> ([CFString: Any], CGImage) {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        return (try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]),
                try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil)))
    }

    private func directory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    }
}
