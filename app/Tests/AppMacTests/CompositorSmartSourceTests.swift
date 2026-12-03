import CoreGraphics
import Foundation
import XCTest
@testable import IOSPS

final class CompositorSmartSourceTests: XCTestCase {
    @MainActor
    func testSmartFilterOrderMaskSourceReplacementAndReopen() async throws {
        let editor = EditorSession()
        let source = try artwork(first: CGColor(red: 0.82, green: 0.25, blue: 0.13, alpha: 1))
        editor.insert(source)
        let original = try XCTUnwrap(editor.activeLayer)
        XCTAssertTrue(editor.useEmbeddedSmartSource())
        var stack = try XCTUnwrap(editor.activeLayer?.smartSource)
        let sharpen = SmartFilterStage(parameters: .sharpen(amount: 175, radius: 2))
        let blur = SmartFilterStage(parameters: .blur(radius: 4, keepsTransparency: true))
        stack.record.stages = [sharpen, blur]
        let appliedFilters = await editor.updateSmartSource(stack)
        XCTAssertTrue(appliedFilters)
        let first = try XCTUnwrap(editor.activeLayer?.asset?.image.dataProvider?.data) as Data

        stack.record.stages.reverse()
        stack.record.stages[0].mask.strokes.append(SmartMaskStroke(points: [CGPoint(x: 0.5, y: 0.5)], radius: 0.22, reveals: false))
        let reorderedFilters = await editor.updateSmartSource(stack)
        XCTAssertTrue(reorderedFilters)
        let second = try XCTUnwrap(editor.activeLayer?.asset?.image.dataProvider?.data) as Data
        XCTAssertNotEqual(first, second)
        XCTAssertTrue(editor.activeLayer?.smartSource?.source.image === source.image)

        let replacement = try artwork(first: CGColor(red: 0.13, green: 0.24, blue: 0.82, alpha: 1))
        stack.source = replacement
        let replacedSource = await editor.updateSmartSource(stack)
        XCTAssertTrue(replacedSource)
        XCTAssertEqual(editor.activeLayer?.transform, original.transform)
        XCTAssertEqual(editor.activeLayer?.mask, original.mask)
        XCTAssertTrue(editor.activeLayer?.smartSource?.source.image === replacement.image)

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("智能源.comp")
        try await ProjectStore.shared.save(XCTUnwrap(editor.projectSnapshot()), to: url)
        let snapshot = try await ProjectStore.shared.load(from: url)
        let reopened = EditorSession()
        reopened.installProject(snapshot, from: url)
        XCTAssertEqual(reopened.activeLayer?.smartSource?.record.stages, stack.record.stages)
        var changed = try XCTUnwrap(reopened.activeLayer?.smartSource)
        changed.record.stages[0].isEnabled = false
        let updatedReopened = await reopened.updateSmartSource(changed)
        XCTAssertTrue(updatedReopened)
        XCTAssertEqual(reopened.activeLayer?.smartSource?.record.stages[0].isEnabled, false)
        reopened.undo()
        XCTAssertEqual(reopened.activeLayer?.smartSource?.record.stages[0].isEnabled, true)
    }

    @MainActor
    func testMissingLinkedFileKeepsCachedPixelsAndCanBeRelocated() async throws {
        let source = try artwork(first: CGColor(red: 0.8, green: 0.3, blue: 0.05, alpha: 1))
        let replacement = try artwork(first: CGColor(red: 0.05, green: 0.3, blue: 0.8, alpha: 1))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let oldURL = directory.appendingPathComponent("原图.png")
        let newURL = directory.appendingPathComponent("新图.png")
        let originalBytes = try await ImageExporter.shared.pngData(ExportRaster(image: source.image))
        let replacedBytes = try await ImageExporter.shared.pngData(ExportRaster(image: replacement.image))
        try originalBytes.write(to: oldURL)
        try replacedBytes.write(to: newURL)

        let editor = EditorSession()
        editor.insert(source)
        XCTAssertTrue(editor.useEmbeddedSmartSource())
        let stack = try XCTUnwrap(editor.activeLayer?.smartSource)
        let linked = try await SmartSourceRenderer.shared.replace(stack, with: oldURL, linked: true)
        let imported = await editor.updateSmartSource(linked)
        XCTAssertTrue(imported)
        let bookmark = try XCTUnwrap(editor.activeLayer?.smartSource?.record.link)
        let available = await SmartSourceRenderer.shared.linkExists(bookmark)
        XCTAssertTrue(available)

        let project = directory.appendingPathComponent("链接.comp")
        try await ProjectStore.shared.save(XCTUnwrap(editor.projectSnapshot()), to: project)
        try FileManager.default.removeItem(at: oldURL)
        let missing = await SmartSourceRenderer.shared.linkExists(bookmark)
        XCTAssertFalse(missing)
        let reopened = EditorSession()
        reopened.installProject(try await ProjectStore.shared.load(from: project), from: project)
        let cached = try XCTUnwrap(reopened.activeLayer?.smartSource)
        XCTAssertEqual(cached.record.link, bookmark)
        let originalPixels = try XCTUnwrap(BrushRaster.copy(linked.source.image).makeImage()?.dataProvider?.data) as Data
        let cachedPixels = try XCTUnwrap(BrushRaster.copy(cached.source.image).makeImage()?.dataProvider?.data) as Data
        XCTAssertEqual(cachedPixels, originalPixels)
        let relocated = try await SmartSourceRenderer.shared.replace(cached, with: newURL, linked: true)
        let updated = await reopened.updateSmartSource(relocated)
        XCTAssertTrue(updated)
        XCTAssertEqual(reopened.activeLayer?.smartSource?.record.link?.name, "新图.png")
        XCTAssertEqual(try Data(contentsOf: newURL), replacedBytes)
    }

    private func artwork(first: CGColor) throws -> ImportedImage {
        let context = try BrushRaster.context(width: 56, height: 44, mask: false)
        context.setFillColor(first)
        context.fill(CGRect(x: 0, y: 0, width: 56, height: 44))
        context.setFillColor(red: 0.07, green: 0.88, blue: 0.39, alpha: 1)
        context.fill(CGRect(x: 14, y: 8, width: 13, height: 27))
        let pixels = try XCTUnwrap(context.makeImage())
        return ImportedImage(image: pixels, thumbnail: pixels, name: "智能滤镜样本")
    }
}
