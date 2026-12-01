import CoreGraphics
import Foundation
import ImageIO
import XCTest
@testable import IOSPS

final class CompositorProjectCompatibilityTests: XCTestCase {
    @MainActor
    func testHistoricalFixturesOpenWithEditableLayersAndBaselinePixels() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let workspace = ProjectWorkspace()

        for (fixture, expectedSize, expectedLayers) in [
            ("prototype", CGSize(width: 320, height: 224), 3),
            ("iosps", CGSize(width: 451, height: 300), 4),
        ] {
            let source = try XCTUnwrap(Bundle(for: Self.self).resourceURL)
                .appendingPathComponent("CompositorMigrationFixtures/\(fixture)", isDirectory: true)
            let original = source.appendingPathComponent("baseline.comp", isDirectory: true)
            let manifest = try Data(contentsOf: original.appendingPathComponent("manifest.json"))
            let sourceBytes = try packageBytes(original)
            let project = directory.appendingPathComponent("\(fixture).comp", isDirectory: true)
            try FileManager.default.copyItem(at: original, to: project)
            let reopened = await workspace.open(project)
            XCTAssertTrue(reopened)

            let session = workspace.current.session
            let snapshot = try XCTUnwrap(session.projectSnapshot())
            let sourceManifest = try JSONDecoder().decode(ProjectManifest.self, from: manifest)
            XCTAssertEqual(snapshot.manifest.documentID, sourceManifest.documentID)
            XCTAssertEqual(session.document?.size, expectedSize)
            XCTAssertEqual(snapshot.manifest.layers.count, expectedLayers)
            XCTAssertEqual(snapshot.manifest.layers.map(\.id), sourceManifest.layers.map(\.id))
            XCTAssertEqual(snapshot.manifest.layers.map(\.name), sourceManifest.layers.map(\.name))
            XCTAssertEqual(snapshot.manifest.layers.map(\.transform), sourceManifest.layers.map(\.transform))
            XCTAssertEqual(snapshot.manifest.layers.map(\.text), sourceManifest.layers.map(\.text))
            XCTAssertEqual(snapshot.manifest.layers.map(\.maskFile), sourceManifest.layers.map(\.maskFile))
            XCTAssertFalse(session.canUndo)

            let rendered = try await ImageExporter.shared.render(snapshot).image
            let sample = try XCTUnwrap(CGImageSourceCreateWithURL(source.appendingPathComponent("composite.png") as CFURL, nil))
            let reference = try XCTUnwrap(CGImageSourceCreateImageAtIndex(sample, 0, nil))
            XCTAssertEqual(try pixels(rendered), try pixels(reference))
            let fork = directory.appendingPathComponent("\(fixture)-copy.comp", isDirectory: true)
            let saved = try await workspace.current.controller.save(to: fork, asNew: true)
            XCTAssertTrue(saved)
            let forkID = try XCTUnwrap(session.document?.id)
            XCTAssertNotEqual(forkID, sourceManifest.documentID)
            let reopenedWorkspace = ProjectWorkspace()
            let openedCopy = await reopenedWorkspace.open(fork)
            XCTAssertTrue(openedCopy)
            let copy = try XCTUnwrap(reopenedWorkspace.current.session.projectSnapshot())
            XCTAssertEqual(copy.manifest.documentID, forkID)
            XCTAssertEqual(copy.manifest.layers.map(\.id), snapshot.manifest.layers.map(\.id))
            XCTAssertEqual(copy.manifest.layers.map(\.parentID), snapshot.manifest.layers.map(\.parentID))
            XCTAssertEqual(copy.manifest.layers.map(\.isGroup), snapshot.manifest.layers.map(\.isGroup))
            XCTAssertEqual(Set(copy.images.keys), Set(snapshot.images.keys))
            XCTAssertEqual(copy.manifest.layers.map(\.transform), snapshot.manifest.layers.map(\.transform))
            XCTAssertEqual(copy.manifest.layers.map(\.text), snapshot.manifest.layers.map(\.text))
            XCTAssertEqual(Set(copy.masks.keys), Set(snapshot.masks.keys))
            let copyImage = try await ImageExporter.shared.render(copy).image
            XCTAssertEqual(try pixels(copyImage), try pixels(reference))
            XCTAssertEqual(try packageBytes(project), sourceBytes)
            XCTAssertEqual(try packageBytes(original), sourceBytes)
        }
        XCTAssertEqual(workspace.tabs.map(\.title), ["prototype-copy", "iosps-copy"])
    }

    @MainActor
    func testSaveEventsRetainIdentityAndProtectConflictingDestinations() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let original = try copyProject("prototype", named: "original", into: root)
        let occupied = try copyProject("iosps", named: "occupied", into: root)
        let otherBytes = try Data(contentsOf: occupied.appendingPathComponent("manifest.json"))
        let workspace = ProjectWorkspace()
        var events: [PhotoProjectSavedEvent] = []
        workspace.onSubstantiveProjectSaved = { events.append($0) }
        let originalOpened = await workspace.open(original)
        XCTAssertTrue(originalOpened)
        let source = workspace.current
        let sourceID = try XCTUnwrap(source.session.document?.id)
        let secondWindow = ProjectWorkspace()
        let otherOpened = await secondWindow.open(occupied)
        XCTAssertTrue(otherOpened)

        let savedWithoutChanges = try await source.controller.save(to: original)
        XCTAssertTrue(savedWithoutChanges)
        XCTAssertTrue(events.isEmpty)
        source.session.rotateCanvas(clockwise: true)
        let saved = try await source.controller.save(to: original)
        XCTAssertTrue(saved)
        XCTAssertEqual(events.map { $0.reference.projectID.rawValue }, [sourceID])
        XCTAssertEqual(events.first?.pixelWidth, 224)
        XCTAssertFalse(events.first?.previewPNGData.isEmpty ?? true)

        let again = try await source.controller.save(to: original)
        XCTAssertTrue(again)
        XCTAssertEqual(events.count, 1)
        let output = root.appendingPathComponent("copy.png")
        let snapshot = try XCTUnwrap(source.session.projectSnapshot())
        try await ImageExporter.shared.exportPNG(snapshot, to: output)
        XCTAssertNotNil(CGImageSourceCreateWithURL(output as CFURL, nil))
        XCTAssertEqual(events.count, 1)
        let previous = try Data(contentsOf: original.appendingPathComponent("manifest.json"))
        do {
            _ = try await source.controller.save(to: occupied, asNew: true)
            XCTFail("An open document already owns the destination.")
        } catch {
            XCTAssertEqual((error as? CocoaError)?.code, .fileWriteFileExists)
        }
        do {
            _ = try await source.controller.save(to: original, asNew: true)
            XCTFail("Save As must not replace the original identity at the same URL.")
        } catch {
            XCTAssertEqual((error as? CocoaError)?.code, .fileWriteFileExists)
        }
        let folder = root.appendingPathComponent("read-only", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o500])
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path) }
        let fork = folder.appendingPathComponent("fork.comp", isDirectory: true)
        do {
            _ = try await source.controller.save(to: fork, asNew: true)
            XCTFail("Read-only destination must report a write failure.")
        } catch {
            XCTAssertEqual(source.session.document?.id, sourceID)
        }
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(try Data(contentsOf: original.appendingPathComponent("manifest.json")), previous)
        XCTAssertEqual(secondWindow.current.session.projectURL, occupied)
        XCTAssertEqual(try Data(contentsOf: occupied.appendingPathComponent("manifest.json")), otherBytes)

        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        let retried = try await source.controller.save(to: fork, asNew: true)
        XCTAssertTrue(retried)
        let newID = try XCTUnwrap(source.session.document?.id)
        XCTAssertNotEqual(newID, sourceID)
        XCTAssertEqual(events.map { $0.reference.projectID.rawValue }, [sourceID, newID])
        XCTAssertTrue(events.last?.isSavedAsNew == true)
        source.session.undo()
        XCTAssertEqual(source.session.document?.id, newID)
        let forkSnapshot = try await ProjectStore.shared.load(from: fork)
        XCTAssertEqual(forkSnapshot.manifest.documentID, newID)
        let savedRevision = try await source.controller.save(to: fork)
        XCTAssertTrue(savedRevision)
        XCTAssertEqual(events.map { $0.reference.projectID.rawValue }, [sourceID, newID, newID])
        XCTAssertFalse(events.last?.isSavedAsNew ?? true)
        XCTAssertEqual(try Data(contentsOf: original.appendingPathComponent("manifest.json")), previous)
    }

    @MainActor
    func testRestoreLegacyDraftAndRecoverOneDamagedTabWithoutChangingTheOther() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let legacy = root.appendingPathComponent("PhotoDrafts")
        let drafts = root.appendingPathComponent("CompositorDrafts")
        let original = try copyProject("prototype", named: "original", into: root)
        let other = try copyProject("iosps", named: "other", into: root)
        let snapshot = try await ProjectStore.shared.load(from: original)
        let state = CompositorProjectPersistence()
        state.begin(snapshot, alreadySaved: true)
        let editor = EditorSession()
        editor.installProject(snapshot, from: original)
        var metadata = state.metadata(for: editor, title: "original", documentID: snapshot.manifest.documentID, at: Date())
        metadata.isModified = nil
        try await PhotoDraftRecoveryStore(directory: legacy).save(snapshot: snapshot, metadata: metadata)

        var events = 0
        let firstWorkspace = ProjectWorkspace()
        firstWorkspace.onSubstantiveProjectSaved = { _ in events += 1 }
        let recovery = CompositorWorkspaceRecovery(directory: drafts, legacyDirectory: legacy)
        recovery.register(firstWorkspace)
        await recovery.restoreOnce(in: firstWorkspace)
        let firstTab = firstWorkspace.current
        XCTAssertTrue(firstTab.wasRestored)
        XCTAssertEqual(firstTab.session.document?.id, snapshot.manifest.documentID)
        let oldBytes = try Data(contentsOf: legacy.appendingPathComponent("latest/draft.comp/manifest.json"))

        let opened = await firstWorkspace.open(other)
        XCTAssertTrue(opened)
        let otherTab = firstWorkspace.current
        recovery.schedule(from: firstWorkspace)
        let firstSave = await recovery.flush()
        XCTAssertTrue(firstSave)
        firstWorkspace.select(firstTab.id)
        firstTab.session.rotateCanvas(clockwise: true)
        let edited = await recovery.flush()
        XCTAssertTrue(edited)
        firstWorkspace.select(otherTab.id)
        let selected = await recovery.flush()
        XCTAssertTrue(selected)

        let primary = drafts.appendingPathComponent(firstTab.id.uuidString + "/latest/draft.comp/manifest.json")
        try Data("invalid manifest".utf8).write(to: primary, options: .atomic)
        let resumedWorkspace = ProjectWorkspace()
        let resumed = CompositorWorkspaceRecovery(directory: drafts, legacyDirectory: legacy)
        resumedWorkspace.onSubstantiveProjectSaved = { _ in events += 1 }
        resumed.register(resumedWorkspace)
        await resumed.restoreOnce(in: resumedWorkspace)
        XCTAssertEqual(resumedWorkspace.tabs.map(\.id), [firstTab.id, otherTab.id])
        XCTAssertEqual(resumedWorkspace.current.id, otherTab.id)
        XCTAssertEqual(resumedWorkspace.tabs.first?.session.document?.size, CGSize(width: 320, height: 224))
        XCTAssertEqual(resumedWorkspace.current.session.document?.size, CGSize(width: 451, height: 300))
        XCTAssertEqual(events, 0)
        XCTAssertEqual(try Data(contentsOf: legacy.appendingPathComponent("latest/draft.comp/manifest.json")), oldBytes)

        let replaced = await resumed.flush()
        XCTAssertTrue(replaced)
        let fallback = drafts.appendingPathComponent(firstTab.id.uuidString + "/backup/draft.comp/manifest.json")
        let decoded = try JSONDecoder().decode(ProjectManifest.self, from: Data(contentsOf: fallback))
        XCTAssertEqual(decoded.documentID, snapshot.manifest.documentID)
    }

    @MainActor
    func testUneditedHistoricalFormatUpgradeDoesNotPublishAnEditedMemory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let project = try copyProject("prototype", named: "legacy-format", into: root)
        let manifestURL = project.appendingPathComponent("manifest.json")
        let sourceBytes = try Data(contentsOf: manifestURL)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: sourceBytes) as? [String: Any])
        let records = try XCTUnwrap(legacy["layers"] as? [[String: Any]])
        let originalLayer = try XCTUnwrap(records.first)
        let supportedFields: Set<String> = ["id", "name", "isVisible", "transform", "imageFile"]
        legacy["layers"] = [originalLayer.filter { supportedFields.contains($0.key) }]
        legacy["activeLayerID"] = originalLayer["id"]
        legacy["version"] = 1
        legacy.removeValue(forKey: "resolution")
        legacy.removeValue(forKey: "guides")
        try JSONSerialization.data(withJSONObject: legacy, options: .sortedKeys).write(to: manifestURL, options: .atomic)

        let workspace = ProjectWorkspace()
        var events: [PhotoProjectSavedEvent] = []
        workspace.onSubstantiveProjectSaved = { events.append($0) }
        let opened = await workspace.open(project)
        XCTAssertTrue(opened)
        let unedited = try await workspace.current.controller.save(to: project)
        XCTAssertTrue(unedited)
        XCTAssertTrue(events.isEmpty)
        workspace.current.session.rotateCanvas(clockwise: true)
        let edited = try await workspace.current.controller.save(to: project)
        XCTAssertTrue(edited)
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.pixelWidth, 224)
    }

    @MainActor
    func testRecoveryUsesNewerSavedPackageAndPreservesConflictingDraft() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let original = try copyProject("prototype", named: "clean", into: root)
        let dirty = try copyProject("iosps", named: "unsaved", into: root)
        let directory = root.appendingPathComponent("CompositorDrafts", isDirectory: true)
        let legacy = root.appendingPathComponent("PhotoDrafts", isDirectory: true)

        do {
            let workspace = ProjectWorkspace()
            let recovery = CompositorWorkspaceRecovery(directory: directory, legacyDirectory: legacy)
            recovery.register(workspace)
            await recovery.restoreOnce(in: workspace)
            let openedOriginal = await workspace.open(original)
            XCTAssertTrue(openedOriginal)
            let openedDirty = await workspace.open(dirty)
            XCTAssertTrue(openedDirty)
            workspace.current.session.rotateCanvas(clockwise: true)
            let flushed = await recovery.flush()
            XCTAssertTrue(flushed)
        }

        for project in [original, dirty] {
            let saved = try await ProjectStore.shared.load(from: project)
            let editor = EditorSession()
            editor.installProject(saved, from: project)
            editor.rotateCanvas(clockwise: true)
            if project == dirty { editor.rotateCanvas(clockwise: true) }
            let newer = try XCTUnwrap(editor.projectSnapshot())
            try await ProjectStore.shared.save(newer, to: project)
        }

        let workspace = ProjectWorkspace()
        let recovery = CompositorWorkspaceRecovery(directory: directory, legacyDirectory: legacy)
        recovery.register(workspace)
        await recovery.restoreOnce(in: workspace)
        XCTAssertEqual(workspace.tabs.count, 2)
        let cleanTab = try XCTUnwrap(workspace.tabs.first)
        let dirtyTab = try XCTUnwrap(workspace.tabs.last)
        XCTAssertFalse(cleanTab.session.isModified)
        XCTAssertEqual(cleanTab.session.document?.size, CGSize(width: 224, height: 320))
        XCTAssertTrue(dirtyTab.session.isModified)
        XCTAssertEqual(dirtyTab.session.document?.size, CGSize(width: 300, height: 451))
        XCTAssertEqual(dirtyTab.controller.conflictingDraftSource, dirty)

        let before = try packageBytes(dirty)
        do {
            _ = try await dirtyTab.controller.save(to: dirty)
            XCTFail("A conflicted draft cannot replace its original package.")
        } catch {
            XCTAssertEqual((error as? CocoaError)?.code, .fileWriteFileExists)
        }
        XCTAssertEqual(try packageBytes(dirty), before)
        let separate = root.appendingPathComponent("recovered.comp", isDirectory: true)
        let preserved = try await dirtyTab.controller.save(to: separate)
        XCTAssertTrue(preserved)
        XCTAssertNil(dirtyTab.controller.conflictingDraftSource)
        let diskProject = try await ProjectStore.shared.load(from: dirty)
        XCTAssertNotEqual(dirtyTab.session.document?.id, diskProject.manifest.documentID)
        XCTAssertEqual(try packageBytes(dirty), before)

        cleanTab.session.rotateCanvas(clockwise: true)
        let anotherEditor = EditorSession()
        let currentDisk = try await ProjectStore.shared.load(from: original)
        anotherEditor.installProject(currentDisk, from: original)
        anotherEditor.rotateCanvas(clockwise: false)
        let externallyEdited = try XCTUnwrap(anotherEditor.projectSnapshot())
        try await ProjectStore.shared.save(externallyEdited, to: original)
        let currentBytes = try packageBytes(original)
        // The watcher can acknowledge a change without reloading the editor's baseline.
        cleanTab.controller.externalChanges.knownDigest = try ProjectDigest.compute(for: original, includingAssetContents: true)
        do {
            _ = try await cleanTab.controller.save(to: original)
            XCTFail("Acknowledging an external version must keep the original draft baseline.")
        } catch {
            XCTAssertEqual((error as? CocoaError)?.code, .fileWriteFileExists)
        }
        XCTAssertEqual(try packageBytes(original), currentBytes)
    }

    @MainActor
    func testIndexedDraftsSurviveMissingFirstIndexAndCorruptPrimaryIndex() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let firstID = UUID()
        let secondID = UUID()
        let project = try copyProject("prototype", named: "fixture", into: root)
        let snapshot = try await ProjectStore.shared.load(from: project)
        let editor = EditorSession()
        editor.installProject(snapshot, from: project)
        let persistence = CompositorProjectPersistence()
        persistence.begin(snapshot, alreadySaved: true)
        let metadata = persistence.metadata(for: editor, title: "fixture", documentID: snapshot.manifest.documentID, at: Date())
        let draft = RestoredPhotoDraft(snapshot: snapshot, metadata: metadata)
        let directory = root.appendingPathComponent("CompositorDrafts", isDirectory: true)
        let store = CompositorWorkspaceDraftStore(directory: directory, legacyDirectory: root.appendingPathComponent("PhotoDrafts"))

        let firstSlot = PhotoDraftRecoveryStore(directory: directory.appendingPathComponent(firstID.uuidString))
        try await firstSlot.save(snapshot: snapshot, metadata: metadata)
        let interrupted = try await store.load()
        XCTAssertTrue(interrupted.usedFallbackIndex)
        XCTAssertEqual(interrupted.entries.map(\.tabID), [firstID])

        try await store.save([.init(tabID: secondID, draft: draft)], index: .init(tabs: [secondID, firstID], selected: firstID))
        let newID = UUID()
        try await store.save([.init(tabID: newID, draft: draft)], index: .init(tabs: [firstID, newID], selected: newID))
        try Data("corrupt index".utf8).write(to: directory.appendingPathComponent("workspace.json"), options: .atomic)
        let recovered = try await store.load()
        XCTAssertTrue(recovered.usedFallbackIndex)
        XCTAssertEqual(recovered.entries.map(\.tabID), [firstID, newID])
        XCTAssertEqual(recovered.selected, newID)
    }

    @MainActor
    func testDraftShutdownCommitsTransformAndExcludesCancelledAdjustmentPreview() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let original = try copyProject("prototype", named: "original", into: root)
        let directory = root.appendingPathComponent("CompositorDrafts", isDirectory: true)
        let legacy = root.appendingPathComponent("PhotoDrafts", isDirectory: true)
        let workspace = ProjectWorkspace()
        let recovery = CompositorWorkspaceRecovery(directory: directory, legacyDirectory: legacy)
        recovery.register(workspace)
        await recovery.restoreOnce(in: workspace)
        let opened = await workspace.open(original)
        XCTAssertTrue(opened)
        let session = workspace.current.session
        session.addAdjustment(.exposure)
        let adjustmentID = try XCTUnwrap(session.activeLayerID)
        let before = try XCTUnwrap(session.activeLayer?.adjustment)
        session.adjustmentEditingID = adjustmentID
        await session.beginAdjustmentEditing(adjustmentID)
        let adjustmentPreview = try XCTUnwrap(session.filterEdit)
        adjustmentPreview.settings.exposure.exposure = 2
        XCTAssertTrue(session.previewAdjustmentEditing(preview: true))
        XCTAssertNotEqual(session.activeLayer?.adjustment, before)
        let second = try copyProject("iosps", named: "other", into: root)
        let secondWindow = ProjectWorkspace()
        recovery.register(secondWindow)
        let secondOpened = await secondWindow.open(second)
        XCTAssertTrue(secondOpened)
        let premature = await recovery.flush()
        XCTAssertFalse(premature)
        let drafts = CompositorWorkspaceDraftStore(directory: directory, legacyDirectory: legacy)
        let savedIndependently = try await drafts.load()
        XCTAssertEqual(savedIndependently.entries.map(\.tabID), [secondWindow.current.id])
        XCTAssertTrue(session.finishAdjustmentEditing(commit: false))
        XCTAssertEqual(session.activeLayer?.adjustment, before)

        let imageLayer = try XCTUnwrap(session.document?.layers.first { $0.asset != nil })
        session.selectLayers([imageLayer.id], primary: imageLayer.id)
        session.beginTransform()
        XCTAssertNotNil(session.transformEdit)
        session.nudgeLayer(dx: 12, dy: 7)
        let prepared = await workspace.prepareForDraftShutdown()
        XCTAssertTrue(prepared)
        let flushed = await recovery.flush()
        XCTAssertTrue(flushed)

        let latest = try await drafts.load()
        let saved = try XCTUnwrap(latest.entries.first { $0.tabID == workspace.current.id }?.draft.snapshot)
        let outputLayer = try XCTUnwrap(saved.manifest.layers.first { $0.id == imageLayer.id })
        XCTAssertEqual(outputLayer.transform.origin.x, imageLayer.transform.origin.x + 12)
        XCTAssertEqual(outputLayer.transform.origin.y, imageLayer.transform.origin.y + 7)
        XCTAssertEqual(saved.manifest.layers.first { $0.id == adjustmentID }?.adjustment, before)
    }

    @MainActor
    func testCoordinatedReplacementDetectsSameSizeExternalAssetChange() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let red = try XCTUnwrap(Data(base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGPYYiMJAAKxAQryN384AAAAAElFTkSuQmCC"))
        let blue = try XCTUnwrap(Data(base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGOQtNkCAAF7AQpzS4iQAAAAAElFTkSuQmCC"))
        XCTAssertEqual(red.count, blue.count)
        let source = root.appendingPathComponent("pixel.png")
        try red.write(to: source)
        let editor = EditorSession()
        await editor.importImages([source])
        let snapshot = try XCTUnwrap(editor.projectSnapshot())
        let project = root.appendingPathComponent("asset-change.comp", isDirectory: true)
        try await ProjectStore.shared.save(snapshot, to: project)
        let imageName = try XCTUnwrap(snapshot.manifest.layers.first?.imageFile)
        let asset = project.appendingPathComponent("images").appendingPathComponent(imageName)
        try red.write(to: asset, options: .atomic)
        let stored = try await ProjectStore.shared.loadWithDigest(from: project)
        let watcherDigest = try ProjectDigest.compute(for: project)
        try blue.write(to: asset, options: .atomic)
        XCTAssertEqual(try ProjectDigest.compute(for: project), watcherDigest)
        let changed = try await ProjectStore.shared.loadWithDigest(from: project)
        XCTAssertNotEqual(stored.digest, changed.digest)
        do {
            try await ProjectStore.shared.save(snapshot, to: project, ifUnchanged: stored.digest)
            XCTFail("An external image edit must survive the coordinated replacement.")
        } catch ProjectError.destinationChanged {
            XCTAssertEqual(try Data(contentsOf: asset), blue)
        }
    }

    private func copyProject(_ fixture: String, named name: String, into directory: URL) throws -> URL {
        let resources = try XCTUnwrap(Bundle(for: Self.self).resourceURL)
        let source = resources.appendingPathComponent("CompositorMigrationFixtures/\(fixture)/baseline.comp", isDirectory: true)
        let copy = directory.appendingPathComponent(name + ".comp", isDirectory: true)
        try FileManager.default.copyItem(at: source, to: copy)
        return copy
    }

    private func packageBytes(_ url: URL) throws -> [String: Data] {
        let base = url.resolvingSymlinksInPath().standardizedFileURL
        let rootComponents = base.pathComponents
        let files = try XCTUnwrap(FileManager.default.enumerator(
            at: base, includingPropertiesForKeys: [.isRegularFileKey]
        ))
        var bytes: [String: Data] = [:]
        for case let file as URL in files {
            if try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true {
                let components = file.resolvingSymlinksInPath().standardizedFileURL.pathComponents
                guard components.starts(with: rootComponents) else { throw CocoaError(.fileReadCorruptFile) }
                let relativePath = components.dropFirst(rootComponents.count).joined(separator: "/")
                bytes[relativePath] = try Data(contentsOf: file)
            }
        }
        return bytes
    }

    private func pixels(_ image: CGImage) throws -> Data {
        let bitmap = try BrushRaster.context(width: image.width, height: image.height, mask: false)
        BrushRaster.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height), mask: false, context: bitmap)
        return Data(bytes: try XCTUnwrap(bitmap.data), count: bitmap.bytesPerRow * image.height)
    }
}
