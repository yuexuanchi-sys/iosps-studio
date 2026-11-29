import BirthdayCore
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

@MainActor
private final class PaintEventRecorder {
    var events: [PhotoProjectSavedEvent] = []
    func record(_ event: PhotoProjectSavedEvent) { events.append(event) }
}

final class PhotoDoodleMosaicTests: XCTestCase {
    @MainActor
    func testDoodleAndMosaicLocalizedStrokesUndoRedoBaseLayerTargetingSaveReopenAndExport() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("checker-scene.png")
        try writeSceneWithFineCheckerboard(to: source, width: 320, height: 240)
        let originalBytes = try Data(contentsOf: source)

        let recorder = PaintEventRecorder()
        let session = PhotoEditingSession(
            draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("Drafts", isDirectory: true))
        )
        session.onSubstantiveProjectSaved = { event in recorder.record(event) }

        let imported = await session.importPhoto(from: source)
        XCTAssertTrue(imported)
        let baselineImage = try await renderCurrentImage(of: session)
        let baselineRGBA = try rgbaBytes(of: baselineImage)

        // Check baseline high-frequency gradient in lower half (fine 2px black/white checkerboard).
        let baseLowerGrad = try meanAdjacentHorizontalGradient(of: baselineImage, in: CGRect(x: 90, y: 170, width: 140, height: 20))
        XCTAssertGreaterThan(baseLowerGrad, 80.0, "Checkerboard should have high baseline pixel gradient")

        // 1. Add a text layer first, then enter Doodle tool -> must automatically target the base photo layer.
        session.beginNewTextLayer()
        session.updateTextConfiguration {
            $0.content = "留念"
            $0.fontSize = 24
        }
        session.placeActiveText(at: .top)
        session.commitTextTool()
        XCTAssertEqual(session.undoCount, 1)
        let afterTextImage = try await renderCurrentImage(of: session)
        let afterTextRGBA = try rgbaBytes(of: afterTextImage)

        // 2. Doodle stroke in bold rose red across y = 85 (x = 70...250).
        session.beginPaintTool(mode: .doodle)
        XCTAssertTrue(session.isPainting)
        XCTAssertEqual(session.paintConfiguration.mode, .doodle)
        session.updatePaintConfiguration {
            $0.brushSize = 26
            $0.opacity = 1.0
            $0.hardness = 1.0
            $0.red = 0.86
            $0.green = 0.24
            $0.blue = 0.30
        }
        session.applyPaintStroke(points: [
            CGPoint(x: 70, y: 85),
            CGPoint(x: 160, y: 85),
            CGPoint(x: 250, y: 85),
        ])
        XCTAssertEqual(session.undoCount, 2)

        let afterDoodleImage = try await renderCurrentImage(of: session)
        let afterDoodleRGBA = try rgbaBytes(of: afterDoodleImage)
        XCTAssertNotEqual(afterDoodleRGBA, afterTextRGBA)

        // Painted region turned rose red (R strongly exceeds B), while untouched corner (4, 130) stays byte-identical.
        let strokeRGB = try meanRGB(of: afterDoodleImage, in: CGRect(x: 110, y: 78, width: 100, height: 14))
        XCTAssertGreaterThan(strokeRGB.r - strokeRGB.b, 100.0, "Doodle stroke should lay down rose color")
        XCTAssertEqual(
            patchBytes(of: afterDoodleRGBA, width: 320, rect: CGRect(x: 4, y: 130, width: 24, height: 24)),
            patchBytes(of: afterTextRGBA, width: 320, rect: CGRect(x: 4, y: 130, width: 24, height: 24))
        )

        session.updatePaintConfiguration { $0.erasesPixels = true }
        session.applyPaintStroke(points: [CGPoint(x: 140, y: 85), CGPoint(x: 180, y: 85)])
        XCTAssertEqual(session.undoCount, 3)
        let erased = try await renderCurrentImage(of: session)
        let erasedRGBA = try rgbaBytes(of: erased)
        let centerAlpha = (85 * 320 + 160) * 4 + 3
        XCTAssertEqual(erasedRGBA[centerAlpha], 0)
        XCTAssertEqual(erasedRGBA[centerAlpha - 80 * 4], 255)
        session.undo()
        let restoredDoodle = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: restoredDoodle), afterDoodleRGBA)

        // 3. Switch to Mosaic brush and stroke across lower checkerboard at y = 180 (x = 70...250).
        session.setPaintMode(.mosaic)
        XCTAssertEqual(session.paintConfiguration.mode, .mosaic)
        session.updatePaintConfiguration {
            $0.brushSize = 48
            $0.mosaicBlockSize = 18
        }
        session.applyPaintStroke(points: [
            CGPoint(x: 70, y: 180),
            CGPoint(x: 160, y: 180),
            CGPoint(x: 250, y: 180),
        ])
        XCTAssertEqual(session.undoCount, 3)

        let afterMosaicImage = try await renderCurrentImage(of: session)
        let afterMosaicRGBA = try rgbaBytes(of: afterMosaicImage)
        XCTAssertNotEqual(afterMosaicRGBA, afterDoodleRGBA)

        // Mosaic drastically reduces fine pixel-to-pixel checkerboard gradient inside the stroked strip,
        // while the untouched lower-left checkerboard corner stays byte-for-byte identical.
        let mosaickedGrad = try meanAdjacentHorizontalGradient(of: afterMosaicImage, in: CGRect(x: 90, y: 170, width: 140, height: 20))
        XCTAssertLessThan(mosaickedGrad, baseLowerGrad * 0.4, "Mosaic stroke must collapse fine texture into blocks (was \(baseLowerGrad), now \(mosaickedGrad))")
        XCTAssertEqual(
            patchBytes(of: afterMosaicRGBA, width: 320, rect: CGRect(x: 4, y: 130, width: 24, height: 24)),
            patchBytes(of: afterDoodleRGBA, width: 320, rect: CGRect(x: 4, y: 130, width: 24, height: 24))
        )

        // 4. Per-stroke Undo & Redo step cleanly back through Mosaic and Doodle.
        session.undo()
        XCTAssertEqual(session.undoCount, 2)
        let afterUndoMosaic = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterUndoMosaic), afterDoodleRGBA)

        session.undo()
        XCTAssertEqual(session.undoCount, 1)
        let afterUndoDoodle = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterUndoDoodle), afterTextRGBA)

        session.redo()
        session.redo()
        XCTAssertEqual(session.undoCount, 3)
        let afterRedoBoth = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterRedoBoth), afterMosaicRGBA)

        session.finishPaintTool()
        XCTAssertFalse(session.isPainting)

        // 5. Save .comp project -> emits memory callback, reopen & full-res PNG export match pixels exactly.
        let savedProject = root.appendingPathComponent("painted.comp", isDirectory: true)
        let saved = await session.saveProject(to: savedProject)
        XCTAssertTrue(saved)
        XCTAssertEqual(recorder.events.count, 1)

        let reopenedSession = PhotoEditingSession(
            draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("DraftsReopen", isDirectory: true))
        )
        let reopened = await reopenedSession.openProject(at: savedProject)
        XCTAssertTrue(reopened)
        let reopenedImage = try await renderCurrentImage(of: reopenedSession)
        XCTAssertEqual(try rgbaBytes(of: reopenedImage), afterMosaicRGBA)

        let exportedPNG = root.appendingPathComponent("painted.png")
        let exported = await reopenedSession.exportImage(format: .png, quality: 1.0, to: exportedPNG)
        XCTAssertTrue(exported)
        let decodedExport = try decodeImage(at: exportedPNG)
        XCTAssertEqual(decodedExport.width, 320)
        XCTAssertEqual(decodedExport.height, 240)
        XCTAssertEqual(try rgbaBytes(of: decodedExport), afterMosaicRGBA)

        // Source photo stays strictly read-only.
        XCTAssertEqual(try Data(contentsOf: source), originalBytes)
        XCTAssertNotEqual(afterMosaicRGBA, baselineRGBA)
    }

    // MARK: - Helpers

    private struct RGBMean {
        let r: Double
        let g: Double
        let b: Double
    }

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

    private func patchBytes(of rgba: Data, width: Int, rect: CGRect) -> Data {
        var out = Data()
        let minX = Int(rect.minX), maxX = Int(rect.maxX)
        let minY = Int(rect.minY), maxY = Int(rect.maxY)
        for y in minY..<maxY {
            let start = (y * width + minX) * 4
            let end = (y * width + maxX) * 4
            out.append(rgba[start..<end])
        }
        return out
    }

    private func meanRGB(of image: CGImage, in rect: CGRect) throws -> RGBMean {
        let data = try rgbaBytes(of: image)
        let width = image.width
        var rSum = 0.0, gSum = 0.0, bSum = 0.0, count = 0.0
        for y in Int(rect.minY)..<Int(rect.maxY) {
            for x in Int(rect.minX)..<Int(rect.maxX) {
                let offset = (y * width + x) * 4
                rSum += Double(data[offset])
                gSum += Double(data[offset + 1])
                bSum += Double(data[offset + 2])
                count += 1
            }
        }
        return RGBMean(r: rSum / max(1, count), g: gSum / max(1, count), b: bSum / max(1, count))
    }

    private func meanAdjacentHorizontalGradient(of image: CGImage, in rect: CGRect) throws -> Double {
        let data = try rgbaBytes(of: image)
        let width = image.width
        var total = 0.0, count = 0.0
        for y in Int(rect.minY)..<Int(rect.maxY) {
            for x in Int(rect.minX)..<(Int(rect.maxX) - 1) {
                let o1 = (y * width + x) * 4
                let o2 = (y * width + x + 1) * 4
                total += abs(Double(data[o1]) - Double(data[o2]))
                count += 1
            }
        }
        return total / max(1, count)
    }

    private func writeSceneWithFineCheckerboard(to url: URL, width: Int, height: Int) throws {
        let bytesPerRow = width * 4
        var buf = [UInt8](repeating: 255, count: bytesPerRow * height)
        for y in 0..<height {
            for x in 0..<width {
                let offset = y * bytesPerRow + x * 4
                if y < height / 2 {
                    buf[offset] = 235
                    buf[offset + 1] = 225
                    buf[offset + 2] = 205
                } else {
                    // 2x2 high-frequency black/white checkerboard in lower half
                    let bright = (((x / 2) + (y / 2)) % 2) == 0
                    let v: UInt8 = bright ? 235 : 20
                    buf[offset] = v
                    buf[offset + 1] = v
                    buf[offset + 2] = v
                }
                buf[offset + 3] = 255
            }
        }
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let image: CGImage = try buf.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let ctx = CGContext(
                    data: base, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ),
                  let made = ctx.makeImage() else {
                throw ExportError.render
            }
            return made
        }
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
