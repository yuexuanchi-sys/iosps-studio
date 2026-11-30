import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

#if MIGRATION_BASELINE_PROTOTYPE
@testable import IOSPSCompositorPrototype
#else
@testable import IOSPS
#endif

final class MigrationBaselineTests: XCTestCase {
    @MainActor
    func testWriteEditableBaselineAndComposite() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let project = directory.appendingPathComponent("baseline.comp", isDirectory: true)
        let output = directory.appendingPathComponent("composite.png")

        #if MIGRATION_BASELINE_PROTOTYPE
        let source = directory.appendingPathComponent("synthetic.png")
        try writeSyntheticInput(to: source)
        let sourceBytes = try Data(contentsOf: source)
        let editor = EditorSession()
        await editor.importImages([source])
        let layer = try XCTUnwrap(editor.activeLayer)
        let selection = CGPath(rect: CGRect(x: 16, y: 16, width: 280, height: 180), transform: nil)
        editor.applySelection(selection, mode: .replace, name: "Fixture selection")
        editor.addMask()
        XCTAssertNotNil(editor.activeLayer?.mask)
        editor.selectLayerTarget(layer.id, mask: false)
        editor.addAdjustment(.invert)
        XCTAssertNotNil(editor.activeLayer?.adjustment)
        editor.beginText(in: CGRect(x: 12, y: 8, width: 180, height: 72))
        var draft = try XCTUnwrap(editor.textDraft)
        draft.style.content = "Compositor baseline"
        draft.style.fontSize = 18
        XCTAssertTrue(editor.applyText(draft))

        let snapshot = try XCTUnwrap(editor.projectSnapshot())
        try await ProjectStore.shared.save(snapshot, to: project)
        let reopened = try await ProjectStore.shared.load(from: project)
        XCTAssertEqual(reopened.manifest.documentID, snapshot.manifest.documentID)
        XCTAssertEqual(reopened.manifest.layers.map(\.id), snapshot.manifest.layers.map(\.id))
        XCTAssertTrue(reopened.manifest.layers.contains { $0.maskFile != nil })
        XCTAssertTrue(reopened.manifest.layers.contains { $0.adjustment != nil })
        XCTAssertTrue(reopened.manifest.layers.contains { $0.text?.content == "Compositor baseline" })
        let png = try await ImageExporter.shared.pngData(reopened)
        try png.write(to: output)
        #else
        let source = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "chelsea", withExtension: "png", subdirectory: "PhotoBackgroundFixtures"
        ))
        let sourceBytes = try Data(contentsOf: source)
        let session = PhotoEditingSession(draftStore: PhotoDraftRecoveryStore(directory: directory.appendingPathComponent("Draft")))
        let imported = await session.importPhoto(from: source)
        XCTAssertTrue(imported)
        await session.beginBackgroundTool()
        XCTAssertTrue(session.canApplyBackground, session.errorMessage ?? "")
        session.previewBackground(.sky)
        session.commitBackgroundTool()
        session.beginBasicAdjustments()
        session.updateBasicAdjustments { $0.brightness = 25 }
        await session.commitActiveAdjustment()
        session.beginNewTextLayer()
        session.updateTextConfiguration { $0.content = "合成基准" }
        session.commitTextTool()
        session.beginNewStickerLayer()
        session.commitStickerTool()
        XCTAssertEqual(session.undoCount, 4)
        let snapshot = try XCTUnwrap(session.editor.projectSnapshot())
        let saved = await session.saveProject(to: project)
        XCTAssertTrue(saved, session.errorMessage ?? "")

        let reopened = PhotoEditingSession(draftStore: PhotoDraftRecoveryStore(directory: directory.appendingPathComponent("Reopened")))
        let opened = await reopened.openProject(at: project)
        XCTAssertTrue(opened, reopened.errorMessage ?? "")
        let roundTrip = try XCTUnwrap(reopened.editor.projectSnapshot())
        XCTAssertEqual(roundTrip.manifest.documentID, snapshot.manifest.documentID)
        XCTAssertEqual(roundTrip.manifest.layers.map(\.id), snapshot.manifest.layers.map(\.id))
        XCTAssertTrue(roundTrip.manifest.layers.contains { $0.maskFile != nil })
        XCTAssertTrue(roundTrip.manifest.layers.contains { $0.text?.content == "合成基准" })
        let exported = await reopened.exportImage(format: .png, quality: 1, to: output)
        XCTAssertTrue(exported, reopened.errorMessage ?? "")
        #endif

        XCTAssertEqual(try Data(contentsOf: source), sourceBytes)
        let original = try await ImageExporter.shared.render(snapshot).image
        let imageSource = try XCTUnwrap(CGImageSourceCreateWithURL(output as CFURL, nil))
        let composite = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imageSource, 0, nil))
        XCTAssertEqual([composite.width, composite.height], [original.width, original.height])
        XCTAssertEqual(try pixels(composite), try pixels(original))
        try attachSample(project: project, composite: output)
    }

    private func writeSyntheticInput(to url: URL) throws {
        let context = try BrushRaster.context(width: 320, height: 224, mask: false)
        context.setFillColor(CGColor(srgbRed: 0.26, green: 0.58, blue: 0.63, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 320, height: 224))
        context.setFillColor(CGColor(srgbRed: 0.86, green: 0.31, blue: 0.2, alpha: 1))
        context.fillEllipse(in: CGRect(x: 80, y: 50, width: 150, height: 120))
        let image = try XCTUnwrap(context.makeImage())
        let writer = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(writer, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(writer))
    }

    private func pixels(_ image: CGImage) throws -> Data {
        let context = try BrushRaster.context(width: image.width, height: image.height, mask: false)
        BrushRaster.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height), mask: false, context: context)
        return Data(bytes: try XCTUnwrap(context.data), count: context.bytesPerRow * image.height)
    }

    private func attachSample(project: URL, composite: URL) throws {
        let manager = FileManager.default
        let images = project.appendingPathComponent("images", isDirectory: true)
        var files = [
            "composite.png": try Data(contentsOf: composite),
            "baseline.comp/manifest.json": try Data(contentsOf: project.appendingPathComponent("manifest.json"))
        ]
        for image in try manager.contentsOfDirectory(at: images, includingPropertiesForKeys: [.isRegularFileKey]) {
            let attributes = try image.resourceValues(forKeys: [.isRegularFileKey])
            XCTAssertEqual(attributes.isRegularFile, true)
            XCTAssertEqual(image.pathExtension, "png")
            files["baseline.comp/images/" + image.lastPathComponent] = try Data(contentsOf: image)
        }
        let attachment = XCTAttachment(data: try JSONEncoder().encode(files), uniformTypeIdentifier: UTType.json.identifier)
        attachment.name = "compositor-migration-baseline"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
