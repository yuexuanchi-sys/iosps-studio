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
