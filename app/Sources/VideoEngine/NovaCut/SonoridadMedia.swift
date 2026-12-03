// Adapted from MIT-licensed NovaCut (722178133bc8d82592ddc093382511e3e8e591b2).
import AudioToolbox
import AVFoundation
import CoreMedia
import Foundation

enum ErrorDeSonoridadMedia: LocalizedError {
    case sinAudio
    case lecturaFallida(String)

    var errorDescription: String? {
        switch self {
        case .sinAudio: "没有可供分析的音频。"
        case .lecturaFallida(let detalle): "无法分析音频：\(detalle)"
        }
    }
}

enum SonoridadMedia {

    @concurrent
    static func measureTimeline(
        _ timeline: LineaDeTiempo,
        sourceURLs: [UUID: URL],
        waveforms: [UUID: [Float]],
        canvas: CGSize? = nil,
        timeRange: CMTimeRange? = nil
    ) async throws -> (medida: MedidaDeSonoridad, curva: [Double]) {
        var sources: [UUID: MedioResuelto] = [:]
        for (identity, url) in sourceURLs {
            try Task.checkCancellation()
            sources[identity] = try await MedioResuelto.cargar(id: identity, url: url)
        }
        let prepared = await ConformadorVFR.preparar(medios: sources, para: timeline.timebase)
        guard prepared.fallos.isEmpty else { throw ErrorDeConformadoVFR.incompleto(prepared.fallos) }
        let render = ConstructorDeMontaje.construir(
            timeline, medios: prepared.medios, tamanoDeSalida: canvas, formasDeOnda: waveforms
        )
        return try medirConCurva(render, timeRange: timeRange)
    }

    static func medir(_ render: MontajeRenderizable, timeRange: CMTimeRange? = nil) throws -> MedidaDeSonoridad {
        try medirConCurva(render, timeRange: timeRange).medida
    }

    static func medirConCurva(
        _ render: MontajeRenderizable,
        timeRange: CMTimeRange? = nil
    ) throws -> (medida: MedidaDeSonoridad, curva: [Double]) {
        try medirConCurva(
            composicion: render.composicion,
            mezcla: render.mezclaDeAudio,
            timeRange: timeRange
        )
    }

    static func medir(
        composicion: AVMutableComposition,
        mezcla: AVMutableAudioMix?,
        timeRange: CMTimeRange? = nil
    ) throws -> MedidaDeSonoridad {
        try medirConCurva(composicion: composicion, mezcla: mezcla, timeRange: timeRange).medida
    }

    static func medirConCurva(
        composicion: AVMutableComposition,
        mezcla: AVMutableAudioMix?,
        timeRange: CMTimeRange? = nil
    ) throws -> (medida: MedidaDeSonoridad, curva: [Double]) {
        let pistas = composicion.tracks(withMediaType: .audio)
        guard !pistas.isEmpty else { throw ErrorDeSonoridadMedia.sinAudio }

        let lector = try AVAssetReader(asset: composicion)
        if let timeRange { lector.timeRange = timeRange }
        let ajustes: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let salida = AVAssetReaderAudioMixOutput(audioTracks: pistas, audioSettings: ajustes)
        salida.audioMix = mezcla
        guard lector.canAdd(salida) else { throw ErrorDeSonoridadMedia.sinAudio }
        lector.add(salida)
        guard lector.startReading() else {
            throw ErrorDeSonoridadMedia.lecturaFallida(lector.error?.localizedDescription ?? "无法读取混音。")
        }

        var medidor: MedidorDeSonoridad?
        defer { lector.cancelReading() }

        while let buffer = salida.copyNextSampleBuffer() {
            try Task.checkCancellation()
            let marcos = CMSampleBufferGetNumSamples(buffer)
            guard marcos > 0,
                  let descripcion = CMSampleBufferGetFormatDescription(buffer),
                  let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(descripcion)
            else { continue }

            let canales = Int(asbd.pointee.mChannelsPerFrame)
            let frecuencia = asbd.pointee.mSampleRate
            guard canales > 0, frecuencia > 0 else { continue }

            if medidor == nil {
                medidor = MedidorDeSonoridad(
                    frecuencia: frecuencia,
                    canales: canales,
                    pesos: Self.pesosDeLaDisposicion(descripcion, canales: canales)
                )
            }

            guard let bloque = CMSampleBufferGetDataBuffer(buffer) else { continue }
            let bytes = marcos * canales * MemoryLayout<Float>.size
            guard CMBlockBufferGetDataLength(bloque) >= bytes else { continue }

            var muestras = [Float](repeating: 0, count: marcos * canales)
            let estado = muestras.withUnsafeMutableBytes { destino in
                CMBlockBufferCopyDataBytes(
                    bloque,
                    atOffset: 0,
                    dataLength: bytes,
                    destination: destino.baseAddress!
                )
            }
            guard estado == kCMBlockBufferNoErr else { continue }
            medidor?.procesar(entrelazado: muestras)
        }

        guard lector.status != .failed else {
            throw ErrorDeSonoridadMedia.lecturaFallida(lector.error?.localizedDescription ?? "音频读取中断。")
        }
        guard let medidor else { throw ErrorDeSonoridadMedia.sinAudio }
        let curva = medidor.curvaMomentanea()
        return (medidor.finalizar(), curva)
    }

    static func pesosDeLaDisposicion(
        _ descripcion: CMFormatDescription?,
        canales: Int
    ) -> [Double]? {
        guard let descripcion else { return nil }
        var tamanoDelLayout = 0
        guard let layout = CMAudioFormatDescriptionGetChannelLayout(descripcion, sizeOut: &tamanoDelLayout) else { return nil }

        if let fijos = pesosDeTagConocido(layout.pointee.mChannelLayoutTag, canales: canales) {
            return fijos
        }

        let contadas = Int(layout.pointee.mNumberChannelDescriptions)
        guard contadas == canales, canales > 0 else { return nil }
        var pesos = [Double](repeating: 1.0, count: canales)
        let offset = MemoryLayout<AudioChannelLayout>.offset(of: \AudioChannelLayout.mChannelDescriptions) ?? 0
        guard offset > 0,
              tamanoDelLayout >= offset + canales * MemoryLayout<AudioChannelDescription>.stride else { return nil }
        let descripciones = UnsafeRawPointer(layout)
            .advanced(by: offset)
            .assumingMemoryBound(to: AudioChannelDescription.self)
        for i in 0..<canales {
            switch descripciones[i].mChannelLabel {
            case kAudioChannelLabel_LFEScreen, kAudioChannelLabel_LFE2:
                pesos[i] = 0
            case kAudioChannelLabel_LeftSurround, kAudioChannelLabel_RightSurround,
                 kAudioChannelLabel_CenterSurround,
                 kAudioChannelLabel_LeftSurroundDirect, kAudioChannelLabel_RightSurroundDirect,
                 kAudioChannelLabel_RearSurroundLeft, kAudioChannelLabel_RearSurroundRight:
                pesos[i] = 1.41
            default:
                pesos[i] = 1.0
            }
        }
        return pesos
    }

    private static func pesosDeTagConocido(_ tag: AudioChannelLayoutTag, canales: Int) -> [Double]? {
        switch tag {
        case kAudioChannelLayoutTag_MPEG_5_1_A,
             kAudioChannelLayoutTag_MPEG_5_1_D,
             kAudioChannelLayoutTag_AudioUnit_5_1:
            return canales == 6 ? [1, 1, 1, 0, 1.41, 1.41] : nil
        case kAudioChannelLayoutTag_MPEG_5_1_B,
             kAudioChannelLayoutTag_MPEG_5_1_C:
            return canales == 6 ? [1, 1, 1, 1.41, 1.41, 0] : nil
        case kAudioChannelLayoutTag_MPEG_7_1_A:
            return canales == 8 ? [1, 1, 1, 0, 1.41, 1.41, 1, 1] : nil
        default:
            return nil
        }
    }
}
