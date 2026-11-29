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
    func testStickerLivePreviewCancelCommitTransformReeditUndoRedoCompReopenAndExport() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("table.png")
        try writeSolidPhoto(to: source, width: 420, height: 280, r: 0.24, g: 0.34, b: 0.52)
        let originalBytes = try Data(contentsOf: source)

        let recorder = StickerEventRecorder()
        let session = PhotoEditingSession(
            draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("Drafts", isDirectory: true))
        )
        session.onSubstantiveProjectSaved = { event in recorder.record(event) }

        let imported = await session.importPhoto(from: source)
        XCTAssertTrue(imported)
        let baselineImage = try await renderCurrentImage(of: session)
        let baselineRGBA = try rgbaBytes(of: baselineImage)

        // 1. Live preview & cancel leaves pixels untouched and produces zero undo entries.
        session.beginNewStickerLayer(.birthdayCake)
        XCTAssertTrue(session.isEditingSticker)
        let previewImage = try await renderCurrentImage(of: session)
        XCTAssertNotEqual(try rgbaBytes(of: previewImage), baselineRGBA)

        session.cancelStickerTool()
        XCTAssertFalse(session.isEditingSticker)
        XCTAssertEqual(session.undoCount, 0)
        XCTAssertTrue(session.stickerLayers.isEmpty)
        let afterCancel = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterCancel), baselineRGBA)

        // 2. Commit birthday cake sticker at top-right -> 1 undo step, pixels changed, transparent corners preserve backdrop.
        session.beginNewStickerLayer(.birthdayCake)
        session.placeActiveSticker(at: .topRight)
        session.updateStickerConfiguration {
            $0.scale = 0.40
            $0.rotationDegrees = 0
            $0.opacity = 1.0
        }
        session.commitStickerTool()
        XCTAssertFalse(session.isEditingSticker)
        XCTAssertEqual(session.undoCount, 1)
        XCTAssertEqual(session.stickerLayers.count, 1)
        XCTAssertEqual(session.stickerLayers.first?.sticker, .birthdayCake)

        let placedImage = try await renderCurrentImage(of: session)
        let placedRGBA = try rgbaBytes(of: placedImage)
        XCTAssertNotEqual(placedRGBA, baselineRGBA)
        // Bottom-left corner of photo remains untouched backdrop color (blue > red).
        XCTAssertEqual(placedRGBA[(270 * 420 + 10) * 4], baselineRGBA[(270 * 420 + 10) * 4])

        // 3. Re-edit sticker: switch to golden crown, rotate 25 deg, scale 50%, opacity 80%, move to bottom-left.
        let stickerID = try XCTUnwrap(session.stickerLayers.first?.id)
        session.beginEditingStickerLayer(id: stickerID)
        XCTAssertTrue(session.isEditingExistingSticker)
        session.updateStickerConfiguration {
            $0.sticker = .goldenCrown
            $0.scale = 0.50
            $0.rotationDegrees = 25
            $0.opacity = 0.80
        }
        session.placeActiveSticker(at: .bottomLeft)
        session.commitStickerTool()
        XCTAssertEqual(session.undoCount, 2)
        XCTAssertEqual(session.stickerLayers.first?.sticker, .goldenCrown)

        let transformedImage = try await renderCurrentImage(of: session)
        let transformedRGBA = try rgbaBytes(of: transformedImage)
        XCTAssertNotEqual(transformedRGBA, placedRGBA)

        // 4. Undo & Redo step cleanly between sticker states.
        session.undo()
        let afterUndo = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterUndo), placedRGBA)
        session.redo()
        let afterRedo = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterRedo), transformedRGBA)

        // 5. Save .comp project -> emits memory callback, reopen keeps sticker layer editable & pixels identical.
        let savedProject = root.appendingPathComponent("decorated.comp", isDirectory: true)
        let saved = await session.saveProject(to: savedProject)
        XCTAssertTrue(saved)
        XCTAssertEqual(recorder.events.count, 1)

        let reopenedSession = PhotoEditingSession(
            draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("DraftsReopen", isDirectory: true))
        )
        let reopened = await reopenedSession.openProject(at: savedProject)
        XCTAssertTrue(reopened)
        XCTAssertEqual(reopenedSession.stickerLayers.count, 1)
        XCTAssertEqual(reopenedSession.stickerLayers.first?.sticker, .goldenCrown)

        let reopenedID = try XCTUnwrap(reopenedSession.stickerLayers.first?.id)
        reopenedSession.beginEditingStickerLayer(id: reopenedID)
        XCTAssertEqual(reopenedSession.stickerConfiguration.sticker, .goldenCrown)
        XCTAssertEqual(reopenedSession.stickerConfiguration.rotationWholeDegrees, 25)
        XCTAssertEqual(reopenedSession.stickerConfiguration.opacityPercentage, 80)
        reopenedSession.cancelStickerTool()

        let reopenedImage = try await renderCurrentImage(of: reopenedSession)
        XCTAssertEqual(try rgbaBytes(of: reopenedImage), transformedRGBA)

        // 6. Full-resolution PNG export matches canvas pixels exactly.
        let exportedPNG = root.appendingPathComponent("decorated.png")
        let exported = await reopenedSession.exportImage(format: .png, quality: 1.0, to: exportedPNG)
        XCTAssertTrue(exported)
        let decodedExport = try decodeImage(at: exportedPNG)
        XCTAssertEqual(decodedExport.width, 420)
        XCTAssertEqual(decodedExport.height, 280)
        XCTAssertEqual(try rgbaBytes(of: decodedExport), transformedRGBA)

        // 7. Delete sticker -> undoable and restores baseline backdrop.
        reopenedSession.deleteStickerLayer(id: reopenedID)
        XCTAssertTrue(reopenedSession.stickerLayers.isEmpty)
        let afterDelete = try await renderCurrentImage(of: reopenedSession)
        XCTAssertEqual(try rgbaBytes(of: afterDelete), baselineRGBA)
        reopenedSession.undo()
        XCTAssertEqual(reopenedSession.stickerLayers.count, 1)

        // Source photo stays strictly read-only.
        XCTAssertEqual(try Data(contentsOf: source), originalBytes)
    }

    // MARK: - Helpers

    @MainActor
    private func renderCurrentImage(of session: PhotoEditingSession) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.editor.projectSnapshot())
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
