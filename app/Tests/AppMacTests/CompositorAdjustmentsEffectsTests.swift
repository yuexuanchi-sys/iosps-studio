import AppKit
import AVFoundation
import ImageIO
import MediaIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class CompositorAdjustmentsEffectsTests: XCTestCase {
    @MainActor
    func testColorAdjustmentsAndLayerRoundTrip() async throws {
        let (session, directory) = try await openFixture()
        defer { try? FileManager.default.removeItem(at: directory) }
        let baseline = try await renderedPixels(session)
        let choices = AdjustmentKind.imageAdjustments.filter { $0 != .basicAdjustments }
        for kind in choices {
            session.addAdjustment(kind)
            let id = try XCTUnwrap(session.activeLayerID)
            if kind.isEditable {
                await session.beginAdjustmentEditing(id)
                if let levels = session.levels {
                    var settings = levels.settings
                    settings.ranges[0].black = 32
                    settings.ranges[0].white = 220
                    session.updateLevels(settings, preview: true)
                    await session.commitLevels()
                } else if let hsv = session.hueSaturation {
                    var settings = hsv.settings
                    settings.saturation = -75
                    session.updateHueSaturation(settings, preview: true)
                    await session.commitHueSaturation()
                } else {
                    var settings = try XCTUnwrap(session.filterEdit).settings
                    switch kind {
                    case .curves: settings.curves.channels[0].insert(CurvePoint(x: 122, y: 172), at: 1)
                    case .exposure: settings.exposure = ExposureSettings(exposure: 0.5, offset: 0.02, gamma: 1.2)
                    case .gradientMap:
                        settings.gradientMap.shadows = AdjustmentColor(red: 0.03, green: 0.25, blue: 0.4)
                        settings.gradientMap.reversed = true
                    case .grain: settings.grain.amount = 50
                    case .blackWhite: settings.blackWhite.reds = 70
                    case .colorBalance:
                        settings.colorBalance.shadowCyanRed = 32
                        settings.colorBalance.midMagentaGreen = -25
                        settings.colorBalance.highlightYellowBlue = 35
                        settings.colorBalance.preserveLuminosity = false
                    case .lutFilter:
                        settings.lutFilter = PhotoLUTFilterSettings(preset: .birthdayCandle, intensity: 0.8)
                    default: XCTFail("No adjustment fixture for \(kind)")
                    }
                    session.updateFilter(settings, preview: true)
                    await session.commitFilter()
                }
            }
            let changed = try await renderedPixels(session)
            XCTAssertNotEqual(changed, baseline, kind.rawValue)
            let snapshot = try XCTUnwrap(session.projectSnapshot())
            let target = directory.appendingPathComponent(kind.controlID + ".comp")
            try await ProjectStore.shared.save(snapshot, to: target)
            let reloaded = try await ProjectStore.shared.load(from: target)
            XCTAssertEqual(reloaded.manifest.layers.last?.adjustment, snapshot.manifest.layers.last?.adjustment)
            let raster = try await ImageExporter.shared.render(reloaded)
            XCTAssertEqual(try pixelBytes(raster.image), changed, kind.rawValue)
            if kind.isEditable { session.undo() }
            session.undo()
            let reverted = try await renderedPixels(session)
            XCTAssertEqual(reverted, baseline, kind.rawValue)
        }
    }

    @MainActor
    func testFilterOutputsSelectionPreviewRepeatAndUndo() async throws {
        let (session, directory) = try await openFixture()
        defer { try? FileManager.default.removeItem(at: directory) }
        let base = try XCTUnwrap(session.activeLayer)
        let source = try XCTUnwrap(base.asset?.image)
        let original = try pixelBytes(source)
        try verifyFilterVariants(source)
        var settings = FilterSettings()
        settings.distortion = 28
        let corrected = try filter(.lensCorrection, source: source, settings: settings)
        XCTAssertNotEqual(try pixelBytes(corrected), original)
        settings.distortion = 0
        settings.lensRedCorrection = 60
        settings.lensBlueCorrection = -45
        let fringes = try filter(.lensCorrection, source: source, settings: settings)
        XCTAssertNotEqual(try pixelBytes(fringes), original)
        XCTAssertEqual(try pixelAlpha(fringes), try pixelAlpha(source))

        settings = FilterSettings()
        settings.scanlines.lineSpacing = 8
        let horizontal = try filter(.scanlines, source: source, settings: settings)
        settings.scanlines.vertical = true
        let vertical = try filter(.scanlines, source: source, settings: settings)
        XCTAssertNotEqual(try pixelBytes(horizontal), try pixelBytes(vertical))
        XCTAssertEqual(vertical.width, source.width)
        XCTAssertEqual(vertical.height, source.height)

        session.applySelection(CGPath(rect: CGRect(x: 16, y: 12, width: 64, height: 48), transform: nil),
                               mode: .replace, name: "Filter Selection")
        let baseline = try await renderedPixels(session)
        let revision = session.history.currentRevision
        session.beginFilter(.gaussianBlur)
        let edit = try XCTUnwrap(session.filterEdit)
        var blur = edit.settings
        blur.radius = 6
        blur.preserveTransparency = true
        session.updateFilter(blur, preview: false)
        XCTAssertFalse(edit.preview)
        XCTAssertNil(edit.preparedPreview)
        session.cancelFilter()
        XCTAssertEqual(session.history.currentRevision, revision)
        session.beginFilter(.gaussianBlur, initialSettings: blur)
        await session.commitFilter()
        XCTAssertEqual(session.lastFilter, .gaussianBlur)
        let blurred = try await renderedPixels(session)
        XCTAssertNotEqual(blurred, baseline)
        session.undo()
        let undone = try await renderedPixels(session)
        XCTAssertEqual(undone, baseline)
        await session.repeatLastFilter()
        let repeated = try await renderedPixels(session)
        XCTAssertEqual(repeated, blurred)
    }

    @MainActor
    func testFilterLayersAndEffectsMaskOrderUndoAndReopen() async throws {
        let (session, directory) = try await openFixture()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try XCTUnwrap(session.activeLayer)
        let baseline = try await renderedPixels(session)
        let revision = session.history.currentRevision
        session.addEffect(.stroke)
        session.changeEffects { $0.stroke?.size = 12 }
        session.finishEffectsEditing(commit: false)
        XCTAssertEqual(session.history.currentRevision, revision)
        XCTAssertNil(session.activeLayer?.effects)
        for kind in LayerEffectKind.allCases {
            let before = session.history.undoCount
            session.addEffect(kind)
            XCTAssertEqual(session.effectsEditing?.kind, kind)
            session.changeEffects { $0.setColor(PaletteColor(red: 0.9, green: 0.5, blue: 0.2), for: kind) }
            session.finishEffectsEditing(commit: true)
            XCTAssertEqual(session.history.undoCount, before + 1)
            XCTAssertTrue(session.activeLayer?.effects?.isEnabled(kind) == true)
            session.undo()
            XCTAssertFalse(session.activeLayer?.effects?.contains(kind) == true)
            session.redo()
            XCTAssertTrue(session.activeLayer?.effects?.contains(kind) == true)
        }
        let styled = try await renderedPixels(session)
        XCTAssertNotEqual(styled, baseline)
        XCTAssertTrue(session.activeLayer?.asset?.image === source.asset?.image)
        session.addAdjustment(.gaussianBlur)
        let adjustmentID = try XCTUnwrap(session.activeLayerID)
        await session.beginAdjustmentEditing(adjustmentID)
        var filterSettings = try XCTUnwrap(session.filterEdit).settings
        filterSettings.radius = 3
        filterSettings.preserveTransparency = true
        session.updateFilter(filterSettings, preview: true)
        await session.commitFilter()
        XCTAssertEqual(session.activeLayer?.adjustment?.gaussianRadius, 3)
        XCTAssertTrue(session.activeLayer?.adjustment?.gaussianPreservesTransparency == true)
        session.addLayerMask(revealing: true)
        let path = directory.appendingPathComponent("Effects.comp", isDirectory: true)
        let before = try XCTUnwrap(session.projectSnapshot())
        try await ProjectStore.shared.save(before, to: path)
        let reopened = try await ProjectStore.shared.load(from: path)
        XCTAssertEqual(reopened.manifest.layers.map(\.id), before.manifest.layers.map(\.id))
        XCTAssertEqual(reopened.manifest.layers.map(\.adjustment), before.manifest.layers.map(\.adjustment))
        XCTAssertEqual(reopened.manifest.layers.map(\.effects), before.manifest.layers.map(\.effects))
        XCTAssertNotNil(reopened.masks[adjustmentID])
        let expected = try await ImageExporter.shared.render(before)
        let actual = try await ImageExporter.shared.render(reopened)
        XCTAssertEqual(try pixelBytes(expected.image), try pixelBytes(actual.image))
    }

    @MainActor
    func testQuickAdjustmentsKeepLegacySRGBPixelsAndParameters() async throws {
        let (session, directory) = try await openFixture()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try XCTUnwrap(session.activeLayer)
        let baseline = try await renderedPixels(session)
        let revision = session.history.currentRevision

        let image = try XCTUnwrap(source.asset?.image)
        let dimensions: [(String, PhotoBasicAdjustments)] = [
            ("brightness", .init(brightness: 20)), ("contrast", .init(contrast: 30)),
            ("saturation", .init(saturation: -50)), ("exposure", .init(exposure: 0.5)),
            ("temperature", .init(temperature: 40)), ("highlights", .init(highlights: -40)),
            ("shadows", .init(shadows: 40)), ("sharpen", .init(sharpen: 60)), ("vignette", .init(vignette: 55)),
        ]
        for (name, settings) in dimensions {
            let rendered = try settings.applyLayer(to: image, region: nil, scale: 1, document: nil)
            XCTAssertNotEqual(try pixelBytes(rendered), try pixelBytes(image), name)
            XCTAssertEqual(try pixelAlpha(rendered), try pixelAlpha(image), name)
        }
        let tone = PhotoBasicAdjustments(highlights: -35, shadows: 35)
        let currentTone = try tone.applyLayer(to: image, region: nil, scale: 1, document: nil)
        let legacyTone = try tone.apply(to: image)
        let currentBytes = try pixelBytes(currentTone)
        let legacyBytes = try pixelBytes(legacyTone)
        let ramp = (0..<256).map { x in Int(currentBytes[(70 * 256 + x) * 4]) }
        XCTAssertTrue(zip(ramp, ramp.dropFirst()).allSatisfy { $0 <= $1 })
        XCTAssertEqual(ramp.first, 0)
        XCTAssertEqual(ramp.last, 255)
        XCTAssertGreaterThan(ramp[55], 55)
        XCTAssertLessThan(ramp[200], 200)
        let largestToneDifference = (0..<256).map { x in
            abs(ramp[x] - Int(legacyBytes[(70 * 256 + x) * 4]))
        }.max() ?? 0
        XCTAssertLessThanOrEqual(largestToneDifference, 3)

        session.beginBasicAdjustmentLayer()
        let firstEdit = try XCTUnwrap(session.filterEdit)
        XCTAssertTrue(firstEdit.settings.basicAdjustments.isIdentity)
        let unchanged = try await renderedPixels(session)
        XCTAssertEqual(unchanged, baseline)
        await session.commitFilter()
        XCTAssertEqual(session.history.currentRevision, revision)
        XCTAssertEqual(session.activeLayerID, source.id)

        session.beginBasicAdjustmentLayer()
        var settings = try XCTUnwrap(session.filterEdit).settings
        for preset in BasicAdjustmentPreset.allCases {
            settings.basicAdjustments = preset.adjustments
            session.updateFilter(settings, preview: true)
            let actual = try await renderedPixels(session)
            if preset == .original { XCTAssertEqual(actual, baseline) }
            else { XCTAssertNotEqual(actual, baseline, "Expected visible changes for \(preset)") }
        }
        session.updateFilter(settings, preview: false)
        let original = try await renderedPixels(session)
        XCTAssertEqual(original, baseline)
        session.updateFilter(settings, preview: true)
        let adjusted = try await renderedPixels(session)
        await session.commitFilter()
        let id = try XCTUnwrap(session.activeLayerID)
        XCTAssertEqual(session.activeLayer?.adjustment?.basicAdjustments, settings.basicAdjustments)
        XCTAssertTrue(session.document?.layers.first(where: { $0.id == source.id })?.asset?.image === source.asset?.image)
        session.undo()
        let undone = try await renderedPixels(session)
        XCTAssertEqual(undone, baseline)
        session.redo()
        let redone = try await renderedPixels(session)
        XCTAssertEqual(redone, adjusted)
        XCTAssertEqual(session.activeLayerID, id)

        session.adjustmentEditingID = id
        await session.beginAdjustmentEditing(id)
        XCTAssertEqual(session.filterEdit?.settings.basicAdjustments, settings.basicAdjustments)
        settings.basicAdjustments = .init()
        session.updateFilter(settings, preview: true)
        let reset = try await renderedPixels(session)
        XCTAssertEqual(reset, baseline)
        session.cancelFilter()
        let cancelled = try await renderedPixels(session)
        XCTAssertEqual(cancelled, adjusted)
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let project = directory.appendingPathComponent("Basic.comp", isDirectory: true)
        try await ProjectStore.shared.save(snapshot, to: project)
        let reopened = try await ProjectStore.shared.load(from: project)
        XCTAssertEqual(reopened.manifest.layers.last?.adjustment?.basicAdjustments, snapshot.manifest.layers.last?.adjustment?.basicAdjustments)
        let beforeSave = try await ImageExporter.shared.render(snapshot)
        let afterOpen = try await ImageExporter.shared.render(reopened)
        XCTAssertEqual(try pixelBytes(beforeSave.image), try pixelBytes(afterOpen.image))
        attach(data: try Data(contentsOf: project.appendingPathComponent("manifest.json")), type: .json, name: "compositor-basic-adjustments-manifest")
        attach(data: try await ImageExporter.shared.pngData(beforeSave), type: .png, name: "compositor-basic-adjustments-before-save")
        attach(data: try await ImageExporter.shared.pngData(afterOpen), type: .png, name: "compositor-basic-adjustments-reopened")
    }

    @MainActor
    func testEditedPhotoLookPersistsInMovieOutput() async throws {
        let (editor, directory) = try await openFixture()
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = try XCTUnwrap(editor.activeLayer?.asset?.image)
        let cool = try PhotoLUTFilterSettings(preset: .nordicCool, intensity: 1).apply(to: source)
        let warm = try PhotoLUTFilterSettings(preset: .birthdayCandle, intensity: 1).apply(to: source)
        let coolURL = directory.appendingPathComponent("cool.png")
        let warmURL = directory.appendingPathComponent("warm.png")
        try write(warm, to: warmURL)
        try write(cool, to: coolURL)

        let session = PhotoMovieSession(library: MediaLibrary(directory: directory.appendingPathComponent("Media")),
                                       previewDirectory: directory.appendingPathComponent("Preview"))
        let imported = try XCTUnwrap(session.importPhotos([warmURL, coolURL]))
        await imported.value
        session.selectTemplate(id: "sunny-journey")
        let preview = try XCTUnwrap(session.preview())
        await preview.value
        session.pausePreview()
        let previewURL = try XCTUnwrap(session.previewURL)
        let exportedURL = directory.appendingPathComponent("looks.mp4")
        let export = try XCTUnwrap(session.export(at: exportedURL))
        await export.value
        XCTAssertEqual(session.lastExportURL, exportedURL)

        let previewFrame = try await movieFrame(previewURL, at: .zero)
        let warmFrame = try await movieFrame(exportedURL, at: .zero)
        let duration = try await AVURLAsset(url: exportedURL).load(.duration)
        let coolFrame = try await movieFrame(exportedURL, at: duration - CMTime(value: 2, timescale: 30))
        XCTAssertEqual(warmFrame.width, 1920)
        XCTAssertEqual(warmFrame.height, 1080)
        let warmCenter = try sample(warmFrame, x: 960, y: 620)
        let coolCenter = try sample(coolFrame, x: 960, y: 620)
        let previewCenter = try sample(previewFrame, x: 960, y: 620)
        XCTAssertGreaterThan(Int(warmCenter[0]) - Int(warmCenter[2]), 12)
        XCTAssertGreaterThan(Int(coolCenter[2]) - Int(coolCenter[0]), 12)
        for channel in 0..<3 {
            XCTAssertEqual(Double(previewCenter[channel]), Double(warmCenter[channel]), accuracy: 5)
        }
        attach(data: try Data(contentsOf: exportedURL), type: .mpeg4Movie, name: "compositor-adjusted-movie")
        attach(data: try Data(contentsOf: warmURL), type: .png, name: "compositor-adjusted-movie-warm-input")
        attach(data: try Data(contentsOf: coolURL), type: .png, name: "compositor-adjusted-movie-cool-input")
    }

    @MainActor
    private func openFixture() async throws -> (EditorSession, URL) {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("Color Ramp.png")
        let color = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(data: nil, width: 256, height: 96, bitsPerComponent: 8, bytesPerRow: 0,
            space: color, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        for x in 0..<256 {
            let gray = CGFloat(x) / 255
            context.setFillColor(CGColor(srgbRed: gray, green: gray, blue: gray, alpha: 1))
            context.fill(CGRect(x: x, y: 0, width: 1, height: 64))
        }
        context.setFillColor(CGColor(srgbRed: 0.72, green: 0.36, blue: 0.2, alpha: 0.65))
        context.fill(CGRect(x: 32, y: 64, width: 176, height: 24))
        let image = try XCTUnwrap(context.makeImage())
        try write(image, to: url)
        let editor = EditorSession()
        await editor.importImages([url])
        XCTAssertNotNil(editor.document)
        return (editor, directory)
    }

    @MainActor
    private func renderedPixels(_ session: EditorSession) async throws -> Data {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let image = try await ImageExporter.shared.render(snapshot).image
        return try pixelBytes(image)
    }

    private func filter(_ kind: FilterKind, source image: CGImage, settings: FilterSettings) throws -> CGImage {
        try PixelFilter.run(FilterJob(kind: kind, image: image, settings: settings, scale: 1,
                                     selection: nil, mapping: .identity, seed: 726))
    }

    private func verifyFilterVariants(_ image: CGImage) throws {
        let baseline = try pixelBytes(image)
        func pixels(_ kind: FilterKind, _ settings: FilterSettings) throws -> Data {
            try pixelBytes(filter(kind, source: image, settings: settings))
        }
        var settings = FilterSettings()
        settings.radius = 5
        let soft = try filter(.gaussianBlur, source: image, settings: settings)
        XCTAssertNotEqual(try pixelAlpha(soft), try pixelAlpha(image))
        settings.preserveTransparency = true
        let protected = try filter(.gaussianBlur, source: image, settings: settings)
        XCTAssertEqual(try pixelAlpha(protected), try pixelAlpha(image))
        XCTAssertNotEqual(try pixelBytes(protected), baseline)

        settings.distance = 25
        let horizontal = try pixels(.motionBlur, settings)
        settings.angle = 90
        XCTAssertNotEqual(try pixels(.motionBlur, settings), horizontal)
        settings.progressiveStart = CGPoint(x: 40, y: 22)
        settings.progressiveEnd = CGPoint(x: 123, y: 60)
        let linear = try pixels(.progressiveBlur, settings)
        settings.progressiveRadial = true
        let radial = try pixels(.progressiveBlur, settings)
        XCTAssertNotEqual(radial, linear)
        settings.progressiveInverted = true
        XCTAssertNotEqual(try pixels(.progressiveBlur, settings), radial)

        settings.sharpenAmount = 220
        XCTAssertNotEqual(try pixels(.sharpen, settings), baseline)
        settings.tonalAmount = 90
        let tonal = try pixels(.tonalContrast, settings)
        settings.tonalRadius = 5
        XCTAssertNotEqual(try pixels(.tonalContrast, settings), tonal)
        XCTAssertNotEqual(tonal, baseline)
        settings.vignetteAmount = 85
        let darkCorners = try pixels(.vignette, settings)
        XCTAssertNotEqual(darkCorners, baseline)
        settings.vignetteFeather = 10
        XCTAssertNotEqual(try pixels(.vignette, settings), darkCorners)
        settings.bloomAmount = 80
        settings.bloomThreshold = 35
        let bloom = try pixels(.bloomGlow, settings)
        settings.bloomThreshold = 85
        XCTAssertNotEqual(try pixels(.bloomGlow, settings), bloom)

        settings.amount = 18
        var noise = Set<Data>()
        for monochrome in [false, true] {
            for gaussian in [false, true] {
                settings.monochromatic = monochrome
                settings.gaussian = gaussian
                let result = try filter(.addNoise, source: image, settings: settings)
                let rendered = try pixelBytes(result)
                noise.insert(rendered)
                XCTAssertEqual(rendered, try pixels(.addNoise, settings))
                let reduced = try filter(.reduceNoise, source: result, settings: settings)
                XCTAssertNotEqual(try pixelBytes(reduced), rendered)
                XCTAssertEqual(try pixelAlpha(reduced), try pixelAlpha(result))
            }
        }
        XCTAssertEqual(noise.count, 4)

        var dithered = Set<Data>()
        for mode in DitherStyle.allCases {
            settings.dither.style = mode
            let rendered = try pixels(.dither, settings)
            XCTAssertNotEqual(rendered, baseline, mode.rawValue)
            dithered.insert(rendered)
        }
        XCTAssertEqual(dithered.count, DitherStyle.allCases.count)
        settings.rgbSplitDistance = 12
        let split = try pixels(.rgbSplit, settings)
        settings.rgbSplitRadial = true
        settings.rgbSplitCenter = CGPoint(x: 107, y: 40)
        settings.rgbSplitReach = 80
        XCTAssertNotEqual(try pixels(.rgbSplit, settings), split)

        settings.lens.threshold = 65
        var optics = Set<Data>()
        for effect in LensEffect.allCases {
            settings.lens.effect = effect
            let rendered = try pixels(.lensEffects, settings)
            XCTAssertNotEqual(rendered, baseline, effect.rawValue)
            optics.insert(rendered)
        }
        XCTAssertEqual(optics.count, LensEffect.allCases.count)
        var bokeh = Set<Data>()
        settings.lens.effect = .bokeh
        settings.lens.bokehRadius = 4
        for shape in BokehShape.allCases {
            settings.lens.bokehShape = shape
            bokeh.insert(try pixels(.lensEffects, settings))
        }
        XCTAssertEqual(bokeh.count, BokehShape.allCases.count)
        let singleLight = try pixels(.rimLight, settings)
        XCTAssertNotEqual(singleLight, baseline)
        settings.rimLight.lights.append(settings.rimLight.nextLight)
        settings.rimLight.lights.append(settings.rimLight.nextLight)
        settings.rimLight.lights[2].angle = 70
        XCTAssertNotEqual(try pixels(.rimLight, settings), singleLight)
    }

    private func pixelAlpha(_ image: CGImage) throws -> [UInt8] {
        let bytes = try pixelBytes(image)
        return stride(from: 3, to: bytes.count, by: 4).map { bytes[$0] }
    }

    private func pixelBytes(_ image: CGImage) throws -> Data {
        let context = try PixelAdjust.bitmap(width: image.width, height: image.height, mask: false)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return Data(bytes: try XCTUnwrap(context.data), count: context.bytesPerRow * context.height)
    }

    private func write(_ image: CGImage, to url: URL) throws {
        let output = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(output))
    }

    private func sample(_ image: CGImage, x: Int, y: Int) throws -> [UInt8] {
        let crop = try XCTUnwrap(image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
        return Array(try pixelBytes(crop))
    }

    @MainActor
    private func movieFrame(_ url: URL, at time: CMTime) async throws -> CGImage {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        return try await generator.image(at: time).image
    }

    private func attach(data: Data, type: UTType, name: String) {
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: type.identifier)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
