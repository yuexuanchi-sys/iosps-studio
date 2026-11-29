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
    func testTextLayerCreationEffectsReeditUndoRedoCompReopenExportAndReadOnlySource() async throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("backdrop.png")
        try writeSolidPhoto(to: source, width: 400, height: 280, r: 0.25, g: 0.42, b: 0.62)
        let originalBytes = try Data(contentsOf: source)

        let recorder = TextEventRecorder()
        let session = PhotoEditingSession(
            draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("Drafts", isDirectory: true))
        )
        session.onSubstantiveProjectSaved = { event in recorder.record(event) }

        let imported = await session.importPhoto(from: source)
        XCTAssertTrue(imported)
        let baselineImage = try await renderCurrentImage(of: session)
        let baselineRGBA = try rgbaBytes(of: baselineImage)

        // 1. Live preview & cancel leaves canvas identical and creates zero undo entries.
        session.beginNewTextLayer()
        XCTAssertTrue(session.isEditingText)
        session.updateTextConfiguration {
            $0.content = "临时预览"
            $0.fontSize = 48
        }
        let previewImage = try await renderCurrentImage(of: session)
        let previewRGBA = try rgbaBytes(of: previewImage)
        XCTAssertNotEqual(previewRGBA, baselineRGBA)

        session.cancelTextTool()
        XCTAssertFalse(session.isEditingText)
        XCTAssertEqual(session.undoCount, 0)
        XCTAssertTrue(session.textLayers.isEmpty)
        let afterCancelImage = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterCancelImage), baselineRGBA)

        // 2. Commit plain white Chinese text -> 1 undo step, live text layer preserved, pixels changed.
        session.beginNewTextLayer()
        session.updateTextConfiguration {
            $0.content = "生日快乐"
            $0.font = .pingFangSemibold
            $0.fontSize = 48
            $0.red = 1.0
            $0.green = 1.0
            $0.blue = 1.0
            $0.strokeEnabled = false
            $0.shadowEnabled = false
        }
        session.placeActiveText(at: .center)
        session.commitTextTool()
        XCTAssertFalse(session.isEditingText)
        XCTAssertEqual(session.undoCount, 1)
        XCTAssertEqual(session.textLayers.count, 1)

        let plainImage = try await renderCurrentImage(of: session)
        let plainRGBA = try rgbaBytes(of: plainImage)
        XCTAssertNotEqual(plainRGBA, baselineRGBA)

        // 3. Re-edit existing text layer: change color to warm gold, enable Stroke -> pixels change vs plain text.
        let textLayerID = try XCTUnwrap(session.textLayers.first?.id)
        session.beginEditingTextLayer(id: textLayerID)
        XCTAssertTrue(session.isEditingExistingText)
        session.updateTextConfiguration {
            $0.content = "岁岁常安"
            $0.font = .kaiti
            $0.red = 0.95
            $0.green = 0.72
            $0.blue = 0.22
            $0.strokeEnabled = true
            $0.strokeWidth = 5
            $0.strokeRed = 0.14
            $0.strokeGreen = 0.13
            $0.strokeBlue = 0.12
            $0.shadowEnabled = false
        }
        session.commitTextTool()
        XCTAssertEqual(session.undoCount, 2)
        let strokedImage = try await renderCurrentImage(of: session)
        let strokedRGBA = try rgbaBytes(of: strokedImage)
        XCTAssertNotEqual(strokedRGBA, plainRGBA)

        // 4. Enable Drop Shadow too -> pixels change further vs stroke-only.
        session.beginEditingTextLayer(id: textLayerID)
        session.updateTextConfiguration {
            $0.shadowEnabled = true
            $0.shadowBlur = 10
            $0.shadowDistance = 6
            $0.shadowOpacity = 0.75
        }
        session.placeActiveText(at: .bottom)
        session.commitTextTool()
        XCTAssertEqual(session.undoCount, 3)
        let fullStyledImage = try await renderCurrentImage(of: session)
        let fullStyledRGBA = try rgbaBytes(of: fullStyledImage)
        XCTAssertNotEqual(fullStyledRGBA, strokedRGBA)

        // 5. Undo & Redo step cleanly between styled states.
        session.undo()
        let afterUndoImage = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterUndoImage), strokedRGBA)
        session.redo()
        let afterRedoImage = try await renderCurrentImage(of: session)
        XCTAssertEqual(try rgbaBytes(of: afterRedoImage), fullStyledRGBA)

        // 6. Save .comp project -> emits memory callback, reopen keeps live editable text + stroke & shadow intact!
        let savedProject = root.appendingPathComponent("blessing-card.comp", isDirectory: true)
        let saved = await session.saveProject(to: savedProject)
        XCTAssertTrue(saved)
        XCTAssertEqual(recorder.events.count, 1)

        let reopenedSession = PhotoEditingSession(
            draftStore: PhotoDraftRecoveryStore(directory: root.appendingPathComponent("DraftsReopen", isDirectory: true))
        )
        let reopened = await reopenedSession.openProject(at: savedProject)
        XCTAssertTrue(reopened)
        XCTAssertEqual(reopenedSession.textLayers.count, 1)
        XCTAssertEqual(reopenedSession.textLayers.first?.content, "岁岁常安")

        let reopenedID = try XCTUnwrap(reopenedSession.textLayers.first?.id)
        reopenedSession.beginEditingTextLayer(id: reopenedID)
        XCTAssertEqual(reopenedSession.textConfiguration.content, "岁岁常安")
        XCTAssertTrue(reopenedSession.textConfiguration.strokeEnabled)
        XCTAssertEqual(reopenedSession.textConfiguration.strokeWidth, 5)
        XCTAssertTrue(reopenedSession.textConfiguration.shadowEnabled)
        XCTAssertEqual(reopenedSession.textConfiguration.shadowBlur, 10)
        reopenedSession.cancelTextTool()

        let reopenedImage = try await renderCurrentImage(of: reopenedSession)
        XCTAssertEqual(try rgbaBytes(of: reopenedImage), fullStyledRGBA)

        // 7. Full-resolution PNG export preserves text + stroke + shadow at exact canvas dimensions.
        let exportedPNG = root.appendingPathComponent("blessing-export.png")
        let exported = await reopenedSession.exportImage(format: .png, quality: 1.0, to: exportedPNG)
        XCTAssertTrue(exported)
        let decodedExport = try decodeImage(at: exportedPNG)
        XCTAssertEqual(decodedExport.width, 400)
        XCTAssertEqual(decodedExport.height, 280)
        XCTAssertEqual(try rgbaBytes(of: decodedExport), fullStyledRGBA)

        // 8. Delete text layer -> undoable and restores baseline image.
        reopenedSession.deleteTextLayer(id: reopenedID)
        XCTAssertTrue(reopenedSession.textLayers.isEmpty)
        let afterDeleteImage = try await renderCurrentImage(of: reopenedSession)
        XCTAssertEqual(try rgbaBytes(of: afterDeleteImage), baselineRGBA)
        reopenedSession.undo()
        XCTAssertEqual(reopenedSession.textLayers.count, 1)

        // Source photo stays strictly read-only.
        XCTAssertEqual(try Data(contentsOf: source), originalBytes)
    }

    // MARK: - Helpers

    @MainActor
    private func renderCurrentImage(of session: PhotoEditingSession) async throws -> CGImage {
        let snapshot = try XCTUnwrap(session.editor.projectSnapshot())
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
