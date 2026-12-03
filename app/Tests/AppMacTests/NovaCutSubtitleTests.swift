import AVFoundation
import CoreGraphics
import CoreMedia
import Foundation
import MediaIO
import XCTest
@testable import VideoEngine

final class NovaCutSubtitleTests: XCTestCase {
    func testSRTUnicodeBOMWindowsLineEndingsAndNTSCFrameRoundTrip() throws {
        let srt = "1\r\n00:00:00,000 --> 00:00:01,001\r\n  生日快乐 🎂\r\n第二行\r\n\r\n\r\n2\r\n01:02:03,456 --> 01:02:04,567\r\n回忆\r\n"
        let source = Data([0xEF, 0xBB, 0xBF]) + Data(srt.utf8)
        let cues = try SubtitulosService.leerSRT(source, timebase: .ntsc30)
        XCTAssertEqual(cues.map(\.texto), ["  生日快乐 🎂\n第二行", "回忆"])
        XCTAssertEqual(cues.first?.inicio, 0)
        XCTAssertEqual(cues.first?.fin, 30)

        let updated = cues.map { cue in
            var cue = cue
            cue.texto += "！"
            return cue
        }
        let output = try SubtitulosService.escribirSRTValidado(updated, timebase: .ntsc30)
        XCTAssertTrue(output.contains("00:00:00,000 --> 00:00:01,001"))
        let reopened = try SubtitulosService.leerSRT(Data(output.utf8), timebase: .ntsc30)
        XCTAssertEqual(reopened.map(\.inicio), updated.map(\.inicio))
        XCTAssertEqual(reopened.map(\.fin), updated.map(\.fin))
        XCTAssertEqual(reopened.map(\.texto), updated.map(\.texto))
    }

    func testSRTRejectsWholeFileWhenLaterCueIsInvalid() throws {
        let first = "1\n00:00:00,000 --> 00:00:01,000\n保留中文\n\n"
        let malformed = [
            "00:61:02,000 --> 00:00:03,000",
            "00:00:02,000 --> 00:00:01,000",
            "00:00:02,000 --> 00:00:02,000",
            "00:00:02,000 --> 00:00:03,000 junk",
            "00:00:02,000 --> 00:00:03,000 --> 00:00:04,000",
            "9999999999999999:00:00,000 --> 9999999999999999:00:01,000",
            "00:00:02,000 -> 00:00:03,000",
        ]
        for range in malformed {
            let source = Data((first + "2\n" + range + "\n时间错误").utf8)
            XCTAssertThrowsError(try SubtitulosService.leerSRT(source, timebase: .p30)) { error in
                XCTAssertTrue(error.localizedDescription.contains("第 2 条"))
            }
        }
        XCTAssertThrowsError(try SubtitulosService.leerSRT(Data([0xFF, 0xFF]), timebase: .p30))
        XCTAssertThrowsError(try SubtitulosService.leerSRT(Data(" \n\n".utf8), timebase: .p30))
        XCTAssertThrowsError(try SubtitulosService.leerSRT(Data((first + "2\n00:00:03,000 --> 00:00:04,000").utf8), timebase: .p30))
    }

    @MainActor
    func testEditorSubtitleTextStyleAndInvalidImportUseSingleUndoSteps() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let editor = EditorState(library: MediaLibrary(directory: root.appendingPathComponent("Media")),
                                 draftDirectory: root.appendingPathComponent("Drafts"))
        let original = Data("1\n00:00:00,000 --> 00:00:01,000\n生日快乐 🎂\n第二行\n".utf8)
        try editor.importarSubtitulos(original)
        let cue = try XCTUnwrap(editor.montaje.subtitulos?.first)
        let imported = editor.montaje
        XCTAssertThrowsError(try editor.importarSubtitulos(original + Data("\n2\n00:00:02,000 --> 00:67:03,000\n坏字幕".utf8)))
        XCTAssertEqual(editor.montaje, imported)

        editor.editarSubtitulo(cue.id, texto: "生日快乐！\n✨")
        let edited = editor.montaje
        XCTAssertEqual(edited.subtitulos?.first?.texto, "生日快乐！\n✨")
        var style = try XCTUnwrap(SubtitulosService.estilosPredefinidos.last)
        style.nombre = "custom-\(cue.id.uuidString)"
        style.cuerpo = 80
        editor.aplicarEstiloDeSubtitulo(cue.id, estilo: style)
        let styled = editor.montaje
        XCTAssertEqual(styled.subtitulos?.first?.estilo, style.nombre)
        XCTAssertTrue(styled.estilosDeSubtitulo.contains(style))

        editor.undo()
        XCTAssertEqual(editor.montaje, edited)
        editor.undo()
        XCTAssertEqual(editor.montaje, imported)
        editor.undo()
        XCTAssertNil(editor.montaje.subtitulos)
        editor.redo()
        XCTAssertEqual(editor.montaje, imported)
        editor.redo()
        XCTAssertEqual(editor.montaje, edited)
        editor.redo()
        XCTAssertEqual(editor.montaje, styled)
    }

    func testSRTKeepsValidSubframeCueAndRefusesAmbiguousExport() throws {
        let source = Data("00:00:00,001 --> 00:00:00,002\n短字幕".utf8)
        let cue = try XCTUnwrap(SubtitulosService.leerSRT(source, timebase: .p25).first)
        XCTAssertEqual(cue.inicio, 0)
        XCTAssertEqual(cue.fin, 1)
        let valid = Subtitulo(inicio: 2, fin: 4, texto: "好")
        let invalid = Subtitulo(inicio: 4, fin: 6, texto: "第一行\n\n第三行")
        XCTAssertThrowsError(try SubtitulosService.escribirSRTValidado([valid, invalid], timebase: .p25))
        var rangeOverflow = valid
        rangeOverflow.fin = Int64.max
        XCTAssertThrowsError(try SubtitulosService.escribirSRTValidado([rangeOverflow], timebase: .p25))
    }

    func testSubtitleShiftIsAtomicAndStylePersistsInProject() throws {
        var project = LineaDeTiempo()
        let preset = try XCTUnwrap(SubtitulosService.estilosPredefinidos.first { $0.nombre == "birthday" })
        var custom = preset
        custom.nombre = "custom"
        custom.cuerpo = 88
        custom.posicion = 1
        custom.contorno = 3
        custom.opacidadDeFondo = 0.45
        project.estilosDeSubtitulo.append(custom)
        project.subtitulos = [
            Subtitulo(inicio: 5, fin: 17, texto: "生日快乐\n✨", estilo: custom.nombre),
            Subtitulo(inicio: 20, fin: 25, texto: "回忆"),
        ]
        let original = try XCTUnwrap(project.subtitulos)
        XCTAssertThrowsError(try SubtitulosService.desplazar(original, frames: -6))
        XCTAssertThrowsError(try SubtitulosService.desplazar(original, frames: Int64.max))
        let shifted = try SubtitulosService.desplazar(original, frames: 4)
        XCTAssertEqual(shifted.map(\.inicio), [9, 24])
        XCTAssertEqual(shifted.map(\.fin), [21, 29])
        XCTAssertEqual(shifted.map(\.id), original.map(\.id))
        XCTAssertEqual(SubtitulosService.buscar(original, consulta: " ✨ ").map(\.id), [original[0].id])
        let reopened = try JSONDecoder().decode(LineaDeTiempo.self, from: JSONEncoder().encode(project))
        XCTAssertEqual(reopened, project)
        let cue = try XCTUnwrap(reopened.subtitulos?.first)
        XCTAssertEqual(SubtitulosService.estilo(para: cue, estilos: reopened.estilosDeSubtitulo), custom)
    }

    func testOverlayMeasuresMultilineChineseAndHonorsSafeZone() throws {
        let canvas = CGSize(width: 1920, height: 1080)
        var style = try XCTUnwrap(SubtitulosService.estilosPredefinidos.first)
        let oneLine = try XCTUnwrap(SubtitleOverlay.render("生日快乐 🎂", estilo: style, tamano: canvas))
        let twoLines = try XCTUnwrap(SubtitleOverlay.render("生日快乐 🎂\nHappy Birthday", estilo: style, tamano: canvas))
        XCTAssertGreaterThan(twoLines.frame.height, oneLine.frame.height)
        XCTAssertEqual(twoLines.frame.midX, canvas.width / 2, accuracy: 0.5)
        XCTAssertEqual(twoLines.image.height, Int(twoLines.frame.height))
        XCTAssertGreaterThan(twoLines.frame.minY, 0)
        style.posicion = 1
        let top = try XCTUnwrap(SubtitleOverlay.render("生日快乐 🎂\nHappy Birthday", estilo: style, tamano: canvas))
        XCTAssertEqual(top.frame.height, twoLines.frame.height)
        XCTAssertGreaterThan(top.frame.minY, twoLines.frame.maxY)
        XCTAssertLessThan(top.frame.maxY, canvas.height)
    }

    @MainActor
    func testSubtitleBurnInAtExactPreviewAnd1080pMP4Frames() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(
            forResource: "source-a", withExtension: "mov", subdirectory: "VideoEditorFixtures"
        ))
        let media = try await MedioResuelto.cargar(id: UUID(), url: fixture)
        var montage = LineaDeTiempo.nueva(timebase: .p30)
        let video = try XCTUnwrap(montage.pistasDeVideo.first)
        montage.insertar(Clip(mediaID: media.id, nombre: "素材", inicio: 0, duracion: 30, entradaEnOrigen: 0),
                          enPista: video.id, en: 0)
        var style = try XCTUnwrap(SubtitulosService.estilosPredefinidos.last)
        style.color = .blanco
        style.colorDeContorno = .negro
        style.fondo = ColorDeSubtitulo(rojo: 1, verde: 0, azul: 1)
        style.opacidadDeFondo = 1
        style.cuerpo = 56
        let cue = Subtitulo(inicio: 10, fin: 20, texto: "生日快乐 🎂\n第二行字幕", estilo: style.nombre)
        montage.estilosDeSubtitulo.append(style)
        montage.subtitulos = [cue]

        let canvas = CGSize(width: 1920, height: 1080)
        let overlay = try XCTUnwrap(SubtitleOverlay.render(cue.texto, estilo: style, tamano: canvas))
        let imageRegion = CGRect(x: overlay.frame.minX, y: canvas.height - overlay.frame.maxY,
                                 width: overlay.frame.width, height: overlay.frame.height).integral
        let render = ConstructorDeMontaje.construir(montage, medios: [media.id: media], tamanoDeSalida: canvas)
        let videoComposition = try XCTUnwrap(render.composicionDeVideo)
        let preview = AVAssetImageGenerator(asset: render.composicion)
        preview.videoComposition = videoComposition
        try await assertSubtitleBoundaries(in: preview, region: imageRegion)

        let preset = PresetExportacion.mp4
        let output = root.appendingPathComponent("字幕烧录.mp4")
        let exporter = try XCTUnwrap(AVAssetExportSession(asset: render.composicion, presetName: preset.presetAV))
        exporter.videoComposition = videoComposition
        exporter.audioMix = render.mezclaDeAudio
        try await exporter.export(to: output, as: .mp4)
        try await assertSubtitleBoundaries(in: AVAssetImageGenerator(asset: AVURLAsset(url: output)), region: imageRegion)
    }

    @MainActor
    private func assertSubtitleBoundaries(in generator: AVAssetImageGenerator, region: CGRect) async throws {
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        for (frame, visible) in [(9, false), (10, true), (19, true), (20, false)] {
            let requested = Timebase.p30.tiempo(Int64(frame))
            let result = try await CapturadorDeFrames.generarImagen(con: generator, en: requested)
            XCTAssertEqual(CMTimeCompare(result.actualTime, requested), 0)
            XCTAssertEqual(result.image.width, 1920)
            XCTAssertEqual(result.image.height, 1080)
            let regionImage = try XCTUnwrap(result.image.cropping(to: region))
            let counts = try subtitlePixelCounts(in: regionImage)
            if visible {
                XCTAssertGreaterThan(counts.background, 1000, "Missing styled background at frame \(frame).")
                XCTAssertGreaterThan(counts.text, 100, "Missing subtitle glyphs at frame \(frame).")
            } else {
                XCTAssertLessThan(counts.background, 100, "Subtitle extends outside its cue at frame \(frame).")
            }
        }
    }

    private func subtitlePixelCounts(in image: CGImage) throws -> (background: Int, text: Int) {
        let colorSpace = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: colorSpace, bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        var background = 0
        var text = 0
        for row in 0..<image.height {
            for column in 0..<image.width {
                let offset = row * context.bytesPerRow + column * 4
                let (red, green, blue) = (bytes[offset], bytes[offset + 1], bytes[offset + 2])
                if red > 180, green < 70, blue > 180 { background += 1 }
                if red > 200, green > 200, blue > 200 { text += 1 }
            }
        }
        return (background, text)
    }
}
