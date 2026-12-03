import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import TemplateKit
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class PhotoPrintTemplateTests: XCTestCase {
    @MainActor
    func testBundledLayoutsNonDestructiveClippedFrameIsolatedTabEditableLayersAndExport() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("photo.png")
        try writePhoto(to: source)
        let original = try Data(contentsOf: source)

        let templates = try PhotoPrintTemplate.load()
        XCTAssertEqual(templates.map(\.kind), [.poster, .poster, .card, .card])

        let workspace = ProjectWorkspace()
        await workspace.receive([source])
        let sourceTab = workspace.current
        let sourceDocID = try XCTUnwrap(sourceTab.session.document?.id)
        let sourceImage = try XCTUnwrap(sourceTab.session.cutoutBaseLayer?.asset?.image)

        // 1. Generating a poster template opens an isolated tab without touching the source photo tab.
        let posterTemplate = try XCTUnwrap(templates.first { $0.kind == .poster })
        let posterTab = try workspace.openTemplateProject(
            posterTemplate, source: sourceImage, heading: "生日快乐", message: "愿岁岁欢喜", includesSticker: false
        )
        XCTAssertEqual(workspace.tabs.count, 2)
        XCTAssertNotEqual(posterTab.id, sourceTab.id)
        XCTAssertNotEqual(posterTab.session.document?.id, sourceDocID)
        XCTAssertEqual(sourceTab.session.document?.size, CGSize(width: 420, height: 280))
        XCTAssertEqual([posterTab.session.document?.width, posterTab.session.document?.height], [1200, 1500])
        XCTAssertFalse(posterTab.session.document?.layers.contains { $0.name.contains("IOSPS.") } == true)

        // 2. Generating keepsake-card with sticker keeps full uncropped photo clipped to native vector frame.
        let cardTemplate = try XCTUnwrap(templates.first { $0.id == "keepsake-card" })
        let cardTab = try workspace.openTemplateProject(
            cardTemplate, source: sourceImage, heading: "生日快乐", message: "愿岁岁欢喜", includesSticker: true
        )
        let session = cardTab.session
        let doc = try XCTUnwrap(session.document)
        XCTAssertEqual([doc.width, doc.height], [1500, 1000])
        XCTAssertEqual(doc.layers[0].name, "相纸底色")
        XCTAssertNotNil(doc.layers[0].liveShape)
        XCTAssertEqual(doc.layers[1].name, "相框装饰")
        XCTAssertEqual(doc.layers[2].name, "照片画框")
        let photoLayer = try XCTUnwrap(doc.layers.first { $0.name == "模板照片" })
        XCTAssertEqual(photoLayer.maskSourceID, doc.layers[2].id)
        XCTAssertEqual(photoLayer.asset?.image.width, 420)
        XCTAssertEqual(photoLayer.asset?.image.height, 280)
        XCTAssertEqual(doc.layers.filter { PhotoSticker.isStickerLayerName($0.name) }.count, 1)

        // 3. Text layer remains live-editable in place while keeping its boxSize and origin.
        let textLayer = try XCTUnwrap(doc.layers.first { $0.liveText?.style.content == "愿岁岁欢喜" })
        let box = try XCTUnwrap(textLayer.liveText?.style.boxSize)
        let noteOrigin = textLayer.transform.origin
        session.selectLayer(textLayer.id)
        session.editActiveText()
        session.changeTextStyle { $0.content = "天天开心" }
        XCTAssertTrue(session.finishText())
        let amended = try XCTUnwrap(session.document?.layers.first { $0.id == textLayer.id })
        XCTAssertEqual(amended.liveText?.style.content, "天天开心")
        XCTAssertEqual(amended.liveText?.style.boxSize, box)
        XCTAssertEqual(amended.transform.origin, noteOrigin)

        // 4. Save .comp, reopen in fresh workspace, verify live text/sticker & identical PNG pixels.
        let project = root.appendingPathComponent("Card.comp", isDirectory: true)
        let saved = try await cardTab.controller.save(to: project)
        XCTAssertTrue(saved)
        let before = try await exportPNG(session, to: root.appendingPathComponent("Before.png"))
        XCTAssertEqual([before.width, before.height], [1500, 1000])

        let reopenedWorkspace = ProjectWorkspace()
        let opened = await reopenedWorkspace.open(project)
        XCTAssertTrue(opened)
        let reopenedLayers = try XCTUnwrap(reopenedWorkspace.current.session.document?.layers)
        XCTAssertTrue(reopenedLayers.contains { $0.liveText?.style.content == "天天开心" })
        XCTAssertEqual(reopenedLayers.filter { PhotoSticker.isStickerLayerName($0.name) }.count, 1)
        let reopened = try await exportPNG(reopenedWorkspace.current.session, to: root.appendingPathComponent("After.png"))
        XCTAssertEqual(try pixels(reopened), try pixels(before))
        XCTAssertEqual(try Data(contentsOf: source), original)
    }

    @MainActor
    private func exportPNG(_ session: EditorSession, to url: URL) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        try await ImageExporter.shared.exportPNG(snapshot, to: url)
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    private func pixels(_ image: CGImage) throws -> Data {
        let bitmap = try BrushRaster.context(width: image.width, height: image.height, mask: false)
        BrushRaster.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height), mask: false, context: bitmap)
        return Data(bytes: try XCTUnwrap(bitmap.data), count: bitmap.bytesPerRow * image.height)
    }

    private func writePhoto(to url: URL) throws {
        let bitmap = try BrushRaster.context(width: 420, height: 280, mask: false)
        bitmap.setFillColor(red: 0.72, green: 0.83, blue: 0.91, alpha: 1)
        bitmap.fill(CGRect(x: 0, y: 0, width: 420, height: 280))
        bitmap.setFillColor(red: 0.62, green: 0.35, blue: 0.23, alpha: 1)
        bitmap.fillEllipse(in: CGRect(x: 130, y: 65, width: 160, height: 145))
        let image = try XCTUnwrap(bitmap.makeImage())
        let output = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(output))
    }
}
