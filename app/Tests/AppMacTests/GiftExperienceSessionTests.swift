import AppKit
import BirthdayCore
import CoreGraphics
import DesignSystem
import Foundation
import GiftKit
import ImageIO
import MediaIO
import SwiftUI
import UniformTypeIdentifiers
@testable import VideoEngine
import XCTest
@testable import IOSPS

final class GiftExperienceSessionTests: XCTestCase {
    @MainActor
    func testFixedChineseNavigationRemovesLegacyMediaImportPage() {
        XCTAssertEqual(MainNavigationPage.allCases, [.birthday, .memories, .photo, .movie, .video])
        XCTAssertEqual(MainNavigationPage.allCases.map(\.title), ["生日主页", "作品回忆", "修图", "回忆短片", "视频剪辑"])
        XCTAssertEqual(
            MainNavigationPage.allCases.map(\.accessibilityIdentifier),
            ["birthday-home-entry", "memories-entry", "photo-editor-entry", "photo-movie-entry", "video-editor-entry"]
        )
        XCTAssertFalse(MainNavigationPage.allCases.map(\.accessibilityIdentifier).contains("shared-media-entry"))
        XCTAssertEqual(HomeDestination.allCases.map(\.title), ["修图工坊", "视频剪辑", "回忆短片", "作品回忆"])
    }

    @MainActor
    func testSharedNavigationAndWorkspacePaletteKeepsNeutralSurfacesAndReadableControls() throws {
        func rgb(_ color: Color) throws -> NSColor {
            try XCTUnwrap(NSColor(color).usingColorSpace(.sRGB))
        }

        func luminance(_ color: Color) throws -> Double {
            let color = try rgb(color)
            func linearize(_ value: CGFloat) -> Double {
                let channel = Double(value)
                return channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linearize(color.redComponent)
                + 0.7152 * linearize(color.greenComponent)
                + 0.0722 * linearize(color.blueComponent)
        }

        func contrast(_ foreground: Color, _ background: Color) throws -> Double {
            let ink = try luminance(foreground)
            let surface = try luminance(background)
            return (max(ink, surface) + 0.05) / (min(ink, surface) + 0.05)
        }

        for scheme in [ColorScheme.light, .dark] {
            let gallery = WarmAlbumPalette(colorScheme: scheme, surface: .gallery)
            XCTAssertGreaterThanOrEqual(try contrast(gallery.ink, gallery.paper), 4.5)
            XCTAssertGreaterThanOrEqual(try contrast(gallery.secondaryInk, gallery.paper), 4.5)
            XCTAssertGreaterThanOrEqual(try contrast(gallery.navigationInk, gallery.navigationSelection), 4.5)
            XCTAssertGreaterThanOrEqual(try contrast(gallery.navigationAccent, gallery.navigationSelection), 3.0)
        }

        for surface in [StudioPalette.surface, StudioPalette.panel, StudioPalette.canvas] {
            let color = try rgb(surface)
            XCTAssertEqual(color.redComponent, color.greenComponent, accuracy: 0.001)
            XCTAssertEqual(color.greenComponent, color.blueComponent, accuracy: 0.001)
        }
        XCTAssertGreaterThanOrEqual(try contrast(StudioPalette.caption, StudioPalette.canvas), 4.5)
        XCTAssertGreaterThanOrEqual(try contrast(.white, StudioPalette.action), 4.5)
    }

    @MainActor
    func testBirthdaySessionSupportsManualCelebrationMultiSlipsAndWishNotesPersistence() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let giftDir = root.appendingPathComponent("PrivateGift", isDirectory: true)
        try FileManager.default.createDirectory(at: giftDir, withIntermediateDirectories: true)
        let wishFile = root.appendingPathComponent("WishNotes/wish-notes.json")
        let domain = "org.iosps.gift-experience.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }

        let session = BirthdayHomeSession(
            directory: giftDir,
            defaults: defaults,
            fixedDay: try LocalDay(isoDate: "2026-07-01"),
            wishNotesURL: wishFile
        )
        XCTAssertTrue(session.canPresentManually())
        XCTAssertFalse(session.shouldPresentAutomatically(on: try LocalDay(isoDate: "2026-07-01")))
        XCTAssertEqual(session.easterEggSlips.count, 4)
        XCTAssertTrue(session.easterEggSlips.allSatisfy { !$0.isCustom })

        XCTAssertFalse(session.addWishNote("   \n  "))
        XCTAssertTrue(session.addWishNote("今年一起去看海"))
        XCTAssertTrue(session.addWishNote("把旅行照片做成回忆短片"))
        XCTAssertEqual(session.wishNotes.count, 2)
        XCTAssertEqual(session.wishNotes.first?.text, "把旅行照片做成回忆短片")

        // Relaunch session from same local wish archive verifies offline persistence.
        try Data("第一段秘密\n---\n第二段秘密".utf8).write(to: giftDir.appendingPathComponent("egg.txt"))
        try Data(#"{"schemaVersion":1,"birthday":"2000-06-15","metOn":"2023-01-01","easterEggPath":"egg.txt","memories":[]}"#.utf8)
            .write(to: giftDir.appendingPathComponent("memories.json"))

        let reopened = BirthdayHomeSession(
            directory: giftDir,
            defaults: defaults,
            fixedDay: try LocalDay(isoDate: "2026-06-15"),
            wishNotesURL: wishFile
        )
        XCTAssertTrue(reopened.shouldPresentAutomatically(on: try LocalDay(isoDate: "2026-06-15")))
        XCTAssertEqual(reopened.easterEggSlips.count, 2)
        XCTAssertEqual(reopened.easterEggSlips.map(\.body), ["第一段秘密", "第二段秘密"])
        XCTAssertEqual(reopened.wishNotes.map(\.text), ["把旅行照片做成回忆短片", "今年一起去看海"])

        let deleting = try XCTUnwrap(reopened.wishNotes.first)
        reopened.deleteWishNote(id: deleting.id)
        XCTAssertEqual(reopened.wishNotes.map(\.text), ["今年一起去看海"])
    }

    @MainActor
    func testAutoImportsSiblingPrivateFolderAndFallsBackToBundledGiftContent() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let domain = "org.iosps.gift-import.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }

        // 1. Sibling `content-private/` next to the app auto-imports into local Application Support on first launch.
        let siblingDir = root.appendingPathComponent("content-private", isDirectory: true)
        try FileManager.default.createDirectory(at: siblingDir, withIntermediateDirectories: true)
        try Data("合成同目录祝福正文。".utf8).write(to: siblingDir.appendingPathComponent("wishes.txt"))
        try Data("第一签测试\n---\n第二签测试".utf8).write(to: siblingDir.appendingPathComponent("easter-egg.txt"))
        try Data(#"{"schemaVersion":1,"birthday":"2001-05-01","wishesPath":"wishes.txt","easterEggPath":"easter-egg.txt","memories":[]}"#.utf8)
            .write(to: siblingDir.appendingPathComponent("memories.json"))

        let appSupportPrivate = root.appendingPathComponent("AppSupport/content/private", isDirectory: true)
        let imported = BirthdayHomeSession(
            directory: appSupportPrivate,
            defaults: defaults,
            fixedDay: try LocalDay(isoDate: "2026-06-01"),
            wishNotesURL: root.appendingPathComponent("WishNotes/import.json"),
            bundledDirectory: nil,
            siblingImportDirectory: siblingDir
        )
        XCTAssertFalse(imported.reloadFailed)
        XCTAssertEqual(imported.wishes, "合成同目录祝福正文。")
        XCTAssertEqual(imported.birthday, try LocalDay(isoDate: "2001-05-01"))
        XCTAssertEqual(imported.easterEggSlips.map(\.body), ["第一签测试", "第二签测试"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: appSupportPrivate.appendingPathComponent("memories.json").path))

        // 2. Embedded `Contents/Resources/GiftContent/` loads automatically when Application Support is empty,
        //    and local Application Support overrides bundled content once present.
        let bundledDir = root.appendingPathComponent("BundleResources/GiftContent", isDirectory: true)
        try FileManager.default.createDirectory(at: bundledDir, withIntermediateDirectories: true)
        try Data("包内内置祝福正文。".utf8).write(to: bundledDir.appendingPathComponent("wishes.txt"))
        try Data("包内彩蛋一\n---\n包内彩蛋二".utf8).write(to: bundledDir.appendingPathComponent("easter-egg.txt"))
        try Data(#"{"schemaVersion":1,"birthday":"2002-08-08","wishesPath":"wishes.txt","easterEggPath":"easter-egg.txt","memories":[]}"#.utf8)
            .write(to: bundledDir.appendingPathComponent("memories.json"))

        let emptyLocal = root.appendingPathComponent("FreshAppSupport/content/private", isDirectory: true)
        let fromBundle = BirthdayHomeSession(
            directory: emptyLocal,
            defaults: defaults,
            fixedDay: try LocalDay(isoDate: "2026-06-01"),
            wishNotesURL: root.appendingPathComponent("WishNotes/bundle.json"),
            bundledDirectory: bundledDir,
            siblingImportDirectory: nil
        )
        XCTAssertFalse(fromBundle.reloadFailed)
        XCTAssertEqual(fromBundle.wishes, "包内内置祝福正文。")
        XCTAssertEqual(fromBundle.birthday, try LocalDay(isoDate: "2002-08-08"))
        XCTAssertEqual(fromBundle.easterEggSlips.map(\.body), ["包内彩蛋一", "包内彩蛋二"])

        try FileManager.default.createDirectory(at: emptyLocal, withIntermediateDirectories: true)
        try Data("本地覆盖祝福。".utf8).write(to: emptyLocal.appendingPathComponent("wishes.txt"))
        try Data(#"{"schemaVersion":1,"birthday":"2002-08-08","wishesPath":"wishes.txt","memories":[]}"#.utf8)
            .write(to: emptyLocal.appendingPathComponent("memories.json"))
        fromBundle.reload()
        XCTAssertEqual(fromBundle.wishes, "本地覆盖祝福。")
    }

    @MainActor
    func testMemoryMultiSelectBatchHandoffToMovieAndVideoEditor() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let library = MediaLibrary(directory: root.appendingPathComponent("Media", isDirectory: true))
        let memoryStore = PhotoMemoryStore(
            directory: root.appendingPathComponent("Memories", isDirectory: true),
            library: library
        )
        let memories = PhotoMemorySession(store: memoryStore)
        let movie = PhotoMovieSession(library: library)
        let editor = EditorState(
            library: library,
            draftDirectory: root.appendingPathComponent("Drafts", isDirectory: true)
        )

        let projectA = root.appendingPathComponent("sunset.comp", isDirectory: true)
        let projectB = root.appendingPathComponent("sea.comp", isDirectory: true)
        try FileManager.default.createDirectory(at: projectA, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: projectB, withIntermediateDirectories: true)
        let pngA = try makePNGData(color: (0.85, 0.42, 0.28))
        let pngB = try makePNGData(color: (0.20, 0.52, 0.72))

        let idA = ProjectID()
        let idB = ProjectID()
        let okA = await memories.publishNow(PhotoMemoryPublication(
            projectID: idA,
            title: "日落海边",
            projectURL: projectA,
            savedAt: Date(timeIntervalSince1970: 1_765_000_000),
            pixelWidth: 320,
            pixelHeight: 240,
            previewPNGData: pngA
        ))
        let okB = await memories.publishNow(PhotoMemoryPublication(
            projectID: idB,
            title: "清晨花园",
            projectURL: projectB,
            savedAt: Date(timeIntervalSince1970: 1_765_000_120),
            pixelWidth: 320,
            pixelHeight: 240,
            previewPNGData: pngB
        ))
        XCTAssertTrue(okA && okB)
        XCTAssertEqual(memories.items.count, 2)

        memories.toggleSelection(idA)
        memories.toggleSelection(idB)
        XCTAssertTrue(memories.isSelected(idA))
        XCTAssertTrue(memories.isSelected(idB))
        let batch = memories.selectedMovieInputs
        XCTAssertEqual(batch.map(\.title), ["日落海边", "清晨花园"])

        let addedCount = movie.addPreparedPhotos(batch.map { ($0.media, $0.title) })
        XCTAssertEqual(addedCount, 2)
        XCTAssertEqual(movie.photos.map(\.name), ["日落海边", "清晨花园"])

        await editor.appendPhotos(batch.map { ($0.media.id, $0.media.sourceURL, $0.title) })
        XCTAssertEqual(editor.montaje.pistasDeVideo.last?.clips.count, 2)
        XCTAssertEqual(editor.media.map(\.name), ["日落海边", "清晨花园"])

        memories.toggleSelection(idA)
        XCTAssertFalse(memories.isSelected(idA))
        XCTAssertEqual(memories.selectedMemoryIDs, [idB])
        memories.clearSelection()
        XCTAssertTrue(memories.selectedMemoryIDs.isEmpty)
    }

    private func makeDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        return dir
    }

    private func makePNGData(color: (CGFloat, CGFloat, CGFloat)) throws -> Data {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 320, height: 240, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: color.0, green: color.1, blue: color.2, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
        let image = try XCTUnwrap(context.makeImage())
        let data = NSMutableData()
        let dest = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return data as Data
    }
}
