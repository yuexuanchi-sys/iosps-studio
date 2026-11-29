import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import XCTest
@testable import IOSPS

final class PhotoBackgroundTests: XCTestCase {
    @MainActor
    func testVisionTransparencyReplacementHistoryAndFullSizeExport() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "chelsea", withExtension: "png", subdirectory: "PhotoBackgroundFixtures"
        ))
        let originalBytes = try Data(contentsOf: fixture)
        let session = makeSession(in: root, name: "Draft")
        let imported = await session.importPhoto(from: fixture)
        XCTAssertTrue(imported)
        let source = try XCTUnwrap(session.editor.document?.layers.first?.asset?.image)
        let baseline = try await render(session)

        await session.beginBackgroundTool()
        XCTAssertTrue(session.canApplyBackground, session.errorMessage ?? "Vision must produce a usable foreground")
        XCTAssertEqual(session.backgroundChoice, .transparent)
        XCTAssertEqual(session.undoCount, 0)
        let foreground = try await render(session)
        let alpha = try alphaExtremes(of: foreground)
        XCTAssertLessThan(alpha.min, 16)
        XCTAssertGreaterThan(alpha.max, 240)
        session.cancelBackgroundTool()
        let cancelled = try await render(session)
        XCTAssertEqual(try rgba(cancelled), try rgba(baseline))

        await session.beginBackgroundTool()
        session.previewBackground(.sky)
        let painted = try await render(session)
        XCTAssertEqual(try alphaExtremes(of: painted).min, 255)
        XCTAssertEqual(session.undoCount, 0)
        session.commitBackgroundTool()
        XCTAssertEqual(session.undoCount, 1)
        XCTAssertTrue(session.editor.document?.layers.last?.asset?.image === source)
        session.undo()
        let undone = try await render(session)
        XCTAssertEqual(try rgba(undone), try rgba(baseline))
        session.redo()
        let redone = try await render(session)
        XCTAssertEqual(try rgba(redone), try rgba(painted))

        await session.beginBackgroundTool()
        let failed = await session.previewBackgroundPhoto(from: root.appendingPathComponent("missing.png"))
        XCTAssertFalse(failed)
        let afterFailure = try await render(session)
        XCTAssertEqual(try rgba(afterFailure), try rgba(painted))
        let loaded = await session.previewBackgroundPhoto(from: fixture)
        XCTAssertTrue(loaded)
        XCTAssertEqual(session.backgroundChoice, .photo)
        session.cancelBackgroundTool()
        XCTAssertEqual(session.undoCount, 1)

        let project = root.appendingPathComponent("Cutout.comp")
        let saved = await session.saveProject(to: project)
        XCTAssertTrue(saved)
        let reopened = makeSession(in: root, name: "Reopened")
        let opened = await reopened.openProject(at: project)
        XCTAssertTrue(opened)
        let output = root.appendingPathComponent("Cutout.png")
        let exported = await reopened.exportImage(format: .png, quality: 1, to: output)
        XCTAssertTrue(exported)
        let imageSource = try XCTUnwrap(CGImageSourceCreateWithURL(output as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imageSource, 0, nil))
        XCTAssertEqual(image.width, 451)
        XCTAssertEqual(image.height, 300)
        XCTAssertEqual(try rgba(image), try rgba(painted))
        XCTAssertEqual(try Data(contentsOf: fixture), originalBytes)

        reopened.beginNewTextLayer()
        reopened.updateTextConfiguration { $0.content = "留念" }
        reopened.commitTextTool()
        reopened.beginNewStickerLayer()
        reopened.commitStickerTool()
        let overlays = try XCTUnwrap(reopened.editor.document?.layers.suffix(2))
        XCTAssertEqual(overlays.count, 2)
        await reopened.beginBackgroundTool()
        reopened.previewBackground(.ivory)
        reopened.commitBackgroundTool()
        XCTAssertEqual(reopened.editor.document?.layers.suffix(2), overlays)
        XCTAssertEqual(reopened.undoCount, 3)
    }

    @MainActor
    private func makeSession(in directory: URL, name: String) -> PhotoEditingSession {
        PhotoEditingSession(draftStore: PhotoDraftRecoveryStore(directory: directory.appendingPathComponent(name)))
    }

    @MainActor
    private func render(_ session: PhotoEditingSession) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.editor.projectSnapshot())
        return try await ImageExporter.shared.render(snapshot).image
    }

    private func alphaExtremes(of image: CGImage) throws -> (min: UInt8, max: UInt8) {
        let bytes = try rgba(image)
        let alpha = stride(from: 3, to: bytes.count, by: 4).map { bytes[$0] }
        return (try XCTUnwrap(alpha.min()), try XCTUnwrap(alpha.max()))
    }

    private func rgba(_ image: CGImage) throws -> Data {
        let colorSpace = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: image.width * 4, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let pixels = try XCTUnwrap(context.data)
        return Data(bytes: pixels, count: context.bytesPerRow * image.height)
    }
}
