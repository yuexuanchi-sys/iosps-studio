import CoreGraphics
import Foundation
import ImageIO
import XCTest
@testable import IOSPS

final class CompositorTransformGeometryTests: XCTestCase {
    @MainActor
    func testTenPercentProjectRetainsSourceDetailAtOneHundredPercent() async throws {
        let editor = EditorSession()
        editor.createDocument(width: 40, height: 30)
        let id = try insert(CGRect(x: 0, y: 0, width: 40, height: 30), into: editor)
        let original = try layer(id, in: editor)
        let source = try pixels(XCTUnwrap(original.asset?.image))
        let originalExport = try await exportedPixels(editor)
        XCTAssertEqual(originalExport, source)

        try scale(editor, percent: 10)
        let small = try layer(id, in: editor)
        XCTAssertEqual(small.transform.size, CGSize(width: 4, height: 3))
        XCTAssertEqual(small.transform.center, original.transform.center)
        XCTAssertEqual(try pixels(XCTUnwrap(small.asset?.image)), source)
        let smallExport = try await exportedPixels(editor)
        XCTAssertNotEqual(smallExport, originalExport)

        let reopened = try await reopenAndCompare(editor)
        XCTAssertEqual(reopened.transformPixelSize, original.transform.size)
        try scale(reopened, percent: 100)
        let restored = try layer(id, in: reopened)
        XCTAssertEqual(restored.transform, original.transform)
        XCTAssertEqual(try pixels(XCTUnwrap(restored.asset?.image)), source)
        let restoredExport = try await exportedPixels(reopened)
        XCTAssertEqual(restoredExport, originalExport)
    }

    @MainActor
    func testFractionalTranslationAndFolderRotationPreserveMembershipAndPixels() async throws {
        let (editor, originals) = try threeLayers()
        let a = originals[0], b = originals[1], outsider = originals[2]
        editor.selectLayers([a.id, b.id], primary: a.id)
        editor.beginTransform()
        var draft = try XCTUnwrap(editor.transformEdit?.draft)
        XCTAssertEqual(draft.origin, CGPoint(x: 8, y: 12))
        XCTAssertEqual(draft.size, CGSize(width: 32, height: 20))
        draft.origin.x += 2.25
        draft.origin.y -= 1.5
        editor.previewTransform(draft)
        XCTAssertEqual(editor.displayedTransform(for: a).origin, CGPoint(x: 10.25, y: 10.5))
        XCTAssertEqual(try layer(a.id, in: editor).transform, a.transform)
        editor.commitTransform()
        XCTAssertEqual(try layer(a.id, in: editor).origin, CGPoint(x: 10.25, y: 10.5))
        XCTAssertEqual(try layer(b.id, in: editor).origin, CGPoint(x: 30.25, y: 20.5))
        editor.undo()
        XCTAssertEqual(try layer(a.id, in: editor).transform, a.transform)
        XCTAssertEqual(try layer(b.id, in: editor).transform, b.transform)
        editor.redo()

        editor.selectLayers([a.id, b.id], primary: b.id)
        editor.groupSelectedLayers()
        let folder = try XCTUnwrap(editor.activeLayer)
        XCTAssertTrue(folder.isGroup)
        XCTAssertEqual(editor.selectedLayerIDs, [folder.id])
        let beforeRotation = try await exportedPixels(editor)
        editor.beginTransform()
        draft = try XCTUnwrap(editor.transformEdit?.draft)
        XCTAssertEqual(draft.center, CGPoint(x: 26.25, y: 20.5))
        draft.rotation = 37.5
        editor.previewTransform(draft)
        editor.commitTransform()
        let radians = CGFloat(37.5 * Double.pi / 180)
        for (original, offset) in [(a, CGPoint(x: -12, y: -8)), (b, CGPoint(x: 10, y: 5))] {
            let moved = try layer(original.id, in: editor)
            XCTAssertEqual(moved.parentID, folder.id)
            XCTAssertEqual(moved.transform.rotation, 37.5, accuracy: 1e-8)
            XCTAssertEqual(moved.transform.center.x,
                           26.25 + offset.x * cos(radians) - offset.y * sin(radians), accuracy: 1e-8)
            XCTAssertEqual(moved.transform.center.y,
                           20.5 + offset.x * sin(radians) + offset.y * cos(radians), accuracy: 1e-8)
            XCTAssertEqual(try pixels(XCTUnwrap(moved.asset?.image)), try pixels(XCTUnwrap(original.asset?.image)))
        }
        XCTAssertEqual(try layer(outsider.id, in: editor), outsider)
        let rotated = try await exportedPixels(editor)
        XCTAssertNotEqual(rotated, beforeRotation)
        _ = try await reopenAndCompare(editor)
        editor.undo()
        let undone = try await exportedPixels(editor)
        XCTAssertEqual(undone, beforeRotation)
    }

    @MainActor
    func testSixAlignmentsUseCanvasSelectedLayerBoundsOrPixelSelection() throws {
        let (editor, originals) = try threeLayers()
        let canvas = CGRect(x: 0, y: 0, width: 100, height: 80)
        let union = CGRect(x: 8, y: 12, width: 78, height: 56)
        let marquee = CGRect(x: 30, y: 20, width: 42, height: 30)
        for (members, target) in [([originals[1]], canvas), (originals, union), (originals, marquee)] {
            if target == marquee {
                editor.setSelection(DocumentSelection(path: CGPath(rect: marquee, transform: nil)), name: "Marquee")
            }
            for direction in LayerAlignment.allCases {
                editor.selectLayers(Set(members.map(\.id)), primary: members[0].id)
                XCTAssertTrue(editor.canAlignLayers)
                editor.alignLayers(direction)
                for original in members {
                    let transform = try layer(original.id, in: editor).transform
                    var expected = original.transform
                    switch direction {
                    case .left: expected.origin.x = target.minX
                    case .horizontalCenter: expected.origin.x = target.midX - expected.size.width / 2
                    case .right: expected.origin.x = target.maxX - expected.size.width
                    case .top: expected.origin.y = target.minY
                    case .verticalCenter: expected.origin.y = target.midY - expected.size.height / 2
                    case .bottom: expected.origin.y = target.maxY - expected.size.height
                    }
                    XCTAssertEqual(transform, expected, "\(direction) in \(target)")
                }
                editor.undo()
                XCTAssertEqual(editor.document?.layers, originals)
            }
        }
    }

    @MainActor
    func testFourDistributionsKeepEndpointsAndDistinguishCentersFromGaps() throws {
        let (editor, originals) = try threeLayers()
        let a = originals[0], middle = originals[1], c = originals[2]
        editor.selectLayers([a.id, c.id], primary: c.id)
        XCTAssertFalse(editor.canDistributeLayers)
        editor.distributeLayers(.horizontalSpacing)
        XCTAssertEqual(editor.document?.layers, originals)
        let expected: [(LayerDistribution, CGPoint)] = [
            (.horizontalCenters, CGPoint(x: 39, y: 22)),
            (.horizontalSpacing, CGPoint(x: 37, y: 22)),
            (.verticalCenters, CGPoint(x: 28, y: 33)),
            (.verticalSpacing, CGPoint(x: 28, y: 30))
        ]
        for (distribution, point) in expected {
            editor.selectLayers([c.id, a.id, middle.id], primary: c.id)
            XCTAssertTrue(editor.canDistributeLayers)
            editor.distributeLayers(distribution)
            XCTAssertEqual(try layer(middle.id, in: editor).origin, point, distribution.rawValue)
            XCTAssertEqual(try layer(a.id, in: editor), a)
            XCTAssertEqual(try layer(c.id, in: editor), c)
            editor.undo()
            XCTAssertEqual(editor.document?.layers, originals)
        }
    }

    @MainActor
    func testMoveAndHoverMeasureNearestPixelGapsAndSnapToNeighbor() throws {
        let editor = EditorSession()
        editor.createDocument(width: 100, height: 80)
        let id = try insert(CGRect(x: 20, y: 20, width: 12, height: 10), into: editor)
        _ = try insert(CGRect(x: 50, y: 22, width: 10, height: 6), into: editor)
        _ = try insert(CGRect(x: 22, y: 50, width: 8, height: 8), into: editor)
        editor.selectLayer(id)
        let placed = try layer(id, in: editor).transform
        let neighborGap = DistanceLine(horizontal: true, from: 32, to: 50, across: 25)
        let moving = editor.movingDistances(placed, moving: [id])
        XCTAssertEqual(moving, [
            DistanceLine(horizontal: true, from: 0, to: 20, across: 25), neighborGap,
            DistanceLine(horizontal: false, from: 0, to: 20, across: 26),
            DistanceLine(horizontal: false, from: 30, to: 50, across: 26)
        ])
        XCTAssertEqual(editor.hoverDistances(at: CGPoint(x: 55, y: 24)), [neighborGap])
        XCTAssertEqual(editor.hoverDistances(at: CGPoint(x: 99, y: 79)).map(\.length), [20, 68, 20, 50])

        let old = (editor.snapEnabled, editor.snapToLayers, editor.snapToGrid, editor.snapToDocumentBounds)
        defer {
            (editor.snapEnabled, editor.snapToLayers, editor.snapToGrid, editor.snapToDocumentBounds) = old
        }
        editor.snapEnabled = true
        editor.snapToLayers = true
        editor.snapToGrid = false
        editor.snapToDocumentBounds = false
        var near = placed
        near.origin = CGPoint(x: 38.4, y: 6.75)
        let snapped = editor.snappedMove(near, moving: [id], tolerance: 1)
        XCTAssertEqual(snapped.origin.x, 38, accuracy: 1e-8)
        XCTAssertEqual(snapped.origin.y, near.origin.y)
        XCTAssertEqual(editor.snapGuides.xs, [50])
        editor.snapEnabled = false
        XCTAssertEqual(editor.snappedMove(near, moving: [id], tolerance: 1), near)
        XCTAssertTrue(editor.snapGuides.xs.isEmpty)
    }

    @MainActor
    func testDistortionChangesOnlyAppliedPixelsAndSurvivesUndoRedoAndReopen() async throws {
        let editor = EditorSession()
        editor.createDocument(width: 60, height: 50)
        let id = try insert(CGRect(x: 10, y: 10, width: 40, height: 30), into: editor)
        let original = try layer(id, in: editor)
        let before = try await exportedPixels(editor)
        editor.beginTransform()
        editor.beginDistort()
        var corners = try XCTUnwrap(editor.transformEdit?.corners)
        XCTAssertEqual(corners, [CGPoint(x: 10, y: 10), CGPoint(x: 50, y: 10),
                                 CGPoint(x: 50, y: 40), CGPoint(x: 10, y: 40)])
        corners[1] = CGPoint(x: 32, y: 10)
        editor.previewCorners(corners)
        editor.previewCorners(Array(repeating: .zero, count: 4))
        XCTAssertEqual(editor.transformEdit?.corners, corners)
        XCTAssertEqual(try layer(id, in: editor), original)
        editor.commitTransform()
        XCTAssertNil(editor.brushError)
        let distorted = try await exportedPixels(editor)
        let upper = (14 * 60 + 44) * 4 + 3
        let lower = (36 * 60 + 44) * 4 + 3
        XCTAssertEqual(before[upper], 255)
        XCTAssertEqual(distorted[upper], 0)
        XCTAssertEqual(distorted[lower], 255)
        editor.undo()
        XCTAssertEqual(try layer(id, in: editor), original)
        let undone = try await exportedPixels(editor)
        XCTAssertEqual(undone, before)
        editor.redo()
        let redone = try await exportedPixels(editor)
        XCTAssertEqual(redone, distorted)
        _ = try await reopenAndCompare(editor)
    }

    @MainActor
    func testLayerAndCanvasFlipsUseDifferentAxesAndAffectDifferentLayers() async throws {
        let (editor, originals) = try threeLayers()
        let selected = originals[0]
        editor.selectLayer(selected.id)
        let before = try await exportedPixels(editor)
        for horizontal in [true, false] {
            editor.flipLayers(horizontally: horizontal)
            let flipped = try layer(selected.id, in: editor).transform
            XCTAssertEqual(flipped.origin, selected.origin)
            XCTAssertEqual(flipped.flipX, horizontal)
            XCTAssertEqual(flipped.flipY, !horizontal)
            for other in originals.dropFirst() { XCTAssertEqual(try layer(other.id, in: editor), other) }
            let layerOnly = try await exportedPixels(editor)
            XCTAssertNotEqual(layerOnly, before)
            editor.undo()
            XCTAssertEqual(editor.document?.layers, originals)

            editor.flipCanvas(horizontally: horizontal)
            for original in originals {
                let t = try layer(original.id, in: editor).transform
                XCTAssertEqual(t.flipX, horizontal)
                XCTAssertEqual(t.flipY, !horizontal)
                XCTAssertEqual(t.origin.x, horizontal ? 100 - original.origin.x - original.size.width : original.origin.x)
                XCTAssertEqual(t.origin.y, horizontal ? original.origin.y : 80 - original.origin.y - original.size.height)
            }
            let wholeCanvas = try await exportedPixels(editor)
            XCTAssertNotEqual(wholeCanvas, layerOnly)
            editor.undo()
            let restored = try await exportedPixels(editor)
            XCTAssertEqual(restored, before)
        }
    }

    @MainActor
    private func threeLayers() throws -> (EditorSession, [ImageLayer]) {
        let editor = EditorSession()
        editor.createDocument(width: 100, height: 80)
        for rect in [CGRect(x: 8, y: 12, width: 8, height: 4), CGRect(x: 28, y: 22, width: 12, height: 10),
                     CGRect(x: 70, y: 54, width: 16, height: 14)] {
            _ = try insert(rect, into: editor)
        }
        return (editor, try XCTUnwrap(editor.document).layers)
    }

    @MainActor
    private func insert(_ rect: CGRect, into editor: EditorSession) throws -> UUID {
        let width = Int(rect.width), height = Int(rect.height)
        let bitmap = try BrushRaster.context(width: width, height: height, mask: false)
        bitmap.setFillColor(gray: 1, alpha: 1)
        bitmap.fill(CGRect(origin: .zero, size: rect.size))
        bitmap.setFillColor(gray: 0, alpha: 1)
        for y in 0..<height {
            for x in stride(from: y % 2, to: width, by: 2) {
                bitmap.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        bitmap.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        bitmap.fill(CGRect(x: 1, y: 0, width: 2, height: 1))
        let image = try XCTUnwrap(bitmap.makeImage())
        editor.insert(ImportedImage(image: image, thumbnail: image, name: "Pattern \(width)x\(height)"),
                      centeredAt: CGPoint(x: rect.midX, y: rect.midY))
        return try XCTUnwrap(editor.activeLayerID)
    }

    @MainActor
    private func layer(_ id: UUID, in editor: EditorSession) throws -> ImageLayer {
        try XCTUnwrap(editor.document?.layers.first { $0.id == id })
    }

    @MainActor
    private func scale(_ editor: EditorSession, percent: CGFloat) throws {
        editor.beginTransform()
        let draft = try XCTUnwrap(editor.transformEdit?.draft)
        let pixelSize = try XCTUnwrap(editor.transformPixelSize)
        editor.previewTransform(draft.scaled(toPercent: percent, pixelSize: pixelSize))
        editor.commitTransform()
    }

    private func pixels(_ image: CGImage) throws -> Data {
        let bitmap = try BrushRaster.copy(image)
        return Data(bytes: try XCTUnwrap(bitmap.data), count: image.height * bitmap.bytesPerRow)
    }

    @MainActor
    private func exportedPixels(_ editor: EditorSession) async throws -> Data {
        let snapshot = try XCTUnwrap(editor.projectSnapshot())
        let data = try await ImageExporter.shared.pngData(snapshot)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, snapshot.manifest.width)
        XCTAssertEqual(image.height, snapshot.manifest.height)
        return try pixels(image)
    }

    @MainActor
    private func reopenAndCompare(_ editor: EditorSession) async throws -> EditorSession {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("Geometry.comp", isDirectory: true)
        let snapshot = try XCTUnwrap(editor.projectSnapshot())
        try await ProjectStore.shared.save(snapshot, to: url)
        let loaded = try await ProjectStore.shared.load(from: url)
        let reopened = EditorSession()
        reopened.installProject(loaded, from: url)
        let actual = try XCTUnwrap(reopened.projectSnapshot())
        XCTAssertEqual(actual.manifest.documentID, snapshot.manifest.documentID)
        XCTAssertEqual(actual.manifest.activeLayerID, snapshot.manifest.activeLayerID)
        XCTAssertEqual(actual.manifest.layers.map(\.id), snapshot.manifest.layers.map(\.id))
        XCTAssertEqual(actual.manifest.layers.map(\.parentID), snapshot.manifest.layers.map(\.parentID))
        XCTAssertEqual(actual.manifest.layers.map(\.isGroup), snapshot.manifest.layers.map(\.isGroup))
        XCTAssertEqual(actual.manifest.layers.map(\.transform), snapshot.manifest.layers.map(\.transform))
        XCTAssertEqual(Set(actual.images.keys), Set(snapshot.images.keys))
        for (id, asset) in snapshot.images {
            let reloadedImage = try XCTUnwrap(actual.images[id]?.image)
            XCTAssertEqual(reloadedImage.width, asset.image.width)
            XCTAssertEqual(reloadedImage.height, asset.image.height)
            XCTAssertEqual(try pixels(reloadedImage), try pixels(asset.image))
        }
        let before = try await exportedPixels(editor)
        let after = try await exportedPixels(reopened)
        XCTAssertEqual(after, before)
        return reopened
    }
}
