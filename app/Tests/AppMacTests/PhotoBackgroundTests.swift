import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class PhotoBackgroundTests: XCTestCase {
    @MainActor
    func testVisionCutoutNativeVectorGradientPhotoBackgroundsOverlayProtectionAndRoundTrip() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "chelsea", withExtension: "png", subdirectory: "PhotoBackgroundFixtures"
        ))
        let originalBytes = try Data(contentsOf: fixture)

        let workspace = ProjectWorkspace()
        await workspace.receive([fixture])
        let session = workspace.current.session
        let source = try XCTUnwrap(session.document?.layers.first?.asset?.image)
        let baseline = try await render(session)

        // 1. One-click cutout attaches an editable LayerMask without altering original source pixels.
        let cut = await session.runOneClickCutout(quality: .basic)
        XCTAssertTrue(cut, session.brushError ?? "Vision must produce a usable foreground")
        XCTAssertTrue(session.showsCutoutEdgeRefineBar)
        XCTAssertEqual(session.currentBackgroundChoice, .transparent)
        XCTAssertEqual(session.history.undoCount, 1)
        let foreground = try await render(session)
        let alpha = try alphaExtremes(of: foreground)
        XCTAssertLessThan(alpha.min, 16)
        XCTAssertGreaterThan(alpha.max, 240)

        // Edge soften runs in 1 undoable step.
        session.softenCutoutMaskEdge(radius: 1.5)
        XCTAssertEqual(session.history.undoCount, 2)
        session.undo()
        XCTAssertEqual(session.history.undoCount, 1)

        // 2. Replace with solid sky background -> native vector shape layer with clean Chinese name.
        let appliedSky = await session.applyBackgroundChoice(.sky)
        XCTAssertTrue(appliedSky)
        XCTAssertEqual(session.currentBackgroundChoice, .sky)
        let skyLayer = try XCTUnwrap(session.document?.layers.first)
        XCTAssertEqual(skyLayer.name, "背景 · 浅蓝")
        XCTAssertNotNil(skyLayer.liveShape)
        XCTAssertFalse(skyLayer.name.contains("IOSPS."))
        let painted = try await render(session)
        XCTAssertEqual(try alphaExtremes(of: painted).min, 255)
        XCTAssertTrue(session.cutoutBaseLayer?.asset?.image === source)

        // 3. Switch to native gradient background -> live gradient layer with clean Chinese name.
        let appliedGradient = await session.applyBackgroundChoice(.warmGradient)
        XCTAssertTrue(appliedGradient)
        XCTAssertEqual(session.currentBackgroundChoice, .warmGradient)
        let gradientLayer = try XCTUnwrap(session.document?.layers.first)
        XCTAssertEqual(gradientLayer.name, "背景 · 暖霞渐变")
        XCTAssertNotNil(gradientLayer.liveGradient)
        XCTAssertFalse(gradientLayer.name.contains("IOSPS."))

        // Undo returns cleanly to sky background.
        session.undo()
        XCTAssertEqual(session.currentBackgroundChoice, .sky)
        let afterUndo = try await render(session)
        XCTAssertEqual(try rgba(afterUndo), try rgba(painted))

        // 4. Failed local photo background preserves existing background; valid photo background replaces cleanly.
        let failedPhoto = await session.applyBackgroundChoice(.photo, photoURL: root.appendingPathComponent("missing.png"))
        XCTAssertFalse(failedPhoto)
        session.brushError = nil
        XCTAssertEqual(session.currentBackgroundChoice, .sky)

        let loadedPhoto = await session.applyBackgroundChoice(.photo, photoURL: fixture)
        XCTAssertTrue(loadedPhoto)
        XCTAssertEqual(session.currentBackgroundChoice, .photo)
        XCTAssertEqual(session.document?.layers.first?.name, "背景照片")
        session.undo()
        XCTAssertEqual(session.currentBackgroundChoice, .sky)

        // 5. Save .comp, reopen, and export full-size PNG matching pixels exactly.
        let project = root.appendingPathComponent("Cutout.comp", isDirectory: true)
        let saved = try await workspace.current.controller.save(to: project)
        XCTAssertTrue(saved)

        let reopenedWorkspace = ProjectWorkspace()
        let opened = await reopenedWorkspace.open(project)
        XCTAssertTrue(opened)
        let reopened = reopenedWorkspace.current.session
        XCTAssertEqual(reopened.currentBackgroundChoice, .sky)
        let snapshot = try XCTUnwrap(reopened.projectSnapshot())
        let output = root.appendingPathComponent("Cutout.png")
        try await ImageExporter.shared.exportPNG(snapshot, to: output)
        let imageSource = try XCTUnwrap(CGImageSourceCreateWithURL(output as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imageSource, 0, nil))
        XCTAssertEqual(image.width, 451)
        XCTAssertEqual(image.height, 300)
        XCTAssertEqual(try rgba(image), try rgba(painted))
        XCTAssertEqual(try Data(contentsOf: fixture), originalBytes)

        // 6. Overlays (text + sticker) stay strictly intact above base photo when replacing background.
        _ = reopened.applyTextStylePreset(.warmGold)
        _ = reopened.finishText()
        _ = reopened.insertSticker(.birthdayCake)
        let overlays = try XCTUnwrap(reopened.document?.layers.suffix(2))
        XCTAssertEqual(overlays.count, 2)
        let appliedIvory = await reopened.applyBackgroundChoice(.ivory)
        XCTAssertTrue(appliedIvory)
        XCTAssertEqual(reopened.document?.layers.suffix(2), overlays)

        // Restoring original background removes cutout mask.
        reopened.restoreCutoutBackground()
        XCTAssertNil(reopened.cutoutBaseLayer?.mask)
        _ = baseline
    }

    @MainActor
    private func render(_ session: EditorSession) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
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
