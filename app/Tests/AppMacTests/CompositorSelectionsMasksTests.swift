import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import IOSPS

final class CompositorSelectionsMasksTests: XCTestCase {
    @MainActor
    func testFurSampleSelectionsFeatherMaskBlackGrayWhiteTransformAndReopen() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        // Licensed CC0 1.0 fur-edge sample (451x300) centered inside a 520x360 canvas with transparent margins.
        let chelseaURL = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "chelsea", withExtension: "png", subdirectory: "PhotoBackgroundFixtures"
        ))
        let chelseaSource = try XCTUnwrap(CGImageSourceCreateWithURL(chelseaURL as CFURL, nil))
        let chelseaImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(chelseaSource, 0, nil))
        let canvasWidth = 520
        let canvasHeight = 360
        let photoOrigin = CGPoint(x: 34, y: 30)
        let framedURL = directory.appendingPathComponent("ChelseaFramed.png")
        try writeFramedTransparentSample(chelseaImage, canvasSize: CGSize(width: canvasWidth, height: canvasHeight),
                                         origin: photoOrigin, to: framedURL)

        let workspace = ProjectWorkspace()
        await workspace.receive([framedURL], into: workspace.current.id)
        let session = workspace.current.session
        let photoLayerID = try XCTUnwrap(session.activeLayerID)
        let originalPixels = try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image))

        // S-01: Rectangular & Elliptical Marquee
        session.pressMarqueeKey()
        XCTAssertEqual(session.tool, .marquee)
        XCTAssertEqual(session.marqueeKind, .rectangle)
        session.beginLasso(at: CGPoint(x: 60, y: 50), mode: .replace)
        session.dragMarquee(to: CGPoint(x: 260, y: 210), square: false, fromCenter: false)
        session.finishLasso()
        let rectSize = try XCTUnwrap(session.selectionSize)
        XCTAssertEqual(rectSize.width, 200)
        XCTAssertEqual(rectSize.height, 160)

        session.toggleMarqueeKind()
        XCTAssertEqual(session.marqueeKind, .ellipse)
        session.beginLasso(at: CGPoint(x: 100, y: 80), mode: .replace)
        session.dragMarquee(to: CGPoint(x: 220, y: 150), square: true, fromCenter: false)
        session.finishLasso()
        let circleSize = try XCTUnwrap(session.selectionSize)
        XCTAssertEqual(circleSize.width, 120)
        XCTAssertEqual(circleSize.height, 120)
        let ellipseCoverage = try grayPixels(try XCTUnwrap(session.selection).coverage(width: canvasWidth, height: canvasHeight))
        XCTAssertEqual(ellipseCoverage[140 * canvasWidth + 160], 255)
        XCTAssertEqual(ellipseCoverage[82 * canvasWidth + 102], 0)

        // S-02: Freehand & Polygonal Lasso (removeLastLassoPoint, cancelLasso, close polygon)
        session.pressLassoKey()
        XCTAssertEqual(session.tool, .lasso)
        XCTAssertEqual(session.lassoKind, .freehand)
        session.beginLasso(at: CGPoint(x: 80, y: 80), mode: .replace)
        session.extendLasso(to: CGPoint(x: 180, y: 80))
        session.extendLasso(to: CGPoint(x: 180, y: 180))
        session.extendLasso(to: CGPoint(x: 80, y: 180))
        session.finishLasso()
        XCTAssertEqual(session.selectionSize?.width, 100)

        session.toggleLassoKind()
        XCTAssertEqual(session.lassoKind, .polygonal)
        session.beginLasso(at: CGPoint(x: 100, y: 60), mode: .replace)
        session.extendLasso(to: CGPoint(x: 220, y: 60))
        session.extendLasso(to: CGPoint(x: 220, y: 190))
        session.removeLastLassoPoint()
        XCTAssertEqual(session.lassoDraft?.points.count, 2)
        session.cancelLasso()
        XCTAssertNil(session.lassoDraft)
        session.beginLasso(at: CGPoint(x: 100, y: 60), mode: .replace)
        session.extendLasso(to: CGPoint(x: 220, y: 60))
        session.extendLasso(to: CGPoint(x: 160, y: 180))
        session.finishLasso()
        XCTAssertEqual(session.selectionSize?.width, 120)
        XCTAssertEqual(session.selectionSize?.height, 120)

        // S-04: Select All, Inverse, Deselect
        session.selectAll()
        XCTAssertEqual(session.selectionSize?.width, canvasWidth)
        XCTAssertEqual(session.selectionSize?.height, canvasHeight)
        session.invertSelection()
        XCTAssertNil(session.selection)
        session.applySelection(CGPath(rect: CGRect(x: 40, y: 40, width: 100, height: 100), transform: nil),
                               mode: .replace, name: "Rect")
        session.invertSelection()
        let invertedCoverage = try grayPixels(try XCTUnwrap(session.selection).coverage(width: canvasWidth, height: canvasHeight))
        XCTAssertEqual(invertedCoverage[90 * canvasWidth + 90], 0)
        XCTAssertEqual(invertedCoverage[10 * canvasWidth + 10], 255)
        session.deselect()
        XCTAssertNil(session.selection)

        // S-03 & S-05: Vision Select Subject & Object Selection on fur sample + no-subject guard
        await session.selectSubject()
        XCTAssertNil(session.brushError)
        let subjectSelection = try XCTUnwrap(session.selection)
        XCTAssertFalse(subjectSelection.isEmpty)
        let subjectSize = try XCTUnwrap(session.selectionSize)
        XCTAssertGreaterThan(subjectSize.width, 120)
        XCTAssertGreaterThan(subjectSize.height, 100)

        session.deselect()
        session.pressWandKey()
        session.wandMode = .object
        await session.selectObject(at: CGPoint(x: 260, y: 180), mode: .replace)
        XCTAssertNotNil(session.selection)
        XCTAssertFalse(try XCTUnwrap(session.selection).isEmpty)
        // Clicking transparent margin yields no object and clears selection cleanly in Replace mode.
        await session.selectObject(at: CGPoint(x: 5, y: 5), mode: .replace)
        XCTAssertNil(session.selection)

        // Solid no-subject canvas reports failure cleanly without crashing or mutating document.
        let blankWorkspace = ProjectWorkspace()
        blankWorkspace.current.session.createDocument(width: 96, height: 96, emptyLayer: true,
                                                      background: CGColor(srgbRed: 0.4, green: 0.4, blue: 0.4, alpha: 1))
        await blankWorkspace.current.session.selectSubject()
        XCTAssertNotNil(blankWorkspace.current.session.brushError)
        XCTAssertNil(blankWorkspace.current.session.selection)

        // S-03 Magic Wand (contiguous vs non-contiguous) & S-06 Color Range (cancel & commit) on known color bands
        let swatchWorkspace = ProjectWorkspace()
        let swatchFile = directory.appendingPathComponent("Swatches.png")
        try writeThreeColorBlocks(width: 120, height: 80, to: swatchFile)
        await swatchWorkspace.receive([swatchFile], into: swatchWorkspace.current.id)
        let swatchSession = swatchWorkspace.current.session
        swatchSession.wandSettings.tolerance = 16
        swatchSession.wandSettings.contiguous = true
        await swatchSession.magicWand(at: CGPoint(x: 15, y: 40), mode: .replace)
        let contiguous = try grayPixels(try XCTUnwrap(swatchSession.selection).coverage(width: 120, height: 80))
        XCTAssertEqual(contiguous[40 * 120 + 15], 255)
        XCTAssertEqual(contiguous[40 * 120 + 105], 0) // Same red block on right is disconnected.

        swatchSession.wandSettings.contiguous = false
        await swatchSession.magicWand(at: CGPoint(x: 15, y: 40), mode: .replace)
        let nonContiguous = try grayPixels(try XCTUnwrap(swatchSession.selection).coverage(width: 120, height: 80))
        XCTAssertEqual(nonContiguous[40 * 120 + 15], 255)
        XCTAssertEqual(nonContiguous[40 * 120 + 105], 255)
        XCTAssertEqual(nonContiguous[40 * 120 + 60], 0) // Middle blue block stays unselected.

        let priorSelection = swatchSession.selection
        swatchSession.beginColorRange()
        swatchSession.sampleColorRange(at: CGPoint(x: 60, y: 40), shift: false, option: false)
        try await waitForColorRange(swatchSession)
        swatchSession.cancelColorRange()
        XCTAssertNil(swatchSession.colorRange)
        XCTAssertEqual(swatchSession.selection, priorSelection)

        swatchSession.beginColorRange()
        swatchSession.colorRange?.fuzziness = 30
        swatchSession.sampleColorRange(at: CGPoint(x: 60, y: 40), shift: false, option: false)
        try await waitForColorRange(swatchSession)
        swatchSession.commitColorRange()
        XCTAssertNil(swatchSession.colorRange)
        let colorRangeCoverage = try grayPixels(try XCTUnwrap(swatchSession.selection).coverage(width: 120, height: 80))
        XCTAssertEqual(colorRangeCoverage[40 * 120 + 60], 255)
        XCTAssertEqual(colorRangeCoverage[40 * 120 + 15], 0)

        // S-07: Load Layer Pixels ignores transparent margin around Chelsea.
        session.loadLayerSelection(layerID: photoLayerID)
        let loadedSize = try XCTUnwrap(session.selectionSize)
        XCTAssertEqual(loadedSize.width, chelseaImage.width)
        XCTAssertEqual(loadedSize.height, chelseaImage.height)

        // S-08 & S-09: Add, subtract, move outline, expand, contract, feather, pixel move/duplicate & floating transform.
        session.applySelection(CGPath(rect: CGRect(x: 90, y: 70, width: 180, height: 140), transform: nil),
                               mode: .replace, name: "Base Selection")
        session.applySelection(CGPath(rect: CGRect(x: 230, y: 90, width: 150, height: 150), transform: nil),
                               mode: .add, name: "Add Selection")
        session.applySelection(CGPath(rect: CGRect(x: 130, y: 110, width: 40, height: 40), transform: nil),
                               mode: .subtract, name: "Subtract Selection")
        let combinedSize = try XCTUnwrap(session.selectionSize)
        XCTAssertEqual(combinedSize.width, 290)
        XCTAssertEqual(combinedSize.height, 170)

        // Move outline only (source pixels untouched) and nudge back.
        XCTAssertTrue(session.beginSelectionMove())
        session.moveSelection(by: CGSize(width: 10, height: 5))
        session.endSelectionMove()
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), originalPixels)
        session.nudgeSelection(dx: -10, dy: -5)
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), originalPixels)

        // Move selected pixels & duplicate selected pixels, then undo both so original stays intact for mask step.
        XCTAssertTrue(session.beginPixelMove(duplicate: false))
        session.movePixels(by: CGSize(width: 12, height: 0))
        await session.finishPixelMove()
        XCTAssertNotEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), originalPixels)
        session.undo()
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), originalPixels)

        XCTAssertTrue(session.beginPixelMove(duplicate: true))
        session.movePixels(by: CGSize(width: 16, height: 0))
        await session.finishPixelMove()
        session.undo()
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), originalPixels)

        // Floating selection transform (Cmd-T with selection) & undo.
        XCTAssertTrue(session.canTransformSelection)
        await session.beginSelectionTransform()
        var floatingDraft = try XCTUnwrap(session.transformEdit?.draft)
        floatingDraft.origin.x += 18
        session.previewTransform(floatingDraft)
        session.commitTransform()
        XCTAssertEqual(session.document?.layers.count, 1)
        session.undo()
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), originalPixels)

        // Expand, contract, and feather the union-minus-hole selection.
        session.expandSelection(by: 10)
        XCTAssertEqual(session.selectionSize?.width, 310)
        session.contractSelection(by: 6)
        XCTAssertEqual(session.selectionSize?.width, 298)
        session.featherSelection(by: 8)
        XCTAssertEqual(session.selectionFeather, 8)

        // AC1: Convert feathered selection to layer mask, edit mask with black/gray/white, unlink & transform mask.
        session.addMask(revealing: true)
        XCTAssertNil(session.selection)
        XCTAssertTrue(session.isMaskSelected)
        let featheredMask = try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image))
        XCTAssertTrue(featheredMask.contains(where: { $0 == 255 }))
        XCTAssertTrue(featheredMask.contains(where: { $0 == 0 }))
        XCTAssertTrue(featheredMask.contains(where: { $0 > 10 && $0 < 245 }), "Feathered selection mask must preserve soft gray falloff.")

        // Load mask black areas (S-07) and deselect before painting mask.
        session.loadMaskSelection(layerID: photoLayerID)
        XCTAssertNotNil(session.selection)
        XCTAssertFalse(try XCTUnwrap(session.selection).isEmpty)
        session.deselect()

        // Paint Black (0), 50% Gray (~128), and White (255) on distinct regions of the mask.
        session.selectTool(.brush)
        session.brushMode = .paint
        session.brushSettings.diameter = 28
        session.brushSettings.hardness = 1
        session.brushSettings.opacity = 1
        session.brushSettings.smoothing = 0

        // Black hide inside revealed region (280, 160)
        session.setPaletteColor(.black, background: false)
        paintStroke(session, from: CGPoint(x: 270, y: 160), to: CGPoint(x: 290, y: 160))

        // 50% Gray semi-transparent inside revealed region (330, 160)
        session.setPaletteColor(PaletteColor(red: 0.5, green: 0.5, blue: 0.5), background: false)
        XCTAssertEqual(session.maskForegroundGray, 0.5, accuracy: 0.01)
        paintStroke(session, from: CGPoint(x: 320, y: 160), to: CGPoint(x: 340, y: 160))

        // White reveal inside hidden hole (150, 130)
        session.setPaletteColor(.white, background: false)
        XCTAssertTrue(session.maskPaintWhite)
        paintStroke(session, from: CGPoint(x: 145, y: 130), to: CGPoint(x: 155, y: 130))

        let editedMaskImage = try XCTUnwrap(session.activeLayer?.mask?.asset.image)
        let editedMask = try grayPixels(editedMaskImage)
        XCTAssertEqual(editedMask[160 * editedMaskImage.width + 280], 0)
        XCTAssertEqual(Double(editedMask[160 * editedMaskImage.width + 330]), 128, accuracy: 4)
        XCTAssertEqual(editedMask[130 * editedMaskImage.width + 150], 255)
        // Layer's own pixels must remain untouched by all mask painting.
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), originalPixels)

        // Unlink mask and transform mask independently without moving layer pixels.
        let layerTransformBefore = try XCTUnwrap(session.activeLayer?.transform)
        session.toggleMaskLink(photoLayerID)
        XCTAssertEqual(session.activeLayer?.mask?.isLinked, false)
        XCTAssertTrue(session.transformTargetsMask)
        session.beginTransform()
        XCTAssertEqual(session.transformEdit?.mask, true)
        var maskDraft = try XCTUnwrap(session.transformEdit?.draft)
        maskDraft.origin.x += 20
        maskDraft.origin.y += 12
        session.previewTransform(maskDraft)
        session.commitTransform()
        XCTAssertEqual(session.activeLayer?.transform, layerTransformBefore)
        let maskPlacement = try XCTUnwrap(session.activeLayer?.mask?.placement)
        XCTAssertEqual(maskPlacement.origin.x, layerTransformBefore.origin.x + 20, accuracy: 0.01)
        XCTAssertEqual(maskPlacement.origin.y, layerTransformBefore.origin.y + 12, accuracy: 0.01)

        // Composite reflects shifted black/gray/white mask windows.
        let beforeSaveComposite = try await exportComposite(session, in: directory, named: "selections-ac1-before-save", attach: true)
        let blackSample = samplePixel(beforeSaveComposite, width: canvasWidth, x: 300, y: 172)
        let graySample = samplePixel(beforeSaveComposite, width: canvasWidth, x: 350, y: 172)
        let whiteSample = samplePixel(beforeSaveComposite, width: canvasWidth, x: 170, y: 142)
        XCTAssertEqual(blackSample[3], 0)
        XCTAssertGreaterThan(graySample[3], 90)
        XCTAssertLessThan(graySample[3], 165)
        XCTAssertEqual(whiteSample[3], 255)

        // Save .comp and reopen in fresh workspace; verify both pixels & mask remain intact and editable.
        let package = directory.appendingPathComponent("ChelseaMask.comp", isDirectory: true)
        let saved = try await workspace.current.controller.save(to: package)
        XCTAssertTrue(saved)
        let reopenedWorkspace = ProjectWorkspace()
        let opened = await reopenedWorkspace.open(package)
        XCTAssertTrue(opened)
        let reopened = reopenedWorkspace.current.session
        let reopenedLayer = try XCTUnwrap(reopened.activeLayer)
        XCTAssertEqual(reopenedLayer.mask?.isLinked, false)
        XCTAssertEqual(reopenedLayer.mask?.placement?.origin.x ?? -1, maskPlacement.origin.x, accuracy: 0.01)
        XCTAssertEqual(reopenedLayer.mask?.placement?.origin.y ?? -1, maskPlacement.origin.y, accuracy: 0.01)
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(reopenedLayer.asset?.image)), originalPixels)
        let reopenedComposite = try await exportComposite(reopened, in: directory, named: "selections-ac1-reopened", attach: true)
        XCTAssertEqual(reopenedComposite, beforeSaveComposite)

        // Confirm mask is still editable after reopen.
        reopened.selectLayerTarget(reopenedLayer.id, mask: true)
        reopened.selectTool(.brush)
        reopened.brushSettings.diameter = 20
        reopened.setPaletteColor(.white, background: false)
        paintStroke(reopened, from: CGPoint(x: 300, y: 172), to: CGPoint(x: 302, y: 172))
        let afterMaskEdit = try await exportComposite(reopened, in: directory, named: "after-reopen-mask-edit")
        XCTAssertEqual(samplePixel(afterMaskEdit, width: canvasWidth, x: 300, y: 172)[3], 255)
        reopened.undo()

        // Confirm layer pixels are also still editable after reopen.
        reopened.selectLayerTarget(reopenedLayer.id, mask: false)
        reopened.applySelection(CGPath(rect: CGRect(x: 160, y: 132, width: 24, height: 24), transform: nil),
                                mode: .replace, name: "Patch")
        await reopened.invertPixels()
        XCTAssertNotEqual(try rgbaPixels(XCTUnwrap(reopened.activeLayer?.asset?.image)), originalPixels)
        reopened.undo()
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(reopened.activeLayer?.asset?.image)), originalPixels)
    }

    @MainActor
    func testLayerFolderAndClippingMasksTargetRoutingAndUndo() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let width = 160
        let height = 120
        let baseFile = directory.appendingPathComponent("Base.png")
        let topFile = directory.appendingPathComponent("Top.png")
        let badgeFile = directory.appendingPathComponent("Badge.png")
        try writeSolidPNG(width: width, height: height, color: CGColor(srgbRed: 0.15, green: 0.35, blue: 0.78, alpha: 1), to: baseFile)
        try writeSolidPNG(width: width, height: height, color: CGColor(srgbRed: 0.90, green: 0.25, blue: 0.20, alpha: 1), to: topFile)
        try writeSolidPNG(width: width, height: height, color: CGColor(srgbRed: 0.12, green: 0.76, blue: 0.34, alpha: 1), to: badgeFile)

        let workspace = ProjectWorkspace()
        await workspace.receive([baseFile, topFile, badgeFile], into: workspace.current.id)
        let session = workspace.current.session
        let layers = try XCTUnwrap(session.document?.layers)
        let baseID = layers[0].id
        let topID = layers[1].id
        let badgeID = layers[2].id

        // Nested folder: Outer -> Inner -> Badge
        session.selectLayer(badgeID)
        session.groupSelectedLayers()
        let innerID = try XCTUnwrap(session.activeLayerID)
        session.renameLayer(innerID, to: "Inner")
        session.groupSelectedLayers()
        let outerID = try XCTUnwrap(session.activeLayerID)
        session.renameLayer(outerID, to: "Outer")

        // S-10: Verify all 4 mask initializers on Top (Reveal All, Hide All, Reveal Selection, Hide Selection) + undo
        session.selectLayer(topID)
        session.addLayerMask(revealing: true)
        XCTAssertEqual(try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image)).first, 255)
        session.undo()
        XCTAssertNil(session.activeLayer?.mask)

        session.addLayerMask(revealing: false)
        XCTAssertEqual(try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image)).first, 0)
        session.undo()
        XCTAssertNil(session.activeLayer?.mask)

        session.applySelection(CGPath(rect: CGRect(x: 0, y: 0, width: 80, height: height), transform: nil),
                               mode: .replace, name: "Left Half")
        session.addMask(revealing: true)
        let revealSelMask = try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image))
        XCTAssertEqual(revealSelMask[60 * width + 20], 255)
        XCTAssertEqual(revealSelMask[60 * width + 120], 0)
        session.undo()
        XCTAssertNil(session.activeLayer?.mask)
        XCTAssertNotNil(session.selection)

        session.addMask(revealing: false)
        let hideSelMask = try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image))
        XCTAssertEqual(hideSelMask[60 * width + 20], 0)
        XCTAssertEqual(hideSelMask[60 * width + 120], 255)

        // Nested Folder Mask on Outer: hide left 80 px of Badge inside Inner -> Outer
        session.selectLayer(outerID)
        session.addLayerMask(revealing: true)
        XCTAssertTrue(session.isMaskSelected)
        session.applySelection(CGPath(rect: CGRect(x: 0, y: 0, width: 80, height: height), transform: nil),
                               mode: .replace, name: "Hide Folder Left")
        session.setPaletteColor(.black, background: false)
        await session.fillSelection(with: .foreground)
        session.deselect()

        // At x=20: Outer's folder mask hides Badge AND Top's mask hides Top -> Base blue shows!
        // At x=120: Outer's folder mask reveals Badge -> Badge green shows on top!
        let nestedRender = try await exportComposite(session, in: directory, named: "nested-folder-mask")
        assertPixel(nestedRender, width: width, x: 20, y: 60, expected: [38, 89, 199, 255], tolerance: 3)
        assertPixel(nestedRender, width: width, x: 120, y: 60, expected: [31, 194, 87, 255], tolerance: 3)

        // Disable Outer's folder mask -> Badge green shows at x=20 too; undo restores hidden left half.
        session.toggleLayerMask()
        let disabledFolderMask = try await exportComposite(session, in: directory, named: "disabled-folder-mask")
        assertPixel(disabledFolderMask, width: width, x: 20, y: 60, expected: [31, 194, 87, 255], tolerance: 3)
        session.undo()
        let restoredFolderMask = try await exportComposite(session, in: directory, named: "restored-folder-mask")
        assertPixel(restoredFolderMask, width: width, x: 20, y: 60, expected: [38, 89, 199, 255], tolerance: 3)

        // Hide Outer temporarily to isolate Top & Base target-switching checks.
        session.toggleLayerVisibility(outerID)

        // AC2 Target Switching: Brush, Fill, Clear, Invert on Top's MASK must not alter Top's PIXELS.
        let topPixelsOriginal = try rgbaPixels(XCTUnwrap(session.document?.layers.first { $0.id == topID }?.asset?.image))
        session.selectLayerTarget(topID, mask: true)
        XCTAssertTrue(session.isMaskSelected)
        session.selectTool(.brush)
        session.brushSettings.diameter = 24
        session.brushSettings.hardness = 1
        session.brushSettings.opacity = 1
        session.setPaletteColor(.white, background: false)
        paintStroke(session, from: CGPoint(x: 20, y: 60), to: CGPoint(x: 24, y: 60))
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), topPixelsOriginal)
        let afterMaskBrush = try await exportComposite(session, in: directory, named: "after-mask-brush")
        assertPixel(afterMaskBrush, width: width, x: 20, y: 60, expected: [230, 64, 51, 255], tolerance: 3)
        session.undo()
        let afterMaskBrushUndo = try await exportComposite(session, in: directory, named: "after-mask-brush-undo")
        assertPixel(afterMaskBrushUndo, width: width, x: 20, y: 60, expected: [38, 89, 199, 255], tolerance: 3)

        // S-13 on Mask: Fill, Clear (fills with mask background), Invert inside selection only.
        session.applySelection(CGPath(rect: CGRect(x: 10, y: 50, width: 20, height: 20), transform: nil),
                               mode: .replace, name: "Small")
        session.setPaletteColor(.white, background: false)
        await session.fillSelection(with: .foreground)
        XCTAssertEqual(try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image))[60 * width + 20], 255)
        XCTAssertEqual(try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image))[20 * width + 20], 0)
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), topPixelsOriginal)

        await session.invertPixels()
        XCTAssertEqual(try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image))[60 * width + 20], 0)
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), topPixelsOriginal)

        session.setPaletteColor(.white, background: true)
        await session.clearSelectedPixels()
        XCTAssertEqual(try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image))[60 * width + 20], 255)
        session.undo()
        session.undo()
        session.undo()
        XCTAssertEqual(try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image))[60 * width + 20], 0)
        session.deselect()

        // Switch target to Top's PIXELS: Brush, Fill, Clear, Invert must not alter Top's MASK.
        let topMaskBeforePixelEdits = try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image))
        session.selectLayerTarget(topID, mask: false)
        XCTAssertFalse(session.isMaskSelected)
        session.setPaletteColor(PaletteColor(red: 1, green: 0.9, blue: 0.1), background: false)
        paintStroke(session, from: CGPoint(x: 115, y: 60), to: CGPoint(x: 125, y: 60))
        XCTAssertEqual(try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image)), topMaskBeforePixelEdits)
        let afterPixelBrush = try await exportComposite(session, in: directory, named: "after-pixel-brush")
        assertPixel(afterPixelBrush, width: width, x: 120, y: 60, expected: [255, 230, 26, 255], tolerance: 3)
        session.undo()

        session.applySelection(CGPath(rect: CGRect(x: 110, y: 50, width: 20, height: 20), transform: nil),
                               mode: .replace, name: "Right Patch")
        await session.invertPixels()
        XCTAssertEqual(try grayPixels(XCTUnwrap(session.activeLayer?.mask?.asset.image)), topMaskBeforePixelEdits)
        let afterPixelInvert = try await exportComposite(session, in: directory, named: "after-pixel-invert")
        assertPixel(afterPixelInvert, width: width, x: 120, y: 60, expected: [25, 191, 204, 255], tolerance: 4)
        assertPixel(afterPixelInvert, width: width, x: 145, y: 60, expected: [230, 64, 51, 255], tolerance: 3)

        await session.clearSelectedPixels()
        let afterPixelClear = try await exportComposite(session, in: directory, named: "after-pixel-clear")
        // Top cleared inside right patch -> reveals Base blue underneath.
        assertPixel(afterPixelClear, width: width, x: 120, y: 60, expected: [38, 89, 199, 255], tolerance: 3)
        session.undo()
        session.undo()
        session.deselect()
        XCTAssertEqual(try rgbaPixels(XCTUnwrap(session.activeLayer?.asset?.image)), topPixelsOriginal)

        // Mask lifecycle: Copy mask, View mask alone, Delete mask & Undo.
        XCTAssertTrue(session.canCopyMask(from: topID, to: baseID))
        session.copyMask(from: topID, to: baseID)
        XCTAssertNotNil(session.document?.layers.first { $0.id == baseID }?.mask)
        session.undo()
        XCTAssertNil(session.document?.layers.first { $0.id == baseID }?.mask)

        session.toggleMaskAlone(topID)
        XCTAssertEqual(session.maskAloneLayer?.id, topID)
        session.toggleMaskAlone(topID)
        XCTAssertNil(session.maskAloneLayer)

        session.selectLayerTarget(topID, mask: true)
        session.deleteLayerMask()
        XCTAssertNil(session.document?.layers.first { $0.id == topID }?.mask)
        session.undo()
        XCTAssertNotNil(session.document?.layers.first { $0.id == topID }?.mask)

        // Restore Outer visibility before adding clipping mask on top.
        session.toggleLayerVisibility(outerID)

        // S-12: Text layer as clipping base + clipped fill layer above it, save/reopen & release/undo.
        session.selectLayer(outerID)
        session.beginText(in: CGRect(x: 16, y: 18, width: 128, height: 84))
        session.textDraft?.style.content = "MM"
        session.textDraft?.style.fontName = "Helvetica-Bold"
        session.textDraft?.style.fontSize = 68
        session.textDraft?.style.red = 0
        session.textDraft?.style.green = 0
        session.textDraft?.style.blue = 0
        XCTAssertTrue(session.finishText())
        if session.activeLayer?.parentID != nil {
            session.moveActiveLayerOutOfGroup()
        }
        let textLayerID = try XCTUnwrap(session.activeLayerID)
        XCTAssertNil(session.activeLayer?.parentID)
        XCTAssertNotNil(session.activeLayer?.liveText)

        let magentaFile = directory.appendingPathComponent("Magenta.png")
        try writeSolidPNG(width: width, height: height, color: CGColor(srgbRed: 0.96, green: 0.12, blue: 0.72, alpha: 1), to: magentaFile)
        await workspace.receive([magentaFile], into: workspace.current.id)
        let clippedID = try XCTUnwrap(session.activeLayerID)

        XCTAssertTrue(session.canToggleSelectedClipping)
        XCTAssertFalse(session.releasesSelectedClipping)
        session.toggleSelectedClipping()
        XCTAssertEqual(session.activeLayer?.maskSourceID, textLayerID)
        XCTAssertTrue(session.releasesSelectedClipping)

        let clippedRender = try await exportComposite(session, in: directory, named: "selections-ac2-composite", attach: true)
        // Corner (5,5) is outside text glyph -> must NOT be solid magenta (it shows Base blue from below!).
        let cornerPixel = samplePixel(clippedRender, width: width, x: 5, y: 5)
        XCTAssertNotEqual(cornerPixel[0], 245)
        // Inside the clipped render there must be magenta pixels painted through the text glyph!
        let hasMagenta = stride(from: 0, to: clippedRender.count, by: 4).contains { offset in
            clippedRender[offset] > 220 && clippedRender[offset + 1] < 50 && clippedRender[offset + 2] > 160 && clippedRender[offset + 3] == 255
        }
        XCTAssertTrue(hasMagenta, "Clipped magenta layer must render through the text base glyphs.")

        let projectURL = directory.appendingPathComponent("MasksAndClipping.comp", isDirectory: true)
        let saved = try await workspace.current.controller.save(to: projectURL)
        XCTAssertTrue(saved)
        let fresh = ProjectWorkspace()
        let opened = await fresh.open(projectURL)
        XCTAssertTrue(opened)
        let restored = fresh.current.session
        XCTAssertEqual(restored.document?.layers.first { $0.id == clippedID }?.maskSourceID, textLayerID)
        XCTAssertNotNil(restored.document?.layers.first { $0.id == textLayerID }?.liveText)
        XCTAssertNotNil(restored.document?.layers.first { $0.id == outerID }?.mask)
        XCTAssertNotNil(restored.document?.layers.first { $0.id == topID }?.mask)
        let reopenedRender = try await exportComposite(restored, in: directory, named: "selections-ac2-reopened", attach: true)
        XCTAssertEqual(reopenedRender, clippedRender)

        // Release clipping mask -> full magenta covers corner; Undo restores clipping mask!
        restored.selectLayer(clippedID)
        restored.toggleSelectedClipping()
        XCTAssertNil(restored.activeLayer?.maskSourceID)
        let unclippedRender = try await exportComposite(restored, in: directory, named: "unclipped")
        assertPixel(unclippedRender, width: width, x: 5, y: 5, expected: [245, 31, 184, 255], tolerance: 3)
        restored.undo()
        XCTAssertEqual(restored.document?.layers.first { $0.id == clippedID }?.maskSourceID, textLayerID)
        let reclippedRender = try await exportComposite(restored, in: directory, named: "reclipped")
        XCTAssertEqual(reclippedRender, clippedRender)
    }

    // MARK: - Helpers

    @MainActor
    private func paintStroke(_ session: EditorSession, from start: CGPoint, to end: CGPoint) {
        session.beginBrush(at: start)
        session.continueBrush(at: end)
        XCTAssertTrue(session.finishBrushImmediately())
    }

    @MainActor
    private func waitForColorRange(_ session: EditorSession) async throws {
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            if session.colorRange?.preview != nil && session.selection != nil { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTFail("Timed out waiting for Color Range preview and selection.")
    }

    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func writeFramedTransparentSample(_ image: CGImage, canvasSize: CGSize, origin: CGPoint, to url: URL) throws {
        let context = try BrushRaster.context(width: Int(canvasSize.width), height: Int(canvasSize.height), mask: false)
        context.clear(CGRect(origin: .zero, size: canvasSize))
        BrushRaster.draw(image, in: CGRect(origin: origin, size: CGSize(width: image.width, height: image.height)),
                         mask: false, context: context)
        let framed = try XCTUnwrap(context.makeImage())
        try writePNG(framed, to: url)
    }

    private func writeThreeColorBlocks(width: Int, height: Int, to url: URL) throws {
        let context = try BrushRaster.context(width: width, height: height, mask: false)
        context.setFillColor(CGColor(srgbRed: 0.85, green: 0.12, blue: 0.12, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width / 3, height: height))
        context.setFillColor(CGColor(srgbRed: 0.12, green: 0.35, blue: 0.88, alpha: 1))
        context.fill(CGRect(x: width / 3, y: 0, width: width / 3, height: height))
        context.setFillColor(CGColor(srgbRed: 0.85, green: 0.12, blue: 0.12, alpha: 1))
        context.fill(CGRect(x: (width * 2) / 3, y: 0, width: width - (width * 2) / 3, height: height))
        try writePNG(try XCTUnwrap(context.makeImage()), to: url)
    }

    private func writeSolidPNG(width: Int, height: Int, color: CGColor, to url: URL) throws {
        let context = try BrushRaster.context(width: width, height: height, mask: false)
        context.setFillColor(color)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        try writePNG(try XCTUnwrap(context.makeImage()), to: url)
    }

    private func writePNG(_ image: CGImage, to url: URL) throws {
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    private func rgbaPixels(_ image: CGImage) throws -> Data {
        let bitmap = try BrushRaster.copy(image)
        return Data(bytes: try XCTUnwrap(bitmap.data), count: bitmap.bytesPerRow * bitmap.height)
    }

    private func grayPixels(_ image: CGImage) throws -> [UInt8] {
        let context = try BrushRaster.context(width: image.width, height: image.height, mask: true)
        BrushRaster.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height), mask: true, context: context)
        let data = try XCTUnwrap(context.data?.assumingMemoryBound(to: UInt8.self))
        var result = [UInt8](repeating: 0, count: image.width * image.height)
        for y in 0..<image.height {
            for x in 0..<image.width {
                result[y * image.width + x] = data[y * context.bytesPerRow + x]
            }
        }
        return result
    }

    @MainActor
    private func exportComposite(_ session: EditorSession, in directory: URL, named name: String,
                                 attach: Bool = false) async throws -> Data {
        let snapshot = try XCTUnwrap(session.projectSnapshot())
        let file = directory.appendingPathComponent(name + ".png")
        try await ImageExporter.shared.exportPNG(snapshot, to: file)
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(file as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        if attach {
            let attachment = XCTAttachment(data: try Data(contentsOf: file), uniformTypeIdentifier: UTType.png.identifier)
            attachment.name = file.lastPathComponent
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        return try rgbaPixels(image)
    }

    private func samplePixel(_ data: Data, width: Int, x: Int, y: Int) -> [Int] {
        let offset = (y * width + x) * 4
        return data[offset..<(offset + 4)].map(Int.init)
    }

    private func assertPixel(_ data: Data, width: Int, x: Int, y: Int, expected: [Int], tolerance: Int = 2,
                             file: StaticString = #filePath, line: UInt = #line) {
        let actual = samplePixel(data, width: width, x: x, y: y)
        for (channel, value) in zip(actual, expected) {
            XCTAssertEqual(Double(channel), Double(value), accuracy: Double(tolerance),
                           "Pixel (\(x),\(y)) RGBA=\(actual), expected \(expected)", file: file, line: line)
        }
    }
}
