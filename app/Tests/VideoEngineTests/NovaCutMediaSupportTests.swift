import AVFoundation
import CoreGraphics
import CoreVideo
import Foundation
import XCTest
@testable import VideoEngine

final class NovaCutMediaSupportTests: XCTestCase {
    func testSmartFoldersUseChineseNamesAndRealMediaProperties() {
        let variableRate = MediaBin(nombre: "智能素材箱：VFR", filtro: "VFR")
        let audio = MediaBin(nombre: "智能素材箱：Audio", filtro: "Audio")
        let ultraHD = MediaBin(nombre: "智能素材箱：4k", filtro: "4k")
        let portrait = CGSize(width: 2160, height: 3840)
        let landscape = CGSize(width: 1920, height: 1080)
        XCTAssertEqual(variableRate.displayName, "智能素材箱：可变帧率")
        XCTAssertEqual(audio.displayName, "智能素材箱：音频")
        XCTAssertEqual(ultraHD.displayName, "智能素材箱：超高清视频")
        XCTAssertEqual(MediaBin(nombre: "Smart: VFR", filtro: "VFR").displayName, "智能素材箱：可变帧率")
        XCTAssertEqual(MediaBin(nombre: "Bin 2").displayName, "素材箱 2")
        XCTAssertEqual(MediaBin(nombre: "朋友的素材").displayName, "朋友的素材")
        XCTAssertTrue(variableRate.contiene(("手机竖拍", true, false, false, portrait)))
        XCTAssertFalse(variableRate.contiene(("VFR 名称", false, false, false, landscape)))
        XCTAssertTrue(audio.contiene(("配乐", false, true, false, .zero)))
        XCTAssertFalse(audio.contiene(("Audio 名称", false, false, false, landscape)))
        XCTAssertTrue(ultraHD.contiene(("竖屏素材", false, false, false, portrait)))
        XCTAssertFalse(ultraHD.contiene(("4K 只是文件名", false, false, false, landscape)))
        XCTAssertFalse(ultraHD.contiene(("大幅照片", false, false, true, portrait)))
    }

    @MainActor
    func testConformingVariableCadencePreservesTheSourceAndReusesCache() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("variable-rate.mov")
        try await makeVideo(at: url)
        let original = try Data(contentsOf: url)
        let medium = try await MedioResuelto.cargar(id: UUID(), url: url)
        XCTAssertTrue(medium.esVFR)

        let first = try await ConformadorVFR.preparar(medium, para: .p30)
        XCTAssertTrue(first.estaConformado)
        XCTAssertEqual(first.url, url)
        XCTAssertNotEqual(first.assetParaMontaje.url, url)
        defer { try? FileManager.default.removeItem(at: first.assetParaMontaje.url) }
        let track = try XCTUnwrap(first.pistaDeVideoParaMontaje)
        let timestamps = await MedioResuelto.marcasDePresentacion(pista: track)
        let summary = try XCTUnwrap(timestamps.flatMap(MedioResuelto.resumenDePTS))
        XCTAssertTrue(summary.esCFR(para: .p30))

        let second = try await ConformadorVFR.preparar(medium, para: .p30)
        XCTAssertEqual(second.assetParaMontaje.url, first.assetParaMontaje.url)
        XCTAssertEqual(try Data(contentsOf: url), original)
    }

    func testProjectRoundTripKeepsRelativeMediaLinkAndExactTimebase() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("素材.mov")
        try Data([1]).write(to: url)
        let medium = ProyectoEditorcito.MedioGuardado(
            id: UUID(), ruta: "/原位置/素材.mov",
            rutaRelativa: ProyectoEditorcito.rutaRelativa(de: url, respectoA: folder),
            duracion: 1, ancho: 64, alto: 64, bytes: 1, fps: 23.976, vfr: false,
            nombre: "素材.mov", bin: "全部素材", subclip: nil
        )
        let timeline = LineaDeTiempo.nueva(timebase: .ntsc24)
        let document = ProyectoEditorcito(version: 2, nombre: "剪辑", medios: [medium], montaje: timeline)
        let loaded = try ProyectoEditorcito.leer(JSONEncoder().encode(document))
        let loadedMedium = try XCTUnwrap(loaded.medios.first)
        XCTAssertEqual(loaded.montaje, timeline)
        XCTAssertEqual(loadedMedium.rutaRelativa, "素材.mov")
        XCTAssertEqual(loaded.localizar(loadedMedium, carpetaDelProyecto: folder), url)
    }

    func testFrameShapeAndTransitionKeepTheirProjectValues() throws {
        var timeline = LineaDeTiempo.nueva(timebase: .p30)
        timeline.encuadre = .vertical
        timeline.relleno = .cubrir
        let videoTrack = try XCTUnwrap(timeline.pistas.first(where: { $0.tipo == .video }))
        var clip = Clip(mediaID: UUID(), nombre: "素材", inicio: 0, duracion: 30, entradaEnOrigen: 0)
        clip.transicionSalida = Transicion(tipo: .barrido, duracion: 12)
        clip.intensidadDeLUT = 0.35
        timeline.sobrescribir(clip, enPista: videoTrack.id, en: 0)
        let decoded = try JSONDecoder().decode(LineaDeTiempo.self, from: JSONEncoder().encode(timeline))
        XCTAssertEqual(decoded, timeline)
        XCTAssertEqual(ConstructorDeMontaje.tamanoSugerido(decoded, medios: [:]), CGSize(width: 1080, height: 1920))
    }

    func testNativeProjectRejectsInvalidClockAndOverlappingIdentities() throws {
        var timeline = LineaDeTiempo.nueva(timebase: .p30)
        timeline.timebase.denominador = 0
        let badClock = ProyectoEditorcito(version: 2, nombre: "损坏工程", medios: [], montaje: timeline)
        XCTAssertThrowsError(try ProyectoEditorcito.leer(JSONEncoder().encode(badClock)))

        timeline.timebase = .p30
        let id = UUID()
        let medium = ProyectoEditorcito.MedioGuardado(
            id: id, ruta: "/素材.mov", rutaRelativa: nil, duracion: 1, ancho: 64,
            alto: 64, bytes: nil, fps: 30, vfr: false, nombre: "素材", bin: nil, subclip: nil
        )
        let repeated = ProyectoEditorcito(version: 2, nombre: "重复素材", medios: [medium, medium], montaje: timeline)
        XCTAssertThrowsError(try ProyectoEditorcito.leer(JSONEncoder().encode(repeated)))
    }

    func testDuckingMapsAudibleSourceThroughTrimAndSpeed() {
        var clip = Clip(mediaID: UUID(), nombre: "解说", inicio: 100, duracion: 20, entradaEnOrigen: 10)
        clip.velocidad = 2
        let ranges = ConstructorDeMontaje.rangosAudibles(
            clip, picos: [0, 0, 0.5, 0.5, 0, 0], duracionDelMedio: 60, nivelDePista: 0
        )
        XCTAssertEqual(ranges.count, 1)
        XCTAssertEqual(ranges.first?.inicio, 105)
        XCTAssertEqual(ranges.first?.fin, 115)
    }

    @MainActor
    private func makeVideo(at url: URL) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: 64,
            AVVideoHeightKey: 64,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: 64,
            kCVPixelBufferHeightKey as String: 64,
        ])
        guard writer.canAdd(input) else {
            XCTFail("H.264 writer unavailable")
            return
        }
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        let pool = try XCTUnwrap(adaptor.pixelBufferPool)
        var buffer: CVPixelBuffer?
        XCTAssertEqual(CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer), kCVReturnSuccess)
        let pixels = try XCTUnwrap(buffer)
        CVPixelBufferLockBaseAddress(pixels, [])
        if let address = CVPixelBufferGetBaseAddress(pixels) {
            memset(address, 64, CVPixelBufferGetDataSize(pixels))
        }
        CVPixelBufferUnlockBaseAddress(pixels, [])
        for frame in 0..<45 where frame % 5 != 3 {
            let deadline = ContinuousClock.now + .seconds(3)
            while !input.isReadyForMoreMediaData, ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(5))
            }
            XCTAssertTrue(input.isReadyForMoreMediaData)
            XCTAssertTrue(adaptor.append(pixels, withPresentationTime: CMTime(value: Int64(frame), timescale: 30)))
        }
        input.markAsFinished()
        await writer.finishWriting()
        XCTAssertEqual(writer.status, .completed)
    }
}
