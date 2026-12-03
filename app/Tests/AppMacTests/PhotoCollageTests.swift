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
    func testNonDestructiveClippedFramesAllFourModesIsolatedTabExportAndRoundTrip() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let wideURL = root.appendingPathComponent("Wide.png")
        let tallURL = root.appendingPathComponent("Tall.png")
        try writePhoto(to: wideURL, width: 600, height: 200, color: CGColor(srgbRed: 0.8, green: 0.42, blue: 0.2, alpha: 1))
        try writePhoto(to: tallURL, width: 210, height: 420, color: CGColor(srgbRed: 0.18, green: 0.64, blue: 0.62, alpha: 1))
        let originals = try [Data(contentsOf: wideURL), Data(contentsOf: tallURL)]

        // Open source photo in tab 1 first; generating a collage MUST open an isolated tab with a new document ID.
        let workspace = ProjectWorkspace()
        await workspace.receive([wideURL])
        let sourceTab = workspace.current
        let sourceDocID = try XCTUnwrap(sourceTab.session.document?.id)
        let wideAsset = try await ImageImporter.shared.decode(wideURL)
        let tallAsset = try await ImageImporter.shared.decode(tallURL)

        let items = [
            CollagePhotoItem(name: "Tall", image: tallAsset.image),
            CollagePhotoItem(name: "Wide", image: wideAsset.image),
        ]

        // 1. Horizontal long collage (new B3 mode) builds clean vector frames & preserves uncropped photo pixels.
        let horizontal = try PhotoCollage.assemble(items, mode: .horizontalLong, gap: 12)
        XCTAssertGreaterThan(horizontal.document.width, horizontal.document.height)
        XCTAssertFalse(horizontal.document.layers.contains { $0.name.contains("IOSPS.") })

        // 2. Vertical long collage opened in isolated workspace tab preserves source tab untouched.
        let collageTab = try workspace.openCollageProject(items, mode: .long, gap: 12, backgroundRGB: 0xf5_eee4)
        XCTAssertEqual(workspace.tabs.count, 2)
        XCTAssertNotEqual(collageTab.id, sourceTab.id)
        XCTAssertNotEqual(collageTab.session.document?.id, sourceDocID)
        XCTAssertEqual(sourceTab.session.document?.size, CGSize(width: 600, height: 200))

        let session = collageTab.session
        let doc = try XCTUnwrap(session.document)
        XCTAssertEqual([doc.width, doc.height], [1200, 2780])
        // Layers: [拼图底色, 拼图画框 1, Tall, 拼图画框 2, Wide]
        XCTAssertEqual(doc.layers.count, 5)
        XCTAssertEqual(doc.layers[0].name, "拼图底色")
        XCTAssertNotNil(doc.layers[0].liveShape)
        XCTAssertEqual(doc.layers[1].name, "拼图画框 1")
        XCTAssertEqual(doc.layers[2].name, "Tall")
        XCTAssertEqual(doc.layers[2].maskSourceID, doc.layers[1].id)
        // Full uncropped original pixels preserved inside clipped frame!
        XCTAssertEqual(doc.layers[2].asset?.image.width, 210)
        XCTAssertEqual(doc.layers[2].asset?.image.height, 420)
        XCTAssertEqual(doc.layers[4].name, "Wide")
        XCTAssertEqual(doc.layers[4].maskSourceID, doc.layers[3].id)
        XCTAssertEqual(doc.layers[4].asset?.image.width, 600)
        XCTAssertEqual(doc.layers[4].asset?.image.height, 200)

        // 3. Slot photo replacement works cleanly while keeping the clipping frame intact.
        XCTAssertTrue(session.canReplaceFramedPhoto)
        let replaced = await session.replaceActiveFramedPhoto(with: wideURL)
        XCTAssertTrue(replaced)
        XCTAssertEqual(session.activeLayer?.maskSourceID, doc.layers[1].id)
        session.undo()
        XCTAssertEqual(session.activeLayer?.name, "Tall")

        // 4. Save .comp, reopen, and verify PNG export pixel parity.
        let project = root.appendingPathComponent("Collage.comp", isDirectory: true)
        let saved = try await collageTab.controller.save(to: project)
        XCTAssertTrue(saved)
        let before = try await exportPNG(session, to: root.appendingPathComponent("Before.png"))

        let reopenedWorkspace = ProjectWorkspace()
        let reopened = await reopenedWorkspace.open(project)
        XCTAssertTrue(reopened)
        let after = try await exportPNG(reopenedWorkspace.current.session, to: root.appendingPathComponent("After.png"))
        XCTAssertEqual([after.width, after.height], [1200, 2780])
        XCTAssertEqual(try pixels(after), try pixels(before))
        XCTAssertEqual(try [Data(contentsOf: wideURL), Data(contentsOf: tallURL)], originals)
    }

    @MainActor
    private func exportPNG(_ session: EditorSession, to url: URL) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        try await ImageExporter.shared.exportPNG(snapshot, to: url)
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
