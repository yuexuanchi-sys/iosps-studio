import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class CompositorLayersTransformsTests: XCTestCase {
    private let width = 96
    private let height = 64

    @MainActor
    func testNestedLayersSurvivePackageAndGroupMerge() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let workspace = ProjectWorkspace()
        let ids = try await importSamples(into: workspace, directory: directory)
        let session = workspace.current.session
        session.selectLayers([ids.base, ids.ink], primary: ids.ink)
        session.groupSelectedLayers()
        let inner = try XCTUnwrap(session.activeLayerID)
        session.renameLayer(inner, to: "Color pair")
        session.selectLayers([inner, ids.light], primary: inner)
        session.groupSelectedLayers()
        let outer = try XCTUnwrap(session.activeLayerID)
        session.renameLayer(outer, to: "All samples")
        session.renameLayer(ids.ink, to: "Rose ink")
        session.selectLayer(ids.ink)
        session.setLayerBlendMode(.screen)
        XCTAssertEqual(session.document?.hierarchy.drawn, [ids.base, ids.ink, ids.light])
        let screened = try await export(session, in: directory, named: "screened")
        assertPixel(screened, x: 34, expected: [213, 188, 233, 255], tolerance: 2)

        session.moveActiveLayer(by: -1)
        XCTAssertEqual(session.document?.hierarchy.drawn, [ids.ink, ids.base, ids.light])
        let reordered = try await export(session, in: directory, named: "reordered")
        assertPixel(reordered, x: 34, expected: [60, 150, 210, 255])
        session.selectLayer(ids.base)
        session.setLayerBlendMode(.multiply)
        session.selectLayer(inner)
        session.setLayerOpacity(0.5)
        session.selectLayer(outer)
        session.beginOpacityEdit()
        session.setLayerOpacity(0.75)
        session.setLayerOpacity(0.5)
        session.finishOpacityEdit()
        let doc = try XCTUnwrap(session.document)
        XCTAssertEqual(doc.effectiveOpacities[ids.base], 0.25)
        XCTAssertEqual(doc.effectiveOpacities[ids.ink], 0.25)
        XCTAssertEqual(doc.effectiveOpacities[ids.light], 0.5)
        XCTAssertEqual(doc.layers.first { $0.id == inner }?.parentID, outer)
        XCTAssertEqual(doc.layers.first { $0.id == ids.ink }?.parentID, inner)
        XCTAssertEqual(doc.layers.first { $0.id == ids.base }?.parentID, inner)
        XCTAssertEqual(doc.layers.first { $0.id == ids.light }?.parentID, outer)
        session.selectLayer(inner)
        session.toggleSelectedLayersVisibility()
        XCTAssertEqual(session.document?.hierarchy.drawn, [ids.light])
        let hidden = try await export(session, in: directory, named: "hidden-folder")
        assertPixel(hidden, x: 34, expected: [0, 0, 0, 0])
        session.undo()
        XCTAssertEqual(session.document?.hierarchy.drawn, [ids.ink, ids.base, ids.light])

        session.selectLayer(outer)
        let savedSnapshot = try XCTUnwrap(session.projectSnapshot())
        let package = directory.appendingPathComponent("nested.comp", isDirectory: true)
        let saved = try await workspace.current.controller.save(to: package)
        XCTAssertTrue(saved)
        let manifestAttachment = XCTAttachment(
            data: try Data(contentsOf: package.appendingPathComponent("manifest.json")),
            uniformTypeIdentifier: UTType.json.identifier
        )
        keep(manifestAttachment, named: "layers-nested-manifest.json")
        let before = try await export(session, in: directory, named: "layers-before-save", attach: true)
        assertPixel(before, x: 0, expected: [0, 0, 0, 0])
        assertPixel(before, x: 4, expected: [8, 19, 26, 32])
        assertPixel(before, x: 10, expected: [15, 38, 53, 64])
        assertPixel(before, x: 88, expected: [22, 95, 29, 128])
        // At this point only the two quarter-opacity nested layers overlap.
        assertPixel(before, x: 34, expected: [52, 49, 70, 112], tolerance: 3)

        let fresh = ProjectWorkspace()
        let opened = await fresh.open(package)
        XCTAssertTrue(opened)
        let restored = fresh.current.session
        let loaded = try XCTUnwrap(restored.projectSnapshot())
        XCTAssertEqual(loaded.manifest.documentID, savedSnapshot.manifest.documentID)
        XCTAssertEqual(try layerRecords(loaded), try layerRecords(savedSnapshot))
        XCTAssertEqual(Set(loaded.images.keys), [ids.base, ids.ink, ids.light])
        for id in [ids.base, ids.ink, ids.light] {
            let beforeImage = try XCTUnwrap(savedSnapshot.images[id]?.image)
            let afterImage = try XCTUnwrap(loaded.images[id]?.image)
            XCTAssertEqual(try pixels(afterImage), try pixels(beforeImage))
        }
        XCTAssertFalse(restored.canUndo)
        let reopened = try await export(restored, in: directory, named: "layers-reopened", attach: true)
        XCTAssertEqual(reopened, before)

        restored.selectLayer(outer)
        XCTAssertEqual(restored.mergeTitle, "Merge Group")
        restored.mergeLayers()
        XCTAssertEqual(restored.history.undoCount, 1)
        XCTAssertEqual(restored.document?.layers.count, 1)
        XCTAssertEqual(restored.activeLayer?.name, "All samples")
        XCTAssertEqual(restored.activeLayer?.isGroup, false)
        XCTAssertNil(restored.activeLayer?.parentID)
        let merged = try await export(restored, in: directory, named: "layers-merged-group", attach: true)
        assertSameComposite(merged, reopened)
        restored.undo()
        let undone = try XCTUnwrap(restored.projectSnapshot())
        XCTAssertEqual(try layerRecords(undone), try layerRecords(loaded))
        let undonePixels = try await export(restored, in: directory, named: "undone-group")
        XCTAssertEqual(undonePixels, reopened)
    }

    @MainActor
    func testMergeDownAndMultipleLayersPreservePixelsAndUndo() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let workspace = ProjectWorkspace()
        let ids = try await importSamples(into: workspace, directory: directory)
        let session = workspace.current.session
        session.selectLayer(ids.ink)
        session.setLayerBlendMode(.multiply)
        let before = try XCTUnwrap(session.projectSnapshot())
        let original = try await export(session, in: directory, named: "layers-before-merge", attach: true)
        assertPixel(original, x: 34, expected: [47, 54, 105, 255], tolerance: 2)

        for (title, name, expectedCount) in [
            ("Merge Down", "layers-merged-down", 2),
            ("Merge Layers", "layers-merged-multiple", 1),
        ] {
            if title == "Merge Layers" {
                session.selectLayers([ids.base, ids.ink, ids.light], primary: ids.light)
            } else {
                session.selectLayer(ids.ink)
            }
            let priorHistory = session.history.undoCount
            XCTAssertTrue(session.canMergeLayers)
            XCTAssertEqual(session.mergeTitle, title)
            session.mergeLayers()
            XCTAssertEqual(session.history.undoName, title)
            XCTAssertEqual(session.history.undoCount, priorHistory + 1)
            XCTAssertEqual(session.document?.layers.count, expectedCount)
            XCTAssertEqual(session.activeLayer?.isGroup, false)
            let mergedID = try XCTUnwrap(session.activeLayerID)
            XCTAssertFalse([ids.base, ids.ink, ids.light].contains(mergedID))
            if expectedCount == 2 {
                XCTAssertEqual(session.document?.hierarchy.drawn, [mergedID, ids.light])
            }
            let merged = try await export(session, in: directory, named: name, attach: true)
            assertSameComposite(merged, original)
            session.undo()
            XCTAssertEqual(session.history.undoCount, priorHistory)
            let undone = try XCTUnwrap(session.projectSnapshot())
            XCTAssertEqual(try layerRecords(undone), try layerRecords(before))
            let undonePixels = try await export(session, in: directory, named: "\(name)-undone")
            XCTAssertEqual(undonePixels, original)
            session.redo()
            XCTAssertEqual(session.activeLayerID, mergedID)
            let redone = try await export(session, in: directory, named: "\(name)-redone")
            XCTAssertEqual(redone, merged)
            session.undo()
        }
    }

    @MainActor
    func testAllBlendModesRenderTheirExpectedOverlapColor() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let workspace = ProjectWorkspace()
        let ids = try await importSamples(into: workspace, directory: directory)
        let session = workspace.current.session
        session.selectLayer(ids.ink)
        // Opaque sRGB source (200,92,128) over backdrop (60,150,210) at x=34.
        var expected: [LayerBlendMode: [Int]] = [
            .normal: [200, 92, 128], .darken: [60, 92, 128], .multiply: [47, 54, 105],
            .colorBurn: [6, 0, 165], .linearBurn: [5, 0, 83], .lighten: [200, 150, 210],
            .screen: [213, 188, 233], .colorDodge: [255, 235, 255], .linearDodge: [255, 242, 255],
            .overlay: [94, 121, 210], .softLight: [96, 133, 210], .hardLight: [171, 108, 210],
            .vividLight: [139, 109, 211], .linearLight: [205, 79, 211], .pinLight: [145, 150, 210],
            .hardMix: [255, 0, 255], .difference: [140, 58, 82], .exclusion: [166, 134, 127],
            .subtract: [0, 58, 82], .divide: [77, 255, 255],
        ]
        // Quartz defines the four nonseparable modes. Draw a one-pixel reference
        // independently of the editor's blend mapping, layer order and exporter.
        let componentModes: [(LayerBlendMode, CGBlendMode)] = [
            (.hue, .hue), (.saturation, .saturation), (.color, .color), (.luminosity, .luminosity),
        ]
        for (mode, quartzMode) in componentModes {
            let context = try BrushRaster.context(width: 1, height: 1, mask: false)
            let onePixel = CGRect(x: 0, y: 0, width: 1, height: 1)
            context.setFillColor(color(60, 150, 210))
            context.fill(onePixel)
            context.setBlendMode(quartzMode)
            context.setFillColor(color(200, 92, 128))
            context.fill(onePixel)
            let reference = try pixels(XCTUnwrap(context.makeImage()))
            expected[mode] = reference.prefix(3).map(Int.init)
        }
        XCTAssertEqual(expected.count, 24)
        XCTAssertEqual(Set(expected.keys), Set(LayerBlendMode.allCases))
        for mode in LayerBlendMode.allCases {
            session.setLayerBlendMode(mode)
            XCTAssertEqual(session.activeLayer?.blendMode, mode)
            let result = try await export(session, in: directory, named: "mode")
            let rgb = try XCTUnwrap(expected[mode])
            assertPixel(result, x: 34, expected: rgb + [255], tolerance: mode == .softLight ? 6 : 3,
                        message: mode.rawValue)
        }
    }

    @MainActor
    func testDuplicateBlankDeleteAndMoveOutKeepSourceLayersEditable() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let workspace = ProjectWorkspace()
        let ids = try await importSamples(into: workspace, directory: directory)
        let session = workspace.current.session
        session.selectLayer(ids.ink)
        session.groupSelectedLayers()
        let folder = try XCTUnwrap(session.activeLayerID)
        session.selectLayer(ids.ink)
        session.duplicateActiveLayer()
        let copy = try XCTUnwrap(session.activeLayer)
        XCTAssertNotEqual(copy.id, ids.ink)
        XCTAssertEqual(copy.parentID, folder)
        let source = try XCTUnwrap(session.document?.layers.first { $0.id == ids.ink }?.asset?.image)
        XCTAssertEqual(try pixels(XCTUnwrap(copy.asset?.image)), try pixels(source))
        session.moveActiveLayerOutOfGroup()
        XCTAssertNil(session.activeLayer?.parentID)
        session.undo()
        XCTAssertEqual(session.activeLayer?.parentID, folder)
        session.addBlankLayer()
        let blank = try XCTUnwrap(session.activeLayerID)
        XCTAssertEqual(session.activeLayer?.parentID, folder)
        XCTAssertNil(session.activeLayer?.asset)
        session.deleteLayer(blank)
        XCTAssertFalse(session.document?.layers.contains { $0.id == blank } ?? true)
        session.undo()
        XCTAssertEqual(session.activeLayerID, blank)
        XCTAssertEqual(session.document?.layers.first { $0.id == ids.ink }?.parentID, folder)

        // Collapsing a folder with an active descendant promotes selection to the folder itself.
        session.toggleGroupExpansion(folder)
        XCTAssertTrue(session.collapsedGroupIDs.contains(folder))
        XCTAssertEqual(session.activeLayerID, folder)
        session.toggleGroupExpansion(folder)
        XCTAssertFalse(session.collapsedGroupIDs.contains(folder))

        session.selectLayer(folder)
        XCTAssertTrue(session.canUngroupLayers)
        session.ungroupLayers()
        XCTAssertFalse(session.document?.layers.contains { $0.id == folder } ?? true)
        XCTAssertNil(session.document?.layers.first { $0.id == ids.ink }?.parentID)
        session.undo()
        XCTAssertEqual(session.activeLayerID, folder)
        XCTAssertEqual(session.document?.layers.first { $0.id == ids.ink }?.parentID, folder)

        session.addGroup()
        let emptyFolder = try XCTUnwrap(session.activeLayer)
        XCTAssertTrue(emptyFolder.isGroup)
        XCTAssertEqual(emptyFolder.parentID, folder)
        session.undo()
        XCTAssertFalse(session.document?.layers.contains { $0.id == emptyFolder.id } ?? true)
    }

    private func makeDirectory() throws -> URL {
        let location = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: location, withIntermediateDirectories: true)
        return location
    }

    private func color(_ red: Int, _ green: Int, _ blue: Int, alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: alpha)
    }

    @MainActor
    private func importSamples(into workspace: ProjectWorkspace, directory: URL) async throws
        -> (base: UUID, ink: UUID, light: UUID) {
        let samples: [(String, CGRect, CGColor, CGFloat)] = [
            ("Base", CGRect(x: 4, y: 6, width: 66, height: 52), color(60, 150, 210), 0.5),
            ("Ink", CGRect(x: 24, y: 12, width: 60, height: 40), color(200, 92, 128), 0.25),
            ("Light", CGRect(x: 42, y: 20, width: 50, height: 24), color(44, 190, 58), 0.75),
        ]
        var files: [URL] = []
        for (name, rect, color, edgeAlpha) in samples {
            let context = try BrushRaster.context(width: width, height: height, mask: false)
            context.clear(CGRect(x: 0, y: 0, width: width, height: height))
            context.setFillColor(color)
            context.setAlpha(edgeAlpha)
            context.fill(rect)
            context.setAlpha(1)
            context.fill(rect.insetBy(dx: 2, dy: 2))
            let image = try XCTUnwrap(context.makeImage())
            let file = directory.appendingPathComponent("\(name).png")
            let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, image, nil)
            XCTAssertTrue(CGImageDestinationFinalize(destination))
            files.append(file)
        }
        await workspace.receive(files, into: workspace.current.id)
        let layers = try XCTUnwrap(workspace.current.session.document?.layers)
        XCTAssertEqual(layers.map(\.name), ["Base", "Ink", "Light"])
        let byName = Dictionary(uniqueKeysWithValues: layers.map { ($0.name, $0.id) })
        return (try XCTUnwrap(byName["Base"]), try XCTUnwrap(byName["Ink"]), try XCTUnwrap(byName["Light"]))
    }

    private func layerRecords(_ snapshot: ProjectSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(snapshot.manifest.layers)
    }

    private func pixels(_ image: CGImage) throws -> Data {
        let bitmap = try BrushRaster.copy(image)
        return Data(bytes: try XCTUnwrap(bitmap.data), count: bitmap.bytesPerRow * bitmap.height)
    }

    @MainActor
    private func export(_ session: EditorSession, in directory: URL, named name: String,
                        attach: Bool = false) async throws -> Data {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let file = directory.appendingPathComponent(name + ".png")
        try await ImageExporter.shared.exportPNG(snapshot, to: file)
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(file as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, width)
        XCTAssertEqual(image.height, height)
        if attach {
            let attachment = XCTAttachment(data: try Data(contentsOf: file), uniformTypeIdentifier: UTType.png.identifier)
            keep(attachment, named: file.lastPathComponent)
        }
        return try pixels(image)
    }

    private func assertPixel(_ data: Data, x: Int, expected: [Int], tolerance: Int = 2, message: String = "",
                             file: StaticString = #filePath, line: UInt = #line) {
        let offset = (width * (height / 2) + x) * 4
        guard data.count >= offset + 4 else {
            XCTFail("Missing sample at x=\(x) \(message)", file: file, line: line)
            return
        }
        let actual = data[offset..<(offset + 4)].map(Int.init)
        for (channel, value) in zip(actual, expected) {
            XCTAssertEqual(Double(channel), Double(value), accuracy: Double(tolerance),
                           "x=\(x) RGBA \(actual), expected \(expected) \(message)", file: file, line: line)
        }
    }

    private func assertSameComposite(_ result: Data, _ expected: Data,
                                     file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(result.count, expected.count, file: file, line: line)
        let greatestError = zip(result, expected).map { abs(Int($0.0) - Int($0.1)) }.max() ?? 0
        // A merged pixel passes through one additional 8-bit premultiplication.
        XCTAssertLessThanOrEqual(greatestError, 2, file: file, line: line)
    }

    private func keep(_ attachment: XCTAttachment, named name: String) {
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
