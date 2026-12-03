// Adapted from MIT-licensed NovaCut (722178133bc8d82592ddc093382511e3e8e591b2).
import AVFoundation
import CryptoKit
import CoreVideo
import Foundation

struct ResultadoDeConformadoVFR {
    let medios: [UUID: MedioResuelto]
    let conformados: Int
    let fallos: [String]
}

enum ErrorDeConformadoVFR: LocalizedError {
    case sinVideo
    case sinCache
    case exportacion(String)
    case cacheInvalida
    case incompleto([String])

    var errorDescription: String? {
        switch self {
        case .sinVideo:
            return "可变帧率素材中没有可用的视频轨道。"
        case .sinCache:
            return "无法创建恒定帧率缓存文件夹。"
        case .exportacion(let detalle):
            return "无法转换可变帧率素材：\(detalle)"
        case .cacheInvalida:
            return "恒定帧率缓存文件不完整或无法播放。"
        case .incompleto(let fallos):
            return "素材尚未完成帧率转换，已停止导出："
                + fallos.joined(separator: " · ")
        }
    }
}

enum ConformadorVFR {

    static func preparar(
        medios: [UUID: MedioResuelto],
        para timebase: Timebase,
        isolation: isolated (any Actor)? = #isolation
    ) async -> ResultadoDeConformadoVFR {
        var preparados = medios
        var conformados = 0
        var fallos: [String] = []

        for medio in medios.values.sorted(by: { $0.id.uuidString < $1.id.uuidString }) {
            guard !Task.isCancelled else { break }
            guard medio.esVFR, medio.tieneVideo else { continue }
            if medio.timebaseDeMontaje == timebase,
               medio.estaConformado {
                continue
            }
            do {
                preparados[medio.id] = try await preparar(medio, para: timebase)
                conformados += 1
            } catch is CancellationError {
                break
            } catch {
                fallos.append("\(medio.url.lastPathComponent)：\(error.localizedDescription)")
            }
        }

        return ResultadoDeConformadoVFR(medios: preparados, conformados: conformados, fallos: fallos)
    }

    static func preparar(
        _ medio: MedioResuelto, para timebase: Timebase, isolation: isolated (any Actor)? = #isolation
    ) async throws -> MedioResuelto {
        try Task.checkCancellation()
        guard medio.esVFR, medio.tieneVideo else { return medio }
        if medio.timebaseDeMontaje == timebase,
           medio.estaConformado {
            return medio
        }

        let cache = try urlDeCache(para: medio, timebase: timebase)
        if FileManager.default.fileExists(atPath: cache.path),
           let preparado = try? await cargarCache(cache, sobre: medio, timebase: timebase) {
            return preparado
        }

        do {
            try await generarCache(en: cache, origen: medio.url, id: medio.id, timebase: timebase)
        } catch {
            try Task.checkCancellation()
            if let existente = try? await cargarCache(cache, sobre: medio, timebase: timebase) {
                return existente
            }
            throw error
        }
        return try await cargarCache(cache, sobre: medio, timebase: timebase)
    }

    private static func cargarCache(
        _ url: URL,
        sobre medio: MedioResuelto,
        timebase: Timebase,
        isolation: isolated (any Actor)? = #isolation
    ) async throws -> MedioResuelto {
        let asset = AVURLAsset(
            url: url,
            options: [
                AVURLAssetPreferPreciseDurationAndTimingKey: true,
                AVURLAssetReferenceRestrictionsKey: NSNumber(value: AVAssetReferenceRestrictions.forbidAll.rawValue),
            ]
        )
        guard try await asset.load(.isPlayable) else { throw ErrorDeConformadoVFR.cacheInvalida }
        let video = try await asset.loadTracks(withMediaType: .video).first
        let audio = try await asset.loadTracks(withMediaType: .audio).first
        let duration = try await asset.load(.duration)
        guard let video, duration.isNumeric, duration.seconds > 0 else {
            throw ErrorDeConformadoVFR.cacheInvalida
        }

        let toleranciaDeReloj = max(timebase.tiempo(1).seconds * 2, 0.05)
        let rangoDeVideo = try await video.load(.timeRange)
        let rangoOriginal = try await medio.pistaDeVideo?.load(.timeRange)
        guard rangoDeVideo.start.isNumeric,
              rangoDeVideo.duration.isNumeric,
              rangoOriginal?.start.isNumeric == true,
              rangoOriginal?.duration.isNumeric == true,
              abs(rangoDeVideo.start.seconds - (rangoOriginal?.start.seconds ?? 0)) <= toleranciaDeReloj,
              abs(rangoDeVideo.duration.seconds - (rangoOriginal?.duration.seconds ?? 0)) <= toleranciaDeReloj,
              abs(duration.seconds - medio.duracion.seconds) <= toleranciaDeReloj,
              let marcas = await MedioResuelto.marcasDePresentacion(pista: video),
              let resumen = MedioResuelto.resumenDePTS(marcas),
              resumen.esCFR(para: timebase) else {
            throw ErrorDeConformadoVFR.cacheInvalida
        }

        if let audioOriginal = medio.pistaDeAudio {
            guard let audio else { throw ErrorDeConformadoVFR.cacheInvalida }
            let rangoDeAudio = try await audio.load(.timeRange)
            let rangoOriginalDeAudio = try await audioOriginal.load(.timeRange)
            guard rangoDeAudio.start.isNumeric,
                  rangoDeAudio.duration.isNumeric,
                  rangoOriginalDeAudio.start.isNumeric,
                  rangoOriginalDeAudio.duration.isNumeric,
                  abs(rangoDeAudio.start.seconds - rangoOriginalDeAudio.start.seconds) <= toleranciaDeReloj,
                  abs(rangoDeAudio.duration.seconds - rangoOriginalDeAudio.duration.seconds) <= toleranciaDeReloj else {
                throw ErrorDeConformadoVFR.cacheInvalida
            }
        }
        return medio.conMontaje(
            asset: asset,
            video: video,
            audio: audio,
            duration: duration,
            timebase: timebase
        )
    }

    @concurrent
    private static func generarCache(en url: URL, origen: URL, id: UUID, timebase: Timebase) async throws {
        let medio = try await MedioResuelto.cargar(id: id, url: origen)
        guard let video = medio.pistaDeVideo else { throw ErrorDeConformadoVFR.sinVideo }
        guard medio.duracion.isNumeric, medio.duracion.seconds > 0,
              timebase.numerador > 0, timebase.denominador > 0 else {
            throw ErrorDeConformadoVFR.exportacion("素材时长或目标帧率无效")
        }
        let tamano = medio.tamanoNatural
        guard tamano.width.isFinite, tamano.height.isFinite,
              tamano.width > 0, tamano.height > 0 else {
            throw ErrorDeConformadoVFR.exportacion("视频尺寸无效")
        }
        let rangoDeVideo = try await video.load(.timeRange)
        guard rangoDeVideo.start.isNumeric, rangoDeVideo.duration.isNumeric,
              rangoDeVideo.duration.seconds > 0 else {
            throw ErrorDeConformadoVFR.exportacion("视频轨道时长无效")
        }
        // Use the source raster, with orientation applied only in the edit.
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = tamano
        videoComposition.frameDuration = timebase.tiempo(1)
        let instruccion = AVMutableVideoCompositionInstruction()
        instruccion.timeRange = rangoDeVideo
        let capa = AVMutableVideoCompositionLayerInstruction(assetTrack: video)
        capa.setTransform(.identity, at: .zero)
        instruccion.layerInstructions = [capa]
        videoComposition.instructions = [instruccion]

        let temporal = EscrituraAtomica.temporal(para: url)
        defer { try? FileManager.default.removeItem(at: temporal) }

        let lector = try AVAssetReader(asset: medio.asset)
        let salidaDeVideo = AVAssetReaderVideoCompositionOutput(
            videoTracks: [video],
            videoSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
        )
        salidaDeVideo.videoComposition = videoComposition
        guard lector.canAdd(salidaDeVideo) else {
            throw ErrorDeConformadoVFR.exportacion("无法读取用于转换帧率的视频轨道")
        }
        lector.add(salidaDeVideo)

        let salidaDeAudio: AVAssetReaderTrackOutput?
        let formatoDeAudio: CMFormatDescription?
        if let audio = medio.pistaDeAudio {
            let salida = AVAssetReaderTrackOutput(track: audio, outputSettings: nil)
            guard lector.canAdd(salida),
                  let formato = try await audio.load(.formatDescriptions).first else {
                throw ErrorDeConformadoVFR.exportacion("无法读取原始音频轨道")
            }
            lector.add(salida)
            salidaDeAudio = salida
            formatoDeAudio = formato
        } else {
            salidaDeAudio = nil
            formatoDeAudio = nil
        }

        let escritor = try AVAssetWriter(outputURL: temporal, fileType: .mov)
        let ancho = Int(tamano.width.rounded())
        let alto = Int(tamano.height.rounded())
        let entradaDeVideo = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.proRes422,
                AVVideoWidthKey: ancho,
                AVVideoHeightKey: alto,
            ]
        )
        guard escritor.canAdd(entradaDeVideo) else {
            throw ErrorDeConformadoVFR.exportacion("视频编码器不支持当前尺寸")
        }
        escritor.add(entradaDeVideo)
        let adaptador = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: entradaDeVideo,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: ancho,
                kCVPixelBufferHeightKey as String: alto,
            ]
        )

        let entradaDeAudio: AVAssetWriterInput?
        if let formatoDeAudio {
            let entrada = AVAssetWriterInput(
                mediaType: .audio,
                outputSettings: nil,
                sourceFormatHint: formatoDeAudio
            )
            guard escritor.canAdd(entrada) else {
                throw ErrorDeConformadoVFR.exportacion("缓存格式不支持原始音频")
            }
            escritor.add(entrada)
            entradaDeAudio = entrada
        } else {
            entradaDeAudio = nil
        }

        guard escritor.startWriting() else {
            throw ErrorDeConformadoVFR.exportacion(
                escritor.error?.localizedDescription ?? "无法创建缓存视频"
            )
        }
        escritor.startSession(atSourceTime: .zero)
        guard lector.startReading() else {
            escritor.cancelWriting()
            throw ErrorDeConformadoVFR.exportacion(
                lector.error?.localizedDescription ?? "无法开始读取素材"
            )
        }

        defer {
            if lector.status == .reading { lector.cancelReading() }
            if escritor.status == .writing { escritor.cancelWriting() }
        }

        // Keep buffer ownership and writer state on one executor. Feed audio and
        // video together because the writer may apply backpressure to either one.
        var siguienteDeVideo: CMSampleBuffer? = salidaDeVideo.copyNextSampleBuffer()
        var ultimoBuffer = siguienteDeVideo.flatMap(CMSampleBufferGetImageBuffer)
        var indiceDeFrame: Int64 = 0
        var videoTerminado = false
        var audioTerminado = entradaDeAudio == nil
        while !videoTerminado || !audioTerminado {
            try Task.checkCancellation()
            guard lector.status != .failed, escritor.status == .writing else {
                throw ErrorDeConformadoVFR.exportacion(
                    escritor.error?.localizedDescription ?? lector.error?.localizedDescription ?? "读取或编码中断"
                )
            }
            var avanzo = false
            if !videoTerminado, entradaDeVideo.isReadyForMoreMediaData {
                avanzo = true
                let tiempoDeSalida = CMTimeAdd(rangoDeVideo.start, timebase.tiempo(indiceDeFrame))
                if CMTimeCompare(tiempoDeSalida, rangoDeVideo.end) >= 0 {
                    entradaDeVideo.markAsFinished()
                    videoTerminado = true
                } else {
                    // A gap in source timestamps repeats the most recent image.
                    while let muestra = siguienteDeVideo {
                        let pts = CMSampleBufferGetPresentationTimeStamp(muestra)
                        if pts.isNumeric {
                            guard pts.seconds <= tiempoDeSalida.seconds + 1e-6 else { break }
                            ultimoBuffer = CMSampleBufferGetImageBuffer(muestra) ?? ultimoBuffer
                        }
                        siguienteDeVideo = salidaDeVideo.copyNextSampleBuffer()
                    }
                    guard let buffer = ultimoBuffer,
                          adaptador.append(buffer, withPresentationTime: tiempoDeSalida) else {
                        throw ErrorDeConformadoVFR.exportacion(
                            escritor.error?.localizedDescription ?? "无法写入恒定帧率画面"
                        )
                    }
                    indiceDeFrame += 1
                }
            }
            if !audioTerminado, let salidaDeAudio, let entradaDeAudio,
               entradaDeAudio.isReadyForMoreMediaData {
                avanzo = true
                if let muestra = salidaDeAudio.copyNextSampleBuffer() {
                    guard entradaDeAudio.append(muestra) else {
                        throw ErrorDeConformadoVFR.exportacion(
                            escritor.error?.localizedDescription ?? "无法写入原始音频"
                        )
                    }
                } else {
                    entradaDeAudio.markAsFinished()
                    audioTerminado = true
                }
            }
            if !avanzo { try await Task.sleep(for: .milliseconds(2)) }
        }

        guard lector.status != .failed else {
            throw ErrorDeConformadoVFR.exportacion(
                lector.error?.localizedDescription ?? "读取素材时发生错误"
            )
        }
        await escritor.finishWriting()
        try Task.checkCancellation()
        guard escritor.status == .completed else {
            throw ErrorDeConformadoVFR.exportacion(
                escritor.error?.localizedDescription ?? "视频缓存写入未完成"
            )
        }
        try EscrituraAtomica.instalar(temporal, en: url)
    }

    private static func carpeta() throws -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let url = base.appendingPathComponent("IOSPS/NovaCut/VFR", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            return url
        } catch {
            throw ErrorDeConformadoVFR.sinCache
        }
    }

    private static func urlDeCache(para medio: MedioResuelto, timebase: Timebase) throws -> URL {
        let valores = try? medio.url.resourceValues(forKeys: [
            .fileSizeKey,
            .contentModificationDateKey,
            .fileResourceIdentifierKey
        ])
        let identidad = [
            medio.url.standardizedFileURL.path,
            String(describing: valores?.fileResourceIdentifier),
            String(describing: valores?.fileSize),
            String(describing: valores?.contentModificationDate),
            "\(timebase.numerador)/\(timebase.denominador)/\(timebase.dropFrame ? 1 : 0)",
            "cfr-prores-v1"
        ].joined(separator: "|")
        let digest = SHA256.hash(data: Data(identidad.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
        return try carpeta().appendingPathComponent("vfr-\(digest).mov")
    }

}

extension MedioResuelto {
    func conMontaje(
        asset: AVURLAsset,
        video: AVAssetTrack,
        audio: AVAssetTrack?,
        duration: CMTime,
        timebase: Timebase
    ) -> MedioResuelto {
        MedioResuelto(
            id: id,
            url: url,
            asset: self.asset,
            pistaDeVideo: pistaDeVideo,
            pistaDeAudio: pistaDeAudio,
            duracion: duracion,
            tamanoNatural: tamanoNatural,
            transformacionPreferida: transformacionPreferida,
            fps: fps,
            esVFR: esVFR,
            assetDeMontaje: asset,
            pistaDeVideoDeMontaje: video,
            pistaDeAudioDeMontaje: audio,
            duracionDeMontaje: duration,
            timebaseDeMontaje: timebase
        )
    }
}
