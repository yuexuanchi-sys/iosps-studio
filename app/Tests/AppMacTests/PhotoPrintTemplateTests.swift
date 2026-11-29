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
    func testBundledLayoutsPreviewHistoryEditableLayersAndExport() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("photo.png")
        try writePhoto(to: source)
        let original = try Data(contentsOf: source)
        let session = PhotoEditingSession(draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("Draft")))
        let imported = await session.importPhoto(from: source)
        XCTAssertTrue(imported)

        await session.beginPrintTemplate()
        XCTAssertTrue(session.canApplyPrintTemplate, session.errorMessage ?? "Template preview failed")
        XCTAssertEqual(session.printTemplates.map(\.kind), [.poster, .poster, .card, .card])
        XCTAssertEqual([session.pixelWidth, session.pixelHeight], [1200, 1500])
        session.selectPrintTemplate("starlight-card")
        XCTAssertEqual([session.pixelWidth, session.pixelHeight], [1500, 1000])
        session.updatePrintHeading("生日快乐")
        session.updatePrintMessage("愿岁岁欢喜")
        session.setPrintIncludesSticker(false)
        XCTAssertEqual(session.stickerLayers.count, 0)
        XCTAssertEqual(session.undoCount, 0)
        session.cancelPrintTemplate()
        XCTAssertEqual([session.pixelWidth, session.pixelHeight], [420, 280])
        XCTAssertEqual(session.undoCount, 0)

        await session.beginPrintTemplate()
        session.commitPrintTemplate()
        let poster = try await export(session, to: root.appendingPathComponent("Poster.png"))
        XCTAssertEqual([poster.width, poster.height], [1200, 1500])
        session.undo()

        await session.beginPrintTemplate()
        session.selectPrintTemplate("keepsake-card")
        session.updatePrintMessage("愿岁岁欢喜")
        XCTAssertEqual(session.stickerLayers.count, 1)
        session.commitPrintTemplate()
        XCTAssertEqual(session.undoCount, 1)
        XCTAssertEqual([session.pixelWidth, session.pixelHeight], [1500, 1000])
        session.undo()
        XCTAssertEqual([session.pixelWidth, session.pixelHeight], [420, 280])
        session.redo()
        XCTAssertEqual([session.pixelWidth, session.pixelHeight], [1500, 1000])

        let text = try XCTUnwrap(session.textLayers.first { $0.content == "愿岁岁欢喜" })
        let layer = try XCTUnwrap(session.editor.document?.layers.first { $0.id == text.id })
        let box = try XCTUnwrap(layer.liveText?.style.boxSize)
        let noteOrigin = layer.transform.origin
        session.beginEditingTextLayer(id: text.id)
        session.updateTextConfiguration { $0.content = "天天开心" }
        session.commitTextTool()
        XCTAssertEqual(session.textLayers.first?.content, "天天开心")
        let amended = try XCTUnwrap(session.editor.document?.layers.first { $0.id == text.id })
        XCTAssertEqual(amended.liveText?.style.boxSize, box)
        XCTAssertEqual(amended.transform.origin, noteOrigin)

        let project = root.appendingPathComponent("Card.comp")
        let saved = await session.saveProject(to: project)
        XCTAssertTrue(saved)
        let before = try await export(session, to: root.appendingPathComponent("Before.png"))
        XCTAssertEqual([before.width, before.height], [1500, 1000])
        let opened = await session.openProject(at: project)
        XCTAssertTrue(opened)
        XCTAssertTrue(session.textLayers.contains { $0.content == "天天开心" })
        XCTAssertEqual(session.stickerLayers.count, 1)
        let reopened = try await export(session, to: root.appendingPathComponent("After.png"))
        XCTAssertEqual(try pixels(reopened), try pixels(before))
        XCTAssertEqual(try Data(contentsOf: source), original)
    }

    @MainActor
    private func export(_ session: PhotoEditingSession, to url: URL) async throws -> CGImage {
        let success = await session.exportImage(format: .png, quality: 1, to: url)
        XCTAssertTrue(success)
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
