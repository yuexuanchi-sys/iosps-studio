import CoreGraphics
import Foundation
import ImageIO
import XCTest
@testable import IOSPS

final class CompositorProjectCompatibilityTests: XCTestCase {
    @MainActor
    func testHistoricalFixturesOpenWithEditableLayersAndBaselinePixels() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let workspace = ProjectWorkspace()

        for (fixture, expectedSize, expectedLayers) in [
            ("prototype", CGSize(width: 320, height: 224), 3),
            ("iosps", CGSize(width: 451, height: 300), 4),
        ] {
            let source = try XCTUnwrap(Bundle(for: Self.self).resourceURL)
                .appendingPathComponent("CompositorMigrationFixtures/\(fixture)", isDirectory: true)
            let original = source.appendingPathComponent("baseline.comp", isDirectory: true)
            let manifest = try Data(contentsOf: original.appendingPathComponent("manifest.json"))
            let project = directory.appendingPathComponent("\(fixture).comp", isDirectory: true)
            try FileManager.default.copyItem(at: original, to: project)
            let reopened = await workspace.open(project)
            XCTAssertTrue(reopened)

            let session = workspace.current.session
            let snapshot = try XCTUnwrap(session.projectSnapshot())
            let sourceManifest = try JSONDecoder().decode(ProjectManifest.self, from: manifest)
            XCTAssertEqual(snapshot.manifest.documentID, sourceManifest.documentID)
            XCTAssertEqual(session.document?.size, expectedSize)
            XCTAssertEqual(snapshot.manifest.layers.count, expectedLayers)
            XCTAssertEqual(snapshot.manifest.layers.map(\.id), sourceManifest.layers.map(\.id))
            XCTAssertEqual(snapshot.manifest.layers.map(\.name), sourceManifest.layers.map(\.name))
            XCTAssertEqual(snapshot.manifest.layers.map(\.transform), sourceManifest.layers.map(\.transform))
            XCTAssertEqual(snapshot.manifest.layers.map(\.text), sourceManifest.layers.map(\.text))
            XCTAssertEqual(snapshot.manifest.layers.map(\.maskFile), sourceManifest.layers.map(\.maskFile))
            XCTAssertFalse(session.canUndo)

            let rendered = try await ImageExporter.shared.render(snapshot).image
            let sample = try XCTUnwrap(CGImageSourceCreateWithURL(source.appendingPathComponent("composite.png") as CFURL, nil))
            let reference = try XCTUnwrap(CGImageSourceCreateImageAtIndex(sample, 0, nil))
            XCTAssertEqual(try pixels(rendered), try pixels(reference))
            XCTAssertEqual(try Data(contentsOf: original.appendingPathComponent("manifest.json")), manifest)
        }
        XCTAssertEqual(workspace.tabs.map(\.title), ["prototype", "iosps"])
    }

    private func pixels(_ image: CGImage) throws -> Data {
        let bitmap = try BrushRaster.context(width: image.width, height: image.height, mask: false)
        BrushRaster.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height), mask: false, context: bitmap)
        return Data(bytes: try XCTUnwrap(bitmap.data), count: bitmap.bytesPerRow * image.height)
    }
}
