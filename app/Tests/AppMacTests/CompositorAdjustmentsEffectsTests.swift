import AppKit
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class CompositorAdjustmentsEffectsTests: XCTestCase {
    @MainActor
    func testQuickAdjustmentsKeepLegacySRGBPixelsAndParameters() async throws {
        let (session, directory) = try await openFixture()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try XCTUnwrap(session.activeLayer)
        let baseline = try await renderedPixels(session)
        let revision = session.history.currentRevision

        session.beginBasicAdjustmentLayer()
        let firstEdit = try XCTUnwrap(session.filterEdit)
        XCTAssertTrue(firstEdit.settings.basicAdjustments.isIdentity)
        let unchanged = try await renderedPixels(session)
        XCTAssertEqual(unchanged, baseline)
        await session.commitFilter()
        XCTAssertEqual(session.history.currentRevision, revision)
        XCTAssertEqual(session.activeLayerID, source.id)

        session.beginBasicAdjustmentLayer()
        var settings = try XCTUnwrap(session.filterEdit).settings
        for preset in BasicAdjustmentPreset.allCases {
            settings.basicAdjustments = preset.adjustments
            session.updateFilter(settings, preview: true)
            let actual = try await renderedPixels(session)
            if preset == .original { XCTAssertEqual(actual, baseline) }
            else { XCTAssertNotEqual(actual, baseline, "Expected visible changes for \(preset)") }
        }
        session.updateFilter(settings, preview: false)
        let original = try await renderedPixels(session)
        XCTAssertEqual(original, baseline)
        session.updateFilter(settings, preview: true)
        let adjusted = try await renderedPixels(session)
        await session.commitFilter()
        let id = try XCTUnwrap(session.activeLayerID)
        XCTAssertEqual(session.activeLayer?.adjustment?.basicAdjustments, settings.basicAdjustments)
        XCTAssertTrue(session.document?.layers.first(where: { $0.id == source.id })?.asset?.image === source.asset?.image)
        session.undo()
        let undone = try await renderedPixels(session)
        XCTAssertEqual(undone, baseline)
        session.redo()
        let redone = try await renderedPixels(session)
        XCTAssertEqual(redone, adjusted)
        XCTAssertEqual(session.activeLayerID, id)

        session.adjustmentEditingID = id
        await session.beginAdjustmentEditing(id)
        XCTAssertEqual(session.filterEdit?.settings.basicAdjustments, settings.basicAdjustments)
        settings.basicAdjustments = .init()
        session.updateFilter(settings, preview: true)
        let reset = try await renderedPixels(session)
        XCTAssertEqual(reset, baseline)
        session.cancelFilter()
        let cancelled = try await renderedPixels(session)
        XCTAssertEqual(cancelled, adjusted)
    }

    @MainActor
    private func openFixture() async throws -> (EditorSession, URL) {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("Color Ramp.png")
        let color = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(data: nil, width: 256, height: 96, bitsPerComponent: 8, bytesPerRow: 0,
            space: color, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        for x in 0..<256 {
            let gray = CGFloat(x) / 255
            context.setFillColor(CGColor(srgbRed: gray, green: gray, blue: gray, alpha: 1))
            context.fill(CGRect(x: x, y: 0, width: 1, height: 64))
        }
        context.setFillColor(CGColor(srgbRed: 0.72, green: 0.36, blue: 0.2, alpha: 0.65))
        context.fill(CGRect(x: 32, y: 64, width: 176, height: 24))
        let image = try XCTUnwrap(context.makeImage())
        let output = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(output))
        let editor = EditorSession()
        await editor.importImages([url])
        XCTAssertNotNil(editor.document)
        return (editor, directory)
    }

    @MainActor
    private func renderedPixels(_ session: EditorSession) async throws -> Data {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let image = try await ImageExporter.shared.render(snapshot).image
        let context = try BrushRaster.context(width: image.width, height: image.height, mask: false)
        BrushRaster.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height), mask: false, context: context)
        return Data(bytes: try XCTUnwrap(context.data), count: context.bytesPerRow * context.height)
    }
}
