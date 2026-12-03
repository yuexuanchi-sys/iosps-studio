import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import XCTest
@testable import IOSPS

final class CompositorBatchPhotoTests: XCTestCase {
    @MainActor
    func testBatchPublishesIndependentCopiesAndRetriesWithoutReplacingFiles() async throws {
        let folder = try directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        var inputs = [URL]()
        for index in 1...3 {
            let image = try sample(color: Double(index) / 5)
            let data = try await ImageExporter.shared.pngData(ExportRaster(image: image))
            let file = folder.appendingPathComponent("照片 \(index).png")
            try data.write(to: file)
            inputs.append(file)
        }
        let damaged = folder.appendingPathComponent("损坏的照片.png")
        try Data("非法照片内容".utf8).write(to: damaged)
        let all = [inputs[0], damaged, inputs[1], inputs[2]]
        let hashes = try all.map(digest)
        let taken = folder.appendingPathComponent("照片 1-批处理.tiff")
        let occupied = Data("已有文件".utf8)
        try occupied.write(to: taken)

        let queue = BatchPhotoQueue()
        queue.outputFolder = folder
        queue.add(all + [inputs[0]])
        XCTAssertEqual(queue.items.count, 4)
        let options = BatchPhotoOptions(operation: .preset(.warmFilm), size: .init(width: 25, height: 16), format: .tiff)
        let interrupted = Task { @MainActor in
            await queue.run(options) { _ in withUnsafeCurrentTask { $0?.cancel() } }
        }
        await interrupted.value
        XCTAssertTrue(queue.wasCancelled)
        XCTAssertEqual(queue.successCount, 1)
        guard case .exported(let first) = queue.items[0].state else {
            return XCTFail("停止前第一张应已单独写出。")
        }
        XCTAssertEqual(first.lastPathComponent, "照片 1-批处理-2.tiff")
        let firstHash = try digest(first)
        await queue.run(options)
        XCTAssertFalse(queue.wasCancelled)
        XCTAssertEqual(queue.successCount, 3)
        XCTAssertEqual(queue.failureCount, 1)
        XCTAssertTrue(queue.items[1].state.label.contains("无法读取"))
        XCTAssertEqual(try all.map(digest), hashes)
        XCTAssertEqual(try digest(first), firstHash)
        XCTAssertEqual(try Data(contentsOf: taken), occupied)
        for item in queue.items {
            if case .exported(let file) = item.state {
                let result = try XCTUnwrap(CGImageSourceCreateWithURL(file as CFURL, nil))
                XCTAssertEqual(CGImageSourceGetType(result) as String?, "public.tiff")
                let pixels = try XCTUnwrap(CGImageSourceCreateImageAtIndex(result, 0, nil))
                XCTAssertEqual(pixels.width, 25)
                XCTAssertEqual(pixels.height, 16)
            }
        }
        await queue.run(options)
        XCTAssertEqual(queue.successCount, 3)
        XCTAssertEqual(try digest(first), firstHash)
    }

    @MainActor
    func testRepeatingTheLastFilterProducesTheSamePixelsInBatch() async throws {
        let folder = try directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appendingPathComponent("颗粒试样.png")
        let image = try sample(color: 0.4)
        let png = try await ImageExporter.shared.pngData(ExportRaster(image: image))
        try png.write(to: source)
        let input = try await ImageImporter.shared.decode(source)
        let session = EditorSession()
        session.insert(input)
        var settings = FilterSettings()
        settings.amount = 27
        let filter = RecordedPhotoFilter(kind: .addNoise, settings: settings, seed: 0x3e3)
        session.lastFilter = filter.kind
        session.lastFilterSettings = filter.settings
        session.lastFilterSeed = filter.seed
        await session.repeatLastFilter()
        XCTAssertNil(session.brushError)
        let edited = try XCTUnwrap(session.projectSnapshot())
        let expected = try await ImageExporter.shared.pngData(edited)
        XCTAssertNotEqual(try digest(source), SHA256.hash(data: expected))

        let queue = BatchPhotoQueue()
        queue.outputFolder = folder
        queue.add([source])
        await queue.run(BatchPhotoOptions(operation: .repeatEdit(.filter(filter))))
        guard case .exported(let file)? = queue.items.first?.state else {
            return XCTFail(queue.items.first?.state.label ?? "照片未导出。")
        }
        XCTAssertEqual(try Data(contentsOf: file), expected)

        let adjustmentEditor = EditorSession()
        adjustmentEditor.insert(input)
        adjustmentEditor.beginLevels()
        var levels = LevelsSettings()
        levels.ranges[0].gamma = 1.22
        adjustmentEditor.updateLevels(levels, preview: false)
        await adjustmentEditor.commitLevels()
        let recent = try XCTUnwrap(adjustmentEditor.recordedPhotoEdit)
        let adjusted = try await ImageExporter.shared.pngData(XCTUnwrap(adjustmentEditor.projectSnapshot()))
        let adjustments = BatchPhotoQueue()
        adjustments.outputFolder = folder
        adjustments.add([source])
        await adjustments.run(BatchPhotoOptions(operation: .repeatEdit(recent)))
        guard case .exported(let adjustedURL)? = adjustments.items.first?.state else {
            return XCTFail(adjustments.items.first?.state.label ?? "调色结果未导出。")
        }
        XCTAssertEqual(try Data(contentsOf: adjustedURL), adjusted)
        XCTAssertEqual(try Data(contentsOf: source), png)
    }

    func testBrushPresetRoundTripRestoresTipWithoutReplacingColor() throws {
        var settings = BrushSettings()
        settings.red = 0.75
        let builtIn = try XCTUnwrap(BrushTipPreset.supplied.last)
        builtIn.apply(to: &settings)
        XCTAssertEqual(settings.diameter, 1)
        XCTAssertFalse(settings.antialiased)
        let saved = BrushTipPreset(name: "像素勾边", settings: settings)
        let encoded = try JSONEncoder().encode([saved, saved])
        let restored = BrushTipPreset.decode(encoded)
        XCTAssertEqual(restored, [saved])
        var target = BrushSettings()
        target.red = 0.125
        restored.first?.apply(to: &target)
        XCTAssertEqual(target.red, 0.125)
        XCTAssertEqual(target.diameter, 1)
        XCTAssertFalse(target.antialiased)
        XCTAssertTrue(BrushTipPreset.decode(Data("坏数据".utf8)).isEmpty)
    }

    private func digest(_ url: URL) throws -> SHA256.Digest {
        SHA256.hash(data: try Data(contentsOf: url))
    }

    private func sample(color: Double) throws -> CGImage {
        let context = try BrushRaster.context(width: 48, height: 36, mask: false)
        context.setFillColor(CGColor(srgbRed: color, green: 0.45, blue: 0.7, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 48, height: 36))
        context.setFillColor(CGColor(srgbRed: 0.77, green: color, blue: 0.27, alpha: 1))
        context.fill(CGRect(x: 12, y: 8, width: 24, height: 20))
        return try XCTUnwrap(context.makeImage())
    }

    private func directory() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        return folder
    }
}
