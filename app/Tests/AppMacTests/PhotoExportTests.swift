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

        // Create a rich 1920x1280 synthetic source so JPEG quality differences are clear and full resolution is tested.
        let source = root.appendingPathComponent("highres.png")
        try writeDetailedPNG(to: source, width: 1920, height: 1280)
        let originalBytes = try Data(contentsOf: source)

        let recorder = ExportEventRecorder()
        let session = PhotoEditingSession(
            draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("Drafts", isDirectory: true))
        )
        session.onSubstantiveProjectSaved = { event in recorder.record(event) }

        let imported = await session.importPhoto(from: source)
        XCTAssertTrue(imported)
        XCTAssertFalse(session.canShareLastExport)

        // 1. Refuse overwriting the read-only source original.
        let overwritten = await session.exportImage(format: .png, to: source)
        XCTAssertFalse(overwritten)
        XCTAssertNotNil(session.errorMessage)
        XCTAssertEqual(try Data(contentsOf: source), originalBytes)
        XCTAssertNil(session.lastExportReceipt)

        // 2. Full-resolution 1920x1280 PNG export preserves exact original pixel dimensions.
        let fullPNG = outputs.appendingPathComponent("full-original.png")
        let exportedFullPNG = await session.exportImage(format: .png, to: fullPNG)
        XCTAssertTrue(exportedFullPNG)
        let fullInfo = try inspectImageFile(at: fullPNG)
        XCTAssertEqual(fullInfo.width, 1920)
        XCTAssertEqual(fullInfo.height, 1280)
        XCTAssertEqual(fullInfo.typeIdentifier, UTType.png.identifier)
        XCTAssertTrue(session.canShareLastExport)
        XCTAssertEqual(session.lastExportReceipt?.pixelWidth, 1920)
        XCTAssertEqual(session.lastExportReceipt?.pixelHeight, 1280)

        // 3. Crop to 16:9 (1920x1080) and apply basic adjustment, then export JPEG at high (0.95) vs low (0.25) quality.
        session.beginCrop(.sixteenNine)
        await session.commitCrop()
        XCTAssertEqual(session.pixelWidth, 1920)
        XCTAssertEqual(session.pixelHeight, 1080)
        session.beginBasicAdjustments()
        session.updateBasicAdjustments {
            $0.temperature = 35
            $0.contrast = 20
        }
        await session.commitActiveAdjustment()

        let highJPEG = outputs.appendingPathComponent("graded-high.jpg")
        let lowJPEG = outputs.appendingPathComponent("graded-low.jpg")
        let okHigh = await session.exportImage(format: .jpeg, quality: 0.95, to: highJPEG)
        XCTAssertTrue(okHigh)
        let highReceipt = try XCTUnwrap(session.lastExportReceipt)
        let okLow = await session.exportImage(format: .jpeg, quality: 0.25, to: lowJPEG)
        XCTAssertTrue(okLow)
        let lowReceipt = try XCTUnwrap(session.lastExportReceipt)

        let highInfo = try inspectImageFile(at: highJPEG)
        let lowInfo = try inspectImageFile(at: lowJPEG)
        XCTAssertEqual(highInfo.width, 1920)
        XCTAssertEqual(highInfo.height, 1080)
        XCTAssertEqual(lowInfo.width, 1920)
        XCTAssertEqual(lowInfo.height, 1080)
        XCTAssertEqual(highInfo.typeIdentifier, UTType.jpeg.identifier)
        XCTAssertEqual(lowInfo.typeIdentifier, UTType.jpeg.identifier)
        XCTAssertGreaterThan(highReceipt.fileByteCount, lowReceipt.fileByteCount)

        // 4. Read-only destination directory preserves existing file bytes, keeps prior receipt & draft, and allows retry.
        let lockedDir = root.appendingPathComponent("Locked", isDirectory: true)
        try FileManager.default.createDirectory(at: lockedDir, withIntermediateDirectories: false)
        let protectedFile = lockedDir.appendingPathComponent("keep.jpg")
        let previousBytes = Data("existing-good-export".utf8)
        try previousBytes.write(to: protectedFile, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: lockedDir.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: lockedDir.path) }

        let failedWrite = await session.exportImage(format: .jpeg, quality: 0.9, to: protectedFile)
        XCTAssertFalse(failedWrite)
        XCTAssertNotNil(session.errorMessage)
        XCTAssertEqual(try Data(contentsOf: protectedFile), previousBytes)
        XCTAssertEqual(session.lastExportReceipt, lowReceipt)
        XCTAssertEqual(session.pixelWidth, 1920)
        XCTAssertEqual(session.pixelHeight, 1080)

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: lockedDir.path)
        let retriedWrite = await session.exportImage(format: .jpeg, quality: 0.9, to: protectedFile)
        XCTAssertTrue(retriedWrite)
        let retriedInfo = try inspectImageFile(at: protectedFile)
        XCTAssertEqual(retriedInfo.width, 1920)
        XCTAssertEqual(retriedInfo.height, 1080)
        XCTAssertEqual(session.lastExportReceipt?.fileURL, protectedFile)

        // 5. Standalone exports NEVER notify Memories Timeline, and source original remains untouched.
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
        // Textured grid & stripes so JPEG quality differences produce a clear file size delta.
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
