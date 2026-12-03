import BirthdayCore
import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

@MainActor
private final class EventRecorder {
    private(set) var events: [PhotoProjectSavedEvent] = []

    func record(_ event: PhotoProjectSavedEvent) {
        events.append(event)
    }
}

@MainActor
private final class StepClock {
    private var tick = 0
    private let start: Date

    init(start: Date) {
        self.start = start
    }

    func next() -> Date {
        tick += 1
        return start.addingTimeInterval(TimeInterval(tick * 10))
    }
}

final class PhotoEditingSessionTests: XCTestCase {
    @MainActor
    func testHistorySupportsTwentyFiveUndoRedoAndClearsRedoOnNewEdit() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("fixture.png")
        try writeImage(to: source, width: 160, height: 120, type: .png)
        let originalDigest = SHA256.hash(data: try Data(contentsOf: source))

        let workspace = ProjectWorkspace()
        let recorder = EventRecorder()
        workspace.onSubstantiveProjectSaved = { recorder.record($0) }
        await workspace.receive([source])
        let session = workspace.current.session

        XCTAssertEqual(session.document?.width, 160)
        XCTAssertEqual(session.document?.height, 120)
        XCTAssertEqual(session.history.undoCount, 0)
        XCTAssertEqual(session.history.redoCount, 0)
        XCTAssertTrue(recorder.events.isEmpty)

        // Commit 25 undoable edits (23 geometry steps + 2 exposure commits).
        for step in 0..<23 {
            if step % 3 == 0 {
                session.flipCanvas(horizontally: true)
            } else {
                session.rotateCanvas(clockwise: true)
            }
        }
        session.beginFilter(.exposure)
        var s1 = FilterSettings()
        s1.exposure.exposure = 0.6
        session.updateFilter(s1, preview: true)
        await session.commitFilter()

        session.beginFilter(.exposure)
        var s2 = FilterSettings()
        s2.exposure.exposure = -0.3
        session.updateFilter(s2, preview: true)
        await session.commitFilter()

        XCTAssertEqual(session.history.undoCount, 25)
        XCTAssertTrue(session.canUndo)
        XCTAssertFalse(session.canRedo)

        for _ in 0..<22 { session.undo() }
        XCTAssertEqual(session.history.undoCount, 3)
        XCTAssertEqual(session.history.redoCount, 22)

        for _ in 0..<5 { session.redo() }
        XCTAssertEqual(session.history.undoCount, 8)
        XCTAssertEqual(session.history.redoCount, 17)

        session.rotateCanvas(clockwise: true)
        XCTAssertEqual(session.history.undoCount, 9)
        XCTAssertEqual(session.history.redoCount, 0)
        XCTAssertFalse(session.canRedo)

        XCTAssertTrue(recorder.events.isEmpty)
        XCTAssertEqual(SHA256.hash(data: try Data(contentsOf: source)), originalDigest)
    }

    @MainActor
    func testDraftRecoveryPracticeSamplesCompareOriginalAndEXIFOrientation() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("oriented.jpg")
        try writeImage(to: source, width: 160, height: 120, type: .jpeg, orientation: .right)
        let originalDigest = SHA256.hash(data: try Data(contentsOf: source))

        let draftDir = root.appendingPathComponent("CompositorDrafts", isDirectory: true)
        let legacyDir = root.appendingPathComponent("LegacyDrafts", isDirectory: true)
        let recovery = CompositorWorkspaceRecovery(directory: draftDir, legacyDirectory: legacyDir)
        let workspace = ProjectWorkspace()
        recovery.register(workspace)
        await workspace.receive([source])
        let session = workspace.current.session

        // EXIF .right rotates 160x120 into 120x160.
        XCTAssertEqual(session.document?.width, 120)
        XCTAssertEqual(session.document?.height, 160)
        XCTAssertNotNil(session.compareOriginalImage)

        // Compare original & simplified/pro mode switch never alter document state or history.
        session.toggleCompareOriginal()
        XCTAssertTrue(session.isComparingOriginal)
        session.showsProPanels = false
        XCTAssertFalse(session.showsProPanels)
        session.showsProPanels = true
        session.toggleCompareOriginal()
        XCTAssertFalse(session.isComparingOriginal)
        XCTAssertEqual(session.history.undoCount, 0)

        // Crop 1:1 (120x120) and flush draft recovery.
        session.selectTool(.crop)
        session.cropRatioChoice = "1:1"
        session.changeCropRatio()
        await session.commitCrop()
        XCTAssertEqual(session.document?.width, 120)
        XCTAssertEqual(session.document?.height, 120)
        let flushed = await recovery.flush()
        XCTAssertTrue(flushed)

        // Fresh workspace restores the cropped draft cleanly.
        let restoredWorkspace = ProjectWorkspace()
        let restoredRecovery = CompositorWorkspaceRecovery(directory: draftDir, legacyDirectory: legacyDir)
        restoredRecovery.register(restoredWorkspace)
        await restoredRecovery.restoreOnce(in: restoredWorkspace)
        XCTAssertTrue(restoredWorkspace.current.wasRestored)
        XCTAssertEqual(restoredWorkspace.current.session.document?.width, 120)
        XCTAssertEqual(restoredWorkspace.current.session.document?.height, 120)

        // Built-in offline practice samples open cleanly in separate tabs without altering existing work.
        let tabCountBefore = restoredWorkspace.tabs.count
        for sample in BuiltInPracticeSample.allCases {
            restoredWorkspace.openPracticeSample(sample)
            XCTAssertNotNil(restoredWorkspace.current.session.document)
            XCTAssertNotNil(restoredWorkspace.current.session.sampleGuideTip)
        }
        XCTAssertEqual(restoredWorkspace.tabs.count, tabCountBefore + BuiltInPracticeSample.allCases.count)

        XCTAssertEqual(SHA256.hash(data: try Data(contentsOf: source)), originalDigest)
    }

    @MainActor
    func testSubstantiveSaveCallbackMatrixAndReadOnlyFailureProtection() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let outputs = root.appendingPathComponent("Outputs", isDirectory: true)
        try FileManager.default.createDirectory(at: outputs, withIntermediateDirectories: false)

        let source = root.appendingPathComponent("photo.png")
        try writeImage(to: source, width: 160, height: 120, type: .png)
        let originalDigest = SHA256.hash(data: try Data(contentsOf: source))

        let clock = StepClock(start: Date(timeIntervalSince1970: 1_795_000_000))
        let workspace = ProjectWorkspace()
        let recorder = EventRecorder()
        workspace.onSubstantiveProjectSaved = { recorder.record($0) }
        await workspace.receive([source])
        let tab = workspace.current
        tab.controller.clock = { clock.next() }
        let session = tab.session

        // 1. Import only -> 0 events.
        XCTAssertEqual(recorder.events.count, 0)

        // 2. Save without substantive edit -> writes file, 0 events.
        let uneditedProject = outputs.appendingPathComponent("unedited.comp", isDirectory: true)
        let savedUnedited = try await tab.controller.save(to: uneditedProject)
        XCTAssertTrue(savedUnedited)
        XCTAssertEqual(recorder.events.count, 0)

        // 3. Standalone PNG export -> 0 events.
        let exportedPNG = outputs.appendingPathComponent("standalone.png")
        try await ImageExporter.shared.exportPNG(try XCTUnwrap(session.projectSnapshot()), to: exportedPNG)
        let pngImg = try decodeImage(at: exportedPNG)
        XCTAssertEqual(pngImg.width, 160)
        XCTAssertEqual(pngImg.height, 120)
        XCTAssertEqual(recorder.events.count, 0)

        // 4. Substantive edit (2:1 crop + CW rotate -> 80x160) + Save -> Event #1.
        session.selectTool(.crop)
        session.cropRatioChoice = "2:1"
        session.changeCropRatio()
        await session.commitCrop()
        session.rotateCanvas(clockwise: true)
        XCTAssertEqual(session.document?.width, 80)
        XCTAssertEqual(session.document?.height, 160)
        let projectA = outputs.appendingPathComponent("project-a.comp", isDirectory: true)
        let savedA1 = try await tab.controller.save(to: projectA)
        XCTAssertTrue(savedA1)
        XCTAssertEqual(recorder.events.count, 1)
        XCTAssertEqual(recorder.events[0].reference.fileURL, projectA)
        XCTAssertEqual(recorder.events[0].pixelWidth, 80)
        XCTAssertEqual(recorder.events[0].pixelHeight, 160)
        XCTAssertFalse(recorder.events[0].previewPNGData.isEmpty)
        XCTAssertFalse(recorder.events[0].isSavedAsNew)

        // 5. Repeat save with no new edits -> 0 new events.
        let savedA2 = try await tab.controller.save(to: projectA)
        XCTAssertTrue(savedA2)
        XCTAssertEqual(recorder.events.count, 1)

        // 6. Edit then undo back to saved state -> 0 new events.
        session.rotateCanvas(clockwise: true)
        session.undo()
        let savedA3 = try await tab.controller.save(to: projectA)
        XCTAssertTrue(savedA3)
        XCTAssertEqual(recorder.events.count, 1)

        // 7. Substantive edit + failed save in read-only directory -> 0 new events, previous file intact.
        session.rotateCanvas(clockwise: true)
        let projectABeforeFailure = try Data(contentsOf: projectA.appendingPathComponent("manifest.json"))
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: outputs.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: outputs.path) }
        do {
            _ = try await tab.controller.save(to: projectA)
            XCTFail("Expected write failure into read-only folder")
        } catch {
            XCTAssertEqual(recorder.events.count, 1)
            XCTAssertEqual(try Data(contentsOf: projectA.appendingPathComponent("manifest.json")), projectABeforeFailure)
        }

        // 8. Restore permissions & retry save -> Event #2 with same ProjectID.
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: outputs.path)
        let savedA4 = try await tab.controller.save(to: projectA)
        XCTAssertTrue(savedA4)
        XCTAssertEqual(recorder.events.count, 2)
        XCTAssertEqual(recorder.events[1].reference.projectID, recorder.events[0].reference.projectID)
        XCTAssertGreaterThan(recorder.events[1].savedAt, recorder.events[0].savedAt)

        // 9. Save As independent project -> Event #3 with brand-new ProjectID.
        let projectB = outputs.appendingPathComponent("project-b.comp", isDirectory: true)
        let savedB = try await tab.controller.save(to: projectB, asNew: true)
        XCTAssertTrue(savedB)
        XCTAssertEqual(recorder.events.count, 3)
        XCTAssertNotEqual(recorder.events[2].reference.projectID, recorder.events[0].reference.projectID)
        XCTAssertEqual(recorder.events[2].reference.fileURL, projectB)
        XCTAssertTrue(recorder.events[2].isSavedAsNew)

        XCTAssertEqual(SHA256.hash(data: try Data(contentsOf: source)), originalDigest)
    }

    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        return directory
    }

    private func writeImage(
        to url: URL, width: Int, height: Int, type: UTType, orientation: CGImagePropertyOrientation? = nil
    ) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let alpha: CGImageAlphaInfo = type == .png ? .premultipliedLast : .noneSkipLast
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: alpha.rawValue
        ))
        if type == .png {
            context.clear(CGRect(x: 0, y: 0, width: width, height: height))
        } else {
            context.setFillColor(red: 0.94, green: 0.90, blue: 0.84, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        context.setFillColor(red: 0.22, green: 0.45, blue: 0.78, alpha: 1)
        context.fill(CGRect(x: 10, y: 10, width: width - 20, height: height - 20))
        context.setFillColor(red: 0.85, green: 0.34, blue: 0.22, alpha: 1)
        context.fill(CGRect(x: width / 2, y: 16, width: width / 3, height: height / 3))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil))
        let properties = orientation.map { [kCGImagePropertyOrientation: $0.rawValue] as CFDictionary }
        CGImageDestinationAddImage(destination, image, properties)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    private func decodeImage(at url: URL) throws -> CGImage {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }
}
