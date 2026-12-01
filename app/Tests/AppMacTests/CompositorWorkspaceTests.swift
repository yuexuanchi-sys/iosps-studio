import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class CompositorWorkspaceTests: XCTestCase {
    @MainActor
    func testProjectsKeepTheirOwnLayerPixelsAndHistoryAcrossTabs() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let wide = directory.appendingPathComponent("Wide.png")
        let tall = directory.appendingPathComponent("Tall.png")
        try writeImage(wide, width: 80, height: 40)
        try writeImage(tall, width: 30, height: 90)

        let workspace = ProjectWorkspace()
        await workspace.receive([wide, tall])
        XCTAssertEqual(workspace.tabs.map(\.title), ["Wide", "Tall"])
        let first = try XCTUnwrap(workspace.tabs.first)
        let second = workspace.current
        XCTAssertNotEqual(first.id, second.id)
        let unchanged = try XCTUnwrap(second.session.projectSnapshot())
        let pixels = try await ImageExporter.shared.pngData(unchanged)

        workspace.select(first.id)
        workspace.current.session.rotateCanvas(clockwise: true)
        XCTAssertEqual(first.session.document?.size, CGSize(width: 40, height: 80))
        XCTAssertTrue(first.session.canUndo)
        workspace.select(second.id)
        XCTAssertFalse(workspace.current.session.canUndo)
        let after = try XCTUnwrap(workspace.current.session.projectSnapshot())
        let afterPixels = try await ImageExporter.shared.pngData(after)
        XCTAssertEqual(after.manifest.documentID, unchanged.manifest.documentID)
        XCTAssertEqual(afterPixels, pixels)

        workspace.select(first.id)
        workspace.current.session.undo()
        XCTAssertEqual(first.session.document?.size, CGSize(width: 80, height: 40))
        XCTAssertFalse(first.session.canUndo)
    }

    @MainActor
    func testProjectFileWatcherReloadsAnExternalPackageAndProtectsDirtyEdits() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let image = directory.appendingPathComponent("Photo.png")
        let project = directory.appendingPathComponent("Shared.comp", isDirectory: true)
        try writeImage(image, width: 80, height: 40)
        let workspace = ProjectWorkspace()
        await workspace.receive([image])
        let tab = workspace.current
        let initialSave = try await tab.controller.save(to: project)
        XCTAssertTrue(initialSave)

        tab.session.rotateCanvas(clockwise: true)
        let ownSave = try await tab.controller.save(to: project)
        XCTAssertTrue(ownSave)
        try await Task.sleep(for: ProjectWatcher.coalescing + .milliseconds(250))
        XCTAssertEqual(tab.controller.externalChanges.reloadCount, 0)

        let otherEditor = EditorSession()
        let firstVersion = try await ProjectStore.shared.load(from: project)
        otherEditor.installProject(firstVersion, from: project)
        otherEditor.rotateCanvas(clockwise: false)
        let secondVersion = try XCTUnwrap(otherEditor.projectSnapshot())
        tab.session.beginOpacityEdit()
        tab.session.setLayerOpacity(0.4)
        XCTAssertFalse(tab.session.isModified)
        try await ProjectStore.shared.save(secondVersion, to: project)
        try await Task.sleep(for: ProjectWatcher.coalescing + .milliseconds(250))
        XCTAssertEqual(tab.controller.externalChanges.reloadCount, 0)
        XCTAssertEqual(tab.session.activeLayer?.opacity, 0.4)
        tab.session.setLayerOpacity(1)
        tab.session.finishOpacityEdit()
        let deadline = ContinuousClock.now + .seconds(8)
        while tab.controller.externalChanges.reloadCount == 0 && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(tab.controller.externalChanges.reloadCount, 1)
        XCTAssertEqual(tab.session.document?.size, CGSize(width: 80, height: 40))
        XCTAssertFalse(tab.session.canUndo)

        tab.session.rotateCanvas(clockwise: true)
        otherEditor.rotateCanvas(clockwise: true)
        otherEditor.rotateCanvas(clockwise: true)
        let thirdVersion = try XCTUnwrap(otherEditor.projectSnapshot())
        try await ProjectStore.shared.save(thirdVersion, to: project)
        try await Task.sleep(for: ProjectWatcher.coalescing + .milliseconds(250))
        XCTAssertEqual(tab.controller.externalChanges.reloadCount, 1)
        XCTAssertTrue(tab.session.isModified)
        XCTAssertEqual(tab.session.document?.size, CGSize(width: 40, height: 80))
        let digest = try ProjectDigest.compute(for: project, includingAssetContents: true)
        do {
            _ = try await tab.controller.save(to: project)
            XCTFail("Dirty work must save to a new path after the linked disk version changes.")
        } catch {
            XCTAssertEqual((error as? CocoaError)?.code, .fileWriteFileExists)
        }
        XCTAssertEqual(try ProjectDigest.compute(for: project, includingAssetContents: true), digest)
        XCTAssertEqual(tab.controller.conflictingDraftSource, project)
        let fork = directory.appendingPathComponent("Kept.comp", isDirectory: true)
        let kept = try await tab.controller.save(to: fork)
        XCTAssertTrue(kept)
        let reopened = try await ProjectStore.shared.load(from: fork)
        XCTAssertNotEqual(reopened.manifest.documentID, thirdVersion.manifest.documentID)
        XCTAssertEqual(reopened.manifest.width, 40)
        XCTAssertEqual(reopened.manifest.height, 80)
    }

    @MainActor
    func testConflictCopyRequiresDurableDraftAndCanRetryWithoutLosingCurrentEdit() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let image = root.appendingPathComponent("Photo.png")
        try writeImage(image, width: 80, height: 40)
        let drafts = root.appendingPathComponent("CompositorDrafts", isDirectory: true)
        let legacy = root.appendingPathComponent("PhotoDrafts", isDirectory: true)
        let workspace = ProjectWorkspace()
        let recovery = CompositorWorkspaceRecovery(directory: drafts, legacyDirectory: legacy)
        recovery.register(workspace)
        await recovery.restoreOnce(in: workspace)
        await workspace.receive([image])
        let original = workspace.current
        original.session.rotateCanvas(clockwise: true)
        let modified = original.session.history.currentRevision

        try Data("blocked draft directory".utf8).write(to: drafts)
        let failed = await workspace.preserveUnsavedCopy(from: original.controller)
        XCTAssertFalse(failed)
        XCTAssertNotNil(recovery.errorMessage)
        XCTAssertEqual(workspace.tabs.map(\.id), [original.id])
        XCTAssertEqual(original.session.history.currentRevision, modified)
        XCTAssertEqual(original.session.document?.size, CGSize(width: 40, height: 80))

        try FileManager.default.removeItem(at: drafts)
        let copied = await workspace.preserveUnsavedCopy(from: original.controller)
        XCTAssertTrue(copied)
        XCTAssertNil(recovery.errorMessage)
        let copy = try XCTUnwrap(workspace.tabs.last)
        XCTAssertNotEqual(copy.id, original.id)
        let reading = CompositorWorkspaceDraftStore(directory: drafts, legacyDirectory: legacy)
        let loaded = try await reading.load()
        let stored = try XCTUnwrap(loaded.entries.first { $0.tabID == copy.id })
        XCTAssertNotEqual(stored.draft.snapshot.manifest.documentID, original.session.document?.id)
        XCTAssertEqual(stored.draft.snapshot.manifest.width, 40)
        XCTAssertEqual(stored.draft.snapshot.manifest.height, 80)
    }

    @MainActor
    func testCopyGroupAcrossTabsKeepsHierarchyPixelsAndSeparateUndo() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let a = directory.appendingPathComponent("A.png")
        let b = directory.appendingPathComponent("B.png")
        try writeImage(a, width: 80, height: 40)
        try writeImage(b, width: 30, height: 90)
        let workspace = ProjectWorkspace()
        await workspace.receive([a, b])
        let source = try XCTUnwrap(workspace.tabs.first)
        let destination = workspace.current
        let oldDestination = try XCTUnwrap(destination.session.projectSnapshot())
        let beforeDestination = try await ImageExporter.shared.pngData(oldDestination)
        workspace.select(source.id)
        source.session.groupSelectedLayers()
        let folderID = try XCTUnwrap(source.session.activeLayerID)
        let sourceSnapshot = try XCTUnwrap(source.session.projectSnapshot())
        let sourceChild = try XCTUnwrap(sourceSnapshot.manifest.layers.first { $0.parentID == folderID })
        let pixels = try XCTUnwrap(sourceSnapshot.images[sourceChild.id]?.image.dataProvider?.data)
        let sourceHistory = source.session.history.undoCount

        await workspace.copyLayers([folderID], into: destination.id)
        let added = try XCTUnwrap(destination.session.projectSnapshot())
        let newFolder = try XCTUnwrap(added.manifest.layers.first { $0.isGroup == true })
        let newChild = try XCTUnwrap(added.manifest.layers.first { $0.parentID == newFolder.id })
        XCTAssertNotEqual(newFolder.id, folderID)
        XCTAssertNotEqual(newChild.id, sourceChild.id)
        let copiedPixels = try XCTUnwrap(added.images[newChild.id]?.image.dataProvider?.data)
        XCTAssertEqual(copiedPixels as Data, pixels as Data)
        XCTAssertEqual(source.session.history.undoCount, sourceHistory)
        XCTAssertEqual(source.session.activeLayerID, folderID)
        XCTAssertEqual(destination.session.history.undoCount, 1)

        workspace.select(destination.id)
        destination.session.undo()
        let restored = try XCTUnwrap(destination.session.projectSnapshot())
        XCTAssertEqual(restored.manifest.layers.map(\.id), oldDestination.manifest.layers.map(\.id))
        let output = try await ImageExporter.shared.pngData(restored)
        XCTAssertEqual(output, beforeDestination)
        XCTAssertEqual(source.session.history.undoCount, sourceHistory)
    }

    @MainActor
    func testDraggedGuideSnapsToVisibleGridAndSurvivesPackageSave() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let image = directory.appendingPathComponent("Guide.png")
        try writeImage(image, width: 80, height: 40)
        let workspace = ProjectWorkspace()
        await workspace.receive([image])
        let tab = workspace.current
        let session = tab.session
        session.zoom(to: 1)
        session.layoutGrid = LayoutGrid(spacing: 32, subdivisions: 4)
        session.showsGrid = true
        session.snapEnabled = true
        session.snapToGrid = true
        session.snapToGuides = false
        session.snapToDocumentBounds = false
        session.snapToLayers = false
        session.beginGuideCreation(axis: .horizontal, at: 3)
        session.moveGuideDrag(to: 15)
        session.finishGuideDrag(delete: false)
        let guide = try XCTUnwrap(session.document?.guides.first)
        XCTAssertEqual(guide.position, 16)
        XCTAssertTrue(session.canUndo)

        let project = directory.appendingPathComponent("Guided.comp", isDirectory: true)
        let saved = try await tab.controller.save(to: project)
        XCTAssertTrue(saved)
        let stored = try await ProjectStore.shared.load(from: project)
        XCTAssertEqual(stored.manifest.guides, [guide])
        session.showsGrid = false
        XCTAssertEqual(session.snappedGuidePosition(15, axis: .horizontal, excluding: nil), 15)
    }

    @MainActor
    func testBilingualCommandAliasesAndShortcutConflictPersistence() throws {
        let clockwise = CommandPaletteEntry(id: "图像 › 顺时针旋转 90°", shortcut: nil, isEnabled: true, perform: {})
        let counterclockwise = CommandPaletteEntry(id: "图像 › 逆时针旋转 90°", shortcut: nil, isEnabled: true, perform: {})
        let palette = CommandPaletteModel(entries: [counterclockwise, clockwise], aliases: [
            clockwise.title: "Rotate 90° Clockwise",
            counterclockwise.title: "Rotate 90° Counterclockwise",
        ])
        palette.query = "rotate clockwise"
        XCTAssertEqual(palette.selected?.id, clockwise.id)
        palette.query = "顺时针旋转"
        XCTAssertEqual(palette.selected?.id, clockwise.id)

        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = ShortcutSettings(defaults: defaults)
        let ruler = try XCTUnwrap(ShortcutDefinition.all.first { $0.title == "Show Rulers" })
        let save = try XCTUnwrap(ShortcutDefinition.all.first { $0.title == "Save" })
        XCTAssertNotNil(ShortcutSettings.problem(in: [ruler.id: save.original]))
        let newKey = ShortcutChord("k", 9)
        XCTAssertNil(ShortcutSettings.problem(in: [ruler.id: newKey]))
        settings.save([ruler.id: newKey])
        let restarted = ShortcutSettings(defaults: defaults)
        XCTAssertEqual(restarted.chord(ruler), newKey)
        XCTAssertEqual(restarted.menu("r", modifiers: .command), newKey)
    }

    private func writeImage(_ url: URL, width: Int, height: Int) throws {
        let context = try BrushRaster.context(width: width, height: height, mask: false)
        context.setFillColor(CGColor(srgbRed: 0.1, green: 0.6, blue: 0.5, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(CGColor(srgbRed: 0.8, green: 0.4, blue: 0.2, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height / 2))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }
}
