import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import TemplateKit
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class PhotoCollageTests: XCTestCase {
    @MainActor
    func testPreviewReorderFreePositionLongExportAndProjectRoundTrip() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let wide = root.appendingPathComponent("Wide.png")
        let tall = root.appendingPathComponent("Tall.png")
        try writePhoto(to: wide, width: 600, height: 200, color: CGColor(srgbRed: 0.8, green: 0.42, blue: 0.2, alpha: 1))
        try writePhoto(to: tall, width: 210, height: 420, color: CGColor(srgbRed: 0.18, green: 0.64, blue: 0.62, alpha: 1))
        let originals = try [Data(contentsOf: wide), Data(contentsOf: tall)]
        let session = PhotoEditingSession(draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("Draft")))
        let imported = await session.importPhoto(from: wide)
        XCTAssertTrue(imported)

        await session.beginCollage()
        XCTAssertFalse(session.canApplyCollage)
        await session.addCollagePhotos(from: [root.appendingPathComponent("Missing.png"), tall])
        XCTAssertTrue(session.canApplyCollage)
        XCTAssertNotNil(session.errorMessage)
        XCTAssertEqual([session.pixelWidth, session.pixelHeight], [1200, 1200])
        XCTAssertEqual(session.undoCount, 0)
        session.cancelCollage()
        XCTAssertEqual([session.pixelWidth, session.pixelHeight], [600, 200])

        await session.beginCollage()
        await session.addCollagePhotos(from: [tall])
        session.setCollageMode(.free)
        let oldFrame = try XCTUnwrap(session.editor.document?.layers.last?.transform)
        let second = try XCTUnwrap(session.collagePhotos.last)
        session.selectCollagePhoto(second.id)
        session.moveCollagePhoto(horizontal: -0.55, vertical: 0.6)
        let adjusted = try XCTUnwrap(session.editor.document?.layers.last?.transform)
        XCTAssertNotEqual(adjusted.origin, oldFrame.origin)
        session.moveCollagePhoto(by: -1)
        XCTAssertEqual(session.collagePhotos.map(\.name), ["Tall", "Wide"])
        session.setCollageMode(.long)
        session.setCollageGap(12)
        let collageSize = [session.pixelWidth, session.pixelHeight]
        XCTAssertEqual(collageSize, [1200, 2780])
        let placed = try XCTUnwrap(session.editor.document?.layers.suffix(2))
        XCTAssertEqual(placed.map(\.name), ["Tall", "Wide"])
        XCTAssertGreaterThan(placed.first?.transform.size.height ?? 0, placed.last?.transform.size.height ?? 0)
        session.commitCollage()
        XCTAssertEqual(session.undoCount, 1)
        session.undo()
        XCTAssertEqual([session.pixelWidth, session.pixelHeight], [600, 200])
        session.redo()
        XCTAssertEqual([session.pixelWidth, session.pixelHeight], collageSize)

        let project = root.appendingPathComponent("Collage.comp")
        let saved = await session.saveProject(to: project)
        XCTAssertTrue(saved)
        let before = try await export(session, to: root.appendingPathComponent("Before.png"))
        let reopened = await session.openProject(at: project)
        XCTAssertTrue(reopened)
        let after = try await export(session, to: root.appendingPathComponent("After.png"))
        XCTAssertEqual([after.width, after.height], collageSize)
        XCTAssertEqual(try pixels(after), try pixels(before))
        XCTAssertEqual(try [Data(contentsOf: wide), Data(contentsOf: tall)], originals)
    }

    @MainActor
    private func export(_ session: PhotoEditingSession, to url: URL) async throws -> CGImage {
        let exported = await session.exportImage(format: .png, quality: 1, to: url)
        XCTAssertTrue(exported)
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    private func pixels(_ image: CGImage) throws -> Data {
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let bitmap = try BrushRaster.context(width: image.width, height: image.height, mask: false)
        BrushRaster.draw(image, in: bounds, mask: false, context: bitmap)
        return Data(bytes: try XCTUnwrap(bitmap.data), count: bitmap.bytesPerRow * image.height)
    }

    private func writePhoto(to url: URL, width: Int, height: Int, color: CGColor) throws {
        let bitmap = try BrushRaster.context(width: width, height: height, mask: false)
        bitmap.setFillColor(color)
        bitmap.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(bitmap.makeImage())
        let output = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(output))
    }
}
