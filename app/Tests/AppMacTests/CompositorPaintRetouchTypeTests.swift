import AppKit
import CryptoKit
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class CompositorPaintRetouchTypeTests: XCTestCase {
    @MainActor
    func testBrushPressureMosaicAndTargetProtection() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = try writeFixture("Checker", in: folder, width: 320, height: 200) { context in
            for y in stride(from: 0, to: 200, by: 2) {
                for x in stride(from: 0, to: 320, by: 2) {
                    let gray: CGFloat = ((x + y) / 2).isMultiple(of: 2) ? 0.15 : 0.9
                    context.setFillColor(CGColor(srgbRed: gray, green: gray, blue: gray, alpha: 1))
                    context.fill(CGRect(x: x, y: y, width: 2, height: 2))
                }
            }
        }
        let hash = SHA256.hash(data: try Data(contentsOf: source))
        let workspace = ProjectWorkspace()
        await workspace.receive([source], into: workspace.current.id)
        let session = workspace.current.session
        let base = try XCTUnwrap(session.activeLayerID)
        let original = try layerPixels(session)
        let sampled = try XCTUnwrap(session.sampleCompositeColor(at: CGPoint(x: 10.5, y: 11.5)))
        XCTAssertEqual(sampled.red, 0.15, accuracy: 0.02)

        session.addBlankLayer()
        let paint = try XCTUnwrap(session.activeLayerID)
        session.selectTool(.brush)
        session.setPaletteColor(PaletteColor(red: 1, green: 0, blue: 0), background: false)
        session.brushSettings.diameter = 40
        session.brushSettings.hardness = 1
        session.brushSettings.pressureSize = true
        session.brushSettings.pressureOpacity = true
        draw(session, from: CGPoint(x: 40, y: 35), to: CGPoint(x: 100, y: 35), pressure: 0.25)
        draw(session, from: CGPoint(x: 160, y: 35), to: CGPoint(x: 220, y: 35), pressure: 1)
        let pressure = try exportPixels(await saveComposite(session, name: "paint-pressure", in: folder, attach: false))
        XCTAssertGreaterThan(pressure.at(65, 35)[0], original.at(65, 35)[0])
        XCTAssertEqual(pressure.at(65, 45), original.at(65, 45))
        XCTAssertEqual(pressure.at(185, 45), [255, 0, 0, 255])

        session.brushSettings.pressureSize = false
        session.brushSettings.pressureOpacity = false
        session.brushSettings.hardness = 0.25
        draw(session, from: CGPoint(x: 40, y: 85), to: CGPoint(x: 100, y: 85), pressure: 0.25)
        let soft = try exportPixels(await saveComposite(session, name: "paint-soft", in: folder, attach: false))
        XCTAssertEqual(soft.at(65, 85), [255, 0, 0, 255])
        XCTAssertGreaterThan(soft.at(65, 100)[0], original.at(65, 100)[0])
        XCTAssertLessThan(soft.at(65, 100)[0], 255)
        session.undo()
        session.redo()
        let redone = try exportPixels(await saveComposite(session, name: "paint-redone", in: folder, attach: false))
        XCTAssertEqual(redone, soft)

        session.brushMode = .erase
        session.brushSettings.hardness = 1
        draw(session, from: CGPoint(x: 180, y: 35), to: CGPoint(x: 205, y: 35))
        let erased = try exportPixels(await saveComposite(session, name: "paint-erased", in: folder, attach: false))
        XCTAssertEqual(erased.at(190, 35), original.at(190, 35))
        session.selectLayer(base)
        XCTAssertEqual(try layerPixels(session), original)
        session.selectTool(.blur)
        session.blurMode = .blur
        session.brushSettings.diameter = 36
        session.brushSettings.blurRadius = 6
        draw(session, from: CGPoint(x: 52, y: 107), to: CGPoint(x: 162, y: 107))
        let blurred = try layerPixels(session)
        XCTAssertLessThan(blurred.meanGradient(x: 65..<145, y: 101..<110),
                          original.meanGradient(x: 65..<145, y: 101..<110) * 0.4)

        _ = try await saveComposite(session, name: "paint-ac1-before-mosaic", in: folder)
        session.blurMode = .mosaic
        session.brushSettings.mosaicBlockSize = 18
        let before = try layerPixels(session)
        session.brushSettings.diameter = 42
        draw(session, from: CGPoint(x: 52, y: 136), to: CGPoint(x: 162, y: 136))
        let mosaic = try layerPixels(session)
        XCTAssertLessThan(mosaic.meanGradient(x: 60..<150, y: 128..<144),
                          before.meanGradient(x: 60..<150, y: 128..<144) * 0.4)
        XCTAssertEqual(mosaic.at(240, 135), before.at(240, 135))
        _ = try await saveComposite(session, name: "paint-ac1-mosaic", in: folder)
        session.undo()
        session.selectLayer(base)
        XCTAssertEqual(try layerPixels(session), before)
        session.redo()
        session.selectLayer(base)
        XCTAssertEqual(try layerPixels(session), mosaic)

        session.brushSettings.diameter = 30
        session.brushSettings.hardness = 1
        for mode in [BlurToolMode.smudge, .liquify] {
            session.blurMode = mode
            draw(session, from: CGPoint(x: 245, y: 80), to: CGPoint(x: 270, y: 91))
            let warped = try layerPixels(session)
            XCTAssertNotEqual(warped, mosaic, "Expected changed pixels for \(mode)")
            XCTAssertEqual(warped.at(50, 165), mosaic.at(50, 165), "Warp must be local")
            session.undo()
            session.selectLayer(base)
            XCTAssertEqual(try layerPixels(session), mosaic)
        }

        session.blurMode = .mosaic
        session.addMask(revealing: true)
        XCTAssertTrue(session.isMaskSelected)
        let originalMask = try XCTUnwrap(session.activeLayer?.mask)
        let revision = session.history.currentRevision
        draw(session, from: CGPoint(x: 52, y: 136), to: CGPoint(x: 162, y: 136))
        XCTAssertEqual(session.history.currentRevision, revision)
        XCTAssertEqual(session.activeLayer?.mask, originalMask)
        XCTAssertNotNil(session.brushError)
        session.brushError = nil
        session.selectTool(.brush)
        session.brushMode = .paint
        session.setPaletteColor(.black, background: false)
        draw(session, from: CGPoint(x: 52, y: 145), to: CGPoint(x: 125, y: 145))
        let paintedMask = try XCTUnwrap(session.activeLayer?.mask)
        let paintedMaskPixels = try Pixels(paintedMask.asset.image)
        XCTAssertEqual(paintedMaskPixels.at(100, 145)[0], 0)
        XCTAssertEqual(paintedMaskPixels.at(240, 145)[0], 255)
        session.selectTool(.blur)
        session.blurMode = .blur
        draw(session, from: CGPoint(x: 45, y: 133), to: CGPoint(x: 145, y: 133))
        let blurredMask = try Pixels(XCTUnwrap(session.activeLayer?.mask?.asset.image))
        XCTAssertNotEqual(blurredMask, paintedMaskPixels)
        XCTAssertEqual(blurredMask.at(240, 145)[0], 255)
        XCTAssertEqual(try layerPixels(session), mosaic)
        session.undo()
        session.selectLayer(paint)
        session.selectTool(.type)
        session.beginText(at: CGPoint(x: 36, y: 70), newLayer: true)
        session.changeTextStyle { $0.content = "测试"; $0.fontSize = 18 }
        XCTAssertTrue(session.finishText())
        let text = try XCTUnwrap(session.activeLayer)
        session.selectTool(.blur)
        session.blurMode = .mosaic
        let textRevision = session.history.currentRevision
        draw(session, from: CGPoint(x: 38, y: 56), to: CGPoint(x: 60, y: 56))
        XCTAssertEqual(session.history.currentRevision, textRevision)
        XCTAssertEqual(session.activeLayer, text)
        session.brushError = nil
        session.activateQuickMosaic()
        XCTAssertEqual(session.activeLayerID, base)
        XCTAssertNotNil(session.mosaicTargetNotice)
        XCTAssertEqual(SHA256.hash(data: try Data(contentsOf: source)), hash)
    }

    @MainActor
    func testCloneHealingAndContentFillPreserveSource() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = try writeFixture("Retouch", in: folder, width: 160, height: 120) { context in
            context.setFillColor(CGColor(srgbRed: 0.2, green: 0.45, blue: 0.55, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 160, height: 120))
            context.setFillColor(CGColor(srgbRed: 0.9, green: 0.1, blue: 0.12, alpha: 1))
            context.fill(CGRect(x: 10, y: 20, width: 20, height: 20))
            context.setFillColor(CGColor(srgbRed: 0.1, green: 0.8, blue: 0.1, alpha: 1))
            context.fill(CGRect(x: 37, y: 20, width: 20, height: 20))
            context.setFillColor(CGColor(srgbRed: 0.98, green: 0.98, blue: 0.98, alpha: 1))
            context.fill(CGRect(x: 77, y: 57, width: 6, height: 6))
            context.fill(CGRect(x: 117, y: 87, width: 6, height: 6))
        }
        try record(source, label: "retouch-ac2-original-source")
        let hash = SHA256.hash(data: try Data(contentsOf: source))
        let workspace = ProjectWorkspace()
        await workspace.receive([source], into: workspace.current.id)
        let session = workspace.current.session
        let base = try layerPixels(session)
        session.selectTool(.cloneStamp)
        session.brushSettings.diameter = 10
        session.brushSettings.hardness = 1
        draw(session, from: CGPoint(x: 82, y: 30), to: CGPoint(x: 85, y: 30))
        XCTAssertNotNil(session.brushError)
        XCTAssertEqual(try layerPixels(session), base)
        session.brushError = nil

        session.setCloneSource(CGPoint(x: 20, y: 30))
        draw(session, from: CGPoint(x: 82, y: 30), to: CGPoint(x: 85, y: 30))
        draw(session, from: CGPoint(x: 109, y: 30), to: CGPoint(x: 112, y: 30))
        let aligned = try layerPixels(session)
        XCTAssertEqual(aligned.at(82, 30), base.at(20, 30))
        XCTAssertEqual(aligned.at(109, 30), base.at(47, 30))
        session.cloneSettings.aligned = false
        draw(session, from: CGPoint(x: 135, y: 30), to: CGPoint(x: 138, y: 30))
        XCTAssertEqual(try layerPixels(session).at(135, 30), base.at(20, 30))

        session.addBlankLayer()
        let blank = try XCTUnwrap(session.activeLayerID)
        session.cloneSettings.sampleAllLayers = true
        draw(session, from: CGPoint(x: 14, y: 76), to: CGPoint(x: 17, y: 76))
        let cloned = try exportPixels(await saveComposite(session, name: "retouch-cloned", in: folder, attach: false))
        XCTAssertEqual(cloned.at(14, 76), base.at(20, 30))
        session.cloneSettings.aligned = true
        session.setCloneSource(CGPoint(x: 20, y: 30))
        draw(session, from: CGPoint(x: 27, y: 69), to: CGPoint(x: 30, y: 69))
        draw(session, from: CGPoint(x: 54, y: 69), to: CGPoint(x: 57, y: 69))
        let alignedAcrossLayers = try exportPixels(await saveComposite(session, name: "retouch-aligned-all", in: folder, attach: false))
        XCTAssertEqual(alignedAcrossLayers.at(54, 69), base.at(47, 30))
        session.deleteLayer(blank)

        session.selectTool(.spotHealing)
        session.brushSettings.diameter = 16
        session.brushSettings.hardness = 1
        let beforeHeal = try layerPixels(session)
        draw(session, from: CGPoint(x: 119, y: 90), to: CGPoint(x: 121, y: 90))
        let healed = try layerPixels(session)
        XCTAssertNotEqual(healed.at(120, 90), beforeHeal.at(120, 90))
        for (actual, expected) in zip(healed.at(120, 90), beforeHeal.at(108, 90)) {
            XCTAssertEqual(Double(actual), Double(expected), accuracy: 3)
        }
        XCTAssertEqual(healed.at(140, 90), beforeHeal.at(140, 90))
        session.undo()
        XCTAssertEqual(try layerPixels(session), beforeHeal)
        session.redo()
        XCTAssertEqual(try layerPixels(session), healed)

        session.beginFilter(.contentAwareFill)
        XCTAssertNil(session.filterEdit)
        session.applySelection(CGPath(rect: CGRect(x: 68, y: 48, width: 24, height: 24), transform: nil),
                               mode: .replace, name: "Blemish")
        let beforeFill = try exportPixels(await saveComposite(session, name: "retouch-ac2-before-fill", in: folder))
        let fillRevision = session.history.currentRevision
        session.beginFilter(.contentAwareFill)
        XCTAssertNotNil(session.filterEdit)
        session.cancelFilter()
        XCTAssertEqual(session.history.currentRevision, fillRevision)
        XCTAssertEqual(try layerPixels(session), healed)
        session.beginFilter(.contentAwareFill)
        await session.commitFilter()
        XCTAssertNil(session.filterEdit, session.brushError ?? "Content-Aware Fill must finish.")
        XCTAssertNotEqual(session.history.currentRevision, fillRevision)
        let filled = try exportPixels(await saveComposite(session, name: "retouch-ac2-filled", in: folder))
        XCTAssertNotEqual(filled.at(80, 60), beforeFill.at(80, 60))
        XCTAssertEqual(filled.at(80, 60), beforeFill.at(67, 60))
        for y in 0..<120 {
            for x in 0..<160 where !(68..<92).contains(x) || !(48..<72).contains(y) {
                XCTAssertEqual(filled.at(x, y), beforeFill.at(x, y), "Outside selection at \(x),\(y)")
            }
        }
        session.undo()
        XCTAssertEqual(session.history.currentRevision, fillRevision)
        XCTAssertEqual(try layerPixels(session), healed)
        session.deselect()
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let expanded = try await CanvasResizer.shared.resize(snapshot, to: CanvasSizeOptions(width: 184, height: 120, anchor: 0))
        session.applyDocumentSize(expanded, actionName: "Canvas Size")
        let intact = try exportPixels(await saveComposite(session, name: "retouch-before-extension", in: folder, attach: false))
        XCTAssertEqual(intact.at(170, 60)[3], 0)
        session.applySelection(CGPath(rect: CGRect(x: 154, y: 48, width: 30, height: 24), transform: nil),
                               mode: .replace, name: "Extend Edge")
        session.beginFilter(.contentAwareFill)
        await session.commitFilter()
        let extended = try exportPixels(await saveComposite(session, name: "retouch-extended", in: folder, attach: false))
        XCTAssertEqual(extended.at(170, 60)[3], 255)
        XCTAssertEqual(extended.at(148, 60), intact.at(148, 60))
        XCTAssertEqual(extended.at(170, 90)[3], 0)
        session.undo()
        let undone = try exportPixels(await saveComposite(session, name: "retouch-extension-undone", in: folder, attach: false))
        XCTAssertEqual(undone, intact)
        try record(source, label: "retouch-ac2-source-after")
        XCTAssertEqual(SHA256.hash(data: try Data(contentsOf: source)), hash)
    }

    @MainActor
    func testEditableGradientShapeAndOfflineTypeRoundTrip() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = EditorSession()
        XCTAssertTrue(session.createNewProject(width: 320, height: 220))
        let gradientID = try XCTUnwrap(session.activeLayerID)
        session.selectTool(.gradient)
        session.setPaletteColor(PaletteColor(red: 0.25, green: 0.50, blue: 0.85), background: false)
        session.beginGradient(at: CGPoint(x: 42, y: 190))
        session.moveGradient(end: CGPoint(x: 250, y: 190))
        await session.commitGradient()
        let originalGradient = try XCTUnwrap(session.activeLayer?.liveGradient?.style)

        session.selectTool(.shape)
        session.shapeKind = .rectangle
        session.shapeCornerRadius = 9
        session.beginShape(at: CGPoint(x: 28, y: 24))
        session.dragShape(to: CGPoint(x: 176, y: 125), square: false, fromCenter: false)
        session.finishShape()
        let shapeID = try XCTUnwrap(session.activeLayerID)
        XCTAssertNotEqual(shapeID, gradientID)
        XCTAssertEqual(session.activeLayer?.liveShape?.style.kind, .rectangle)
        for (kind, start, end) in [
            (ShapeKind.ellipse, CGPoint(x: 185, y: 36), CGPoint(x: 242, y: 79)),
            (ShapeKind.line, CGPoint(x: 185, y: 95), CGPoint(x: 243, y: 110))
        ] {
            session.shapeKind = kind
            session.beginShape(at: start)
            session.dragShape(to: end, square: false, fromCenter: false)
            session.finishShape()
            XCTAssertEqual(session.activeLayer?.liveShape?.style.kind, kind)
        }

        session.selectTool(.type)
        session.setPaletteColor(.white, background: false)
        session.beginText(in: CGRect(x: 40, y: 34, width: 130, height: 82))
        let start = Date()
        session.changeTextStyle {
            $0.content = "生日快乐\n平安喜乐 🎉"
            $0.fontSize = 17
            $0.fontName = "IOSPS-Missing-Font"
            $0.tracking = 1
            $0.leading = 25
            $0.alignment = .center
        }
        XCTAssertTrue(session.finishText())
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)
        let textID = try XCTUnwrap(session.activeLayerID)
        let originalText = try XCTUnwrap(session.activeLayer?.liveText?.style)
        var expectedFont = originalText
        expectedFont.fontName = InstalledPhotoFonts.resolvedFont(named: originalText.fontName, size: originalText.fontSize).fontName
        XCTAssertEqual(try Pixels(EditorSession.textImage(expectedFont)), try layerPixels(session))
        XCTAssertTrue(try layerPixels(session).bytes.enumerated().contains { $0.offset % 4 == 3 && $0.element != 0 })

        let before = try exportPixels(await saveComposite(session, name: "paint-ac3-before-save", in: folder))
        XCTAssertEqual(before.at(310, 190), [0, 0, 0, 0])
        XCTAssertGreaterThan(before.at(24, 190)[3], 230)
        XCTAssertTrue((6..<230).contains(before.at(120, 190)[3]))
        let project = folder.appendingPathComponent("TypeShapeGradient.comp")
        let controller = ProjectController(session: session)
        let saved = try await controller.save(to: project)
        XCTAssertTrue(saved)
        let zip = folder.appendingPathComponent("TypeShapeGradient.zip")
        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-c", "-k", "--keepParent", project.path, zip.path]
        try ditto.run()
        ditto.waitUntilExit()
        XCTAssertEqual(ditto.terminationStatus, 0)
        try record(zip, label: "paint-ac3-project", type: .zip)

        let reopened = EditorSession()
        let opened = await ProjectController(session: reopened).open(project)
        XCTAssertTrue(opened)
        let pixels = try exportPixels(await saveComposite(reopened, name: "paint-ac3-reopened", in: folder))
        XCTAssertEqual(pixels, before)
        reopened.selectLayer(gradientID)
        reopened.duplicateActiveLayer()
        let copyID = try XCTUnwrap(reopened.activeLayerID)
        XCTAssertNotEqual(copyID, gradientID)
        XCTAssertEqual(reopened.activeLayer?.liveGradient?.style, originalGradient)
        let duplicated = try XCTUnwrap(reopened.projectSnapshot())
        let copyPackage = folder.appendingPathComponent("DuplicatedGradient.comp")
        try await ProjectStore.shared.save(duplicated, to: copyPackage)
        let reopenedCopy = try await ProjectStore.shared.load(from: copyPackage)
        XCTAssertEqual(reopenedCopy.documentLayers.first { $0.id == copyID }?.liveGradient?.style, originalGradient)
        reopened.undo()
        reopened.selectLayer(gradientID)
        reopened.selectTool(.gradient)
        XCTAssertEqual(reopened.activeLayer?.liveGradient?.style, originalGradient)
        reopened.editActiveGradient()
        reopened.gradientSettings.shape = .radial
        reopened.moveGradient(end: CGPoint(x: 160, y: 210))
        reopened.cancelGradient()
        XCTAssertEqual(reopened.activeLayer?.liveGradient?.style, originalGradient)
        reopened.editActiveGradient()
        XCTAssertNotNil(reopened.gradientEdit)
        reopened.moveGradient(end: CGPoint(x: 165, y: 190))
        await reopened.commitGradient()
        let edited = try exportPixels(await saveComposite(reopened, name: "paint-ac3-edited", in: folder))
        XCTAssertNotEqual(edited.at(120, 190), pixels.at(120, 190))
        reopened.undo()
        let undone = try exportPixels(await saveComposite(reopened, name: "paint-ac3-undo", in: folder, attach: false))
        XCTAssertEqual(undone, pixels)

        reopened.selectLayer(shapeID)
        reopened.selectTool(.shape)
        reopened.setDisplayedCornerRadius(20)
        XCTAssertEqual(reopened.activeLayer?.liveShape?.style.cornerRadius, 20)
        reopened.selectLayer(textID)
        reopened.editActiveText()
        XCTAssertEqual(reopened.textDraft?.style, originalText)
        reopened.changeTextStyle { $0.content += "！"; $0.tracking = 2 }
        XCTAssertTrue(reopened.finishText())
        XCTAssertEqual(reopened.activeLayer?.liveText?.style.content, "生日快乐\n平安喜乐 🎉！")
    }

    @MainActor
    private func draw(_ session: EditorSession, from start: CGPoint, to end: CGPoint, pressure: CGFloat? = nil) {
        session.beginBrush(at: start, pressure: pressure)
        session.continueBrush(at: end, pressure: pressure)
        XCTAssertTrue(session.finishBrushImmediately())
    }

    @MainActor
    private func layerPixels(_ session: EditorSession) throws -> Pixels {
        try Pixels(XCTUnwrap(session.activeLayer?.asset?.image))
    }

    private func makeFolder() throws -> URL {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
        return path
    }

    private func writeFixture(_ name: String, in folder: URL, width: Int, height: Int,
                              draw: (CGContext) -> Void) throws -> URL {
        let url = folder.appendingPathComponent(name + ".png")
        let context = try BrushRaster.context(width: width, height: height, mask: false)
        draw(context)
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return url
    }

    @MainActor
    private func saveComposite(_ session: EditorSession, name: String, in folder: URL, attach: Bool = true) async throws -> URL {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let url = folder.appendingPathComponent(name + ".png")
        try await ImageExporter.shared.exportPNG(snapshot, to: url)
        if attach { try record(url, label: name) }
        return url
    }

    private func record(_ url: URL, label: String, type: UTType = .png) throws {
        let attachment = XCTAttachment(data: try Data(contentsOf: url), uniformTypeIdentifier: type.identifier)
        attachment.name = label
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func exportPixels(_ url: URL) throws -> Pixels {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try Pixels(XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil)))
    }

    private struct Pixels: Equatable {
        let width: Int
        let rowBytes: Int
        let bytes: Data

        init(_ image: CGImage) throws {
            let bitmap = try BrushRaster.copy(image)
            width = bitmap.width
            rowBytes = bitmap.bytesPerRow
            bytes = Data(bytes: try XCTUnwrap(bitmap.data), count: bitmap.bytesPerRow * bitmap.height)
        }

        func at(_ x: Int, _ y: Int) -> [UInt8] {
            precondition((0..<width).contains(x))
            let i = y * rowBytes + x * 4
            return Array(bytes[i..<(i + 4)])
        }

        func meanGradient(x: Range<Int>, y: Range<Int>) -> Double {
            var total = 0
            for row in y {
                for column in x.dropFirst() {
                    total += abs(Int(at(column, row)[0]) - Int(at(column - 1, row)[0]))
                }
            }
            return Double(total) / Double((x.count - 1) * y.count)
        }
    }
}
