import CoreGraphics
import CryptoKit
import Foundation
import XCTest
@testable import IOSPS

final class CompositorPSDEditableRoundTripTests: XCTestCase {
    @MainActor
    func testTextAndColorLabelRoundTripWith16BitLayerChannels() async throws {
        let editor = EditorSession()
        XCTAssertTrue(editor.createNewProject(width: 96, height: 64,
                                               background: CGColor(red: 0.25, green: 0.52, blue: 0.7, alpha: 1)))
        var document = try XCTUnwrap(editor.document)
        var style = LayerTextStyle()
        style.content = "生日快乐 (2026)\\"
        style.fontSize = 14
        style.alignment = .center
        style.tracking = 0.35
        style.red = 0.75
        let image = try EditorSession.textImage(style)
        let asset = ImportedImage(image: image, thumbnail: image, name: "贺词")
        let transform = LayerTransform(origin: CGPoint(x: 8, y: 6), size: CGSize(width: image.width, height: image.height))
        var layer = ImageLayer(id: UUID(), asset: asset, name: "贺词", isVisible: true, transform: transform,
                               text: LayerText(style: style, image: image))
        let label = Data([0, 2, 0, 0, 0, 0, 0, 0])
        layer.psdMetadata = PSDLayerMetadata(["lclr": label])
        document.layers.append(layer)
        editor.document = document
        let snapshot = try XCTUnwrap(editor.projectSnapshot())
        let raster = try await ImageExporter.shared.render(snapshot, sixteenBit: true)
        let bytes = try PSDWriter.write(snapshot, composite: raster.image, sixteenBit: true)
        let parsed = try PSDReader.read(bytes)
        XCTAssertEqual(parsed.layers.first?.image?.bitsPerComponent, 16)
        let text = try XCTUnwrap(parsed.layers.last?.text?.style)
        XCTAssertEqual(text.content, style.content)
        XCTAssertEqual(text.alignment, style.alignment)
        XCTAssertEqual(text.fontSize, style.fontSize, accuracy: 0.01)
        XCTAssertEqual(text.tracking, style.tracking, accuracy: 0.02)
        XCTAssertEqual(text.red, style.red, accuracy: 0.001)
        XCTAssertEqual(parsed.layers.last?.roundTripMetadata?.colorLabel, label)
        let rebuilt = try PSDDocumentBuilder.makeImport(parsed, assets: PSDDocumentBuilder.assets(from: parsed))
        XCTAssertEqual(rebuilt.layers.last?.liveText?.style.content, style.content)
        XCTAssertEqual(rebuilt.layers.last?.psdMetadata?.colorLabel, label)
        XCTAssertEqual(rebuilt.layers.first?.asset?.deep?.bitsPerComponent, 16)
        print("B2 PSD 16 位文字输出 SHA-256 \(SHA256.hash(data: bytes))")
    }

    @MainActor
    func testNativeAdjustmentBlocksReadBackAsEditableLayers() async throws {
        let editor = EditorSession()
        XCTAssertTrue(editor.createNewProject(width: 64, height: 40, background: CGColor(red: 0.25, green: 0.5, blue: 0.67, alpha: 1)))
        var document = try XCTUnwrap(editor.document)
        var levels = LayerAdjustment(kind: .levels)
        levels.levels.ranges[0].black = 11
        levels.levels.ranges[0].gamma = 1.2
        var curves = LayerAdjustment(kind: .curves)
        curves.curves.channels[0].insert(CurvePoint(x: 128, y: 138), at: 1)
        var hue = LayerAdjustment(kind: .hsv)
        hue.hsvSettings = HueSaturationSettings(hue: 12, saturation: 16, lightness: 3)
        var exposure = LayerAdjustment(kind: .exposure)
        exposure.exposure = ExposureSettings(exposure: 0.75, offset: 0, gamma: 1)
        var balance = LayerAdjustment(kind: .colorBalance)
        balance.colorBalance = ColorBalanceSettings(midCyanRed: 21, highlightYellowBlue: 16)
        var mono = LayerAdjustment(kind: .blackWhite)
        mono.blackWhite.reds = 62
        let adjustments = [levels, curves, hue, exposure, balance, mono, LayerAdjustment(kind: .invert)]
        for effect in adjustments {
            let transform = LayerTransform(origin: .zero, size: document.size)
            let layer = ImageLayer(id: UUID(), asset: nil, name: effect.kind.displayName,
                                   isVisible: true, transform: transform, adjustment: effect)
            document.layers.append(layer)
        }
        editor.document = document
        let snapshot = try XCTUnwrap(editor.projectSnapshot())
        let composite = try await ImageExporter.shared.render(snapshot)
        let bytes = try PSDWriter.write(snapshot, composite: composite.image, sixteenBit: false)
        let parsed = try PSDReader.read(bytes)
        XCTAssertEqual(parsed.layers.compactMap(\.adjustment).count, 7)
        print("B2 PSD 调整层输出 SHA-256 \(SHA256.hash(data: bytes))")
        let editable = parsed.layers.compactMap(\.adjustment)
        guard editable.count == adjustments.count else { return }
        XCTAssertEqual(editable.map(\.kind), adjustments.map(\.kind))
        XCTAssertEqual(editable[0].levels.ranges[0].black, 11)
        XCTAssertEqual(editable[0].levels.ranges[0].gamma, 1.2)
        XCTAssertEqual(editable[1].curves.channels[0][1], CurvePoint(x: 128, y: 138))
        XCTAssertEqual(editable[2].resolvedHSV.adjustments[.master]?.hue, 12)
        XCTAssertEqual(editable[3].exposure, exposure.exposure)
        XCTAssertEqual(editable[4].colorBalance, balance.colorBalance)
        XCTAssertEqual(editable[5].blackWhite.reds, 62)
        let imported = try PSDDocumentBuilder.makeImport(parsed, assets: PSDDocumentBuilder.assets(from: parsed))
        XCTAssertEqual(imported.layers.compactMap(\.adjustment).map(\.kind), adjustments.map(\.kind))
        let reopened = EditorSession()
        try reopened.insertPhotoshop(imported, named: "重新读取")
        let restored = try await ImageExporter.shared.render(XCTUnwrap(reopened.projectSnapshot()))
        let source = try BrushRaster.copy(composite.image)
        let target = try BrushRaster.copy(restored.image)
        let byteCount = source.bytesPerRow * source.height
        let originalPixels = Data(bytes: try XCTUnwrap(source.data), count: byteCount)
        let restoredPixels = Data(bytes: try XCTUnwrap(target.data), count: byteCount)
        let maximumDifference = zip(originalPixels, restoredPixels).map { abs(Int($0.0) - Int($0.1)) }.max() ?? 256
        XCTAssertLessThanOrEqual(maximumDifference, 1)
        let artifact = XCTAttachment(data: bytes, uniformTypeIdentifier: "com.adobe.photoshop-image")
        artifact.name = "batch-b2-editable-adjustment-roundtrip"
        artifact.lifetime = .keepAlways
        add(artifact)
    }
}
