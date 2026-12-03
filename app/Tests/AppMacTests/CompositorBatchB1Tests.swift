import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class CompositorBatchB1Tests: XCTestCase {
    func testLocalCameraRawGradeChangesEachColorSectionAndKeepsAlpha() throws {
        let source = try testImage()
        let baseline = try pixels(source)
        XCTAssertEqual(try pixels(CameraRawSettings().apply(source)), baseline)
        let adjustments: [(String, (inout CameraRawSettings) -> Void)] = [
            ("曝光", { $0.exposure = 0.7 }),
            ("对比度", { $0.contrast = 65 }),
            ("高光", { $0.highlights = -65 }),
            ("阴影", { $0.shadows = 65 }),
            ("白色", { $0.whites = 50 }),
            ("黑色", { $0.blacks = -50 }),
            ("色温", { $0.temperature = 60 }),
            ("色调", { $0.tint = 60 }),
            ("自然饱和度", { $0.vibrance = 70 }),
            ("饱和度", { $0.saturation = -70 }),
            ("曲线", { $0.curve.darks = 70 }),
            ("混色器", { $0.mixer.saturation[0] = -80 }),
            ("色彩分级", { $0.grading.global = CameraRawGradeWheel(hue: 180, saturation: 70) }),
            ("细节", { $0.detail.sharpenAmount = 100 }),
            ("光学", { $0.optics.vignetteAmount = 100 }),
            ("几何", { $0.geometry.rotate = 12 }),
            ("校准", { $0.calibration.redHue = 80 }),
        ]
        for (name, adjust) in adjustments {
            var settings = CameraRawSettings()
            adjust(&settings)
            let graded = try settings.apply(source)
            let result = try pixels(graded)
            XCTAssertNotEqual(result, baseline, name)
            XCTAssertEqual(graded.width, source.width, name)
            XCTAssertEqual(graded.height, source.height, name)
            if !settings.adjustsGeometry {
                for offset in stride(from: 3, to: baseline.count, by: 4) {
                    XCTAssertEqual(result[offset], baseline[offset], name)
                }
            }
        }
        let balance = try XCTUnwrap(CameraRawSettings.neutralize(straightRed: 0.63, green: 0.50, blue: 0.42))
        XCTAssertLessThan(balance.temperature, 0)
    }

    @MainActor
    func testRawDNGDevelopsWithOrientationAndEditableGradeSurvivesReopen() async throws {
        XCTAssertNil(Bundle.main.url(forResource: "CameraRawTables", withExtension: "bin"))
        XCTAssertNil(Bundle.main.url(forResource: "CameraRawShadows", withExtension: "bin"))
        XCTAssertNil(Bundle.main.url(forResource: "DepthMini", withExtension: "mlmodelc"))
        let url = try fixture("synthetic", "dng")
        let original = try Data(contentsOf: url)
        XCTAssertTrue(RawImporter.matches(url))
        let asShot = try XCTUnwrap(RawImporter.asShot(url))
        let natural = try RawImporter.develop(url, settings: asShot, sixteenBit: true)
        let lifted = RawScenePreset.lowLight.develop(from: asShot)
        let bright = try RawImporter.develop(url, settings: lifted, sixteenBit: true)
        XCTAssertEqual(natural.width, 320)
        XCTAssertEqual(natural.height, 384)
        XCTAssertEqual(natural.bitsPerComponent, 16)
        XCTAssertNotEqual(try pixels(bright), try pixels(natural))
        XCTAssertTrue(RawScenePreset.camera.develop(from: lifted).isAsShot)

        let editor = EditorSession()
        editor.confirmRawDevelop = { _, settings in RawScenePreset.landscape.develop(from: settings) }
        await editor.importImages([url])
        let before = try XCTUnwrap(editor.activeLayer?.asset?.deep)
        XCTAssertEqual(before.bitsPerComponent, 16)
        let id = try XCTUnwrap(editor.activeLayerID)
        editor.beginFilter(.cameraRaw)
        var options = try XCTUnwrap(editor.filterEdit).settings
        options.cameraRaw = RawScenePreset.portrait.grade
        editor.updateFilter(options, preview: true)
        await editor.commitFilter()
        let savedState = try XCTUnwrap(editor.activeLayer?.editableFilter?.settings)
        XCTAssertEqual(savedState.parameters, .cameraRaw(options.cameraRaw))
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let projectURL = directory.appendingPathComponent("显影.comp")
        let snapshot = try XCTUnwrap(editor.projectSnapshot())
        try await ProjectStore.shared.save(snapshot, to: projectURL)
        let saved = try await ProjectStore.shared.load(from: projectURL)
        XCTAssertEqual(saved.manifest.layers.first?.editableFilter, savedState)
        XCTAssertEqual(saved.filterSources[id]?.deep?.bitsPerComponent, 16)
        let reopened = EditorSession()
        reopened.installProject(saved, from: projectURL)
        let beforeCancel = try pixels(XCTUnwrap(reopened.activeLayer?.asset?.image))
        reopened.beginFilter(.cameraRaw)
        XCTAssertEqual(reopened.filterEdit?.settings.cameraRaw, options.cameraRaw)
        reopened.resetCameraRaw(.light)
        XCTAssertEqual(reopened.filterEdit?.settings.cameraRaw.exposure, 0)
        XCTAssertEqual(reopened.filterEdit?.settings.cameraRaw.temperature, options.cameraRaw.temperature)
        reopened.cancelFilter()
        XCTAssertEqual(try pixels(XCTUnwrap(reopened.activeLayer?.asset?.image)), beforeCancel)
        XCTAssertEqual(try Data(contentsOf: url), original)

        let cancelled = EditorSession()
        cancelled.confirmRawDevelop = { _, _ in nil }
        await cancelled.importImages([url])
        XCTAssertNil(cancelled.document)
        let corrupt = directory.appendingPathComponent("损坏.dng")
        try Data("坏文件".utf8).write(to: corrupt)
        await cancelled.importImages([corrupt])
        XCTAssertNotNil(cancelled.importError?.range(of: "无法"))
        XCTAssertNil(cancelled.document)
    }

    @MainActor
    func testVolumetricDepthAndLightPositionsSurviveReopen() async throws {
        let width = 64, height = 48
        let subject = (0..<(width * height)).map { i -> Float in
            (22...42).contains(i % width) && (9...34).contains(i / width) ? 1 : 0
        }
        let guide = subject.map { $0 > 0.5 ? Float(0.24) : Float(0.73) }
        let depth = DepthModel.estimate(luminance: guide, foreground: subject, width: width, height: height)
        XCTAssertGreaterThan(depth.values[22 * width + 32], depth.values[22 * width + 12] + 0.4)
        XCTAssertGreaterThan(depth.values[22 * width + 32], depth.values[10 * width + 23])
        XCTAssertTrue(depth.values.allSatisfy { $0.isFinite && (0...1).contains($0) })
        let source = try testImage()
        let editor = EditorSession()
        editor.insert(ImportedImage(image: source, thumbnail: source, name: "离线光效"), centeredAt: nil)
        let before = try pixels(source)
        let light = CGPoint(x: 18, y: 14)
        editor.beginFilter(.volumetricLight)
        var options = try XCTUnwrap(editor.filterEdit).settings
        options.volumetric = VolumetricLightPreset.backlit.settings(center: light)
        editor.updateFilter(options, preview: true)
        editor.moveVolumetricLight(to: CGPoint(x: 39, y: 20))
        let moved = try XCTUnwrap(editor.filterEdit).settings.volumetric
        XCTAssertNotEqual(moved.center, options.volumetric.center)
        await editor.commitFilter()
        let rendered = try pixels(XCTUnwrap(editor.activeLayer?.asset?.image))
        XCTAssertNotEqual(rendered, before)
        let output = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: output) }
        let url = output.appendingPathComponent("光线.comp")
        try await ProjectStore.shared.save(XCTUnwrap(editor.projectSnapshot()), to: url)
        let stored = try await ProjectStore.shared.load(from: url)
        editor.installProject(stored, from: url)
        editor.beginFilter(.volumetricLight)
        XCTAssertEqual(editor.filterEdit?.settings.volumetric, moved)
        editor.cancelFilter()
        let flattened = try await ImageExporter.shared.render(stored)
        XCTAssertEqual(flattened.image.width, width)
        XCTAssertEqual(flattened.image.height, height)
        XCTAssertEqual(try pixels(flattened.image), rendered)
    }

    @MainActor
    func testPhotoshopLayerImportReportCancelAndExportRoundTrip() async throws {
        let editor = EditorSession()
        let psd = try fixture("layers", "psd")
        let psb = try fixture("layers", "psb")
        for input in [psd, psb] {
            let parsed = try PSDReader.read(from: input)
            XCTAssertEqual(parsed.layers.count, 5)
            XCTAssertEqual(parsed.layers.last?.text?.style.content, "生日快乐")
            XCTAssertTrue(parsed.layers.contains { $0.isGroup })
            let layer = try XCTUnwrap(parsed.layers.first { $0.blendMode == .multiply })
            XCTAssertNotNil(layer.parentID)
            XCTAssertNotNil(layer.mask)
        }
        var report = [PSDConversion]()
        editor.confirmConversions = { items in report = items; return false }
        await editor.importImages([psd])
        XCTAssertNil(editor.document)
        XCTAssertTrue(report.contains { $0.message.contains("普通模式") })
        editor.confirmConversions = { _ in true }
        await editor.importImages([psb])
        let snapshot = try XCTUnwrap(editor.projectSnapshot())
        XCTAssertEqual(snapshot.manifest.layers.count, 5)
        XCTAssertEqual(snapshot.manifest.layers.last?.text?.content, "生日快乐")
        let notes = PSDWriter.summary(PSDWriter.notes(for: snapshot))
        XCTAssertFalse(notes?.contains("无法继续改字") == true)
        let boardFile = try fixture("artboards", "psd")
        let boardContents = try PSDReader.read(from: boardFile)
        let boards = try XCTUnwrap(boardContents.artboards())
        XCTAssertEqual(boards.map(\.name), ["第一张", "第二张"])
        XCTAssertTrue(boards.allSatisfy { $0.document.width == 32 && $0.document.layers.first?.bounds.minX == 0 })
        let output = try await ImageExporter.shared.psdData(snapshot)
        let parsed = try PSDReader.read(output.data)
        XCTAssertTrue(parsed.layers.contains { $0.isGroup })
        XCTAssertTrue(parsed.layers.contains { $0.blendMode == .multiply && $0.mask != nil })
        XCTAssertEqual(parsed.layers.last?.text?.style.content, "生日快乐")
        XCTAssertEqual(output.preview.width, 64)
        XCTAssertThrowsError(try PSDReader.read(Data("8BPS".utf8)))
        var wrong = try Data(contentsOf: psd)
        wrong[23] = 32
        XCTAssertThrowsError(try PSDReader.read(wrong)) { error in
            XCTAssertEqual(error as? PSDError, .unsupportedDepth)
            XCTAssertTrue(error.localizedDescription.contains("8 位"))
        }
    }

    @MainActor
    func testAnimatedGIFEditingAndAtomicExport() async throws {
        let editor = EditorSession()
        let input = try fixture("motion", "gif")
        await editor.importImages([input])
        let id = try XCTUnwrap(editor.activeLayerID)
        let original = try XCTUnwrap(editor.activeLayer?.gifAnimation)
        XCTAssertEqual(original.frames.count, 2)
        XCTAssertEqual(original.frames[0].duration, 0.08, accuracy: 0.002)
        XCTAssertEqual(original.frames[1].duration, 0.24, accuracy: 0.002)
        editor.moveGIFFrame(at: original.frameReferences[0].index, by: 1, for: id)
        let ordering = try XCTUnwrap(editor.activeLayer?.gifAnimation?.frameReferences)
        XCTAssertEqual(ordering.map(\.index), original.frameReferences.reversed().map(\.index))
        var timing = original.timing
        timing.frameDelays[ordering[0].index] = 0.15
        editor.setGIFFrameTiming(timing, for: id)
        let snapshot = try XCTUnwrap(editor.projectSnapshot())
        let exported = try await GIFExporter.shared.encode(snapshot, width: 16, height: 16, options: GIFExportOptions())
        XCTAssertEqual(exported.durations.count, 2)
        XCTAssertEqual(exported.durations[0], 0.15, accuracy: 0.01)

        for index in 0..<24 {
            timing.frameDelays[ordering[0].index] = Double(index + 18) / 100
            editor.setGIFFrameTiming(timing, for: id)
        }
        for _ in 0..<24 { editor.undo() }
        XCTAssertEqual(editor.activeLayer?.gifAnimation?.timing.frameDelays[ordering[0].index], 0.15)
        for _ in 0..<24 { editor.redo() }
        XCTAssertEqual(editor.activeLayer?.gifAnimation?.timing.frameDelays[ordering[0].index], 0.41)
        let output = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: output) }
        let url = output.appendingPathComponent("动图.gif")
        try await ImageExporter.shared.writeNew(exported.data, to: url)
        let decoded = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        XCTAssertEqual(CGImageSourceGetCount(decoded), 2)
        do {
            try await ImageExporter.shared.writeNew(Data("冲突".utf8), to: url)
            XCTFail("A conflicting destination must keep its existing contents")
        } catch {
            XCTAssertEqual(try Data(contentsOf: url), exported.data)
        }
        let cancellationTarget = output.appendingPathComponent("cancel.gif")
        let cancelled = Task { try await ImageExporter.shared.writeNew(exported.data, to: cancellationTarget) }
        cancelled.cancel()
        do {
            try await cancelled.value
            XCTFail("A cancelled export published a GIF")
        } catch is CancellationError {
            XCTAssertFalse(FileManager.default.fileExists(atPath: cancellationTarget.path))
        }
        let readOnly = output.appendingPathComponent("read-only", isDirectory: true)
        try FileManager.default.createDirectory(at: readOnly, withIntermediateDirectories: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: readOnly.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: readOnly.path) }
        let blocked = readOnly.appendingPathComponent("blocked.gif")
        do {
            try await ImageExporter.shared.writeNew(exported.data, to: blocked)
            XCTFail("Read-only export unexpectedly succeeded")
        } catch {
            XCTAssertFalse(FileManager.default.fileExists(atPath: blocked.path))
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: readOnly.path), [])
        XCTAssertEqual(try Data(contentsOf: url), exported.data)
    }

    @MainActor
    func testStaticImportsOrientationTransparencyProfilesAndPrintPageOrder() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try testImage(width: 160, height: 128)
        for (ext, type, orientation) in [("png", UTType.png, 1), ("jpeg", .jpeg, 6), ("tiff", .tiff, 1), ("heic", .heic, 6)] {
            let url = directory.appendingPathComponent("sample." + ext)
            let target = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(target, source, [kCGImagePropertyOrientation: orientation] as CFDictionary)
            XCTAssertTrue(CGImageDestinationFinalize(target), ext)
            let input = try await ImageImporter.shared.decode(url)
            XCTAssertEqual(input.image.width, orientation == 6 ? source.height : source.width, ext)
            XCTAssertEqual(input.image.height, orientation == 6 ? source.width : source.height, ext)
            XCTAssertEqual(input.image.colorSpace?.name, CGColorSpace.sRGB, ext)
            if type == .png || type == .tiff {
                let alpha = try pixels(input.image)[3]
                XCTAssertTrue((127...128).contains(alpha), ext)
            }
        }
        let webp = try await ImageImporter.shared.decode(fixture("sample", "webp"))
        XCTAssertEqual(webp.image.width, 8)
        XCTAssertEqual(webp.image.height, 4)
        let svg = directory.appendingPathComponent("shape.svg")
        try Data(##"<svg xmlns="http://www.w3.org/2000/svg" width="16" height="12"><rect width="8" height="12" fill="#e34f73"/></svg>"##.utf8).write(to: svg)
        let shape = try await ImageImporter.shared.decodeSVG(svg, fitting: nil)
        XCTAssertEqual(shape.image.width, 16)
        XCTAssertEqual(shape.image.height, 12)
        XCTAssertTrue(try pixels(shape.image).contains(0))
        let image = ExportRaster(image: source, resolution: 300)
        let published = try await ImageExporter.shared.pngData(image)
        let png = try XCTUnwrap(CGImageSourceCreateWithData(published as CFData, nil))
        let pngImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(png, 0, nil))
        XCTAssertEqual(try pixels(pngImage), try pixels(source))
        XCTAssertNotNil(pngImage.colorSpace?.copyICCData())
        let jpeg = try await ImageExporter.shared.jpeg(image, options: JPEGOptions(quality: 0.72))
        let embeddedProfile = Data("ICC_PROFILE\0".utf8)
        XCTAssertNotNil(jpeg.data.range(of: embeddedProfile))
        let jpg = try XCTUnwrap(CGImageSourceCreateWithData(jpeg.data as CFData, nil))
        let jpgImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(jpg, 0, nil))
        XCTAssertEqual(jpgImage.width, source.width)
        XCTAssertEqual(jpgImage.height, source.height)
        let jpgProperties = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(jpg, 0, nil) as? [CFString: Any])
        XCTAssertEqual(jpgProperties[kCGImagePropertyDPIWidth] as? Double, 300)
        XCTAssertEqual(jpgProperties[kCGImagePropertyDPIHeight] as? Double, 300)

        let pagesFile = directory.appendingPathComponent("two-pages.pdf")
        var mediaBox = CGRect(x: 0, y: 0, width: 24, height: 18)
        let pdf = try XCTUnwrap(CGContext(pagesFile as CFURL, mediaBox: &mediaBox, nil))
        for red in [0.2, 0.8] {
            pdf.beginPDFPage(nil)
            pdf.setFillColor(red: red, green: 0.3, blue: 0.1, alpha: 1)
            pdf.fill(mediaBox.insetBy(dx: 2, dy: 2))
            pdf.endPDFPage()
        }
        pdf.closePDF()
        let editor = EditorSession()
        await editor.importImages([pagesFile])
        let snapshot = try XCTUnwrap(editor.projectSnapshot())
        XCTAssertEqual(snapshot.manifest.layers.map(\.name), ["第 2 页", "第 1 页"])
        XCTAssertEqual(snapshot.manifest.resolution, 300)
        let merged = try await ImageExporter.shared.render(snapshot)
        let copied = try XCTUnwrap(editor.renderMergedPixels())
        XCTAssertEqual(copied.image.width, merged.image.width)
        XCTAssertEqual(try pixels(copied.image), try pixels(merged.image))
        let printData = try await ImageExporter.shared.pdfData(snapshot)
        let provider = try XCTUnwrap(CGDataProvider(data: printData as CFData))
        let document = try XCTUnwrap(CGPDFDocument(provider))
        let page = try XCTUnwrap(document.page(at: 1))
        XCTAssertEqual(page.getBoxRect(.mediaBox).width, 24, accuracy: 0.25)
        XCTAssertEqual(page.getBoxRect(.mediaBox).height, 18, accuracy: 0.25)
    }

    private func fixture(_ name: String, _ ext: String) throws -> URL {
        try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: ext, subdirectory: "CompositorBatchB1Fixtures"))
    }

    private func temporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func testImage(width: Int = 64, height: Int = 48) throws -> CGImage {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                              bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        for y in 0..<height {
            for x in 0..<width {
                let level = CGFloat(x + y) / CGFloat(width + height)
                context.setFillColor(red: min(1, level + 0.15), green: level * 0.85,
                                     blue: level * 0.85, alpha: x > 3 ? 1 : 0.5)
                context.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        return try XCTUnwrap(context.makeImage())
    }

    private func pixels(_ image: CGImage) throws -> [UInt8] {
        let context = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                                              bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return Array(UnsafeBufferPointer(start: bytes, count: context.bytesPerRow * image.height))
    }
}
