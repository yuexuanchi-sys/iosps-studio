import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class CompositorWorkspaceTests: XCTestCase {
    @MainActor
    func testProjectsKeepTheirOwnLayerPixelsAndHistoryAcrossTabs() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let wide = directory.appendingPathComponent("Wide.png")
        let tall = directory.appendingPathComponent("Tall.png")
        try writeImage(wide, width: 80, height: 40)
        try writeImage(tall, width: 30, height: 90)

        let workspace = ProjectWorkspace()
        await workspace.receive([wide, tall])
        XCTAssertEqual(workspace.tabs.map(\.title), ["Wide", "Tall"])
        let first = try XCTUnwrap(workspace.tabs.first)
        let second = workspace.current
        XCTAssertNotEqual(first.id, second.id)
        let unchanged = try XCTUnwrap(second.session.projectSnapshot())
        let pixels = try await ImageExporter.shared.pngData(unchanged)

        workspace.select(first.id)
        workspace.current.session.rotateCanvas(clockwise: true)
        XCTAssertEqual(first.session.document?.size, CGSize(width: 40, height: 80))
        XCTAssertTrue(first.session.canUndo)
        workspace.select(second.id)
        XCTAssertFalse(workspace.current.session.canUndo)
        let after = try XCTUnwrap(workspace.current.session.projectSnapshot())
        let afterPixels = try await ImageExporter.shared.pngData(after)
        XCTAssertEqual(after.manifest.documentID, unchanged.manifest.documentID)
        XCTAssertEqual(afterPixels, pixels)

        workspace.select(first.id)
        workspace.current.session.undo()
        XCTAssertEqual(first.session.document?.size, CGSize(width: 80, height: 40))
        XCTAssertFalse(first.session.canUndo)
    }

    private func writeImage(_ url: URL, width: Int, height: Int) throws {
        let context = try BrushRaster.context(width: width, height: height, mask: false)
        context.setFillColor(CGColor(srgbRed: 0.1, green: 0.6, blue: 0.5, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(CGColor(srgbRed: 0.8, green: 0.4, blue: 0.2, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height / 2))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }
}
