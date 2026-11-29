import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class PhotoBeautyTests: XCTestCase {
    @MainActor
    func testLocalAdjustmentsComparisonAndProjectRoundTrip() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "astronaut", withExtension: "png", subdirectory: "PhotoBeautyFixtures"
        ))
        let original = try Data(contentsOf: source)
        let session = PhotoEditingSession(draftStore: PhotoDraftRecoveryStore(directory: directory.appendingPathComponent("Draft")))
        let imported = await session.importPhoto(from: source)
        XCTAssertTrue(imported)
        let baseline = try await render(session)
        let baselineBytes = try pixels(of: baseline)

        await session.beginBeautyTool()
        XCTAssertTrue(session.isAdjustingBeauty, session.errorMessage ?? "Expected a detected face")
        let face = try XCTUnwrap(session.beautySettings.faces.first)
        XCTAssertGreaterThanOrEqual(face.protectedRegions.count, 3)
        session.updateBeautySettings {
            $0.smoothing = 0.9
            $0.brightening = 0
        }
        let filteredSource = try XCTUnwrap(session.editor.activeLayer?.asset?.image)
        var filterSettings = FilterSettings()
        filterSettings.portraitBeauty = session.beautySettings
        let smooth = try PixelFilter.run(FilterJob(kind: .portraitBeauty, image: filteredSource, settings: filterSettings,
                                                  scale: 1, selection: nil, mapping: .identity))
        XCTAssertNotEqual(try pixels(of: smooth), baselineBytes)
        session.setComparingOriginal(true)
        XCTAssertTrue(session.isComparingOriginal)
        session.setComparingOriginal(false)
        session.updateBeautySettings {
            $0.smoothing = 0
            $0.brightening = 0
        }
        await session.commitActiveAdjustment()
        XCTAssertEqual(session.undoCount, 0)
        let reset = try await render(session)
        XCTAssertEqual(try pixels(of: reset), baselineBytes)

        await session.beginBeautyTool()
        session.updateBeautySettings {
            $0.smoothing = 0
            $0.brightening = 0.9
        }
        session.cancelActiveAdjustment()
        XCTAssertEqual(session.undoCount, 0)
        let cancelled = try await render(session)
        XCTAssertEqual(try pixels(of: cancelled), baselineBytes)

        await session.beginBeautyTool()
        session.updateBeautySettings {
            $0.smoothing = 0
            $0.brightening = 0.9
        }
        await session.commitActiveAdjustment()
        XCTAssertEqual(session.undoCount, 1)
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
        session.undo()
        let undone = try await render(session)
        XCTAssertEqual(try pixels(of: undone), baselineBytes)
        session.redo()
        let redone = try await render(session)
        XCTAssertEqual(try pixels(of: redone), adjustedBytes)

        let project = directory.appendingPathComponent("Portrait.comp")
        let saved = await session.saveProject(to: project)
        XCTAssertTrue(saved)
        let reopened = await session.openProject(at: project)
        XCTAssertTrue(reopened)
        let output = directory.appendingPathComponent("Portrait.png")
        let exported = await session.exportImage(format: .png, quality: 1, to: output)
        XCTAssertTrue(exported)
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
        let session = PhotoEditingSession(draftStore: PhotoDraftRecoveryStore(directory: directory.appendingPathComponent("Draft")))
        let imported = await session.importPhoto(from: source)
        XCTAssertTrue(imported)
        await session.beginBeautyTool()
        XCTAssertFalse(session.isAdjustingBeauty)
        XCTAssertNotNil(session.errorMessage)
        XCTAssertEqual(session.undoCount, 0)
    }

    @MainActor
    private func render(_ session: PhotoEditingSession) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.editor.projectSnapshot())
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
