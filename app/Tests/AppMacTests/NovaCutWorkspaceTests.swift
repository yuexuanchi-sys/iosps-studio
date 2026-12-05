import AVFoundation
import BirthdayCore
import CoreGraphics
import CoreImage
import CoreMedia
import CoreVideo
import Foundation
import ImageIO
import MediaIO
import XCTest
@testable import VideoEngine

final class NovaCutWorkspaceTests: XCTestCase {
    @MainActor
    func testImportReorderSplitAndRestoreNativeProject() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let fixtures = try videoFixtures()
        let bytes = try fixtures.map { try Data(contentsOf: $0) }
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let drafts = root.appendingPathComponent("Drafts")
        let workspace = EditorState(library: library, draftDirectory: drafts)
        let work = try XCTUnwrap(workspace.importURLs(fixtures))
        await work.value

        let videoTrack = try XCTUnwrap(workspace.montaje.pistas.last { $0.tipo == .video })
        let original = videoTrack.clips
        XCTAssertEqual(original.count, 2)
        XCTAssertEqual(original.map(\.inicio), [0, 60])
        XCTAssertEqual(original.map(\.duracion), [60, 60])
        XCTAssertEqual(try fixtures.map { try Data(contentsOf: $0) }, bytes)

        XCTAssertTrue(workspace.reorderClipByDragging(original[1].id, over: original[0].id, before: true))
        let swapped = try XCTUnwrap(workspace.montaje.pista(videoTrack.id))
        XCTAssertEqual(swapped.clips.map(\.id), original.reversed().map(\.id))
        workspace.seleccionarClip(swapped.clips[0].id)
        workspace.reproducir(a: 1)
        XCTAssertTrue(workspace.isPlaying)
        workspace.scrubProgram(toFrame: 30)
        XCTAssertFalse(workspace.isPlaying)
        XCTAssertEqual(workspace.player.rate, 0)
        XCTAssertEqual(workspace.cabezal, 30)
        workspace.splitAtPlayhead()
        let split = try XCTUnwrap(workspace.montaje.pista(videoTrack.id)).clips
        XCTAssertEqual(split.map(\.inicio), [0, 30, 60])
        XCTAssertEqual(split.map(\.duracion), [30, 30, 60])
        XCTAssertEqual(workspace.selectedClipID, split[1].id)
        XCTAssertEqual(workspace.selectedClipIDs, Set([split[1].id]))
        XCTAssertNotEqual(split[0].enlace, split[1].enlace)
        XCTAssertEqual(workspace.montaje.grupoEnlazado(de: split[0].id).count, 2)
        XCTAssertEqual(workspace.montaje.grupoEnlazado(de: split[1].id).count, 2)

        workspace.undo()
        XCTAssertEqual(workspace.montaje.pista(videoTrack.id), swapped)
        workspace.redo()
        XCTAssertEqual(workspace.montaje.pista(videoTrack.id)?.clips, split)

        workspace.seleccionarClip(split[1].id)
        workspace.borrarConArrastre()
        let withoutWaste = try XCTUnwrap(workspace.montaje.pista(videoTrack.id)).clips
        XCTAssertEqual(withoutWaste.map(\.id), [split[0].id, split[2].id])
        XCTAssertEqual(withoutWaste.map(\.inicio), [0, 30])
        XCTAssertEqual(withoutWaste.map(\.duracion), [30, 60])

        // Dragging a longer clip onto a shorter first clip at frame 0 must still reorder cleanly.
        workspace.finishDraggingClip(
            withoutWaste[1].id,
            from: videoTrack.id,
            frameDelta: -45,
            verticalOffset: 0,
            overwrite: false,
            snapThreshold: 2
        )
        let draggedOrder = try XCTUnwrap(workspace.montaje.pista(videoTrack.id)).clips
        XCTAssertEqual(draggedOrder.map(\.id), [withoutWaste[1].id, withoutWaste[0].id])
        XCTAssertEqual(draggedOrder.map(\.inicio), [0, 60])
        workspace.undo()
        XCTAssertEqual(workspace.montaje.pista(videoTrack.id)?.clips, withoutWaste)

        workspace.undo()
        XCTAssertEqual(workspace.montaje.pista(videoTrack.id)?.clips, split)

        workspace.flushDraft()
        let recovered = EditorState(library: library, draftDirectory: drafts)
        await recovered.restoreDraft()
        XCTAssertEqual(recovered.montaje, workspace.montaje)

        let destination = root.appendingPathComponent("剪辑.editorcito")
        try workspace.saveProject(at: destination)
        let reopened = EditorState(library: library, draftDirectory: root.appendingPathComponent("Reopen"))
        await reopened.cargarProyecto(desde: destination)
        XCTAssertEqual(reopened.montaje, workspace.montaje)

        let invalid = root.appendingPathComponent("损坏.editorcito")
        try Data("invalid".utf8).write(to: invalid)
        await reopened.cargarProyecto(desde: invalid)
        XCTAssertEqual(reopened.montaje, workspace.montaje)
    }

    @MainActor
    func testLegacyVideoDocumentPreservesMediaIDsAndTrimmedFrames() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let results = await library.importFiles(try videoFixtures())
        let imported = try results.map { try $0.get() }
        let legacy = Project(content: .video(VideoProject(
            sources: imported.map(\.id),
            frameRanges: [.init(start: 15, count: 30), .init(start: 0, count: 60)]
        )))
        let url = root.appendingPathComponent("旧剪辑.json")
        try JSONEncoder().encode(legacy).write(to: url)
        let workspace = EditorState(library: library, draftDirectory: root.appendingPathComponent("Drafts"))
        await workspace.cargarProyecto(desde: url)
        let clips = try XCTUnwrap(workspace.montaje.pistas.last { $0.tipo == .video }).clips
        XCTAssertEqual(clips.map(\.mediaID), imported.map(\.id.rawValue))
        XCTAssertEqual(clips.map(\.duracion), [30, 60])
        XCTAssertEqual(clips.map(\.inicio), [0, 30])
    }

    @MainActor
    func testPreparedPhotoProducesHeldFramesAndReopensByMediaIdentity() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "chelsea", withExtension: "png", subdirectory: "PhotoBackgroundFixtures"
        ))
        let expected = try Data(contentsOf: fixture)
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let imported = await library.importFiles([fixture])
        let photo = try XCTUnwrap(imported.first).get()
        let draft = root.appendingPathComponent("Drafts")
        let workspace = EditorState(library: library, draftDirectory: draft)
        await workspace.appendPhoto(photo, name: "相册照片")
        let clip = try XCTUnwrap(workspace.montaje.pistasDeVideo.last?.clips.first)
        XCTAssertEqual(clip.mediaID, photo.id.rawValue)
        XCTAssertEqual(clip.velocidad, 0)
        XCTAssertEqual(clip.duracion, 90)
        XCTAssertEqual(try Data(contentsOf: photo.sourceURL), expected)
        let media = try XCTUnwrap(workspace.media.first { $0.id == photo.id.rawValue })
        XCTAssertEqual(media.fileSize, Int64(expected.count))
        XCTAssertTrue(media.formatDetails.contains("字节"))
        let item = try XCTUnwrap(workspace.player.currentItem)
        let generator = AVAssetImageGenerator(asset: item.asset)
        generator.videoComposition = item.videoComposition
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let first = try await CapturadorDeFrames.generarImagen(con: generator, en: CMTime(value: 15, timescale: 30)).image
        let later = try await CapturadorDeFrames.generarImagen(con: generator, en: CMTime(value: 75, timescale: 30)).image
        XCTAssertEqual(first.width, 1920)
        XCTAssertEqual(first.height, 1080)
        let originalSource = try XCTUnwrap(CGImageSourceCreateWithURL(fixture as CFURL, nil))
        let original = try XCTUnwrap(CGImageSourceCreateImageAtIndex(originalSource, 0, nil))
        XCTAssertEqual(media.size, CGSize(width: original.width, height: original.height))
        let sampledFirst = try centerPixel(first)
        let sampledLater = try centerPixel(later)
        let sampledOriginal = try centerPixel(original)
        XCTAssertGreaterThan(sampledFirst.prefix(3).reduce(0, +), 60)
        for index in 0..<3 {
            XCTAssertEqual(sampledFirst[index], sampledLater[index])
            XCTAssertLessThan(abs(sampledOriginal[index] - sampledFirst[index]), 34)
        }
        let project = root.appendingPathComponent("photo.editorcito")
        try workspace.saveProject(at: project)
        let reopened = EditorState(library: library, draftDirectory: root.appendingPathComponent("Reopen"))
        await reopened.cargarProyecto(desde: project)
        XCTAssertEqual(reopened.montaje, workspace.montaje)
        XCTAssertNotNil(reopened.player.currentItem)
        let restoredMedia = try XCTUnwrap(reopened.media.first { $0.id == media.id })
        XCTAssertEqual(restoredMedia.fileSize, media.fileSize)
        XCTAssertEqual(restoredMedia.size, media.size)
    }

    @MainActor
    func testMixedOrientationTransitionsAndBundledLUTMatchVerticalExport() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let workspace = EditorState(library: library, draftDirectory: root.appendingPathComponent("Drafts"))
        let vertical = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "source-vfr", withExtension: "mov", subdirectory: "VideoEditorFixtures"
        ))
        let horizontal = try XCTUnwrap(try videoFixtures().first)
        let task = try XCTUnwrap(workspace.importURLs([horizontal, vertical]))
        await task.value
        let clips = try XCTUnwrap(workspace.montaje.pistasDeVideo.last).clips
        XCTAssertEqual(clips.count, 2)
        let verticalID = clips[1].mediaID
        XCTAssertEqual(workspace.medioResuelto(verticalID)?.esVFR, true)
        XCTAssertEqual(workspace.medioResuelto(verticalID)?.tieneAudio, true)
        let conformDeadline = ContinuousClock.now + .seconds(20)
        while workspace.medioResuelto(verticalID)?.estaConformado != true, ContinuousClock.now < conformDeadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(workspace.medioResuelto(verticalID)?.estaConformado, true, workspace.status)
        let conformed = try XCTUnwrap(workspace.medioResuelto(verticalID))
        let originalAudio = try XCTUnwrap(conformed.pistaDeAudio)
        let cachedAudio = try XCTUnwrap(conformed.pistaDeAudioParaMontaje)
        let originalRange = try await originalAudio.load(.timeRange)
        let cachedRange = try await cachedAudio.load(.timeRange)
        XCTAssertEqual(cachedRange.start.seconds, originalRange.start.seconds, accuracy: 1.0 / 30)
        XCTAssertEqual(cachedRange.end.seconds, originalRange.end.seconds, accuracy: 1.0 / 30)
        workspace.setFraming(.horizontal)
        let landscape = try await sampleProgram(workspace, at: 15)
        XCTAssertEqual([landscape.width, landscape.height], [1920, 1080])
        workspace.setFraming(.vertical)
        workspace.setVideoFill(.desenfoque)

        let firstID = clips[0].id
        let secondID = clips[1].id
        let before = try await sampleProgram(workspace, at: 15)
        XCTAssertEqual([before.width, before.height], [1080, 1920])
        let background = try centerPixel(before, verticalFraction: 0.1)
        XCTAssertGreaterThan(background.prefix(3).reduce(0, +), 50)

        workspace.fijarTransicion(secondID, tipo: .fundidoNegro, duracion: 12)
        let transitionFrame = clips[1].inicio + 6
        let transitionInstruction = try programInstruction(workspace, at: transitionFrame)
        XCTAssertEqual(transitionInstruction.layerInstructions.count, 2)
        XCTAssertEqual(transitionInstruction.efectosPorCapa.values.compactMap { $0.transicion?.tipo },
                       [.fundidoNegro, .fundidoNegro])
        let black = try await sampleProgram(workspace, at: transitionFrame)
        XCTAssertLessThan(try centerPixel(black).prefix(3).reduce(0, +), 35)
        workspace.fijarTransicion(secondID, tipo: .fundidoBlanco, duracion: 12)
        let white = try await sampleProgram(workspace, at: transitionFrame)
        XCTAssertGreaterThan(try centerPixel(white).prefix(3).reduce(0, +), 680)
        workspace.undo()
        XCTAssertEqual(workspace.montaje.clip(secondID)?.transicionEntrada?.tipo, .fundidoNegro)
        workspace.redo()
        XCTAssertEqual(workspace.montaje.clip(secondID)?.transicionEntrada?.tipo, .fundidoBlanco)
        workspace.fijarTransicion(secondID, tipo: .empuje, duracion: 12)
        let push = try await sampleProgram(workspace, at: transitionFrame)
        let pushEffects = try programInstruction(workspace, at: transitionFrame).efectosPorCapa.values
        XCTAssertEqual(pushEffects.compactMap { $0.transicion?.tipo }, [.empuje, .empuje])
        let pushPixel = try centerPixel(push)
        XCTAssertGreaterThan(pushPixel.prefix(3).reduce(0, +), 35)
        XCTAssertLessThan(pushPixel.prefix(3).reduce(0, +), 680)

        workspace.fijarTransicion(secondID, tipo: .disolucion, duracion: 1_000)
        XCTAssertEqual(workspace.montaje.clip(secondID)?.transicionEntrada?.duracion, clips[1].duracion / 2)
        XCTAssertEqual(workspace.status, "已按相邻片段的长度缩短转场。")
        let dissolve = try await sampleProgram(workspace, at: transitionFrame)
        XCTAssertNotEqual(try centerPixel(dissolve), pushPixel)

        workspace.modificarClip(firstID) {
            $0.lutDeColor = "classic-bw.cube"
            $0.intensidadDeLUT = 1
        }
        XCTAssertTrue(try programInstruction(workspace, at: 15).efectosPorCapa.values.contains {
            $0.lut == "classic-bw.cube" && $0.intensidadDeLUT == 1
        })
        let preview = try await sampleProgram(workspace, at: 15)
        let sampledPreview = try centerPixel(preview)
        let channels = sampledPreview.prefix(3)
        XCTAssertLessThan(abs((channels.max() ?? 0) - (channels.min() ?? 0)), 14)

        let project = root.appendingPathComponent("vertical.editorcito")
        try workspace.saveProject(at: project)
        let reopened = EditorState(library: library, draftDirectory: root.appendingPathComponent("Reopen"))
        await reopened.cargarProyecto(desde: project)
        XCTAssertEqual(reopened.montaje.clip(firstID)?.lutDeColor, "classic-bw.cube")
        XCTAssertEqual(reopened.montaje.clip(firstID)?.intensidadDeLUT, 1)
        XCTAssertEqual(reopened.montaje.encuadre, .vertical)
        XCTAssertEqual(reopened.montaje.relleno, .desenfoque)
        let file = root.appendingPathComponent("vertical.mp4")
        reopened.exportMovie(preset: .vertical, to: file)
        try await waitForExport(reopened)
        let currentItem = try XCTUnwrap(reopened.player.currentItem)
        XCTAssertEqual(reopened.montaje.clip(secondID)?.transicionEntrada?.tipo, .disolucion)
        for offset in [1, 6, 11] as [Int64] {
            let time = clips[1].inicio + offset
            let transitionPreview = try await readDisplayFrame(
                in: currentItem.asset, composition: currentItem.videoComposition, frame: time, timebase: reopened.timebase
            )
            let transitionExport = try await readDisplayFrame(in: AVURLAsset(url: file), frame: time, timebase: reopened.timebase)
            let displayed = try centerPixel(transitionPreview)
            let exported = try centerPixel(transitionExport)
            for index in 0..<3 {
                XCTAssertLessThan(abs(displayed[index] - exported[index]), 18,
                                  "transition frame \(time): preview \(displayed), export \(exported)")
            }
        }
        let expectedFrame = try await readDisplayFrame(
            in: currentItem.asset, composition: currentItem.videoComposition, frame: 15, timebase: reopened.timebase
        )
        let frame = try await readDisplayFrame(in: AVURLAsset(url: file), frame: 15, timebase: reopened.timebase)
        try attachFrame(expectedFrame, named: "novacut-vertical-preview")
        try attachFrame(frame, named: "novacut-vertical-decoded")
        XCTAssertEqual([frame.width, frame.height], [1080, 1920])
        let expectedDisplay = try centerPixel(expectedFrame)
        let sampledExport = try centerPixel(frame)
        for index in 0..<3 {
            XCTAssertLessThan(abs(expectedDisplay[index] - sampledExport[index]), 15,
                              "preview \(expectedDisplay), export \(sampledExport)")
        }
    }

    @MainActor
    private func programInstruction(_ workspace: EditorState, at frame: Int64) throws -> InstruccionConColor {
        let videoComposition = try XCTUnwrap(workspace.player.currentItem?.videoComposition)
        let time = workspace.timebase.tiempo(frame)
        let instruction = videoComposition.instructions.first { CMTimeRangeContainsTime($0.timeRange, time: time) }
        return try XCTUnwrap(instruction as? InstruccionConColor)
    }

    @MainActor
    private func sampleProgram(_ workspace: EditorState, at frame: Int64) async throws -> CGImage {
        let item = try XCTUnwrap(workspace.player.currentItem)
        let generator = AVAssetImageGenerator(asset: item.asset)
        generator.videoComposition = item.videoComposition
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        return try await CapturadorDeFrames.generarImagen(con: generator, en: workspace.timebase.tiempo(frame)).image
    }

    @MainActor
    private func readDisplayFrame(
        in asset: AVAsset, composition: AVVideoComposition? = nil, frame: Int64, timebase: Timebase
    ) async throws -> CGImage {
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let reader = try AVAssetReader(asset: asset)
        let requested = timebase.tiempo(frame)
        reader.timeRange = CMTimeRange(start: requested, duration: timebase.tiempo(1))
        let settings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        let output: AVAssetReaderOutput
        if let composition {
            let composed = AVAssetReaderVideoCompositionOutput(videoTracks: tracks, videoSettings: settings)
            composed.videoComposition = composition
            output = composed
        } else {
            output = AVAssetReaderTrackOutput(track: try XCTUnwrap(tracks.first), outputSettings: settings)
        }
        _ = try XCTUnwrap(reader.canAdd(output) ? true : nil)
        let provider = reader.outputProvider(for: output)
        try reader.start()
        defer { if reader.status == .reading { reader.cancelReading() } }
        let next = try await provider.next()
        let sample = try XCTUnwrap(next, String(describing: reader.error))
        XCTAssertEqual(CMTimeCompare(sample.outputPresentationTimeStamp, requested), 0)

        // Decode both paths through the same color-managed conversion from the native pixel buffers.
        let srgb = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        return try sample.withUnsafeSampleBuffer { buffer in
            let pixels = try XCTUnwrap(CMSampleBufferGetImageBuffer(buffer))
            let image = CIImage(cvPixelBuffer: pixels)
            let transfer = CVBufferCopyAttachment(pixels, kCVImageBufferTransferFunctionKey, nil)
            NSLog("NovaCut display %@ frame %lld, transfer %@", composition == nil ? "movie" : "program", frame,
                  String(describing: transfer))
            return try XCTUnwrap(CIContext().createCGImage(image, from: image.extent, format: .RGBA8, colorSpace: srgb))
        }
    }

    private func attachFrame(_ image: CGImage, named name: String) throws {
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let evidence = XCTAttachment(data: data as Data, uniformTypeIdentifier: "public.png")
        evidence.name = name
        evidence.lifetime = .deleteOnSuccess
        add(evidence)
    }

    private func centerPixel(_ image: CGImage, verticalFraction: Double = 0.5) throws -> [Int] {
        let y = Int(Double(image.height) * verticalFraction)
        let sampled = try XCTUnwrap(image.cropping(to: CGRect(x: image.width / 2, y: y, width: 1, height: 1)))
        var pixel = [UInt8](repeating: 0, count: 4)
        let copied = pixel.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(
                data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(sampled, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        XCTAssertTrue(copied)
        return pixel.map(Int.init)
    }

    @MainActor
    func testMissingLocalCopiesRelinkAndCorruptPrimaryDraftFallsBack() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appendingPathComponent("Relocated")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let drafts = root.appendingPathComponent("Drafts")
        let workspace = EditorState(library: library, draftDirectory: drafts)
        let source = try videoFixtures()
        let importing = try XCTUnwrap(workspace.importURLs(source))
        await importing.value
        XCTAssertEqual(workspace.media.count, 2)
        let timeline = workspace.montaje
        let project = root.appendingPathComponent("edits.editorcito")
        try workspace.saveProject(at: project)
        XCTAssertTrue(workspace.flushDraft())
        for (local, original) in zip(workspace.media, source) {
            let relocated = folder.appendingPathComponent(original.lastPathComponent)
            try FileManager.default.moveItem(at: local.url, to: relocated)
            XCTAssertEqual(try Data(contentsOf: relocated), try Data(contentsOf: original))
        }
        try Data("corrupted draft".utf8).write(to: drafts.appendingPathComponent("current.editorcito"))
        let reopened = EditorState(library: library, draftDirectory: drafts)
        await reopened.restoreDraft()
        XCTAssertEqual(reopened.montaje, timeline)
        XCTAssertTrue(reopened.hayMediosOffline)
        let count = await reopened.relinkMissingMedia(in: folder)
        XCTAssertEqual(count, 2)
        XCTAssertFalse(reopened.hayMediosOffline)
        XCTAssertEqual(reopened.media.map(\.id), workspace.media.map(\.id))
        XCTAssertEqual(reopened.montaje, timeline)
    }

    @MainActor
    func testMixedImportRetimeFreezeAndAtomicExportRecovery() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let videos = try videoFixtures()
        let corrupt = root.appendingPathComponent("corrupt.mov")
        try Data("unreadable".utf8).write(to: corrupt)
        let absent = root.appendingPathComponent("missing.mp4")
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let workspace = EditorState(library: library, draftDirectory: root.appendingPathComponent("Drafts"))
        let pending = try XCTUnwrap(workspace.importURLs([videos[0], corrupt, absent, videos[1]]))
        await pending.value
        XCTAssertTrue(workspace.status.contains(corrupt.lastPathComponent))
        XCTAssertTrue(workspace.status.contains(absent.lastPathComponent))
        let videoTrack = try XCTUnwrap(workspace.montaje.pistasDeVideo.last)
        XCTAssertEqual(videoTrack.clips.count, 2)
        for (index, clip) in videoTrack.clips.enumerated() {
            let media = try await library.load(id: MediaID(rawValue: clip.mediaID))
            let url = try XCTUnwrap(media?.sourceURL)
            XCTAssertNotEqual(url, videos[index])
            XCTAssertEqual(try Data(contentsOf: url), try Data(contentsOf: videos[index]))
        }

        workspace.fijarVelocidad(videoTrack.clips[0].id, 0.5)
        workspace.fijarVelocidad(videoTrack.clips[1].id, 2)
        XCTAssertEqual(workspace.duracionEnFrames, 150)
        let retimed = try XCTUnwrap(workspace.montaje.pista(videoTrack.id))
        XCTAssertEqual(retimed.clips.map(\.duracion), [120, 30])
        XCTAssertEqual(workspace.originalSoundTrack?.clips.map(\.duracion), [120, 30])
        let beforeMicrophone = workspace.montaje
        let permission = try XCTUnwrap(workspace.startVoiceRecording { false })
        await permission.value
        XCTAssertEqual(workspace.montaje, beforeMicrophone)
        XCTAssertFalse(workspace.isRecording)
        XCTAssertTrue(workspace.status.contains("未获授权"))
        workspace.seleccionarClip(retimed.clips[0].id)
        workspace.seek(toFrame: 30)
        workspace.freezeAtPlayhead()
        XCTAssertEqual(workspace.duracionEnFrames, 180)
        let freeze = try XCTUnwrap(workspace.montaje.pista(videoTrack.id)?.clips.first { $0.velocidad == 0 })
        XCTAssertEqual(freeze.inicio, 30)
        XCTAssertEqual(freeze.duracion, 30)
        XCTAssertEqual(freeze.entradaEnOrigen, 15)
        workspace.undo()
        XCTAssertEqual(workspace.montaje.pista(videoTrack.id), retimed)
        workspace.redo()
        XCTAssertEqual(workspace.duracionEnFrames, 180)
        workspace.setFraming(.horizontal)

        let outputs = root.appendingPathComponent("Outputs")
        try FileManager.default.createDirectory(at: outputs, withIntermediateDirectories: false)
        let project = outputs.appendingPathComponent("edit.editorcito")
        let output = outputs.appendingPathComponent("edit.mp4")
        try workspace.saveProject(at: project)
        let saved = try Data(contentsOf: project)
        let reopened = EditorState(library: library, draftDirectory: root.appendingPathComponent("Reopened"))
        await reopened.cargarProyecto(desde: project)
        XCTAssertEqual(reopened.montaje, workspace.montaje)
        XCTAssertEqual(reopened.duracionEnFrames, 180)
        XCTAssertEqual(reopened.montaje.clip(freeze.id), freeze)
        workspace.exportMovie(preset: .mp4, to: output)
        try await waitForExport(workspace)
        let first = try Data(contentsOf: output)
        let evidence = XCTAttachment(data: first, uniformTypeIdentifier: "public.mpeg-4")
        evidence.name = "novacut-retime-frame-clock"
        evidence.lifetime = .deleteOnSuccess
        add(evidence)
        let asset = AVURLAsset(url: output)
        let duration = try await asset.load(.duration)
        let video = try await asset.loadTracks(withMediaType: .video)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(duration.seconds, 6, accuracy: 1.0 / 30)
        XCTAssertEqual(video.count, 1)
        XCTAssertEqual(audio.count, 1)
        let videoTrackOnDisk = try XCTUnwrap(video.first)
        let audioTrackOnDisk = try XCTUnwrap(audio.first)
        let reader = try AVAssetReader(asset: asset)
        let samples = AVAssetReaderTrackOutput(track: videoTrackOnDisk, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        ])
        _ = try XCTUnwrap(reader.canAdd(samples) ? true : nil)
        let decodedFrames = reader.outputProvider(for: samples)
        try reader.start()
        var timecodes: [CMTime] = []
        while let sample = try await decodedFrames.next() {
            timecodes.append(sample.outputPresentationTimeStamp)
        }
        XCTAssertEqual(reader.status, .completed, String(describing: reader.error))
        XCTAssertEqual(timecodes.count, 180)
        var mismatched: [String] = []
        for (index, timecode) in timecodes.enumerated() {
            let expected = workspace.timebase.tiempo(Int64(index))
            if CMTimeCompare(timecode, expected) != 0 {
                mismatched.append("\(index): \(timecode.value)/\(timecode.timescale) instead of \(expected.value)/\(expected.timescale)")
            }
        }
        XCTAssertTrue(mismatched.isEmpty, mismatched.prefix(12).joined(separator: "\n"))
        let audioRange = try await audioTrackOnDisk.load(.timeRange)
        XCTAssertEqual(audioRange.start.seconds, 0, accuracy: 1.0 / 30)
        XCTAssertEqual(audioRange.duration.seconds, 6, accuracy: 1.0 / 30)

        let currentItem = try XCTUnwrap(reopened.player.currentItem)
        let boundaryFrames: [Int64] = [29, 30, 59, 60, 149, 150, 179]
        for frameNumber in boundaryFrames {
            let preview = try await readDisplayFrame(
                in: currentItem.asset, composition: currentItem.videoComposition, frame: frameNumber, timebase: workspace.timebase
            )
            let decoded = try await readDisplayFrame(in: asset, frame: frameNumber, timebase: workspace.timebase)
            let expectedPixel = try centerPixel(preview)
            let actualPixel = try centerPixel(decoded)
            for channel in 0..<3 {
                XCTAssertLessThan(abs(expectedPixel[channel] - actualPixel[channel]), 18,
                                  "frame \(frameNumber), preview \(expectedPixel), export \(actualPixel)")
            }
        }

        workspace.exportMovie(preset: .mp4, to: output)
        workspace.cancelarExportacion()
        try await waitForExport(workspace)
        XCTAssertEqual(try Data(contentsOf: output), first)

        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: outputs.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: outputs.path) }
        XCTAssertThrowsError(try workspace.saveProject(at: project))
        workspace.exportMovie(preset: .mp4, to: output)
        try await waitForExport(workspace)
        XCTAssertEqual(try Data(contentsOf: project), saved)
        XCTAssertEqual(try Data(contentsOf: output), first)
        XCTAssertFalse(try FileManager.default.contentsOfDirectory(atPath: outputs.path).contains { $0.hasSuffix(".part") })
    }

    @MainActor
    func testPlaybackResetsStateWhenItemReachesEndOrPaused() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let library = MediaLibrary(directory: root.appendingPathComponent("Media"))
        let workspace = EditorState(library: library, draftDirectory: root.appendingPathComponent("Drafts"))
        let source = try XCTUnwrap(try videoFixtures().first)
        let importTask = try XCTUnwrap(workspace.importURLs([source]))
        await importTask.value

        let currentItem = try XCTUnwrap(workspace.player.currentItem)
        workspace.seek(to: max(0, workspace.timelineDuration - 0.15))
        workspace.togglePlayback()
        XCTAssertTrue(workspace.isPlaying)

        let naturalEndDeadline = ContinuousClock.now + .seconds(5)
        while workspace.isPlaying, ContinuousClock.now < naturalEndDeadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertFalse(workspace.isPlaying)
        XCTAssertEqual(workspace.playbackRate, 0)
        XCTAssertEqual(workspace.playhead, workspace.timelineDuration, accuracy: 0.1)

        workspace.seek(to: 0)
        workspace.togglePlayback()
        XCTAssertTrue(workspace.isPlaying)
        NotificationCenter.default.post(name: AVPlayerItem.didPlayToEndTimeNotification, object: currentItem)
        let notificationDeadline = ContinuousClock.now + .seconds(2)
        while workspace.isPlaying, ContinuousClock.now < notificationDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(workspace.isPlaying)
        XCTAssertEqual(workspace.playbackRate, 0)
        XCTAssertEqual(workspace.player.rate, 0)

        workspace.seek(to: 0)
        workspace.togglePlayback()
        XCTAssertTrue(workspace.isPlaying)
        workspace.pause()
        XCTAssertFalse(workspace.isPlaying)
        XCTAssertEqual(workspace.playbackRate, 0)
        XCTAssertEqual(workspace.player.rate, 0)
    }

    @MainActor
    private func waitForExport(_ workspace: EditorState) async throws {
        let deadline = ContinuousClock.now + .seconds(25)
        while workspace.isExporting, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(15))
        }
        XCTAssertFalse(workspace.isExporting, workspace.status)
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    }

    private func videoFixtures() throws -> [URL] {
        let bundle = Bundle(for: Self.self)
        return try [("source-a", "mov"), ("source-b", "mp4")].map { name, ext in
            try XCTUnwrap(bundle.url(forResource: name, withExtension: ext, subdirectory: "VideoEditorFixtures"))
        }
    }
}
