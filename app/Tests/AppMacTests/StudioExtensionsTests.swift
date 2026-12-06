import AppKit
import AVFoundation
import BirthdayCore
import CoreGraphics
import CoreImage
import CoreMedia
import CoreVideo
import DesignSystem
import Foundation
import GiftKit
import ImageIO
import MediaIO
import SwiftUI
import TemplateKit
import TimelineKit
import UniformTypeIdentifiers
@testable import VideoEngine
import XCTest
@testable import IOSPS

final class StudioExtensionsTests: XCTestCase {

    // MARK: - T-0711: Bundled Permissive Packs, Local Import, Templates, Privacy-Safe Export

    @MainActor
    func testBundledAssetPacksLoadApplyAcrossAllThreeModulesAndSurviveRestart() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let libraryDir = root.appendingPathComponent("AssetLibrary", isDirectory: true)
        let library = StudioAssetLibrary(directory: libraryDir)

        // 1. Verify bundled permissive packs (12 Fluent MIT + 8 Noto Apache-2.0/OFL-1.1 + 3 GTG CC0 LUTs).
        let fluent = library.stickers(for: .fluentEmoji)
        let noto = library.stickers(for: .notoEmoji)
        let gtg = library.luts(for: .gtgColorGrading)
        XCTAssertEqual(fluent.count, 12)
        XCTAssertEqual(noto.count, 8)
        XCTAssertEqual(gtg.count, 3)
        XCTAssertTrue(fluent.allSatisfy { !$0.isBrokenReference && $0.fileURL != nil })
        XCTAssertTrue(noto.allSatisfy { !$0.isBrokenReference && $0.fileURL != nil })
        XCTAssertTrue(gtg.allSatisfy { !$0.isBrokenReference && $0.fileURL != nil })
        XCTAssertGreaterThanOrEqual(library.allEffectPresets.count, 5)
        XCTAssertGreaterThanOrEqual(library.allPhotoTemplates.count, 6)
        XCTAssertGreaterThanOrEqual(library.allMovieTemplates.count, 11)
        XCTAssertGreaterThanOrEqual(library.allVideoTemplates.count, 3)

        // 2. Photo Editor: apply Fluent 3D sticker, GTG CC0 LUT, and effect preset -> verify pixel change & save/reopen.
        let photoURL = root.appendingPathComponent("chart.png")
        try writePNG(try makeColorChart(width: 160, height: 120), to: photoURL)

        let workspace = ProjectWorkspace()
        await workspace.receive([photoURL])
        let session = workspace.current.session
        let baselineRGBA = try rgbaBytes(of: try await renderCurrentImage(of: session))

        let firstFluent = try XCTUnwrap(fluent.first)
        let stickerLayerID = session.insertExternalSticker(at: try XCTUnwrap(firstFluent.fileURL), displayName: firstFluent.name)
        XCTAssertNotNil(stickerLayerID)
        let afterStickerRGBA = try rgbaBytes(of: try await renderCurrentImage(of: session))
        XCTAssertNotEqual(afterStickerRGBA, baselineRGBA)

        let firstGTG = try XCTUnwrap(gtg.first)
        let lutLayerID = session.applyLUTAsset(id: firstGTG.id, name: firstGTG.name, url: firstGTG.fileURL, intensity: 1.0)
        XCTAssertNotNil(lutLayerID)
        let afterLUTRGBA = try rgbaBytes(of: try await renderCurrentImage(of: session))
        XCTAssertNotEqual(afterLUTRGBA, afterStickerRGBA)

        let compURL = root.appendingPathComponent("graded.comp", isDirectory: true)
        let savedComp = try await workspace.current.controller.save(to: compURL)
        XCTAssertTrue(savedComp)

        let reopenedWorkspace = ProjectWorkspace()
        let reopened = await reopenedWorkspace.open(compURL)
        XCTAssertTrue(reopened)
        let reopenedRGBA = try rgbaBytes(of: try await renderCurrentImage(of: reopenedWorkspace.current.session))
        XCTAssertEqual(reopenedRGBA, afterLUTRGBA)

        // Save current photo work as reusable template -> reload library (restart) -> open in fresh workspace.
        let capturedPhotoTemplate = try XCTUnwrap(session.captureStudioPhotoTemplate(
            name: "我的电影感海报模板",
            stickerIDResolver: library.stickerID(forLayerName:)
        ))
        XCTAssertEqual(capturedPhotoTemplate.stickerAssetID, firstFluent.id)
        XCTAssertEqual(capturedPhotoTemplate.effect?.lutID, firstGTG.id)
        XCTAssertTrue(capturedPhotoTemplate.usesPlaceholderMedia)
        let savePhotoOutcome = try library.savePhotoTemplate(capturedPhotoTemplate)
        if case .imported(let id, _) = savePhotoOutcome {
            XCTAssertEqual(id, capturedPhotoTemplate.id)
        } else {
            XCTFail("Expected .imported photo template, got \(savePhotoOutcome)")
        }

        // 3. Memory Movie: verify GTG CC0 LUT visibly alters rendered MP4 pixels + save/restart custom movie template.
        let mediaLibrary = MediaLibrary(directory: root.appendingPathComponent("Media", isDirectory: true))
        let movieSession = PhotoMovieSession(library: mediaLibrary)
        movieSession.setExtraTemplates(library.extraMovieDescriptors)
        movieSession.setLUTResolver { id in StudioLUTRegistry.resolveURL(id: id, path: nil) }
        XCTAssertEqual(movieSession.catalog.count, 8, "Existing 8-template core catalog count must stay intact")
        XCTAssertGreaterThanOrEqual(movieSession.allTemplates.count, 11)

        let baseTemplate = try MemoryTemplate.validated(
            id: "test-base-movie",
            name: "测试基础短片",
            scenes: [TemplateScene(frames: 15, transitionFrames: 0, motion: .still, caption: nil, filterID: nil)],
            music: nil
        )
        let gtgTemplate = baseTemplate.withFilterID(firstGTG.id)
        let photoInput = PhotoMovieInput(id: MediaID(), url: photoURL)
        let plainMovieURL = root.appendingPathComponent("plain.mp4")
        let gradedMovieURL = root.appendingPathComponent("graded.mp4")

        try await PhotoMovieRenderer.write(
            photos: [photoInput],
            template: baseTemplate,
            lutResolver: { id in StudioLUTRegistry.resolveURL(id: id, path: nil) },
            to: plainMovieURL
        )
        try await PhotoMovieRenderer.write(
            photos: [photoInput],
            template: gtgTemplate,
            lutResolver: { id in StudioLUTRegistry.resolveURL(id: id, path: nil) },
            to: gradedMovieURL
        )
        let plainFrame = try await Self.extractMidFrameRGBA(from: plainMovieURL)
        let gradedFrame = try await Self.extractMidFrameRGBA(from: gradedMovieURL)
        XCTAssertNotEqual(plainFrame, gradedFrame, "GTG CC0 LUT must visibly grade rendered Memory Movie frames")

        movieSession.applyLUTFilter(id: firstGTG.id)
        let capturedMovieTemplate = try XCTUnwrap(movieSession.captureCurrentTemplate(name: "我的胶片回忆短片"))
        XCTAssertEqual(capturedMovieTemplate.template.scenes.first?.filterID, firstGTG.id)
        _ = try library.saveMovieTemplate(capturedMovieTemplate)

        // 4. Video Editor (NovaCut): apply GTG LUT, effect preset, video template, and capture reusable placeholder template.
        let editor = EditorState(
            library: mediaLibrary,
            draftDirectory: root.appendingPathComponent("NovaCutDrafts", isDirectory: true)
        )
        if let importTask = editor.importURLs([photoURL]) {
            await importTask.value
        }
        XCTAssertFalse(editor.montaje.pistasDeVideo.flatMap(\.clips).isEmpty)

        XCTAssertTrue(editor.applyLUTReference(try XCTUnwrap(firstGTG.videoLUTReference), intensity: 0.9))
        let clipAfterLUT = try XCTUnwrap(editor.montaje.pistasDeVideo.flatMap(\.clips).first)
        XCTAssertEqual(clipAfterLUT.lutDeColor, firstGTG.videoLUTReference)
        XCTAssertEqual(clipAfterLUT.intensidadDeLUT ?? 0, 0.9, accuracy: 0.001)

        let builtInVideoTemplate = try XCTUnwrap(StudioBuiltInExtensions.videoTemplates.first)
        XCTAssertTrue(editor.applyVideoTemplate(
            builtInVideoTemplate,
            lutReference: library.resolveVideoLUTReference(id: builtInVideoTemplate.defaultLUTID)
        ))
        let capturedVideoTemplate = editor.captureVideoTemplate(name: "我的旅拍剪辑模板")
        XCTAssertTrue(capturedVideoTemplate.usesPlaceholderMedia)
        XCTAssertFalse(capturedVideoTemplate.slots.isEmpty)
        _ = try library.saveVideoTemplate(capturedVideoTemplate)

        // 5. Simulate app restart by instantiating a brand new StudioAssetLibrary pointing at the same directory.
        let restartedLibrary = StudioAssetLibrary(directory: libraryDir)
        XCTAssertTrue(restartedLibrary.userPhotoTemplates.contains(where: { $0.id == capturedPhotoTemplate.id }))
        XCTAssertTrue(restartedLibrary.userMovieTemplates.contains(where: { $0.id == capturedMovieTemplate.id }))
        XCTAssertTrue(restartedLibrary.userVideoTemplates.contains(where: { $0.id == capturedVideoTemplate.id }))

        // Apply persisted photo template into a clean workspace (placeholder mode without original photo).
        let freshPhotoWorkspace = ProjectWorkspace()
        let persistedPhotoTpl = try XCTUnwrap(restartedLibrary.userPhotoTemplates.first(where: { $0.id == capturedPhotoTemplate.id }))
        let tab = try freshPhotoWorkspace.openStudioPhotoTemplate(
            persistedPhotoTpl,
            source: nil,
            stickerResolver: restartedLibrary.resolveStickerURL(id:),
            lutResolver: restartedLibrary.resolveLUT(id:)
        )
        XCTAssertNotNil(tab.session.document)
        XCTAssertEqual(tab.defaultName, "我的电影感海报模板")
    }

    @MainActor
    func testUserAssetImportDeduplicationCorruptionBrokenRefsAndPrivacySafeShareablePack() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let libraryDir = root.appendingPathComponent("LibA", isDirectory: true)
        let library = StudioAssetLibrary(directory: libraryDir)

        // 1. Sticker import + SHA-256 deduplication + corrupt image rejection.
        let stickerURL = root.appendingPathComponent("custom-star.png")
        try writePNG(try makeColorChart(width: 64, height: 64), to: stickerURL)
        let firstSticker = try library.importSticker(from: stickerURL)
        guard case .imported(let stickerID, _) = firstSticker else {
            return XCTFail("Expected imported sticker")
        }
        let dupSticker = try library.importSticker(from: stickerURL)
        XCTAssertEqual(dupSticker, .duplicate(existingID: stickerID, displayName: "custom-star"))

        let corruptPNG = root.appendingPathComponent("corrupt.png")
        try Data("not-a-valid-png".utf8).write(to: corruptPNG)
        XCTAssertThrowsError(try library.importSticker(from: corruptPNG))

        // 2. .cube LUT import (3D 2^3, 1D LUT, and 65^3 auto-resample to 33^3) + dedup + corrupt rejection.
        let simpleCubeURL = root.appendingPathComponent("warm-custom.cube")
        try Data(makeSimpleCube(rBoost: 0.08).utf8).write(to: simpleCubeURL)
        let firstLUT = try library.importLUT(from: simpleCubeURL)
        guard case .imported(let lutID, _) = firstLUT else {
            return XCTFail("Expected imported LUT")
        }
        let dupLUT = try library.importLUT(from: simpleCubeURL)
        XCTAssertEqual(dupLUT, .duplicate(existingID: lutID, displayName: "warm-custom"))

        let oneDCube = try ParsedCubeLUT.parse("TITLE \"1D Warm\"\nLUT_1D_SIZE 2\n0.0 0.0 0.0\n1.0 0.9 0.8\n")
        XCTAssertEqual(oneDCube.dimension, 17)

        let cube65 = try ParsedCubeLUT.parse(makeIdentityCube(size: 65))
        XCTAssertEqual(cube65.dimension, 33, "65^3 LUTs must resample cleanly to <= 64 for macOS CIColorCube")

        let corruptCube = root.appendingPathComponent("bad.cube")
        try Data("LUT_3D_SIZE 3\n0 0 0\n".utf8).write(to: corruptCube)
        XCTAssertThrowsError(try library.importLUT(from: corruptCube))

        // 3. Corrupt template JSON rejected cleanly.
        let badTemplate = root.appendingPathComponent("bad.iosps-pack")
        try Data(#"{"schemaVersion":99,"category":"photoTemplates"}"#.utf8).write(to: badTemplate)
        XCTAssertThrowsError(try library.importTemplateOrPreset(from: badTemplate))

        // 4. Privacy-safe shareable template package export (default placeholdersOnly vs opt-in custom assets).
        let customPhotoTpl = StudioPhotoTemplateDefinition(
            id: "user-photo-tpl-share01",
            name: "暖色分享模板",
            subtitle: "含自定贴纸与自定 LUT",
            sourceID: StudioAssetSourceID.userImported.rawValue,
            license: "用户自备",
            canvasWidth: 1200,
            canvasHeight: 1500,
            paperRGB: 0xFAF2E6,
            inkRGB: 0x33221C,
            accentRGB: 0xC67B59,
            photoFrame: BirthdayPrintFrame(x: 0.1, y: 0.2, width: 0.8, height: 0.55),
            headingFrame: BirthdayPrintFrame(x: 0.1, y: 0.06, width: 0.8, height: 0.1),
            messageFrame: BirthdayPrintFrame(x: 0.1, y: 0.8, width: 0.8, height: 0.12),
            defaultHeading: "美好瞬间",
            defaultMessage: "留给未来的温暖纪念",
            stickerFrame: BirthdayPrintFrame(x: 0.72, y: 0.06, width: 0.16, height: 0.16),
            stickerAssetID: stickerID,
            effect: StudioPhotoEffectParameters(lutID: lutID, lutIntensity: 0.85),
            usesPlaceholderMedia: true
        )
        _ = try library.savePhotoTemplate(customPhotoTpl)

        // 4a. Default export (placeholdersOnly): zero embedded assets, zero local user paths.
        let placeholderPackURL = root.appendingPathComponent("placeholders.iosps-pack")
        let placeholderPkg = try library.exportTemplatePackage(
            category: .photoTemplates,
            id: customPhotoTpl.id,
            includeCustomAssets: false,
            to: placeholderPackURL
        )
        XCTAssertEqual(placeholderPkg.privacyMode, .placeholdersOnly)
        XCTAssertFalse(placeholderPkg.containsPersonalMedia)
        XCTAssertTrue(placeholderPkg.embeddedAssets.isEmpty)
        let rawPlaceholderJSON = try String(contentsOf: placeholderPackURL, encoding: .utf8)
        XCTAssertFalse(rawPlaceholderJSON.contains(root.path))

        // 4b. Opt-in export (includeCustomAssets: true) -> import into a brand-new isolated library!
        let bundledPackURL = root.appendingPathComponent("with-custom-assets.iosps-pack")
        let bundledPkg = try library.exportTemplatePackage(
            category: .photoTemplates,
            id: customPhotoTpl.id,
            includeCustomAssets: true,
            to: bundledPackURL
        )
        XCTAssertEqual(bundledPkg.privacyMode, .includeSelectedCustomAssets)
        XCTAssertFalse(bundledPkg.containsPersonalMedia)
        XCTAssertEqual(bundledPkg.embeddedAssets.count, 2)

        let secondLibrary = StudioAssetLibrary(directory: root.appendingPathComponent("LibB", isDirectory: true))
        let importOutcome = try secondLibrary.importTemplateOrPreset(from: bundledPackURL)
        if case .imported(_, let importedName) = importOutcome {
            XCTAssertEqual(importedName, "暖色分享模板")
        } else {
            XCTFail("Expected .imported template package in LibB")
        }
        XCTAssertEqual(secondLibrary.userStickers.count, 1)
        XCTAssertEqual(secondLibrary.userLUTs.count, 1)
        XCTAssertNil(secondLibrary.brokenReferenceNotice(for: try XCTUnwrap(secondLibrary.userPhotoTemplates.first)))

        // 5. Broken-reference detection & graceful fallback when backing file is deleted on disk.
        let lutFileOnDisk = try XCTUnwrap(library.userLUTs.first?.fileURL)
        try FileManager.default.removeItem(at: lutFileOnDisk)
        let libraryAfterDelete = StudioAssetLibrary(directory: libraryDir)
        XCTAssertTrue(libraryAfterDelete.userLUTs.first?.isBrokenReference == true)
        let brokenNotice = libraryAfterDelete.brokenReferenceNotice(for: customPhotoTpl)
        XCTAssertNotNil(brokenNotice)
        let safeWorkspace = ProjectWorkspace()
        let fallbackTab = try safeWorkspace.openStudioPhotoTemplate(
            customPhotoTpl,
            source: nil,
            stickerResolver: libraryAfterDelete.resolveStickerURL(id:),
            lutResolver: libraryAfterDelete.resolveLUT(id:)
        )
        XCTAssertNotNil(fallbackTab.session.document, "Opening template with broken LUT reference must degrade safely without crashing")
    }

    // MARK: - T-0712: Day & Night Eye-Care Settings, Local Time Schedule, Contrast & Pixel Isolation

    @MainActor
    func testEyeCareSettingsPersistenceScheduleContrastAndMediaPixelIsolation() async throws {
        let domain = "org.iosps.eyecare.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }

        let settings = AppDisplaySettings(defaults: defaults)
        XCTAssertEqual(settings.eyeCareMode, .system)
        XCTAssertFalse(settings.autoScheduleByLocalTime)

        settings.eyeCareMode = .night
        XCTAssertEqual(settings.resolvedTone(), .nightEyeCare)
        XCTAssertEqual(settings.preferredColorScheme(), .dark)

        settings.autoScheduleByLocalTime = true
        settings.dayStartHour = 7
        settings.nightStartHour = 19

        let calendar = Calendar(identifier: .gregorian)
        let morningDate = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 10, minute: 30)))
        let lateEveningDate = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 22, minute: 15)))
        let preDawnDate = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 16, hour: 3, minute: 45)))

        XCTAssertEqual(settings.effectiveMode(at: morningDate, calendar: calendar), .day)
        XCTAssertEqual(settings.resolvedTone(at: morningDate, calendar: calendar), .dayEyeCare)
        XCTAssertEqual(settings.effectiveMode(at: lateEveningDate, calendar: calendar), .night)
        XCTAssertEqual(settings.resolvedTone(at: lateEveningDate, calendar: calendar), .nightEyeCare)
        XCTAssertEqual(settings.effectiveMode(at: preDawnDate, calendar: calendar), .night)

        // Persistence across restart.
        let reloaded = AppDisplaySettings(defaults: defaults)
        XCTAssertEqual(reloaded.eyeCareMode, .night)
        XCTAssertTrue(reloaded.autoScheduleByLocalTime)
        XCTAssertEqual(reloaded.dayStartHour, 7)
        XCTAssertEqual(reloaded.nightStartHour, 19)

        // WCAG contrast >= 4.5:1 text / >= 3.0:1 controls across all Eye-Care tones & neutral StudioPalette.
        for tone in [EyeCareResolvedTone.standard, .dayEyeCare, .nightEyeCare] {
            let scheme: ColorScheme = tone == .nightEyeCare ? .dark : .light
            for surface in [WarmAlbumPalette.Surface.keepsake, .gallery] {
                let palette = WarmAlbumPalette(colorScheme: scheme, surface: surface, eyeCareTone: tone)
                XCTAssertGreaterThanOrEqual(try contrast(palette.ink, palette.paper), 4.5, "ink contrast failed for \(tone)/\(surface)")
                XCTAssertGreaterThanOrEqual(try contrast(palette.secondaryInk, palette.paper), 4.5, "secondaryInk failed for \(tone)/\(surface)")
                XCTAssertGreaterThanOrEqual(try contrast(palette.navigationInk, palette.navigationSelection), 4.5)
                XCTAssertGreaterThanOrEqual(try contrast(palette.navigationAccent, palette.navigationSelection), 3.0)
            }
            for studioColor in [StudioPalette.surface(for: tone), StudioPalette.panel(for: tone), StudioPalette.canvas] {
                let rgbColor = try sRGB(studioColor)
                XCTAssertEqual(rgbColor.redComponent, rgbColor.greenComponent, accuracy: 0.001)
                XCTAssertEqual(rgbColor.greenComponent, rgbColor.blueComponent, accuracy: 0.001)
            }
        }

        // Media pixel isolation: photo render output must be bit-for-bit identical under standard, day, and night eye-care.
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let photoURL = root.appendingPathComponent("isolation.png")
        try writePNG(try makeColorChart(width: 120, height: 80), to: photoURL)

        let workspace = ProjectWorkspace()
        await workspace.receive([photoURL])
        let session = workspace.current.session

        settings.autoScheduleByLocalTime = false
        settings.eyeCareMode = .system
        let standardPixels = try rgbaBytes(of: try await renderCurrentImage(of: session))

        settings.eyeCareMode = .day
        let dayPixels = try rgbaBytes(of: try await renderCurrentImage(of: session))

        settings.eyeCareMode = .night
        let nightPixels = try rgbaBytes(of: try await renderCurrentImage(of: session))

        XCTAssertEqual(dayPixels, standardPixels, "Day eye-care must not alter photo canvas/export pixels")
        XCTAssertEqual(nightPixels, standardPixels, "Night eye-care must not alter photo canvas/export pixels")
    }

    // MARK: - T-0713: Global Interface Scaling, NovaCut Unification & Zoom Independence

    @MainActor
    func testGlobalInterfaceScaleClampingPersistenceNovaCutSyncAndZoomIndependence() async throws {
        let domain = "org.iosps.scale.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }

        // Legacy NovaCut key migrates automatically into unified global interface scale.
        defaults.set(1.25, forKey: AppDisplaySettings.legacyVideoScaleKey)
        let migrated = AppDisplaySettings(defaults: defaults)
        XCTAssertEqual(migrated.interfaceScale, 1.25, accuracy: 0.001)
        XCTAssertFalse(migrated.isDefaultScale)

        // Clamping bounds & mirror sync.
        migrated.interfaceScale = 2.4
        XCTAssertEqual(migrated.interfaceScale, AppInterfaceScale.maxScale, accuracy: 0.001)
        XCTAssertEqual(defaults.double(forKey: AppDisplaySettings.legacyVideoScaleKey), AppInterfaceScale.maxScale, accuracy: 0.001)

        migrated.interfaceScale = 0.2
        XCTAssertEqual(migrated.interfaceScale, AppInterfaceScale.minScale, accuracy: 0.001)

        migrated.interfaceScale = 1.35
        let restarted = AppDisplaySettings(defaults: defaults)
        XCTAssertEqual(restarted.interfaceScale, 1.35, accuracy: 0.001)

        // Independence from Compositor canvas zoom & NovaCut timeline/monitor zoom.
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let photoURL = root.appendingPathComponent("zoom-check.png")
        try writePNG(try makeColorChart(width: 200, height: 150), to: photoURL)

        let workspace = ProjectWorkspace()
        await workspace.receive([photoURL])
        let photoSession = workspace.current.session
        photoSession.viewport.setZoom(2.5, anchoredAt: .zero, documentSize: CGSize(width: 200, height: 150))

        let mediaLib = MediaLibrary(directory: root.appendingPathComponent("Media", isDirectory: true))
        let editor = EditorState(library: mediaLib, draftDirectory: root.appendingPathComponent("Drafts", isDirectory: true))
        editor.timelineScale = 64.0
        editor.zoomDeMonitor = 1.75

        restarted.interfaceScale = 1.45
        XCTAssertEqual(photoSession.viewport.zoom, 2.5, accuracy: 0.001)
        XCTAssertEqual(photoSession.document?.width, 200)
        XCTAssertEqual(photoSession.document?.height, 150)
        XCTAssertEqual(editor.timelineScale, 64.0, accuracy: 0.001)
        XCTAssertEqual(editor.zoomDeMonitor, 1.75, accuracy: 0.001)

        restarted.resetInterfaceScale()
        XCTAssertEqual(restarted.interfaceScale, 1.0, accuracy: 0.001)
        XCTAssertTrue(restarted.isDefaultScale)
    }

    // MARK: - T-0104 / T-0806: Synthetic Gift Import, Reload, Restart, Optional Dates & Audio Fallback

    @MainActor
    func testSyntheticT0104GiftImportParentDiscoveryRestartAndAudioFallback() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let domain = "org.iosps.t0104.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }

        let localAppSupportPrivate = root.appendingPathComponent("AppSupport/content/private", isDirectory: true)
        let wishNotesURL = root.appendingPathComponent("AppSupport/WishNotes/notes.json")

        // 1. Empty directory starts with default built-in content.
        let session = BirthdayHomeSession(
            directory: localAppSupportPrivate,
            defaults: defaults,
            fixedDay: try LocalDay(isoDate: "2026-06-15"),
            wishNotesURL: wishNotesURL
        )
        XCTAssertEqual(session.contentSource, .defaultBuiltIn)
        XCTAssertFalse(session.hasCustomWishes)
        XCTAssertEqual(session.customEasterEggSlipCount, 0)

        // 2. Prepare synthetic delivery bundle (parent folder containing `content-private/`) with valid .m4a voice.
        let deliveryParent = root.appendingPathComponent("SyntheticDelivery", isDirectory: true)
        let syntheticPrivate = deliveryParent.appendingPathComponent("content-private", isDirectory: true)
        let audioDir = syntheticPrivate.appendingPathComponent("audio", isDirectory: true)
        try FileManager.default.createDirectory(at: audioDir, withIntermediateDirectories: true)

        let bundledMusicBox = try XCTUnwrap(Bundle.main.url(forResource: "music-box", withExtension: "m4a", subdirectory: "Music"))
        let syntheticVoice = audioDir.appendingPathComponent("synthetic-voice.m4a")
        try FileManager.default.copyItem(at: bundledMusicBox, to: syntheticVoice)

        try Data("第一行合成祝福\n第二行合成祝福\n第三行合成祝福".utf8)
            .write(to: syntheticPrivate.appendingPathComponent("wishes.txt"))
        try Data("第一签合成悄悄话\n---\n第二签合成悄悄话\n---\n第三签合成悄悄话\n---\n第四签合成悄悄话".utf8)
            .write(to: syntheticPrivate.appendingPathComponent("easter-egg.txt"))
        try Data(#"{"schemaVersion":1,"birthday":"2000-06-15","metOn":"2023-05-01","wishesPath":"wishes.txt","easterEggPath":"easter-egg.txt","audioPath":"audio/synthetic-voice.m4a","memories":[]}"#.utf8)
            .write(to: syntheticPrivate.appendingPathComponent("memories.json"))

        // Import by selecting the PARENT folder -> auto-resolves `content-private/`.
        XCTAssertTrue(session.importGiftFolder(from: deliveryParent))
        XCTAssertEqual(session.contentSource, .localApplicationSupport)
        XCTAssertEqual(session.wishes, "第一行合成祝福\n第二行合成祝福\n第三行合成祝福")
        XCTAssertEqual(session.customEasterEggSlipCount, 4)
        XCTAssertEqual(session.birthday, try LocalDay(isoDate: "2000-06-15"))
        XCTAssertEqual(session.metOn, try LocalDay(isoDate: "2023-05-01"))
        XCTAssertTrue(session.audioStatus.isAvailable)
        XCTAssertTrue(session.audioStatus.isCustomAudio)
        XCTAssertTrue(session.statusSummary.contains("专属语音"))

        // 3. Restart verification: fresh BirthdayHomeSession reads persisted local copy.
        let restarted = BirthdayHomeSession(
            directory: localAppSupportPrivate,
            defaults: defaults,
            fixedDay: try LocalDay(isoDate: "2026-06-15"),
            wishNotesURL: wishNotesURL
        )
        XCTAssertEqual(restarted.contentSource, .localApplicationSupport)
        XCTAssertEqual(restarted.wishes, session.wishes)
        XCTAssertEqual(restarted.customEasterEggSlipCount, 4)
        XCTAssertTrue(restarted.audioStatus.isCustomAudio)

        // 4. Reject invalid/corrupt folder WITHOUT clobbering existing valid local content.
        let badFolder = root.appendingPathComponent("BadGift", isDirectory: true)
        try FileManager.default.createDirectory(at: badFolder, withIntermediateDirectories: true)
        try Data(#"{"schemaVersion":99}"#.utf8).write(to: badFolder.appendingPathComponent("memories.json"))
        XCTAssertFalse(restarted.importGiftFolder(from: badFolder))
        XCTAssertEqual(restarted.wishes, session.wishes, "Failed import must preserve existing valid gift content")

        // 5. Corrupt custom audio file gracefully falls back to built-in music box while preserving custom wishes & egg.
        let fallbackFolder = root.appendingPathComponent("FallbackGift", isDirectory: true)
        let fallbackAudioDir = fallbackFolder.appendingPathComponent("audio", isDirectory: true)
        try FileManager.default.createDirectory(at: fallbackAudioDir, withIntermediateDirectories: true)
        try Data("corrupt-audio-bytes".utf8).write(to: fallbackAudioDir.appendingPathComponent("broken.m4a"))
        try Data("音频回退合成祝福".utf8).write(to: fallbackFolder.appendingPathComponent("wishes.txt"))
        try Data("回退第一签\n---\n回退第二签".utf8).write(to: fallbackFolder.appendingPathComponent("easter-egg.txt"))
        try Data(#"{"schemaVersion":1,"birthday":"2001-04-20","wishesPath":"wishes.txt","easterEggPath":"easter-egg.txt","audioPath":"audio/broken.m4a","memories":[]}"#.utf8)
            .write(to: fallbackFolder.appendingPathComponent("memories.json"))

        XCTAssertTrue(restarted.importGiftFolder(from: fallbackFolder))
        XCTAssertEqual(restarted.wishes, "音频回退合成祝福")
        XCTAssertEqual(restarted.customEasterEggSlipCount, 2)
        XCTAssertNil(restarted.metOn)
        XCTAssertTrue(restarted.audioStatus.isAvailable, "Corrupt custom audio must fall back to built-in music box")
        XCTAssertFalse(restarted.audioStatus.isCustomAudio)
    }

    // MARK: - ADR-0008: Strictly User-Triggered Online CC0 Catalog (Mocked Offline URLProtocol)

    @MainActor
    func testOnlineCC0CatalogEnforcesStrictLicenseFilterDownloadAndOfflinePersistence() async throws {
        // 1. Pure license whitelist checks (must accept CC0 / PDM / Public domain, reject BY / BY-SA / NC / ND).
        XCTAssertTrue(OnlineCC0AssetCatalog.isAllowedPermissiveLicense("cc0"))
        XCTAssertTrue(OnlineCC0AssetCatalog.isAllowedPermissiveLicense("CC0 1.0"))
        XCTAssertTrue(OnlineCC0AssetCatalog.isAllowedPermissiveLicense("pdm"))
        XCTAssertTrue(OnlineCC0AssetCatalog.isAllowedPermissiveLicense("Public domain"))
        XCTAssertFalse(OnlineCC0AssetCatalog.isAllowedPermissiveLicense("CC BY-SA 4.0"))
        XCTAssertFalse(OnlineCC0AssetCatalog.isAllowedPermissiveLicense("CC-BY 4.0"))
        XCTAssertFalse(OnlineCC0AssetCatalog.isAllowedPermissiveLicense("by-nc"))
        XCTAssertFalse(OnlineCC0AssetCatalog.isAllowedPermissiveLicense(""))
        XCTAssertFalse(OnlineCC0AssetCatalog.isAllowedPermissiveLicense(nil))

        // 2. Configure offline stubbed URLSession so zero real network calls occur in CI.
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let samplePNGURL = root.appendingPathComponent("online-sample.png")
        try writePNG(try makeColorChart(width: 64, height: 64), to: samplePNGURL)
        let samplePNGBytes = try Data(contentsOf: samplePNGURL)

        let openverseJSON = Data("""
        {
          "results": [
            {
              "id": "good-cc0-1",
              "title": "Warm Celebration Cake",
              "license": "cc0",
              "license_version": "1.0",
              "creator": "Public Author",
              "url": "https://stub.openverse.test/cake.png",
              "thumbnail": "https://stub.openverse.test/cake-thumb.png",
              "width": 64,
              "height": 64
            },
            {
              "id": "bad-bysa-2",
              "title": "Restricted Photo",
              "license": "by-sa",
              "license_version": "4.0",
              "url": "https://stub.openverse.test/restricted.png"
            }
          ]
        }
        """.utf8)

        let wikimediaJSON = Data("""
        {
          "query": {
            "pages": {
              "101": {
                "pageid": 101,
                "title": "File:Birthday_Star_CC0.png",
                "imageinfo": [{
                  "url": "https://stub.wikimedia.test/star.png",
                  "thumburl": "https://stub.wikimedia.test/star-thumb.png",
                  "mime": "image/png",
                  "width": 64,
                  "height": 64,
                  "extmetadata": {
                    "LicenseShortName": { "value": "CC0" }
                  }
                }]
              },
              "102": {
                "pageid": 102,
                "title": "File:ShareAlike_Image.jpg",
                "imageinfo": [{
                  "url": "https://stub.wikimedia.test/sa.jpg",
                  "mime": "image/jpeg",
                  "extmetadata": {
                    "LicenseShortName": { "value": "CC BY-SA 4.0" }
                  }
                }]
              }
            }
          }
        }
        """.utf8)

        MockOnlineCC0URLProtocol.setHandler { request in
            let url = try XCTUnwrap(request.url)
            let ok = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            if url.host == "api.openverse.org" {
                return (ok, openverseJSON)
            }
            if url.host == "commons.wikimedia.org" {
                return (ok, wikimediaJSON)
            }
            if url.host == "stub.openverse.test" || url.host == "stub.wikimedia.test" {
                return (ok, samplePNGBytes)
            }
            let rateLimited = HTTPURLResponse(url: url, statusCode: 429, httpVersion: nil, headerFields: nil)!
            return (rateLimited, Data())
        }
        defer { MockOnlineCC0URLProtocol.reset() }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockOnlineCC0URLProtocol.self]
        let stubSession = URLSession(configuration: config)
        let catalog = OnlineCC0AssetCatalog(session: stubSession)

        // Init fires zero requests.
        XCTAssertEqual(MockOnlineCC0URLProtocol.requestCount, 0)

        // Search Openverse -> only CC0 item survives filter; BY-SA is rejected.
        await catalog.search(query: "cake", source: .openverse)
        XCTAssertEqual(catalog.results.count, 1)
        XCTAssertEqual(catalog.results.first?.id, "ov-good-cc0-1")
        XCTAssertEqual(catalog.results.first?.licenseDisplay, "CC0 1.0")

        // Download verified item into StudioAssetLibrary and confirm offline persistence across restart.
        let libDir = root.appendingPathComponent("OnlineLib", isDirectory: true)
        let library = StudioAssetLibrary(directory: libDir)
        let item = try XCTUnwrap(catalog.results.first)
        let outcome = await catalog.downloadAndImport(item, into: library)
        guard case .imported(let importedID, let importedName) = outcome else {
            return XCTFail("Expected downloaded CC0 asset to import cleanly, got \(String(describing: outcome))")
        }
        XCTAssertEqual(importedName, "Warm Celebration Cake")

        let restartedLibrary = StudioAssetLibrary(directory: libDir)
        XCTAssertTrue(restartedLibrary.userStickers.contains(where: { $0.id == importedID && !$0.isBrokenReference }))

        // Search Wikimedia Commons -> only CC0 item survives filter; CC BY-SA 4.0 is rejected.
        await catalog.search(query: "star", source: .wikimediaCommons)
        XCTAssertEqual(catalog.results.count, 1)
        XCTAssertEqual(catalog.results.first?.id, "wm-101")
        XCTAssertEqual(catalog.results.first?.title, "Birthday Star CC0")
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
        let settings: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        ]
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        XCTAssertTrue(reader.canAdd(output))
        reader.add(output)
        XCTAssertTrue(reader.startReading(), String(describing: reader.error))
        defer { if reader.status == .reading { reader.cancelReading() } }

        var chosenBuffer: CVImageBuffer?
        var index = 0
        while let sample = output.copyNextSampleBuffer() {
            if let img = CMSampleBufferGetImageBuffer(sample) {
                chosenBuffer = img
                if index >= 5 { break }
            }
            index += 1
        }
        let pixels = try XCTUnwrap(chosenBuffer, "Failed to decode frame from \(movieURL.lastPathComponent)")
        let srgb = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let ciImage = CIImage(cvPixelBuffer: pixels)
        let cgImage = try XCTUnwrap(CIContext().createCGImage(ciImage, from: ciImage.extent, format: .RGBA8, colorSpace: srgb))
        return try Self.rgbaBytes(of: cgImage)
    }

    private func rgbaBytes(of image: CGImage) throws -> Data {
        try Self.rgbaBytes(of: image)
    }

    private static func rgbaBytes(of image: CGImage) throws -> Data {
        let width = image.width
        let height = image.height
        let bytesPerRow = width * 4
        var buffer = Data(count: bytesPerRow * height)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        try buffer.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let context = CGContext(
                    data: base, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                throw ExportError.render
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return buffer
    }

    private func sRGB(_ color: Color) throws -> NSColor {
        try XCTUnwrap(NSColor(color).usingColorSpace(.sRGB))
    }

    private func luminance(_ color: Color) throws -> Double {
        let c = try sRGB(color)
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
            (0.15, 0.12, 0.10),
            (0.85, 0.35, 0.25),
            (0.25, 0.72, 0.45),
            (0.22, 0.48, 0.85),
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

    private func makeSimpleCube(rBoost: Double) -> String {
        var lines = ["TITLE \"Test Warm\"", "LUT_3D_SIZE 2"]
        for bi in 0..<2 {
            for gi in 0..<2 {
                for ri in 0..<2 {
                    let r = min(1.0, Double(ri) + rBoost)
                    let g = Double(gi)
                    let b = max(0.0, Double(bi) - rBoost * 0.5)
                    lines.append(String(format: "%.6f %.6f %.6f", r, g, b))
                }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private func makeIdentityCube(size: Int) -> String {
        var lines: [String] = ["TITLE \"Identity \(size)\"", "LUT_3D_SIZE \(size)"]
        lines.reserveCapacity(size * size * size + 2)
        let denom = Double(size - 1)
        for bi in 0..<size {
            let b = Double(bi) / denom
            for gi in 0..<size {
                let g = Double(gi) / denom
                for ri in 0..<size {
                    let r = Double(ri) / denom
                    lines.append(String(format: "%.5f %.5f %.5f", r, g, b))
                }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private func makeDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("iosps-ext-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}

private final class MockOnlineCC0URLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?
    nonisolated(unsafe) private static var count = 0

    static var requestCount: Int {
        lock.withLock { count }
    }

    static func setHandler(_ newHandler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)) {
        lock.withLock {
            count = 0
            handler = newHandler
        }
    }

    static func reset() {
        lock.withLock {
            count = 0
            handler = nil
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let currentHandler = Self.lock.withLock { () -> (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))? in
            Self.count += 1
            return Self.handler
        }
        guard let currentHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try currentHandler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
