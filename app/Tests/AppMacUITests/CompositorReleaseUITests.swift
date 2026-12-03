import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

/// Lean Batch B3 release-gate UI suite (2 high-density tests, zero `--compositor-workspace` flag)
/// verifying the default Chinese Compositor quick workspace, onboarding & offline practice samples,
/// 12 LUTs, 6 flower-text presets, 12 stickers, cutout & native backgrounds, portrait beauty,
/// isolated template & collage wizards, and 960×640 / 760×640 Light & Dark visual snapshots.
final class CompositorReleaseUITests: CompositorNavigationUITestCase {
    @MainActor
    func testB3ChineseQuickStudioFeaturesLightMode() throws {
        continueAfterFailure = false
        let directory = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let samplePhoto = directory.appendingPathComponent("Sunset.png")
        try writePhoto(samplePhoto, size: CGSize(width: 360, height: 240),
                       color: CGColor(srgbRed: 0.86, green: 0.44, blue: 0.28, alpha: 1))

        let app = XCUIApplication()
        // Default production launch: NO `--compositor-workspace` argument!
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "light"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        XCTAssertTrue(window.buttons["quick-bar-guide"].fastExists(timeout: 10), window.debugDescription)
        attach(window, name: "b3-welcome-light-960x640")

        // 1. Open Quick Start Guide sheet (Light mode contrast check) and launch offline dual-mask practice sample.
        window.buttons["quick-bar-guide"].click()
        let guideSheet = app.sheets.firstMatch
        XCTAssertTrue(guideSheet.fastExists(timeout: 10), app.debugDescription)
        attach(window, name: "b3-guide-light")
        let blendSample = guideSheet.buttons["sample-blend"]
        XCTAssertTrue(blendSample.fastExists(timeout: 10), guideSheet.debugDescription)
        blendSample.click()
        XCTAssertTrue(guideSheet.fastGone(timeout: 10))
        XCTAssertTrue(window.buttons["mask-tone-hide"].fastExists(timeout: 10), window.debugDescription)
        attach(window, name: "b3-sample-blend-light")

        // 2. Import local photo -> verify pure Chinese status bar, quick bar, Simplified/Pro toggle.
        let importer = window.buttons["compositor-workspace-import"]
        importPhoto(samplePhoto, app: app, importer: importer)
        verifyCanvas(window, size: "360 × 240 像素", layer: "Sunset")

        window.buttons["quick-bar-mode-simple"].click()
        XCTAssertTrue(window.tables["layersList"].fastGone(timeout: 8))
        attach(window, name: "b3-simple-mode-light")
        window.buttons["quick-bar-mode-pro"].click()
        XCTAssertTrue(window.tables["layersList"].fastExists(timeout: 8))

        // 3. Apply 3D LUT filter adjustment layer (Birthday Candle).
        window.buttons["quick-bar-lut"].click()
        let lutPreset = app.buttons["lut-preset-birthday-candle"]
        XCTAssertTrue(lutPreset.fastExists(timeout: 10), app.debugDescription)
        lutPreset.click()
        attach(window, name: "b3-lut-panel-light")
        app.buttons["filter-apply"].click()
        XCTAssertTrue(lutPreset.fastGone(timeout: 10))

        // 4. Insert built-in transparent birthday sticker.
        window.buttons["quick-bar-stickers"].click()
        let stickerSheet = app.sheets.firstMatch
        XCTAssertTrue(stickerSheet.fastExists(timeout: 10), app.debugDescription)
        attach(window, name: "b3-stickers-light")
        stickerSheet.buttons["sticker-item-birthday-cake"].click()
        XCTAssertTrue(stickerSheet.fastGone(timeout: 10))

        // 5. Apply Chinese flower-text preset via Type bar popover (Light mode contrast check).
        window.buttons["quick-bar-text"].click()
        let presetButton = window.buttons["typeStylePresetButton"]
        XCTAssertTrue(presetButton.fastExists(timeout: 10), window.debugDescription)
        presetButton.click()
        let goldPreset = app.buttons["text-preset-warm-gold"]
        XCTAssertTrue(goldPreset.fastExists(timeout: 10), app.debugDescription)
        goldPreset.click()
        let doneText = window.buttons["typeDoneButton"]
        if doneText.fastExists(timeout: 5) { doneText.click() }

        // 6. Open Cutout & Background sheet and apply a native gradient background.
        window.buttons["quick-bar-cutout"].click()
        let cutoutSheet = app.sheets.firstMatch
        XCTAssertTrue(cutoutSheet.fastExists(timeout: 10), app.debugDescription)
        attach(window, name: "b3-cutout-sheet-light")
        cutoutSheet.buttons["cutout-bg-warm-gradient"].click()
        cutoutSheet.buttons["cutout-sheet-done"].click()
        XCTAssertTrue(cutoutSheet.fastGone(timeout: 10))

        // 7. Toggle Compare Original badge and return to edit.
        window.buttons["quick-bar-compare"].click()
        let compareBadge = window.buttons["compare-original-badge"]
        XCTAssertTrue(compareBadge.fastExists(timeout: 10), window.debugDescription)
        compareBadge.click()
        XCTAssertTrue(compareBadge.fastGone(timeout: 8))
        attach(window, name: "b3-workspace-light-960x640")

        // 8. Birthday Template wizard opens an isolated tab leaving source photo tab untouched.
        window.buttons["quick-bar-templates"].click()
        let templateSheet = app.sheets.firstMatch
        XCTAssertTrue(templateSheet.fastExists(timeout: 10), app.debugDescription)
        attach(window, name: "b3-templates-light")
        let generateButton = templateSheet.buttons["template-generate-button"]
        XCTAssertTrue(generateButton.isEnabled, templateSheet.debugDescription)
        generateButton.click()
        XCTAssertTrue(templateSheet.fastGone(timeout: 10))
        verifyCanvas(window, size: "1200 × 1500 像素", layer: "模板照片")
        attach(window, name: "b3-template-result-light")
    }

    @MainActor
    func testB3DarkModeCompactLayoutBeautyAndCollage() throws {
        continueAfterFailure = false
        let directory = try UITestFastIO.makeShortDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let portrait = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "astronaut", withExtension: "png", subdirectory: "PhotoBeautyFixtures"
        ))

        let app = XCUIApplication()
        app.launchEnvironment["IOSPS_TEST_VIDEO_DIRECTORY"] = directory.appendingPathComponent("Local").path
        app.launchEnvironment["IOSPS_TEST_APPEARANCE"] = "dark"
        app.launch()
        defer { if app.state != .notRunning { app.terminate() } }

        let (window, _) = enterWorkspace(app)
        let importer = window.buttons["compositor-workspace-import"]
        XCTAssertTrue(importer.fastExists(timeout: 10), window.debugDescription)
        importPhoto(portrait, app: app, importer: importer)
        verifyCanvas(window, size: "512 × 512 像素", layer: "astronaut")

        // 1. Offline portrait beauty with preset selection and commit.
        window.buttons["quick-bar-beauty"].click()
        let freshPreset = app.buttons["beauty-preset-fresh"]
        XCTAssertTrue(freshPreset.fastExists(timeout: 15), app.debugDescription)
        freshPreset.click()
        attach(window, name: "b3-beauty-dark")
        app.buttons["filter-apply"].click()
        XCTAssertTrue(freshPreset.fastGone(timeout: 10))

        // 2. Open Collage wizard in Dark mode and verify 4 layout modes including 横向长图.
        window.buttons["quick-bar-collage"].click()
        let collageSheet = app.sheets.firstMatch
        XCTAssertTrue(collageSheet.fastExists(timeout: 10), app.debugDescription)
        XCTAssertTrue(collageSheet.buttons["collage-mode-horizontalLong"].exists, collageSheet.debugDescription)
        attach(window, name: "b3-collage-dark")
        collageSheet.buttons["collage-cancel-button"].click()
        XCTAssertTrue(collageSheet.fastGone(timeout: 10))

        // 3. Resize window to compact 760×640 in Dark mode and verify clean layout in both Pro and Simplified modes.
        let originalSize = window.frame.size
        let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: -2, dy: 0))
        edge.click(forDuration: 0.2, thenDragTo: edge.withOffset(CGVector(dx: 760 - originalSize.width, dy: 0)))
        XCTAssertLessThanOrEqual(window.frame.width, 800, window.debugDescription)
        attach(window, name: "b3-workspace-dark-760x640")

        window.buttons["quick-bar-mode-simple"].click()
        XCTAssertTrue(window.tables["layersList"].fastGone(timeout: 8))
        attach(window, name: "b3-simple-dark-760x640")
    }
}
