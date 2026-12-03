import AVFoundation
import BirthdayCore
import Foundation
import MediaIO
import XCTest
@testable import VideoEngine

final class NovaCutWorkspaceTests: XCTestCase {
    @MainActor
    func testImportReorderSplitAndRestoreNativeProject() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let fixtures = try videoFixtures()
        let bytes = try fixtures.map { try Data(contentsOf: $0) }
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let drafts = root.appendingPathComponent("Drafts")
        let workspace = EditorState(library: library, draftDirectory: drafts)
        let work = try XCTUnwrap(workspace.importURLs(fixtures))
        await work.value

        let videoTrack = try XCTUnwrap(workspace.montaje.pistas.last { $0.tipo == .video })
        let original = videoTrack.clips
        XCTAssertEqual(original.count, 2)
        XCTAssertEqual(original.map(\.inicio), [0, 60])
        XCTAssertEqual(original.map(\.duracion), [60, 60])
        XCTAssertEqual(try fixtures.map { try Data(contentsOf: $0) }, bytes)

        XCTAssertTrue(workspace.reorderClipByDragging(original[1].id, over: original[0].id, before: true))
        let swapped = try XCTUnwrap(workspace.montaje.pista(videoTrack.id))
        XCTAssertEqual(swapped.clips.map(\.id), original.reversed().map(\.id))
        workspace.seleccionarClip(swapped.clips[0].id)
        workspace.seek(toFrame: 30)
        workspace.splitAtPlayhead()
        let split = try XCTUnwrap(workspace.montaje.pista(videoTrack.id)).clips
        XCTAssertEqual(split.map(\.inicio), [0, 30, 60])
        XCTAssertEqual(split.map(\.duracion), [30, 30, 60])
        XCTAssertNotEqual(split[0].enlace, split[1].enlace)
        XCTAssertEqual(workspace.montaje.grupoEnlazado(de: split[0].id).count, 2)
        XCTAssertEqual(workspace.montaje.grupoEnlazado(de: split[1].id).count, 2)

        workspace.undo()
        XCTAssertEqual(workspace.montaje.pista(videoTrack.id), swapped)
        workspace.redo()
        XCTAssertEqual(workspace.montaje.pista(videoTrack.id)?.clips, split)

        workspace.seleccionarClip(split[1].id)
        workspace.borrarConArrastre()
        let withoutWaste = try XCTUnwrap(workspace.montaje.pista(videoTrack.id)).clips
        XCTAssertEqual(withoutWaste.map(\.id), [split[0].id, split[2].id])
        XCTAssertEqual(withoutWaste.map(\.inicio), [0, 30])
        workspace.undo()
        XCTAssertEqual(workspace.montaje.pista(videoTrack.id)?.clips, split)

        workspace.flushDraft()
        let recovered = EditorState(library: library, draftDirectory: drafts)
        await recovered.restoreDraft()
        XCTAssertEqual(recovered.montaje, workspace.montaje)

        let destination = root.appendingPathComponent("剪辑.editorcito")
        try workspace.saveProject(at: destination)
        let reopened = EditorState(library: library, draftDirectory: root.appendingPathComponent("Reopen"))
        await reopened.cargarProyecto(desde: destination)
        XCTAssertEqual(reopened.montaje, workspace.montaje)

        let invalid = root.appendingPathComponent("损坏.editorcito")
        try Data("invalid".utf8).write(to: invalid)
        await reopened.cargarProyecto(desde: invalid)
        XCTAssertEqual(reopened.montaje, workspace.montaje)
    }

    @MainActor
    func testLegacyVideoDocumentPreservesMediaIDsAndTrimmedFrames() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let results = await library.importFiles(try videoFixtures())
        let imported = try results.map { try $0.get() }
        let legacy = Project(content: .video(VideoProject(
            sources: imported.map(\.id),
            frameRanges: [.init(start: 15, count: 30), .init(start: 0, count: 60)]
        )))
        let url = root.appendingPathComponent("旧剪辑.json")
        try JSONEncoder().encode(legacy).write(to: url)
        let workspace = EditorState(library: library, draftDirectory: root.appendingPathComponent("Drafts"))
        await workspace.cargarProyecto(desde: url)
        let clips = try XCTUnwrap(workspace.montaje.pistas.last { $0.tipo == .video }).clips
        XCTAssertEqual(clips.map(\.mediaID), imported.map(\.id.rawValue))
        XCTAssertEqual(clips.map(\.duracion), [30, 60])
        XCTAssertEqual(clips.map(\.inicio), [0, 30])
    }

    @MainActor
    func testMixedImportRetimeFreezeAndAtomicExportRecovery() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let videos = try videoFixtures()
        let corrupt = root.appendingPathComponent("corrupt.mov")
        try Data("unreadable".utf8).write(to: corrupt)
        let absent = root.appendingPathComponent("missing.mp4")
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let workspace = EditorState(library: library, draftDirectory: root.appendingPathComponent("Drafts"))
        let pending = try XCTUnwrap(workspace.importURLs([videos[0], corrupt, absent, videos[1]]))
        await pending.value
        XCTAssertTrue(workspace.status.contains(corrupt.lastPathComponent))
        XCTAssertTrue(workspace.status.contains(absent.lastPathComponent))
        let videoTrack = try XCTUnwrap(workspace.montaje.pistasDeVideo.last)
        XCTAssertEqual(videoTrack.clips.count, 2)
        for (index, clip) in videoTrack.clips.enumerated() {
            let media = try await library.load(id: MediaID(rawValue: clip.mediaID))
            let url = try XCTUnwrap(media?.sourceURL)
            XCTAssertNotEqual(url, videos[index])
            XCTAssertEqual(try Data(contentsOf: url), try Data(contentsOf: videos[index]))
        }

        workspace.fijarVelocidad(videoTrack.clips[0].id, 0.5)
        workspace.fijarVelocidad(videoTrack.clips[1].id, 2)
        XCTAssertEqual(workspace.duracionEnFrames, 150)
        let retimed = try XCTUnwrap(workspace.montaje.pista(videoTrack.id))
        XCTAssertEqual(retimed.clips.map(\.duracion), [120, 30])
        XCTAssertEqual(workspace.originalSoundTrack?.clips.map(\.duracion), [120, 30])
        workspace.seleccionarClip(retimed.clips[0].id)
        workspace.seek(toFrame: 30)
        workspace.freezeAtPlayhead()
        XCTAssertEqual(workspace.duracionEnFrames, 180)
        let freeze = try XCTUnwrap(workspace.montaje.pista(videoTrack.id)?.clips.first { $0.velocidad == 0 })
        XCTAssertEqual(freeze.inicio, 30)
        XCTAssertEqual(freeze.duracion, 30)
        XCTAssertEqual(freeze.entradaEnOrigen, 15)
        workspace.undo()
        XCTAssertEqual(workspace.montaje.pista(videoTrack.id), retimed)
        workspace.redo()
        XCTAssertEqual(workspace.duracionEnFrames, 180)

        let outputs = root.appendingPathComponent("Outputs")
        try FileManager.default.createDirectory(at: outputs, withIntermediateDirectories: false)
        let project = outputs.appendingPathComponent("edit.editorcito")
        let output = outputs.appendingPathComponent("edit.mp4")
        try workspace.saveProject(at: project)
        let saved = try Data(contentsOf: project)
        workspace.exportMovie(preset: .mp4, to: output)
        try await waitForExport(workspace)
        let first = try Data(contentsOf: output)
        let asset = AVURLAsset(url: output)
        let duration = try await asset.load(.duration)
        let video = try await asset.loadTracks(withMediaType: .video)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(duration.seconds, 6, accuracy: 1.0 / 30)
        XCTAssertEqual(video.count, 1)
        XCTAssertEqual(audio.count, 1)

        workspace.exportMovie(preset: .mp4, to: output)
        workspace.cancelarExportacion()
        try await waitForExport(workspace)
        XCTAssertEqual(try Data(contentsOf: output), first)

        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: outputs.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: outputs.path) }
        XCTAssertThrowsError(try workspace.saveProject(at: project))
        workspace.exportMovie(preset: .mp4, to: output)
        try await waitForExport(workspace)
        XCTAssertEqual(try Data(contentsOf: project), saved)
        XCTAssertEqual(try Data(contentsOf: output), first)
        XCTAssertFalse(try FileManager.default.contentsOfDirectory(atPath: outputs.path).contains { $0.hasSuffix(".part") })
    }

    @MainActor
    private func waitForExport(_ workspace: EditorState) async throws {
        let deadline = ContinuousClock.now + .seconds(25)
        while workspace.isExporting, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(15))
        }
        XCTAssertFalse(workspace.isExporting, workspace.status)
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    }

    private func videoFixtures() throws -> [URL] {
        let bundle = Bundle(for: Self.self)
        return try [("source-a", "mov"), ("source-b", "mp4")].map { name, ext in
            try XCTUnwrap(bundle.url(forResource: name, withExtension: ext, subdirectory: "VideoEditorFixtures"))
        }
    }
}
