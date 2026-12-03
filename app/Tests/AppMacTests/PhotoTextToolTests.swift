import BirthdayCore
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

@MainActor
private final class TextEventRecorder {
    var events: [PhotoProjectSavedEvent] = []
    func record(_ event: PhotoProjectSavedEvent) { events.append(event) }
}

final class PhotoTextToolTests: XCTestCase {
    func testOfflineChineseFontsResolveAndConfigurationRoundTrips() {
        XCTAssertGreaterThanOrEqual(PhotoTextFont.allCases.count, 4)
        let start = Date()
        var resolvedNames: Set<String> = []
        for font in PhotoTextFont.allCases {
            let name = font.resolvedPostScriptName
            XCTAssertFalse(name.isEmpty, font.rawValue)
            resolvedNames.insert(name)
        }
        let elapsed = Date().timeIntervalSince(start)
        XCTAssertLessThan(elapsed, 5.0, "Offline font resolution must never block on fontd network downloads (took \(elapsed)s)")
        // At least 4 distinct local system font faces resolve offline on macOS.
        XCTAssertGreaterThanOrEqual(resolvedNames.count, 4, "Resolved faces: \(resolvedNames)")

        var config = PhotoTextConfiguration()
        config.content = "生日快乐，岁岁常安"
        config.font = .songti
        config.fontSize = 54
        config.red = 0.95
        config.green = 0.72
        config.blue = 0.22
        config.alignment = .right
        config.strokeEnabled = true
        config.strokeWidth = 6
        config.strokeRed = 0.14
        config.strokeGreen = 0.13
        config.strokeBlue = 0.12
        config.shadowEnabled = true
        config.shadowBlur = 12
        config.shadowDistance = 6
        config.shadowOpacity = 0.7

        let style = config.makeLayerTextStyle()
        let effects = config.makeLayerEffects()
        XCTAssertTrue(style.isValid)
        XCTAssertTrue(effects.isValid)
        XCTAssertNotNil(effects.stroke)
        XCTAssertNotNil(effects.shadow)

        let decoded = PhotoTextConfiguration.from(style: style, effects: effects)
        XCTAssertEqual(decoded.content, config.content)
        XCTAssertEqual(decoded.fontSize, 54)
        XCTAssertEqual(decoded.alignment, .right)
        XCTAssertTrue(decoded.strokeEnabled)
        XCTAssertEqual(decoded.strokeWidth, 6)
        XCTAssertTrue(decoded.shadowEnabled)
        XCTAssertEqual(decoded.shadowBlur, 12)
        XCTAssertEqual(decoded.shadowDistance, 6)
    }

    @MainActor
    func testTextStylePresetsLiveEffectsReeditUndoRedoCompReopenExportAndReadOnlySource() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("backdrop.png")
        try writeSolidPhoto(to: source, width: 400, height: 280, r: 0.25, g: 0.42, b: 0.62)
        let originalBytes = try Data(contentsOf: source)

        XCTAssertEqual(PhotoTextStylePreset.allCases.count, 6)
        let recorder = TextEventRecorder()
        let workspace = ProjectWorkspace()
        workspace.onSubstantiveProjectSaved = { event in recorder.record(event) }
        await workspace.receive([source])
        let session = workspace.current.session
        let baselineImage = try await renderCurrentImage(of: session)
        let baselineRGBA = try rgbaBytes(of: baselineImage)

        // 1. One-click flower-text preset inserts editable Chinese text with native stroke & shadow effects.
        let createdID = try XCTUnwrap(session.applyTextStylePreset(.warmGold))
        XCTAssertNotNil(session.textDraft)
        session.changeTextStyle { $0.content = "岁岁常安" }
        XCTAssertTrue(session.finishText())
        let createdLayer = try XCTUnwrap(session.document?.layers.first { $0.id == createdID })
        XCTAssertEqual(createdLayer.liveText?.style.content, "岁岁常安")
        XCTAssertTrue(createdLayer.effects?.stroke?.isEnabled == true)
        XCTAssertTrue(createdLayer.effects?.shadow?.isEnabled == true)

        let goldImage = try await renderCurrentImage(of: session)
        let goldRGBA = try rgbaBytes(of: goldImage)
        XCTAssertNotEqual(goldRGBA, baselineRGBA)

        // 2. Switching to another preset updates the existing text layer in place with new native effects.
        _ = session.applyTextStylePreset(.roseStroke)
        let roseImage = try await renderCurrentImage(of: session)
        let roseRGBA = try rgbaBytes(of: roseImage)
        XCTAssertNotEqual(roseRGBA, goldRGBA)

        // 3. Undo & Redo step cleanly between preset styles.
        session.undo()
        let afterUndoImage = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterUndoImage), goldRGBA)
        session.redo()
        let afterRedoImage = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterRedoImage), roseRGBA)

        // 4. Save .comp -> emits memory callback, reopen keeps live editable text + stroke & shadow intact!
        let savedProject = root.appendingPathComponent("blessing-card.comp", isDirectory: true)
        let saved = try await workspace.current.controller.save(to: savedProject)
        XCTAssertTrue(saved)
        XCTAssertEqual(recorder.events.count, 1)

        let reopenedWorkspace = ProjectWorkspace()
        let reopened = await reopenedWorkspace.open(savedProject)
        XCTAssertTrue(reopened)
        let reopenedSession = reopenedWorkspace.current.session
        let reopenedText = try XCTUnwrap(reopenedSession.document?.layers.first { $0.liveText != nil })
        XCTAssertEqual(reopenedText.liveText?.style.content, "岁岁常安")
        XCTAssertTrue(reopenedText.effects?.stroke?.isEnabled == true)
        XCTAssertTrue(reopenedText.effects?.shadow?.isEnabled == true)

        let reopenedImage = try await renderCurrentImage(of: reopenedSession)
        XCTAssertEqual(try rgbaBytes(of: reopenedImage), roseRGBA)

        // 5. Full-resolution PNG export preserves text + stroke + shadow at exact canvas dimensions.
        let exportedPNG = root.appendingPathComponent("blessing-export.png")
        try await ImageExporter.shared.exportPNG(try XCTUnwrap(reopenedSession.projectSnapshot()), to: exportedPNG)
        let decodedExport = try decodeImage(at: exportedPNG)
        XCTAssertEqual(decodedExport.width, 400)
        XCTAssertEqual(decodedExport.height, 280)
        XCTAssertEqual(try rgbaBytes(of: decodedExport), roseRGBA)

        // 6. Delete text layer -> undoable and restores baseline image.
        reopenedSession.selectLayer(reopenedText.id)
        reopenedSession.deleteLayerOrMask()
        let afterDeleteImage = try await renderCurrentImage(of: reopenedSession)
        XCTAssertEqual(try rgbaBytes(of: afterDeleteImage), baselineRGBA)
        reopenedSession.undo()
        XCTAssertNotNil(reopenedSession.document?.layers.first { $0.liveText != nil })

        XCTAssertEqual(try Data(contentsOf: source), originalBytes)
    }

    // MARK: - Helpers

    @MainActor
    private func renderCurrentImage(of session: EditorSession) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        return try await ImageExporter.shared.render(snapshot).image
    }

    private func decodeImage(at url: URL) throws -> CGImage {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    private func rgbaBytes(of image: CGImage) throws -> Data {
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

    private func writeSolidPhoto(to url: URL, width: Int, height: Int, r: CGFloat, g: CGFloat, b: CGFloat) throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: r, green: g, blue: b, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
    }

    private func makeDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        return dir
    }
}
