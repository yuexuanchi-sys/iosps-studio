import BirthdayCore
import CoreGraphics
import Foundation
import ImageIO
import MediaIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

@MainActor
private final class ControlledClock {
    private var current: Date
    init(_ start: Date) { self.current = start }
    func set(_ date: Date) { current = date }
    func advance(by seconds: TimeInterval) { current = current.addingTimeInterval(seconds) }
    func now() -> Date { current }
}

final class PhotoMemorySessionTests: XCTestCase {
    @MainActor
    func testEndToEndSaveOrderRestartUpdateSaveAsAndTieBreak() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let mediaDir = root.appendingPathComponent("Media", isDirectory: true)
        let memoriesDir = root.appendingPathComponent("PhotoMemories", isDirectory: true)
        let projectsDir = root.appendingPathComponent("Projects", isDirectory: true)
        try FileManager.default.createDirectory(at: projectsDir, withIntermediateDirectories: true)

        let photoA = root.appendingPathComponent("photo-a.png")
        let photoB = root.appendingPathComponent("photo-b.png")
        try writePNG(to: photoA, width: 160, height: 120, color: (0.85, 0.2, 0.2))
        try writePNG(to: photoB, width: 160, height: 120, color: (0.2, 0.35, 0.85))

        let clock = ControlledClock(Date(timeIntervalSince1970: 1_795_100_000))
        let compA = projectsDir.appendingPathComponent("work-a.comp", isDirectory: true)
        let compB = projectsDir.appendingPathComponent("work-b.comp", isDirectory: true)
        let idA: ProjectID
        let idB: ProjectID

        do {
            let library = MediaLibrary(directory: mediaDir)
            let store = PhotoMemoryStore(directory: memoriesDir, library: library)
            let memories = PhotoMemorySession(store: store)
            let workspace = ProjectWorkspace()
            workspace.onSubstantiveProjectSaved = { event in _ = memories.handleProjectSaved(event) }

            // Save Photo A (2:1 crop -> 160x80).
            await workspace.receive([photoA])
            let tabA = workspace.current
            tabA.controller.clock = { clock.now() }
            tabA.session.selectTool(.crop)
            tabA.session.cropRatioChoice = "2:1"
            tabA.session.changeCropRatio()
            await tabA.session.commitCrop()
            let savedCompA = try await tabA.controller.save(to: compA)
            XCTAssertTrue(savedCompA)
            await memories.waitForInFlightPublications()
            idA = ProjectID(rawValue: try XCTUnwrap(tabA.session.document?.id))

            // Save Photo B later (1:1 crop -> 120x120) in a second tab.
            clock.advance(by: 60)
            await workspace.receive([photoB])
            let tabB = workspace.current
            tabB.controller.clock = { clock.now() }
            tabB.session.selectTool(.crop)
            tabB.session.cropRatioChoice = "1:1"
            tabB.session.changeCropRatio()
            await tabB.session.commitCrop()
            let savedCompB = try await tabB.controller.save(to: compB)
            XCTAssertTrue(savedCompB)
            await memories.waitForInFlightPublications()
            idB = ProjectID(rawValue: try XCTUnwrap(tabB.session.document?.id))

            XCTAssertEqual(memories.items.map(\.id), [idB, idA])
        }

        // Simulate app restart -> order preserved and opening reopens exact project.
        let restartedMemories = PhotoMemorySession(store: PhotoMemoryStore(directory: memoriesDir, library: MediaLibrary(directory: mediaDir)))
        await restartedMemories.reload()
        XCTAssertEqual(restartedMemories.items.map(\.id), [idB, idA])

        let restartedWorkspace = ProjectWorkspace()
        restartedWorkspace.onSubstantiveProjectSaved = { event in _ = restartedMemories.handleProjectSaved(event) }
        let entryA = try XCTUnwrap(restartedMemories.items.first { $0.id == idA })
        let openedA = await restartedWorkspace.open(entryA.projectURL)
        XCTAssertTrue(openedA)
        let reopenedTabA = restartedWorkspace.current
        reopenedTabA.controller.clock = { clock.now() }
        XCTAssertEqual(reopenedTabA.session.document?.width, 160)
        XCTAssertEqual(reopenedTabA.session.document?.height, 80)

        // Re-edit A (rotate 90 -> 80x160) and save -> updates preview & moves A above B with NO duplicate.
        clock.advance(by: 120)
        reopenedTabA.session.rotateCanvas(clockwise: true)
        let resavedCompA = try await reopenedTabA.controller.save(to: compA)
        XCTAssertTrue(resavedCompA)
        await restartedMemories.waitForInFlightPublications()
        XCTAssertEqual(restartedMemories.items.count, 2)
        XCTAssertEqual(restartedMemories.items.map(\.id), [idA, idB])
        XCTAssertEqual(restartedMemories.items[0].entry.pixelWidth, 80)
        XCTAssertEqual(restartedMemories.items[0].entry.pixelHeight, 160)

        // Save As independent project at the EXACT SAME timestamp -> creates 3rd entry sorted by ProjectID.
        let compC = projectsDir.appendingPathComponent("work-c.comp", isDirectory: true)
        let savedCompC = try await reopenedTabA.controller.save(to: compC, asNew: true)
        XCTAssertTrue(savedCompC)
        await restartedMemories.waitForInFlightPublications()
        let idC = ProjectID(rawValue: try XCTUnwrap(reopenedTabA.session.document?.id))
        XCTAssertNotEqual(idC, idA)
        XCTAssertEqual(restartedMemories.items.count, 3)
        let topTwo = Array(restartedMemories.items.prefix(2)).map(\.id)
        let expectedTopTwo = [idA, idC].sorted { $0.rawValue.uuidString < $1.rawValue.uuidString }
        XCTAssertEqual(topTwo, expectedTopTwo)
        XCTAssertEqual(restartedMemories.items[2].id, idB)
    }

    @MainActor
    func testNonSubstantiveActionsKeepTimelineIntactAndMovieHandoffUsesSavedVersion() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let mediaDir = root.appendingPathComponent("Media", isDirectory: true)
        let memoriesDir = root.appendingPathComponent("PhotoMemories", isDirectory: true)
        let projectsDir = root.appendingPathComponent("Projects", isDirectory: true)
        try FileManager.default.createDirectory(at: projectsDir, withIntermediateDirectories: true)

        let source = root.appendingPathComponent("original.png")
        try writePNG(to: source, width: 200, height: 120, color: (0.2, 0.65, 0.35))

        let clock = ControlledClock(Date(timeIntervalSince1970: 1_795_200_000))
        let library = MediaLibrary(directory: mediaDir)
        let store = PhotoMemoryStore(directory: memoriesDir, library: library)
        let memories = PhotoMemorySession(store: store)
        let workspace = ProjectWorkspace()
        workspace.onSubstantiveProjectSaved = { event in _ = memories.handleProjectSaved(event) }

        // 1. Import only, save without edit, standalone export -> timeline stays empty.
        await workspace.receive([source])
        let tab = workspace.current
        tab.controller.clock = { clock.now() }
        let session = tab.session
        let savedRaw = try await tab.controller.save(to: projectsDir.appendingPathComponent("raw.comp", isDirectory: true))
        XCTAssertTrue(savedRaw)
        try await ImageExporter.shared.exportPNG(try XCTUnwrap(session.projectSnapshot()), to: root.appendingPathComponent("out.png"))
        await memories.waitForInFlightPublications()
        XCTAssertTrue(memories.items.isEmpty)

        // 2. Substantive edit (1:1 crop -> 120x120) + save -> 1 entry.
        session.selectTool(.crop)
        session.cropRatioChoice = "1:1"
        session.changeCropRatio()
        await session.commitCrop()
        let savedURL = projectsDir.appendingPathComponent("cropped.comp", isDirectory: true)
        let savedCropped1 = try await tab.controller.save(to: savedURL)
        XCTAssertTrue(savedCropped1)
        await memories.waitForInFlightPublications()
        XCTAssertEqual(memories.items.count, 1)
        let baselineEntry = memories.items[0].entry

        // 3. Repeat save, unsaved edit, undo-back save -> entry & timestamp unchanged.
        clock.advance(by: 30)
        let savedCropped2 = try await tab.controller.save(to: savedURL)
        XCTAssertTrue(savedCropped2)
        session.rotateCanvas(clockwise: true)
        await memories.waitForInFlightPublications()
        XCTAssertEqual(memories.items.count, 1)
        XCTAssertEqual(memories.items[0].entry, baselineEntry)
        session.undo()
        let savedCropped3 = try await tab.controller.save(to: savedURL)
        XCTAssertTrue(savedCropped3)
        await memories.waitForInFlightPublications()
        XCTAssertEqual(memories.items.count, 1)
        XCTAssertEqual(memories.items[0].entry, baselineEntry)

        // 4. Read-only index directory -> previous list stays intact and retry updates cleanly without duplicates.
        clock.advance(by: 60)
        session.selectTool(.crop)
        session.cropRatioChoice = "2:1"
        session.changeCropRatio()
        await session.commitCrop() // 120x60
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: memoriesDir.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: memoriesDir.path) }
        let savedCropped4 = try await tab.controller.save(to: savedURL)
        XCTAssertTrue(savedCropped4)
        await memories.waitForInFlightPublications()
        XCTAssertTrue(memories.hasPendingRetries)
        XCTAssertEqual(memories.items.count, 1)
        XCTAssertEqual(memories.items[0].entry, baselineEntry)

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: memoriesDir.path)
        let retrySucceeded = await memories.retryPendingPublications()
        XCTAssertTrue(retrySucceeded)
        XCTAssertFalse(memories.hasPendingRetries)
        XCTAssertEqual(memories.items.count, 1)
        XCTAssertEqual(memories.items[0].entry.pixelWidth, 120)
        XCTAssertEqual(memories.items[0].entry.pixelHeight, 60)

        // 5. Handoff to PhotoMovieSession resolves the SAVED edited version (120x60).
        let movieMedia = try XCTUnwrap(memories.items[0].movieMedia)
        let movieSession = PhotoMovieSession(library: library, previewDirectory: root.appendingPathComponent("MoviePreview"))
        XCTAssertTrue(movieSession.addPreparedPhoto(movieMedia, name: memories.items[0].entry.title))
        XCTAssertEqual(movieSession.photos.count, 1)
        let handedOffURL = movieSession.photos[0].sourceURL
        let imgSource = try XCTUnwrap(CGImageSourceCreateWithURL(handedOffURL as CFURL, nil))
        let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imgSource, 0, nil))
        XCTAssertEqual(img.width, 120)
        XCTAssertEqual(img.height, 60)
    }

    private func makeDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        return dir
    }

    private func writePNG(to url: URL, width: Int, height: Int, color: (CGFloat, CGFloat, CGFloat)) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: color.0, green: color.1, blue: color.2, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
    }
}
