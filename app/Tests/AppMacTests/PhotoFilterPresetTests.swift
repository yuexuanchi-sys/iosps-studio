import BirthdayCore
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

@MainActor
private final class FilterEventRecorder {
    var events: [PhotoProjectSavedEvent] = []
    func record(_ event: PhotoProjectSavedEvent) { events.append(event) }
}

final class PhotoFilterPresetTests: XCTestCase {
    func testCubeParserRejectsMalformedInputs() {
        XCTAssertThrowsError(try ParsedCubeLUT.parse("TITLE \"Missing Size\"\n0 0 0\n")) { error in
            XCTAssertEqual(error as? CubeLUTError, .invalidHeader)
        }
        XCTAssertThrowsError(try ParsedCubeLUT.parse("LUT_3D_SIZE 2\n0 0 0\n1 1 1\n")) { error in
            XCTAssertEqual(error as? CubeLUTError, .entryCountMismatch(expected: 8, actual: 2))
        }
        XCTAssertThrowsError(try ParsedCubeLUT.parse("LUT_3D_SIZE 2\n0 0 bad\n")) { error in
            XCTAssertEqual(error as? CubeLUTError, .malformedEntry(2))
        }
    }

    func testAllTwelveBundledCubeLUTsParseProduceDistinctDirectionalOutputsAndInterpolateIntensity() throws {
        XCTAssertEqual(PhotoFilterPreset.allCases.count, 12)

        // 1. Every bundled .cube LUT resolves, parses to 17^3, and caches cleanly.
        let expectedBytes = 17 * 17 * 17 * 4 * MemoryLayout<Float>.size
        for preset in PhotoFilterPreset.allCases {
            let url = try XCTUnwrap(preset.bundledURL(), "Missing bundled LUT for \(preset.rawValue)")
            let parsed = try CubeLUTCache.lut(for: preset)
            XCTAssertEqual(parsed.dimension, 17, preset.rawValue)
            XCTAssertEqual(parsed.rgbaFloatData.count, expectedBytes, preset.rawValue)
            let cached = try CubeLUTCache.lut(at: url)
            XCTAssertEqual(cached, parsed, preset.rawValue)
        }

        // 2. Render synthetic color chart across all 12 presets and verify uniqueness & identity.
        let chart = try makeColorChart(width: 150, height: 60)
        let baselineRGBA = try rgbaBytes(of: chart)

        let originalNil = try PhotoLUTFilterSettings(preset: nil, intensity: 1.0).apply(to: chart)
        XCTAssertEqual(try rgbaBytes(of: originalNil), baselineRGBA)

        let zeroIntensity = try PhotoLUTFilterSettings(preset: .birthdayCandle, intensity: 0.0).apply(to: chart)
        XCTAssertEqual(try rgbaBytes(of: zeroIntensity), baselineRGBA)

        var renderedImages: [PhotoFilterPreset: CGImage] = [:]
        var uniqueOutputs: Set<Data> = []
        for preset in PhotoFilterPreset.allCases {
            let out = try PhotoLUTFilterSettings(preset: preset, intensity: 1.0).apply(to: chart)
            let rgba = try rgbaBytes(of: out)
            XCTAssertNotEqual(rgba, baselineRGBA, "Preset \(preset.rawValue) should modify chart pixels")
            renderedImages[preset] = out
            uniqueOutputs.insert(rgba)
        }
        XCTAssertEqual(uniqueOutputs.count, 12, "All 12 LUT presets must produce distinct outputs")

        // Chart patches (each 30x60): [0] black(0,0,0), [1] mid-gray(128,128,128), [2] red(200,70,70), [3] green(70,185,95), [4] blue(70,115,210).
        let blackRect = CGRect(x: 5, y: 10, width: 20, height: 40)
        let midRect = CGRect(x: 35, y: 10, width: 20, height: 40)
        let redRect = CGRect(x: 65, y: 10, width: 20, height: 40)
        let greenRect = CGRect(x: 95, y: 10, width: 20, height: 40)
        let blueRect = CGRect(x: 125, y: 10, width: 20, height: 40)

        // Classic BW converts colorful patches to neutral monochrome.
        let bwImage = try XCTUnwrap(renderedImages[.classicBW])
        for rect in [redRect, greenRect, blueRect] {
            let mean = try meanRGB(of: bwImage, in: rect)
            XCTAssertLessThanOrEqual(abs(mean.r - mean.g), 3.0)
            XCTAssertLessThanOrEqual(abs(mean.r - mean.b), 3.0)
        }

        // Warm presets warm mid-gray (R > B).
        let warmPaperMid = try meanRGB(of: try XCTUnwrap(renderedImages[.warmPaper]), in: midRect)
        XCTAssertGreaterThan(warmPaperMid.r - warmPaperMid.b, 15.0)
        let candleMid = try meanRGB(of: try XCTUnwrap(renderedImages[.birthdayCandle]), in: midRect)
        XCTAssertGreaterThan(candleMid.r - candleMid.b, 25.0)

        // Nordic Cool cools mid-gray (B > R).
        let nordicMid = try meanRGB(of: try XCTUnwrap(renderedImages[.nordicCool]), in: midRect)
        XCTAssertGreaterThan(nordicMid.b - nordicMid.r, 25.0)

        // Vintage Fade lifts pure black noticeably above 15 on all channels.
        let vintageBlack = try meanRGB(of: try XCTUnwrap(renderedImages[.vintageFade]), in: blackRect)
        XCTAssertGreaterThan(vintageBlack.r, 15.0)
        XCTAssertGreaterThan(vintageBlack.g, 15.0)
        XCTAssertGreaterThan(vintageBlack.b, 15.0)

        // 3. 50% intensity interpolates strictly between original (0%) and full preset (100%).
        let halfCandle = try PhotoLUTFilterSettings(preset: .birthdayCandle, intensity: 0.5).apply(to: chart)
        let halfRGBA = try rgbaBytes(of: halfCandle)
        let fullRGBA = try rgbaBytes(of: try XCTUnwrap(renderedImages[.birthdayCandle]))
        XCTAssertNotEqual(halfRGBA, baselineRGBA)
        XCTAssertNotEqual(halfRGBA, fullRGBA)

        let halfMid = try meanRGB(of: halfCandle, in: midRect)
        let halfWarmth = halfMid.r - halfMid.b
        let fullWarmth = candleMid.r - candleMid.b
        XCTAssertGreaterThan(halfWarmth, fullWarmth * 0.35)
        XCTAssertLessThan(halfWarmth, fullWarmth * 0.65)
    }

    @MainActor
    func testSessionFilterPreviewCompareCancelApplyUndoRedoSaveReopenAndMemoryCallback() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("birthday-photo.png")
        try writePNG(try makeColorChart(width: 150, height: 60), to: source)
        let originalBytes = try Data(contentsOf: source)

        let recorder = FilterEventRecorder()
        let session = PhotoEditingSession(
            draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("Drafts", isDirectory: true))
        )
        session.onSubstantiveProjectSaved = { event in recorder.record(event) }

        let imported = await session.importPhoto(from: source)
        XCTAssertTrue(imported)
        let baselineImage = try await renderCurrentImage(of: session)
        let baselineRGBA = try rgbaBytes(of: baselineImage)

        // Open filter presets, select preset, adjust intensity, compare original, reset to original, cancel -> 0 undo.
        session.beginFilterPresets()
        XCTAssertTrue(session.isAdjustingFilter)
        XCTAssertTrue(session.isAdjustingColor)
        XCTAssertNil(session.lutFilterSettings.preset)
        XCTAssertTrue(session.lutFilterSettings.isIdentity)

        session.selectFilterPreset(.warmPaper)
        XCTAssertEqual(session.lutFilterSettings.preset, .warmPaper)
        XCTAssertEqual(session.lutFilterSettings.intensityPercentage, 100)

        session.updateFilterIntensity(0.6)
        XCTAssertEqual(session.lutFilterSettings.intensityPercentage, 60)

        session.setComparingOriginal(true)
        XCTAssertTrue(session.isComparingOriginal)
        XCTAssertEqual(session.lutFilterSettings.preset, .warmPaper)
        session.setComparingOriginal(false)
        XCTAssertFalse(session.isComparingOriginal)

        session.selectFilterPreset(nil)
        XCTAssertTrue(session.lutFilterSettings.isIdentity)

        session.selectFilterPreset(.nordicCool)
        session.cancelActiveAdjustment()
        XCTAssertFalse(session.isAdjustingFilter)
        XCTAssertEqual(session.undoCount, 0)
        let afterCancel = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterCancel), baselineRGBA)

        // Committing with no preset selected (identity) adds zero undo entries.
        session.beginFilterPresets()
        await session.commitActiveAdjustment()
        XCTAssertFalse(session.isAdjustingFilter)
        XCTAssertEqual(session.undoCount, 0)

        // Committing a preset at 85% intensity adds exactly 1 undo step, supports undo/redo & save/reopen.
        session.beginFilterPresets()
        session.selectFilterPreset(.birthdayCandle)
        session.updateFilterIntensity(0.85)
        await session.commitActiveAdjustment()
        XCTAssertFalse(session.isAdjustingFilter)
        XCTAssertEqual(session.undoCount, 1)

        let filteredImage = try await renderCurrentImage(of: session)
        let filteredRGBA = try rgbaBytes(of: filteredImage)
        XCTAssertNotEqual(filteredRGBA, baselineRGBA)

        session.undo()
        let afterUndo = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterUndo), baselineRGBA)

        session.redo()
        let afterRedo = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterRedo), filteredRGBA)

        let savedProject = root.appendingPathComponent("filtered.comp", isDirectory: true)
        let saved = await session.saveProject(to: savedProject)
        XCTAssertTrue(saved)
        XCTAssertEqual(recorder.events.count, 1)

        let reopenedSession = PhotoEditingSession(
            draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("DraftsReopen", isDirectory: true))
        )
        let reopened = await reopenedSession.openProject(at: savedProject)
        XCTAssertTrue(reopened)
        let reopenedImage = try await renderCurrentImage(of: reopenedSession)
        XCTAssertEqual(try rgbaBytes(of: reopenedImage), filteredRGBA)
        XCTAssertEqual(try Data(contentsOf: source), originalBytes)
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

    private func meanRGB(of image: CGImage, in rect: CGRect) throws -> RGBMean {
        let data = try rgbaBytes(of: image)
        let width = image.width
        let minX = max(0, Int(rect.minX))
        let maxX = min(width, Int(rect.maxX))
        let minY = max(0, Int(rect.minY))
        let maxY = min(image.height, Int(rect.maxY))
        var rSum = 0.0, gSum = 0.0, bSum = 0.0, count = 0.0
        for y in minY..<maxY {
            for x in minX..<maxX {
                let offset = (y * width + x) * 4
                rSum += Double(data[offset])
                gSum += Double(data[offset + 1])
                bSum += Double(data[offset + 2])
                count += 1
            }
        }
        return RGBMean(r: rSum / max(1, count), g: gSum / max(1, count), b: bSum / max(1, count))
    }

    private func makeColorChart(width: Int, height: Int) throws -> CGImage {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let bands: [(CGFloat, CGFloat, CGFloat)] = [
            (0.0 / 255.0, 0.0 / 255.0, 0.0 / 255.0),
            (128.0 / 255.0, 128.0 / 255.0, 128.0 / 255.0),
            (200.0 / 255.0, 70.0 / 255.0, 70.0 / 255.0),
            (70.0 / 255.0, 185.0 / 255.0, 95.0 / 255.0),
            (70.0 / 255.0, 115.0 / 255.0, 210.0 / 255.0),
        ]
        let bandWidth = width / bands.count
        for (index, rgb) in bands.enumerated() {
            context.setFillColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
            let x = index * bandWidth
            let w = index == bands.count - 1 ? width - x : bandWidth
            context.fill(CGRect(x: x, y: 0, width: w, height: height))
        }
        return try XCTUnwrap(context.makeImage())
    }

    private func writePNG(_ image: CGImage, to url: URL) throws {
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
