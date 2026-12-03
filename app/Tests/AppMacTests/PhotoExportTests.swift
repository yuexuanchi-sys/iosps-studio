import BirthdayCore
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

@MainActor
private final class ExportEventRecorder {
    var events: [PhotoProjectSavedEvent] = []
    func record(_ event: PhotoProjectSavedEvent) { events.append(event) }
}

final class PhotoExportTests: XCTestCase {
    @MainActor
    func testFullResolutionPNGAndJPEGQualityExportFailureProtectionAndZeroMemoriesEmission() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let outputs = root.appendingPathComponent("Outputs", isDirectory: true)
        try FileManager.default.createDirectory(at: outputs, withIntermediateDirectories: false)

        let source = root.appendingPathComponent("highres.png")
        try writeDetailedPNG(to: source, width: 1920, height: 1280)
        let originalBytes = try Data(contentsOf: source)

        let recorder = ExportEventRecorder()
        let workspace = ProjectWorkspace()
        workspace.onSubstantiveProjectSaved = { event in recorder.record(event) }
        await workspace.receive([source])
        let session = workspace.current.session

        // 1. Full-resolution 1920x1280 PNG export preserves exact original pixel dimensions.
        let fullPNG = outputs.appendingPathComponent("full-original.png")
        try await ImageExporter.shared.exportPNG(try XCTUnwrap(session.projectSnapshot()), to: fullPNG)
        let fullInfo = try inspectImageFile(at: fullPNG)
        XCTAssertEqual(fullInfo.width, 1920)
        XCTAssertEqual(fullInfo.height, 1280)
        XCTAssertEqual(fullInfo.typeIdentifier, UTType.png.identifier)

        // 2. Crop to 16:9 (1920x1080) and apply basic adjustment, then export JPEG at high (0.95) vs low (0.25) quality.
        session.selectTool(.crop)
        session.cropRatioChoice = "16:9"
        session.changeCropRatio()
        await session.commitCrop()
        XCTAssertEqual(session.document?.width, 1920)
        XCTAssertEqual(session.document?.height, 1080)

        session.beginBasicAdjustmentLayer()
        var settings = FilterSettings()
        settings.basicAdjustments = PhotoBasicAdjustments(contrast: 20, temperature: 35)
        session.updateFilter(settings, preview: true)
        await session.commitFilter()

        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let raster = try await ImageExporter.shared.render(snapshot)
        var highOptions = JPEGOptions()
        highOptions.quality = 0.95
        var lowOptions = JPEGOptions()
        lowOptions.quality = 0.25
        let highEncoded = try await ImageExporter.shared.jpeg(raster, options: highOptions)
        let lowEncoded = try await ImageExporter.shared.jpeg(raster, options: lowOptions)

        let highJPEG = outputs.appendingPathComponent("graded-high.jpg")
        let lowJPEG = outputs.appendingPathComponent("graded-low.jpg")
        try await ImageExporter.shared.writeNew(highEncoded.data, to: highJPEG)
        try await ImageExporter.shared.writeNew(lowEncoded.data, to: lowJPEG)

        let highInfo = try inspectImageFile(at: highJPEG)
        let lowInfo = try inspectImageFile(at: lowJPEG)
        XCTAssertEqual(highInfo.width, 1920)
        XCTAssertEqual(highInfo.height, 1080)
        XCTAssertEqual(lowInfo.width, 1920)
        XCTAssertEqual(lowInfo.height, 1080)
        XCTAssertEqual(highInfo.typeIdentifier, UTType.jpeg.identifier)
        XCTAssertEqual(lowInfo.typeIdentifier, UTType.jpeg.identifier)
        XCTAssertGreaterThan(highEncoded.data.count, lowEncoded.data.count)

        // 3. Read-only destination directory preserves existing file bytes and allows retry once writable.
        let lockedDir = root.appendingPathComponent("Locked", isDirectory: true)
        try FileManager.default.createDirectory(at: lockedDir, withIntermediateDirectories: false)
        let protectedFile = lockedDir.appendingPathComponent("keep.jpg")
        let previousBytes = Data("existing-good-export".utf8)
        try previousBytes.write(to: protectedFile, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: lockedDir.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: lockedDir.path) }

        do {
            try await ImageExporter.shared.write(highEncoded.data, to: protectedFile)
            XCTFail("Expected write failure into read-only directory")
        } catch {
            XCTAssertEqual(try Data(contentsOf: protectedFile), previousBytes)
        }

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: lockedDir.path)
        // writeNew refuses to overwrite an existing file without touching its contents.
        do {
            try await ImageExporter.shared.writeNew(highEncoded.data, to: protectedFile)
            XCTFail("Expected writeNew to protect existing file")
        } catch {
            XCTAssertEqual(try Data(contentsOf: protectedFile), previousBytes)
        }
        // Atomic write replaces cleanly once directory is writable.
        try await ImageExporter.shared.write(highEncoded.data, to: protectedFile)
        let retriedInfo = try inspectImageFile(at: protectedFile)
        XCTAssertEqual(retriedInfo.width, 1920)
        XCTAssertEqual(retriedInfo.height, 1080)

        // 4. Standalone exports NEVER notify Memories Timeline, and source original remains untouched.
        XCTAssertTrue(recorder.events.isEmpty)
        XCTAssertEqual(try Data(contentsOf: source), originalBytes)
    }

    private func inspectImageFile(at url: URL) throws -> (width: Int, height: Int, typeIdentifier: String) {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let typeID = try XCTUnwrap(CGImageSourceGetType(source) as String?)
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        return (image.width, image.height, typeID)
    }

    private func writeDetailedPNG(to url: URL, width: Int, height: Int) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let step = 24
        for y in stride(from: 0, to: height, by: step) {
            for x in stride(from: 0, to: width, by: step) {
                let r = CGFloat((x * 7 + y * 3) % 255) / 255.0
                let g = CGFloat((x * 5 + y * 11) % 255) / 255.0
                let b = CGFloat((x * 13 + y * 5) % 255) / 255.0
                context.setFillColor(red: r, green: g, blue: b, alpha: 1)
                context.fill(CGRect(x: x, y: y, width: step, height: step))
            }
        }
        let image = try XCTUnwrap(context.makeImage())
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
    }

    private func makeDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        return dir
    }
}
