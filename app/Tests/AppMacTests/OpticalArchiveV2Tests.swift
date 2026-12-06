import AppKit
import AVFoundation
import BirthdayCore
import CoreGraphics
import DesignSystem
import Foundation
import GiftKit
import ImageIO
import MediaIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class OpticalArchiveV2Tests: XCTestCase {

    // MARK: - T-0718: Offline WKURLSchemeHandler Security, Resolution & Stage Bridge

    @MainActor
    func testOpticalStageSchemeHandlerSecurityAndStageBridgeMapping() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let stageDir = root.appendingPathComponent("StageCore", isDirectory: true)
        try FileManager.default.createDirectory(at: stageDir, withIntermediateDirectories: true)
        let htmlURL = stageDir.appendingPathComponent("stage.html")
        let jsURL = stageDir.appendingPathComponent("stage-core.js")
        try Data("<!doctype html>".utf8).write(to: htmlURL)
        try Data("window.ShiguangbuStage = {};".utf8).write(to: jsURL)

        let outsideFile = root.appendingPathComponent("secret.txt")
        try Data("private".utf8).write(to: outsideFile)
        let escapedLink = stageDir.appendingPathComponent("stage-core-link.js")
        try FileManager.default.createSymbolicLink(at: escapedLink, withDestinationURL: outsideFile)

        let photoURL = root.appendingPathComponent("cover.png")
        try writePNG(color: (0.82, 0.56, 0.32), to: photoURL)
        let photoUUID = UUID()

        let handler = OpticalStageSchemeHandler(stageCoreDirectory: stageDir)
        handler.updateMemoryPhotos([photoUUID.uuidString: photoURL])

        // Valid bundled stage resources resolve with strict UTF-8 MIME types.
        let resolvedHTML = try XCTUnwrap(handler.resolveFile(for: URL(string: "shiguangbu-stage://app/stage.html")!))
        XCTAssertEqual(resolvedHTML.url.standardizedFileURL, htmlURL.standardizedFileURL)
        XCTAssertEqual(resolvedHTML.mimeType, "text/html; charset=utf-8")

        let resolvedJS = try XCTUnwrap(handler.resolveFile(for: URL(string: "shiguangbu-stage://app/stage-core.js")!))
        XCTAssertEqual(resolvedJS.url.standardizedFileURL, jsURL.standardizedFileURL)
        XCTAssertEqual(resolvedJS.mimeType, "application/javascript; charset=utf-8")

        // Valid registered memory photo resolves cleanly.
        let resolvedPhoto = try XCTUnwrap(handler.resolveFile(for: URL(string: "shiguangbu-stage://memory-photo/\(photoUUID.uuidString).png?v=1_0")!))
        XCTAssertEqual(resolvedPhoto.url.standardizedFileURL, photoURL.standardizedFileURL)
        XCTAssertEqual(resolvedPhoto.mimeType, "image/png")

        // Security rejections: path traversal, unknown host, unknown file, unregistered UUID, non-UUID, external scheme.
        let forbiddenURLs = [
            "shiguangbu-stage://app/../secret.txt",
            "shiguangbu-stage://app/sub/stage.html",
            "shiguangbu-stage://app/stage-core-link.js",
            "shiguangbu-stage://app/unknown.js",
            "shiguangbu-stage://evil.com/stage.html",
            "shiguangbu-stage://memory-photo/not-a-uuid.png",
            "shiguangbu-stage://memory-photo/\(UUID().uuidString).png",
            "https://y.qq.com/",
        ]
        for raw in forbiddenURLs {
            let url = try XCTUnwrap(URL(string: raw))
            XCTAssertNil(handler.resolveFile(for: url), "Must reject forbidden stage URL: \(raw)")
        }

        // Layer ID round-trip mapping & bridge suspend/detach lifecycle.
        for kind in KeepsakeBox3DState.LayerKind.allCases {
            let jsID = OpticalStageBridge.jsLayerID(for: kind)
            XCTAssertEqual(OpticalStageBridge.layerKind(forJSID: jsID), kind)
        }
        let bridge = OpticalStageBridge(schemeHandler: handler)
        bridge.handleScriptMessage(["type": "ready"])
        XCTAssertTrue(bridge.isReady)
        bridge.releaseGPU()
        XCTAssertTrue(bridge.isSuspended)
        bridge.detach()
        XCTAssertFalse(bridge.isReady)
        XCTAssertTrue(bridge.isSuspended)
    }

    // MARK: - T-0719: Memory LightBox CRUD, Archive Catalog Linkage, Search & Filtered Detail Stepping

    @MainActor
    func testMemoryLightBoxArchiveLinkageRestartPersistenceSearchAndFavoritesDetailStepping() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let library = MediaLibrary(directory: root.appendingPathComponent("Media", isDirectory: true))
        let memStore = PhotoMemoryStore(directory: root.appendingPathComponent("Memories", isDirectory: true), library: library)
        let memSession = PhotoMemorySession(store: memStore)

        let pngA = try makePNGData(color: (0.85, 0.45, 0.30))
        let pngB = try makePNGData(color: (0.28, 0.56, 0.64))
        let projA = root.appendingPathComponent("a.comp")
        let projB = root.appendingPathComponent("b.comp")
        try Data("stub".utf8).write(to: projA)
        try Data("stub".utf8).write(to: projB)

        let idA = ProjectID()
        let idB = ProjectID()
        _ = await memSession.publishNow(PhotoMemoryPublication(
            projectID: idA, title: "春樱茶室", projectURL: projA,
            savedAt: Date(timeIntervalSince1970: 1_760_000_100), pixelWidth: 320, pixelHeight: 240, previewPNGData: pngA
        ))
        _ = await memSession.publishNow(PhotoMemoryPublication(
            projectID: idB, title: "夏夜花火", projectURL: projB,
            savedAt: Date(timeIntervalSince1970: 1_760_000_200), pixelWidth: 320, pixelHeight: 240, previewPNGData: pngB
        ))

        // Favorites-only detail navigation stays strictly inside favorited subset (bug fix regression test).
        _ = memSession.toggleFavorite(idA)
        memSession.showFavoritesOnly = true
        memSession.openDetail(id: idA)
        XCTAssertEqual(memSession.activeDetailItems.map(\.id), [idA])
        XCTAssertFalse(memSession.canSelectAdjacentDetail(offset: -1))
        XCTAssertFalse(memSession.canSelectAdjacentDetail(offset: 1))
        memSession.showFavoritesOnly = false

        // Create a Memory LightBox from photo memory A.
        let boxDir = root.appendingPathComponent("MemoryLightBoxes", isDirectory: true)
        let boxSession = MemoryLightBoxSession(store: MemoryLightBoxStore(directory: boxDir))
        let resolvedA = try XCTUnwrap(memSession.items.first(where: { $0.id == idA }))
        let createdBox = await boxSession.saveLightBox(
            for: resolvedA,
            title: "京都樱花下午茶",
            subtitle: "320 × 240 px",
            category: "旅途拾光",
            story: "在木质廊檐下听雨喝抹茶的那个安静下午"
        )
        let created = try XCTUnwrap(createdBox)
        XCTAssertTrue(boxSession.contains(memoryID: idA))

        // Unified Homepage 3D Archive Catalog appends NO.006 with verified stage photo cover URL.
        let catalog = boxSession.buildArchiveCatalog(wishes: "生日快乐", memories: memSession.items)
        XCTAssertEqual(catalog.count, 6)
        let customItem = try XCTUnwrap(catalog.last)
        XCTAssertEqual(customItem.code, "NO.006")
        XCTAssertEqual(customItem.kind, .memory)
        XCTAssertEqual(customItem.title, "京都樱花下午茶")
        XCTAssertEqual(customItem.story, "在木质廊檐下听雨喝抹茶的那个安静下午")
        XCTAssertTrue(customItem.stagePhotoURLString?.hasPrefix("shiguangbu-stage://memory-photo/\(idA.rawValue.uuidString).png") == true)
        XCTAssertTrue(customItem.matches(query: "抹茶 安静"))

        // Update story & favorite -> verify restart persistence & Global ⌘K Search hit.
        _ = await boxSession.updateStory(
            lightBoxID: created.id,
            title: "京都樱花茶室 · 终版",
            category: "春日典藏",
            story: "修完光影后最满意的一帧"
        )
        await boxSession.toggleFavorite(lightBoxID: created.id)

        let restarted = MemoryLightBoxSession(store: MemoryLightBoxStore(directory: boxDir))
        await restarted.reload()
        XCTAssertEqual(restarted.count, 1)
        XCTAssertEqual(restarted.items.first?.title, "京都樱花茶室 · 终版")
        XCTAssertEqual(restarted.items.first?.isFavorite, true)

        let assets = StudioAssetLibrary(directory: root.appendingPathComponent("Assets", isDirectory: true))
        let searchCatalog = GlobalSearchEngine.buildCatalog(
            memories: memSession.items,
            favoriteMemoryIDs: memSession.favoriteMemoryIDs,
            assetLibrary: assets,
            lightBoxes: restarted.items
        )
        let hits = GlobalSearchEngine.search(query: "最满意的一帧", in: searchCatalog)
        XCTAssertTrue(hits.contains(where: { $0.action == .openArchiveLightBox(created.id) }))

        // Removing LightBox preserves original PhotoMemory item.
        await restarted.remove(lightBoxID: created.id)
        XCTAssertEqual(restarted.count, 0)
        XCTAssertEqual(memSession.items.count, 2)
    }

    // MARK: - T-0720: Default Birthday Song, Song Switcher, Local Audio Import & QQ Music Mutual Exclusion

    @MainActor
    func testHomepageMusicSwitcherLocalImportPersistenceAndQQMusicMutualExclusion() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let giftDir = root.appendingPathComponent("Gift", isDirectory: true)
        let musicDir = root.appendingPathComponent("HomeMusic", isDirectory: true)
        try FileManager.default.createDirectory(at: giftDir, withIntermediateDirectories: true)

        let domain = "org.iosps.b9.music.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }

        let session = BirthdayHomeSession(
            directory: giftDir,
            defaults: defaults,
            fixedDay: try LocalDay(isoDate: "2026-07-01"),
            wishNotesURL: root.appendingPathComponent("WishNotes/wish.json"),
            homeMusicDirectory: musicDir
        )

        // Default state: ONLY preset birthday song selected, seamless loop enabled, zero QQ Music auto-connection.
        XCTAssertEqual(session.selectedTrackID, BirthdayHomeSession.defaultBirthdayTrackID)
        XCTAssertTrue(session.audioPlayer.loopsWhenFinished)
        XCTAssertFalse(session.isQQMusicConnected)
        XCTAssertTrue(session.audioStatus.sourceTitle.contains("八音盒"))

        // Switch built-in homepage song & persist across simulated restart.
        XCTAssertTrue(session.selectMusicTrack(id: "builtin:warm-piano", autoPlayNow: true))
        XCTAssertEqual(session.selectedTrackID, "builtin:warm-piano")
        XCTAssertTrue(session.audioStatus.isPlaying)
        XCTAssertTrue(session.audioStatus.sourceTitle.contains("钢琴"))

        // Activate on-demand QQ Music -> must immediately pause local AVFoundation audio & block autoplay.
        session.activateQQMusic()
        XCTAssertTrue(session.isQQMusicConnected)
        XCTAssertFalse(session.audioStatus.isPlaying)
        session.playHomeMusicIfEnabled()
        XCTAssertFalse(session.audioStatus.isPlaying)

        // Deactivate QQ Music & resume local playback.
        session.deactivateQQMusic(resumeLocalIfAutoplay: true)
        XCTAssertFalse(session.isQQMusicConnected)
        XCTAssertTrue(session.audioStatus.isPlaying)

        // Import local synthetic M4A track into HomeMusic/, verify persistence across restart, then remove cleanly.
        let externalAudio = root.appendingPathComponent("海边晚风.m4a")
        try writeSyntheticM4A(to: externalAudio, durationSeconds: 2.0)
        let imported = try XCTUnwrap(session.importLocalMusicTrack(from: externalAudio, autoPlayNow: true))
        XCTAssertEqual(imported.title, "海边晚风")
        XCTAssertEqual(session.selectedTrackID, imported.id)
        XCTAssertTrue(session.audioStatus.isPlaying)
        XCTAssertTrue(session.availableMusicTracks.contains(where: { $0.id == imported.id && $0.isImported }))

        let restarted = BirthdayHomeSession(
            directory: giftDir,
            defaults: defaults,
            fixedDay: try LocalDay(isoDate: "2026-07-01"),
            wishNotesURL: root.appendingPathComponent("WishNotes/wish.json"),
            homeMusicDirectory: musicDir
        )
        XCTAssertEqual(restarted.selectedTrackID, imported.id)
        XCTAssertEqual(restarted.importedTracks.map(\.title), ["海边晚风"])

        restarted.removeImportedMusicTrack(id: imported.id)
        XCTAssertTrue(restarted.importedTracks.isEmpty)
        XCTAssertEqual(restarted.selectedTrackID, BirthdayHomeSession.defaultBirthdayTrackID)
    }

    // MARK: - T-0721: Stage Render Quality Persistence & GPU Release Revision

    @MainActor
    func testStageRenderQualityPersistenceAndGPUReleaseTrigger() throws {
        let suite = "org.iosps.b9.quality.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = AppDisplaySettings(defaults: defaults)
        XCTAssertEqual(settings.stageRenderQuality, .high)
        XCTAssertEqual(settings.stageGPUReleaseRevision, 0)

        settings.stageRenderQuality = .balanced
        settings.requestStageGPURelease()
        XCTAssertEqual(settings.stageGPUReleaseRevision, 1)

        let reloaded = AppDisplaySettings(defaults: defaults)
        XCTAssertEqual(reloaded.stageRenderQuality, .balanced)
    }

    // MARK: - Helpers

    private func makeDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("iosps-v2-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makePNGData(color: (CGFloat, CGFloat, CGFloat)) throws -> Data {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let ctx = try XCTUnwrap(CGContext(
            data: nil, width: 320, height: 240, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.setFillColor(red: color.0, green: color.1, blue: color.2, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
        let img = try XCTUnwrap(ctx.makeImage())
        let data = NSMutableData()
        let dest = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, img, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return data as Data
    }

    private func writePNG(color: (CGFloat, CGFloat, CGFloat), to url: URL) throws {
        try makePNGData(color: color).write(to: url)
    }

    private func writeSyntheticM4A(to url: URL, durationSeconds: Double) throws {
        let sampleRate = 44_100.0
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 64_000,
        ]
        let file = try AVAudioFile(forWriting: url, settings: settings)
        let frameCount = AVAudioFrameCount(sampleRate * durationSeconds)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount))
        buffer.frameLength = frameCount
        let channel = try XCTUnwrap(buffer.floatChannelData?[0])
        for idx in 0..<Int(frameCount) {
            channel[idx] = Float(sin(2.0 * Double.pi * 440.0 * Double(idx) / sampleRate) * 0.2)
        }
        try file.write(from: buffer)
    }
}
