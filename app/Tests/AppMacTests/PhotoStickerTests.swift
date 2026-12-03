import BirthdayCore
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

@MainActor
private final class StickerEventRecorder {
    var events: [PhotoProjectSavedEvent] = []
    func record(_ event: PhotoProjectSavedEvent) { events.append(event) }
}

final class PhotoStickerTests: XCTestCase {
    func testAllTwelveBundledBirthdayStickersDecodeAsDistinctTransparent256RGBAPNGs() throws {
        XCTAssertEqual(PhotoSticker.allCases.count, 12)
        var uniquePayloads: Set<Data> = []

        for sticker in PhotoSticker.allCases {
            let url = try XCTUnwrap(sticker.bundledURL(), "Missing bundled sticker \(sticker.rawValue)")
            let image = try PhotoStickerCache.image(for: sticker)
            XCTAssertEqual(image.width, 256, sticker.rawValue)
            XCTAssertEqual(image.height, 256, sticker.rawValue)

            let rgba = try rgbaBytes(of: image)
            uniquePayloads.insert(rgba)

            // Corners must be transparent (alpha == 0) while interior has opaque sticker art.
            XCTAssertEqual(rgba[3], 0, "Top-left corner of \(sticker.rawValue) should be transparent")
            let bottomRightAlphaOffset = ((256 * 256) - 1) * 4 + 3
            XCTAssertEqual(rgba[bottomRightAlphaOffset], 0, "Bottom-right corner of \(sticker.rawValue) should be transparent")

            var opaquePixels = 0
            for i in stride(from: 3, to: rgba.count, by: 4) where rgba[i] > 200 {
                opaquePixels += 1
            }
            XCTAssertGreaterThan(opaquePixels, 4_000, "Sticker \(sticker.rawValue) should have visible artwork")

            // Cache returns the exact same CGImage instance on repeated lookup.
            let cached = try PhotoStickerCache.image(at: url, name: sticker.rawValue)
            XCTAssertTrue(cached === image)
        }

        XCTAssertEqual(uniquePayloads.count, 12, "All 12 birthday stickers must be visually distinct")
    }

    @MainActor
    func testStickerNativeLayerInsertionTransformOpacityUndoRedoCompReopenAndExport() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("table.png")
        try writeSolidPhoto(to: source, width: 420, height: 280, r: 0.24, g: 0.34, b: 0.52)
        let originalBytes = try Data(contentsOf: source)

        let recorder = StickerEventRecorder()
        let workspace = ProjectWorkspace()
        workspace.onSubstantiveProjectSaved = { event in recorder.record(event) }
        await workspace.receive([source])
        let session = workspace.current.session
        let baselineImage = try await renderCurrentImage(of: session)
        let baselineRGBA = try rgbaBytes(of: baselineImage)

        // 1. Insert birthday cake sticker -> clean Chinese name, selects Move tool with transform controls.
        let stickerID = try XCTUnwrap(session.insertSticker(.birthdayCake))
        XCTAssertEqual(session.tool, .move)
        XCTAssertTrue(session.showsTransformControls)
        XCTAssertEqual(session.activeLayerID, stickerID)
        XCTAssertEqual(session.activeLayer?.name, "贴纸 · 生日蛋糕")
        XCTAssertEqual(session.history.undoCount, 1)

        let placedImage = try await renderCurrentImage(of: session)
        let placedRGBA = try rgbaBytes(of: placedImage)
        XCTAssertNotEqual(placedRGBA, baselineRGBA)
        XCTAssertEqual(placedRGBA[(270 * 420 + 10) * 4], baselineRGBA[(270 * 420 + 10) * 4])

        // 2. Transform (move/rotate) and adjust opacity directly as a standard Compositor layer.
        session.beginTransform(persistent: true)
        session.transformEdit?.draft.origin = CGPoint(x: 36, y: 28)
        session.transformEdit?.draft.rotation = 25
        session.commitTransform()
        session.setLayerOpacity(0.8)
        session.finishOpacityEdit()

        let transformedImage = try await renderCurrentImage(of: session)
        let transformedRGBA = try rgbaBytes(of: transformedImage)
        XCTAssertNotEqual(transformedRGBA, placedRGBA)

        // 3. Undo & Redo step cleanly.
        session.undo()
        session.undo()
        let afterUndo = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterUndo), placedRGBA)
        session.redo()
        session.redo()
        let afterRedo = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterRedo), transformedRGBA)

        // 4. Save .comp -> emits memory callback, reopen preserves sticker layer & exact pixels.
        let savedProject = root.appendingPathComponent("decorated.comp", isDirectory: true)
        let saved = try await workspace.current.controller.save(to: savedProject)
        XCTAssertTrue(saved)
        XCTAssertEqual(recorder.events.count, 1)

        let reopenedWorkspace = ProjectWorkspace()
        let reopened = await reopenedWorkspace.open(savedProject)
        XCTAssertTrue(reopened)
        let reopenedSession = reopenedWorkspace.current.session
        let reopenedStickers = (reopenedSession.document?.layers ?? []).filter { PhotoSticker.isStickerLayerName($0.name) }
        XCTAssertEqual(reopenedStickers.count, 1)
        XCTAssertEqual(reopenedStickers.first?.name, "贴纸 · 生日蛋糕")
        let reopenedImage = try await renderCurrentImage(of: reopenedSession)
        XCTAssertEqual(try rgbaBytes(of: reopenedImage), transformedRGBA)

        // 5. Full-resolution PNG export matches canvas pixels exactly.
        let exportedPNG = root.appendingPathComponent("decorated.png")
        try await ImageExporter.shared.exportPNG(try XCTUnwrap(reopenedSession.projectSnapshot()), to: exportedPNG)
        let decodedExport = try decodeImage(at: exportedPNG)
        XCTAssertEqual(decodedExport.width, 420)
        XCTAssertEqual(decodedExport.height, 280)
        XCTAssertEqual(try rgbaBytes(of: decodedExport), transformedRGBA)

        // 6. Delete sticker -> undoable and restores baseline backdrop.
        reopenedSession.selectLayer(try XCTUnwrap(reopenedStickers.first?.id))
        reopenedSession.deleteLayerOrMask()
        let afterDelete = try await renderCurrentImage(of: reopenedSession)
        XCTAssertEqual(try rgbaBytes(of: afterDelete), baselineRGBA)
        reopenedSession.undo()
        XCTAssertEqual(reopenedSession.document?.layers.filter { PhotoSticker.isStickerLayerName($0.name) }.count, 1)

        XCTAssertEqual(try Data(contentsOf: source), originalBytes)
    }

    // MARK: - Helpers

    @MainActor
    private func renderCurrentImage(of session: EditorSession) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        return try await ImageExporter.shared.render(snapshot).image
    }

    private func decodeImage(at url: URL) throws -> CGImage {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    private func rgbaBytes(of image: CGImage) throws -> Data {
        let width = image.width
        let height = image.height
        let bytesPerRow = width * 4
        var buffer = Data(count: bytesPerRow * height)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        try buffer.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let context = CGContext(
                    data: base, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                throw ExportError.render
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return buffer
    }

    private func writeSolidPhoto(to url: URL, width: Int, height: Int, r: CGFloat, g: CGFloat, b: CGFloat) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: r, green: g, blue: b, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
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
