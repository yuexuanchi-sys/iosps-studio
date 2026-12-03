import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class PhotoBeautyTests: XCTestCase {
    @MainActor
    func testLocalAdjustmentsReeditableRasterFilterAndProjectRoundTrip() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "astronaut", withExtension: "png", subdirectory: "PhotoBeautyFixtures"
        ))
        let original = try Data(contentsOf: source)

        let workspace = ProjectWorkspace()
        await workspace.receive([source])
        let session = workspace.current.session
        let baseline = try await render(session)
        let baselineBytes = try pixels(of: baseline)

        // 1. Offline Vision face detection launches portrait beauty with protected eye/brow/lip regions.
        let started = await session.beginPortraitBeauty(initialPreset: .natural)
        XCTAssertTrue(started, session.brushError ?? "Expected a detected face")
        XCTAssertEqual(session.filterEdit?.kind, .portraitBeauty)
        let face = try XCTUnwrap(session.filterEdit?.settings.portraitBeauty.faces.first)
        XCTAssertGreaterThanOrEqual(face.protectedRegions.count, 3)

        // Smoothness changes skin pixels.
        var smoothSettings = try XCTUnwrap(session.filterEdit?.settings)
        smoothSettings.portraitBeauty.smoothing = 0.9
        smoothSettings.portraitBeauty.brightening = 0
        let filteredSource = try XCTUnwrap(session.activeLayer?.asset?.image)
        let smooth = try PixelFilter.run(FilterJob(kind: .portraitBeauty, image: filteredSource, settings: smoothSettings,
                                                   scale: 1, selection: nil, mapping: .identity))
        XCTAssertNotEqual(try pixels(of: smooth), baselineBytes)

        // Cancel leaves pixels identical and adds zero undo entries.
        session.cancelFilter()
        XCTAssertNil(session.filterEdit)
        XCTAssertEqual(session.history.undoCount, 0)
        let cancelled = try await render(session)
        XCTAssertEqual(try pixels(of: cancelled), baselineBytes)

        // 2. Commit brightening beauty edit -> 1 undo step, saves EditableRasterFilter, protects eyes/lips.
        let started2 = await session.beginPortraitBeauty(initialPreset: .fresh)
        XCTAssertTrue(started2)
        var brightSettings = try XCTUnwrap(session.filterEdit?.settings)
        brightSettings.portraitBeauty.smoothing = 0
        brightSettings.portraitBeauty.brightening = 0.9
        session.updateFilter(brightSettings, preview: true)
        await session.commitFilter()
        XCTAssertNil(session.filterEdit)
        XCTAssertEqual(session.history.undoCount, 1)
        XCTAssertNotNil(session.activeLayer?.editableFilter)

        let adjusted = try await render(session)
        let adjustedBytes = try pixels(of: adjusted)
        XCTAssertNotEqual(adjustedBytes, baselineBytes)
        XCTAssertEqual(adjustedBytes.prefix(64), baselineBytes.prefix(64))
        for protected in face.protectedRegions {
            let x = max(0, min(baseline.width - 1, Int(protected.midX * CGFloat(baseline.width))))
            let y = max(0, min(baseline.height - 1, Int((1 - protected.midY) * CGFloat(baseline.height))))
            let pixel = (y * baseline.width + x) * 4
            for channel in pixel..<(pixel + 3) {
                XCTAssertLessThanOrEqual(abs(Int(adjustedBytes[channel]) - Int(baselineBytes[channel])), 3)
            }
        }
        let originalEnergy = baselineBytes.enumerated().reduce(0) { $0 + ($1.offset % 4 == 3 ? 0 : Int($1.element)) }
        let adjustedEnergy = adjustedBytes.enumerated().reduce(0) { $0 + ($1.offset % 4 == 3 ? 0 : Int($1.element)) }
        XCTAssertGreaterThan(adjustedEnergy, originalEnergy)

        // Undo & Redo step cleanly.
        session.undo()
        let undone = try await render(session)
        XCTAssertEqual(try pixels(of: undone), baselineBytes)
        session.redo()
        let redone = try await render(session)
        XCTAssertEqual(try pixels(of: redone), adjustedBytes)

        // 3. Re-opening portrait beauty restores saved parameters non-destructively from EditableRasterFilter.
        let reopenedEdit = await session.beginPortraitBeauty()
        XCTAssertTrue(reopenedEdit)
        XCTAssertEqual(session.filterEdit?.settings.portraitBeauty.brightening ?? 0, 0.9, accuracy: 0.01)
        session.cancelFilter()

        // 4. Save .comp project, reopen in a fresh workspace, and export PNG matching pixels identically.
        let project = directory.appendingPathComponent("Portrait.comp", isDirectory: true)
        let saved = try await workspace.current.controller.save(to: project)
        XCTAssertTrue(saved)

        let reopenedWorkspace = ProjectWorkspace()
        let opened = await reopenedWorkspace.open(project)
        XCTAssertTrue(opened)
        XCTAssertNotNil(reopenedWorkspace.current.session.activeLayer?.editableFilter)
        let snapshot = try XCTUnwrap(reopenedWorkspace.current.session.projectSnapshot())
        let output = directory.appendingPathComponent("Portrait.png")
        try await ImageExporter.shared.exportPNG(snapshot, to: output)
        let imageSource = try XCTUnwrap(CGImageSourceCreateWithURL(output as CFURL, nil))
        let exportedImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imageSource, 0, nil))
        XCTAssertEqual(exportedImage.width, 512)
        XCTAssertEqual(exportedImage.height, 512)
        XCTAssertEqual(try pixels(of: exportedImage), adjustedBytes)
        XCTAssertEqual(try Data(contentsOf: source), original)
    }

    @MainActor
    func testNoFaceDoesNotStartPreviewOrEditHistory() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("solid.png")
        let context = try BrushRaster.context(width: 320, height: 240, mask: false)
        context.setFillColor(red: 0.3, green: 0.5, blue: 0.7, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
        let image = try XCTUnwrap(context.makeImage())
        let output = try XCTUnwrap(CGImageDestinationCreateWithURL(source as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(output))

        let workspace = ProjectWorkspace()
        await workspace.receive([source])
        let session = workspace.current.session
        let started = await session.beginPortraitBeauty()
        XCTAssertFalse(started)
        XCTAssertNil(session.filterEdit)
        XCTAssertNotNil(session.brushError)
        XCTAssertEqual(session.history.undoCount, 0)
    }

    @MainActor
    private func render(_ session: EditorSession) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        return try await ImageExporter.shared.render(snapshot).image
    }

    private func pixels(of image: CGImage) throws -> Data {
        let context = try BrushRaster.context(width: image.width, height: image.height, mask: false)
        BrushRaster.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height), mask: false, context: context)
        let data = try XCTUnwrap(context.data)
        var bytes = Data(capacity: image.width * image.height * 4)
        for row in 0..<image.height {
            bytes.append(data.advanced(by: row * context.bytesPerRow).assumingMemoryBound(to: UInt8.self), count: image.width * 4)
        }
        return bytes
    }
}
