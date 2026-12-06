import AppKit
import AVFoundation
import BirthdayCore
import CoreGraphics
import CoreImage
import CoreMedia
import CoreVideo
import DesignSystem
import Foundation
import ImageIO
import MediaIO
import SwiftUI
import TemplateKit
import TimelineKit
import UniformTypeIdentifiers
@testable import VideoEngine
import XCTest
@testable import IOSPS

final class AtelierRedesignTests: XCTestCase {

    // MARK: - T-0714: Motion Level & Offline Sound Persistence + Reduce Motion Override + Contrast

    @MainActor
    func testMotionLevelAndSoundPersistenceAndReduceMotionOverride() throws {
        let suiteName = "org.iosps.b8.motion.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppDisplaySettings(defaults: defaults)
        XCTAssertEqual(settings.motionLevel, .full)
        XCTAssertFalse(settings.interactionSoundEnabled)
        XCTAssertEqual(settings.resolvedMotionLevel(systemReduceMotion: false), .full)
        XCTAssertEqual(settings.resolvedMotionLevel(systemReduceMotion: true), .staticEyeCare)

        settings.motionLevel = .lite
        settings.interactionSoundEnabled = true

        // Simulate app restart with fresh AppDisplaySettings reading the same UserDefaults suite.
        let reloaded = AppDisplaySettings(defaults: defaults)
        XCTAssertEqual(reloaded.motionLevel, .lite)
        XCTAssertTrue(reloaded.interactionSoundEnabled)
        XCTAssertEqual(reloaded.resolvedMotionLevel(systemReduceMotion: false), .lite)
        XCTAssertEqual(reloaded.resolvedMotionLevel(systemReduceMotion: true), .staticEyeCare)

        // Verify ShiguangbuMotion token behavior across all 3 tiers.
        XCTAssertNotNil(ShiguangbuMotion.tactileSnap(for: .full))
        XCTAssertNotNil(ShiguangbuMotion.cardExtract(for: .full))
        XCTAssertNotNil(ShiguangbuMotion.moduleGlide(for: .full))
        XCTAssertNotNil(ShiguangbuMotion.ceremonialUnfold(for: .full))
        XCTAssertTrue(ShiguangbuMotion.allows3DParallax(for: .full))
        XCTAssertTrue(ShiguangbuMotion.allowsParticles(for: .full))

        XCTAssertNotNil(ShiguangbuMotion.tactileSnap(for: .lite))
        XCTAssertFalse(ShiguangbuMotion.allows3DParallax(for: .lite))
        XCTAssertTrue(ShiguangbuMotion.allowsParticles(for: .lite))

        XCTAssertNil(ShiguangbuMotion.tactileSnap(for: .staticEyeCare))
        XCTAssertNil(ShiguangbuMotion.cardExtract(for: .staticEyeCare))
        XCTAssertNil(ShiguangbuMotion.moduleGlide(for: .staticEyeCare))
        XCTAssertNil(ShiguangbuMotion.ceremonialUnfold(for: .staticEyeCare))
        XCTAssertFalse(ShiguangbuMotion.allows3DParallax(for: .staticEyeCare))
        XCTAssertFalse(ShiguangbuMotion.allowsParticles(for: .staticEyeCare))

        // Verify deterministic offline micro-sound WAV synthesis for every cue.
        for cue in AtelierSoundFeedback.Cue.allCases {
            let wav = AtelierSoundFeedback.synthesizeWAVData(for: cue)
            XCTAssertGreaterThan(wav.count, 44, "Synthesized WAV for \(cue) must include PCM payload")
            XCTAssertEqual(String(data: wav.prefix(4), encoding: .ascii), "RIFF")
            XCTAssertEqual(String(data: wav.subdata(in: 8..<12), encoding: .ascii), "WAVE")
        }

        // Verify WCAG >= 4.5:1 text contrast across standard & eye-care WarmAlbumPalette surfaces.
        for tone: EyeCareResolvedTone in [.standard, .dayEyeCare, .nightEyeCare] {
            for scheme: ColorScheme in [.light, .dark] {
                for surface: WarmAlbumPalette.Surface in [.keepsake, .gallery] {
                    let palette = WarmAlbumPalette(colorScheme: scheme, surface: surface, eyeCareTone: tone)
                    let inkContrast = try contrast(palette.ink, palette.paper)
                    let navContrast = try contrast(palette.navigationInk, palette.navigationSelection)
                    XCTAssertGreaterThanOrEqual(inkContrast, 4.5, "Ink contrast failed for \(tone)/\(scheme)/\(surface)")
                    XCTAssertGreaterThanOrEqual(navContrast, 4.5, "Nav contrast failed for \(tone)/\(scheme)/\(surface)")
                }
            }
        }
    }

    // MARK: - T-0715: 360° 6-Layer Keepsake Box State Machine & Circular Chapter Strip Memory

    func testKeepsakeBox3DStateMachineRotationZoomPanMaterialExplosionAndReassembly() {
        var box = KeepsakeBox3DState()
        XCTAssertEqual(box.yawDegrees, KeepsakeBox3DState.defaultYaw, accuracy: 0.001)
        XCTAssertEqual(box.pitchDegrees, KeepsakeBox3DState.defaultPitch, accuracy: 0.001)
        XCTAssertEqual(box.zoom, 1.0, accuracy: 0.001)
        XCTAssertEqual(box.material, .clearGlass)
        XCTAssertFalse(box.isExploded)
        XCTAssertNil(box.selectedLayer)

        // 360° yaw wrap and pitch clamping.
        box.rotate(deltaYaw: 210, deltaPitch: 120)
        XCTAssertEqual(box.yawDegrees, -176, accuracy: 0.001)
        XCTAssertEqual(box.pitchDegrees, 72, accuracy: 0.001)

        // Zoom and pan clamping.
        box.adjustZoom(by: 2.0)
        XCTAssertEqual(box.zoom, KeepsakeBox3DState.maxZoom, accuracy: 0.001)
        box.adjustZoom(by: -5.0)
        XCTAssertEqual(box.zoom, KeepsakeBox3DState.minZoom, accuracy: 0.001)
        box.setZoom(1.35)
        XCTAssertEqual(box.zoomPercentage, 135)

        box.pan(deltaX: 500, deltaY: -500)
        XCTAssertEqual(box.panOffset.width, KeepsakeBox3DState.maxPan, accuracy: 0.001)
        XCTAssertEqual(box.panOffset.height, -KeepsakeBox3DState.maxPan, accuracy: 0.001)

        // Explode into 6 layers -> verify all 6 layers project and sort cleanly, and back-facing flips past 90°.
        box.toggleExploded()
        XCTAssertTrue(box.isExploded)
        XCTAssertNotNil(box.selectedLayer)
        let backProjected = box.projectedLayers()
        XCTAssertEqual(backProjected.count, 6)
        XCTAssertTrue(backProjected.allSatisfy(\.isBackFacing), "At yaw=-176°, box should expose back cover")
        for idx in 1..<backProjected.count {
            XCTAssertLessThanOrEqual(backProjected[idx - 1].depthZ, backProjected[idx].depthZ)
        }

        // Switching material MUST preserve camera angle, zoom, pan, explosion, and selected layer.
        let snapshotYaw = box.yawDegrees
        let snapshotPitch = box.pitchDegrees
        let snapshotZoom = box.zoom
        let snapshotPan = box.panOffset
        let snapshotLayer = box.selectedLayer
        box.toggleMaterial()
        XCTAssertEqual(box.material, .frostedPaper)
        XCTAssertEqual(box.yawDegrees, snapshotYaw, accuracy: 0.001)
        XCTAssertEqual(box.pitchDegrees, snapshotPitch, accuracy: 0.001)
        XCTAssertEqual(box.zoom, snapshotZoom, accuracy: 0.001)
        XCTAssertEqual(box.panOffset, snapshotPan)
        XCTAssertTrue(box.isExploded)
        XCTAssertEqual(box.selectedLayer, snapshotLayer)

        // Reassemble closes layers without disturbing camera.
        box.reassemble()
        XCTAssertFalse(box.isExploded)
        XCTAssertNil(box.selectedLayer)
        XCTAssertEqual(box.yawDegrees, snapshotYaw, accuracy: 0.001)

        // Reset camera restores default viewing orientation and front-facing projection.
        box.resetCamera()
        XCTAssertEqual(box.yawDegrees, KeepsakeBox3DState.defaultYaw, accuracy: 0.001)
        XCTAssertEqual(box.pitchDegrees, KeepsakeBox3DState.defaultPitch, accuracy: 0.001)
        XCTAssertEqual(box.zoom, 1.0, accuracy: 0.001)
        XCTAssertEqual(box.panOffset, .zero)
        let frontProjected = box.projectedLayers()
        XCTAssertEqual(frontProjected.count, 6)
        XCTAssertTrue(frontProjected.allSatisfy { !$0.isBackFacing })
    }

    func testAtelierChapterStripCircularWrapAndRestingMemoryPersistence() throws {
        let suiteName = "org.iosps.b8.chapters.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var strip = AtelierChapterStripState(defaults: defaults)
        XCTAssertEqual(strip.activeChapter, .keepsake)
        XCTAssertEqual(strip.counterLabel, "01 / 05")

        // Step backwards from 01 wraps infinitely to 05.
        strip.step(by: -1, persistTo: defaults)
        XCTAssertEqual(strip.activeChapter, .video)
        XCTAssertEqual(strip.counterLabel, "05 / 05")

        // Step forward wraps back to 01.
        strip.step(by: 1, persistTo: defaults)
        XCTAssertEqual(strip.activeChapter, .keepsake)

        // Select chapter 03 (photo) and verify circular shortest distances (-2...2).
        strip.select(.photo, persistTo: defaults)
        XCTAssertEqual(strip.counterLabel, "03 / 05")
        XCTAssertEqual(strip.relativeOffset(of: .keepsake), -2)
        XCTAssertEqual(strip.relativeOffset(of: .memories), -1)
        XCTAssertEqual(strip.relativeOffset(of: .photo), 0)
        XCTAssertEqual(strip.relativeOffset(of: .movie), 1)
        XCTAssertEqual(strip.relativeOffset(of: .video), 2)

        // Simulate restart -> remembers resting chapter 03.
        let reloaded = AtelierChapterStripState(defaults: defaults)
        XCTAssertEqual(reloaded.activeChapter, .photo)
        XCTAssertEqual(reloaded.counterLabel, "03 / 05")
    }

    // MARK: - T-0716: Photo Memory Favorites Persistence & Global ⌘K Search Engine

    @MainActor
    func testPhotoMemoryFavoritesPersistenceAndGlobalSearchEngine() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let mediaLib = MediaLibrary(directory: root.appendingPathComponent("Media", isDirectory: true))
        let memDir = root.appendingPathComponent("Memories", isDirectory: true)
        let store = PhotoMemoryStore(directory: memDir, library: mediaLib)
        let session = PhotoMemorySession(store: store)

        let pngURL = root.appendingPathComponent("sample.png")
        try writePNG(try makeColorChart(width: 80, height: 60), to: pngURL)
        let pngData = try Data(contentsOf: pngURL)

        let projA = root.appendingPathComponent("sunset-walk.comp")
        let projB = root.appendingPathComponent("morning-tea.comp")
        try Data("stub".utf8).write(to: projA)
        try Data("stub".utf8).write(to: projB)

        let idA = ProjectID()
        let idB = ProjectID()
        let okA = await session.publishNow(PhotoMemoryPublication(
            projectID: idA,
            title: "日落海边散步",
            projectURL: projA,
            savedAt: Date(timeIntervalSince1970: 1_700_000_100),
            pixelWidth: 80,
            pixelHeight: 60,
            previewPNGData: pngData
        ))
        let okB = await session.publishNow(PhotoMemoryPublication(
            projectID: idB,
            title: "清晨暖茶笔记",
            projectURL: projB,
            savedAt: Date(timeIntervalSince1970: 1_700_000_200),
            pixelWidth: 80,
            pixelHeight: 60,
            previewPNGData: pngData
        ))
        XCTAssertTrue(okA && okB)
        XCTAssertEqual(session.items.count, 2)
        XCTAssertEqual(session.favoritesCount, 0)

        XCTAssertTrue(session.toggleFavorite(idA))
        await session.flushFavorites()
        XCTAssertTrue(session.isFavorite(idA))
        XCTAssertFalse(session.isFavorite(idB))
        XCTAssertEqual(session.favoritesCount, 1)

        session.showFavoritesOnly = true
        XCTAssertEqual(session.visibleItems.map(\.id), [idA])
        XCTAssertEqual(session.visibleDaySections.flatMap(\.items).map(\.id), [idA])

        // Simulate app restart with fresh PhotoMemorySession against the same store directory.
        let restarted = PhotoMemorySession(store: PhotoMemoryStore(directory: memDir, library: mediaLib))
        await restarted.reload()
        XCTAssertTrue(restarted.isFavorite(idA))
        XCTAssertFalse(restarted.isFavorite(idB))
        XCTAssertEqual(restarted.favoritesCount, 1)

        // Verify Global ⌘K Search Engine matches navigation, memories, assets, and settings.
        let assetLibrary = StudioAssetLibrary(directory: root.appendingPathComponent("Assets", isDirectory: true))
        let catalog = GlobalSearchEngine.buildCatalog(
            memories: restarted.items,
            favoriteMemoryIDs: restarted.favoriteMemoryIDs,
            assetLibrary: assetLibrary
        )

        let boxHits = GlobalSearchEngine.search(query: "拾光盒", in: catalog)
        XCTAssertTrue(boxHits.contains(where: { $0.action == .open3DKeepsakeBox }))

        let memHits = GlobalSearchEngine.search(query: "日落", category: .memories, in: catalog)
        XCTAssertEqual(memHits.count, 1)
        XCTAssertEqual(memHits.first?.action, .openMemory(idA))
        XCTAssertEqual(memHits.first?.badge, "已收藏")

        let lutHits = GlobalSearchEngine.search(query: "LUT", category: .assets, in: catalog)
        XCTAssertFalse(lutHits.isEmpty)

        let motionHits = GlobalSearchEngine.search(query: "静态护眼", category: .settings, in: catalog)
        XCTAssertTrue(motionHits.contains(where: { $0.action == .setMotionLevel(.staticEyeCare) }))

        let emptyHits = GlobalSearchEngine.search(query: "不存在的神秘词条XYZ", in: catalog)
        XCTAssertTrue(emptyHits.isEmpty)
    }

    // MARK: - T-0717: Export Pixel Zero-Contamination Across Eye-Care & Motion Tier Switches

    @MainActor
    func testExportPixelsRemainIdenticalAcrossEyeCareAndMotionTierSwitches() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let suiteName = "org.iosps.b8.isolation.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppDisplaySettings(defaults: defaults)
        let photoURL = root.appendingPathComponent("chart.png")
        try writePNG(try makeColorChart(width: 128, height: 96), to: photoURL)
        let originalBytes = try Data(contentsOf: photoURL)

        // Baseline: standard + full motion
        settings.eyeCareMode = .system
        settings.motionLevel = .full
        let workspace = ProjectWorkspace()
        await workspace.receive([photoURL])
        let baselinePhotoRGBA = try rgbaBytes(of: try await renderCurrentImage(of: workspace.current.session))

        let baseTemplate = try MemoryTemplate.validated(
            id: "b8-isolation-movie",
            name: "像素隔离验证",
            scenes: [TemplateScene(frames: 12, transitionFrames: 0, motion: .still, caption: nil, filterID: nil)],
            music: nil
        )
        let movieBaselineURL = root.appendingPathComponent("movie-base.mp4")
        try await PhotoMovieRenderer.write(
            photos: [PhotoMovieInput(id: MediaID(), url: photoURL)],
            template: baseTemplate,
            to: movieBaselineURL
        )
        let baselineMovieRGBA = try await Self.extractMidFrameRGBA(from: movieBaselineURL)

        // Switch to Night Eye-Care + Static Eye-Care motion + 125% UI scale + interaction sound enabled
        settings.eyeCareMode = .night
        settings.motionLevel = .staticEyeCare
        settings.interfaceScale = 1.25
        settings.interactionSoundEnabled = true

        let nightPhotoRGBA = try rgbaBytes(of: try await renderCurrentImage(of: workspace.current.session))
        XCTAssertEqual(nightPhotoRGBA, baselinePhotoRGBA, "Photo render pixels must stay 100% isolated from Eye-Care, MotionLevel, and UI scale")

        let movieNightURL = root.appendingPathComponent("movie-night.mp4")
        try await PhotoMovieRenderer.write(
            photos: [PhotoMovieInput(id: MediaID(), url: photoURL)],
            template: baseTemplate,
            to: movieNightURL
        )
        let nightMovieRGBA = try await Self.extractMidFrameRGBA(from: movieNightURL)
        XCTAssertEqual(nightMovieRGBA, baselineMovieRGBA, "Memory movie MP4 pixels must stay 100% isolated from Eye-Care, MotionLevel, and UI scale")

        // Switch to Day Eye-Care + Lite motion -> verify canvas backdrop stays neutral gray and original photo bytes untouched
        settings.eyeCareMode = .day
        settings.motionLevel = .lite
        let dayPhotoRGBA = try rgbaBytes(of: try await renderCurrentImage(of: workspace.current.session))
        XCTAssertEqual(dayPhotoRGBA, baselinePhotoRGBA)
        XCTAssertEqual(try Data(contentsOf: photoURL), originalBytes)

        let canvasNS = try XCTUnwrap(NSColor(StudioPalette.canvas).usingColorSpace(.sRGB))
        XCTAssertEqual(canvasNS.redComponent, canvasNS.greenComponent, accuracy: 0.002)
        XCTAssertEqual(canvasNS.greenComponent, canvasNS.blueComponent, accuracy: 0.002)
    }

    // MARK: - Helpers

    @MainActor
    private func renderCurrentImage(of session: EditorSession) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        return try await ImageExporter.shared.render(snapshot).image
    }

    private static func extractMidFrameRGBA(from movieURL: URL) async throws -> Data {
        let asset = AVURLAsset(url: movieURL)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        )
        output.alwaysCopiesSampleData = false
        XCTAssertTrue(reader.canAdd(output))
        reader.add(output)
        XCTAssertTrue(reader.startReading(), String(describing: reader.error))
        defer { if reader.status == .reading { reader.cancelReading() } }

        var chosen: CVImageBuffer?
        var idx = 0
        while let sample = output.copyNextSampleBuffer() {
            if let buf = CMSampleBufferGetImageBuffer(sample) {
                chosen = buf
                if idx >= 4 { break }
            }
            idx += 1
        }
        let pixels = try XCTUnwrap(chosen)
        let srgb = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let cg = try XCTUnwrap(CIContext().createCGImage(CIImage(cvPixelBuffer: pixels), from: CIImage(cvPixelBuffer: pixels).extent, format: .RGBA8, colorSpace: srgb))
        return try Self.rgbaBytes(of: cg)
    }

    private func rgbaBytes(of image: CGImage) throws -> Data {
        try Self.rgbaBytes(of: image)
    }

    private static func rgbaBytes(of image: CGImage) throws -> Data {
        let bytesPerRow = image.width * 4
        var buffer = Data(count: bytesPerRow * image.height)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        try buffer.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let ctx = CGContext(
                    data: base, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                throw ExportError.render
            }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return buffer
    }

    private func luminance(_ color: Color) throws -> Double {
        let c = try XCTUnwrap(NSColor(color).usingColorSpace(.sRGB))
        func lin(_ v: CGFloat) -> Double {
            let x = Double(v)
            return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lin(c.redComponent) + 0.7152 * lin(c.greenComponent) + 0.0722 * lin(c.blueComponent)
    }

    private func contrast(_ fg: Color, _ bg: Color) throws -> Double {
        let a = try luminance(fg)
        let b = try luminance(bg)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private func makeColorChart(width: Int, height: Int) throws -> CGImage {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let ctx = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let bands: [(CGFloat, CGFloat, CGFloat)] = [
            (0.16, 0.14, 0.12),
            (0.84, 0.36, 0.26),
            (0.24, 0.70, 0.44),
            (0.20, 0.48, 0.86),
        ]
        let bandW = width / bands.count
        for (i, rgb) in bands.enumerated() {
            ctx.setFillColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
            ctx.fill(CGRect(x: i * bandW, y: 0, width: bandW, height: height))
        }
        return try XCTUnwrap(ctx.makeImage())
    }

    private func writePNG(_ image: CGImage, to url: URL) throws {
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
    }

    private func makeDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("iosps-b8-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
