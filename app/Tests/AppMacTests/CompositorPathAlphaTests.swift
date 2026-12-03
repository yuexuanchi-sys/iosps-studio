import CoreGraphics
import Foundation
import XCTest
@testable import IOSPS

final class CompositorPathAlphaTests: XCTestCase {
    @MainActor
    func testBezierPathAndNamedAlphaPixelsSurviveUndoAndProjectRoundTrip() async throws {
        let editor = EditorSession()
        XCTAssertTrue(editor.createNewProject(width: 80, height: 60))
        let pathID = UUID()
        let corner = PenNode(point: CGPoint(x: 9, y: 8))
        let curve = PenNode(point: CGPoint(x: 64, y: 10),
                            incoming: CGPoint(x: 55, y: 0), outgoing: CGPoint(x: 72, y: 20))
        var trace = PenPath(id: pathID, name: "轮廓", nodes: [corner, curve, PenNode(point: CGPoint(x: 36, y: 51))],
                            isClosed: true)
        editor.setPenPath(trace)
        XCTAssertEqual(editor.penPaths, [trace])
        trace.nodes[0].point.x += 5
        editor.setPenPath(trace)
        editor.undo()
        XCTAssertEqual(editor.penPaths.first?.nodes[0], corner)
        editor.redo()
        XCTAssertEqual(editor.penPaths.first, trace)

        editor.selectPenPath(trace.id)
        var soft = try XCTUnwrap(editor.selection)
        soft.feather = 3
        editor.setSelection(soft, name: "羽化选区")
        let named = try XCTUnwrap(editor.storeAlphaChannel(named: "主体边缘"))
        let before = try XCTUnwrap(soft.coverage(width: 80, height: 60).dataProvider?.data) as Data
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("轮廓.comp")
        try await ProjectStore.shared.save(XCTUnwrap(editor.projectSnapshot()), to: file)
        let snapshot = try await ProjectStore.shared.load(from: file)
        let restored = EditorSession()
        restored.installProject(snapshot, from: file)
        XCTAssertEqual(restored.penPaths, [trace])
        XCTAssertNil(restored.selection)

        restored.loadAlphaChannel(named.id, mode: .replace)
        let selection = try XCTUnwrap(restored.selection)
        let actual = try XCTUnwrap(selection.coverage(width: 80, height: 60).dataProvider?.data) as Data
        XCTAssertEqual(actual, before)
        restored.renameAlphaChannel(named.id, name: "保留轮廓")
        XCTAssertEqual(restored.namedAlphaChannels.first?.name, "保留轮廓")
        restored.loadAlphaChannel(named.id, mode: .subtract)
        XCTAssertTrue(restored.selection?.isEmpty == true)
        restored.loadAlphaChannel(named.id, mode: .add)
        XCTAssertTrue(restored.selection?.path.contains(CGPoint(x: 35, y: 23)) == true)
        restored.removeAlphaChannel(named.id)
        XCTAssertTrue(restored.namedAlphaChannels.isEmpty)
        restored.undo()
        XCTAssertEqual(restored.namedAlphaChannels.first?.id, named.id)
        restored.applyPenMask(pathID)
        XCTAssertNotNil(restored.activeLayer?.mask?.vectorOutline)
        let mask = try XCTUnwrap(restored.activeLayer?.mask?.asset.image)
        XCTAssertEqual(mask.width, 80)
        XCTAssertEqual(mask.height, 60)
        restored.undo()
        XCTAssertNil(restored.activeLayer?.mask)
    }

    @MainActor
    func testRefinementBuildsSoftCoverageAndKeepsTheOriginalLayer() async throws {
        let editor = EditorSession()
        let size = CGSize(width: 72, height: 56)
        let surface = try BrushRaster.context(width: 72, height: 56, mask: false)
        surface.setFillColor(red: 0.91, green: 0.05, blue: 0.36, alpha: 1)
        surface.fill(CGRect(origin: .zero, size: size))
        surface.setFillColor(red: 0.18, green: 0.76, blue: 0.32, alpha: 1)
        surface.fill(CGRect(x: 17, y: 15, width: 38, height: 26))
        let source = try XCTUnwrap(surface.makeImage())
        editor.insert(ImportedImage(image: source, thumbnail: source, name: "边缘样本"))
        let selection = DocumentSelection(path: CGPath(ellipseIn: CGRect(x: 14, y: 11, width: 45, height: 34),
                                                        transform: nil))
        editor.setSelection(selection, name: "样本选区")
        let job = try XCTUnwrap(editor.selectionRefinementJob())
        let request = SelectionRefinement(radius: 2, smoothness: 1, feather: 3, shift: -1, decontaminates: true)
        let result = try await SelectionRefiner.shared.prepare(job, options: request)
        let pixels = try XCTUnwrap(result.mask.asset.image.dataProvider?.data) as Data
        XCTAssertTrue(pixels.contains(0))
        XCTAssertTrue(pixels.contains { (5...245).contains($0) })
        XCTAssertTrue(editor.applyRefinedSelection(job, result: result))
        let layers = try XCTUnwrap(editor.document?.layers)
        XCTAssertEqual(layers.count, 2)
        XCTAssertFalse(layers[0].isVisible)
        XCTAssertTrue(layers[0].asset?.image === source)
        XCTAssertNotNil(layers[1].mask)
        XCTAssertEqual(editor.activeLayerID, layers[1].id)
        editor.undo()
        XCTAssertEqual(editor.document?.layers.count, 1)
        XCTAssertTrue(editor.activeLayer?.isVisible == true)
        XCTAssertEqual(editor.selection, selection)
    }
}
