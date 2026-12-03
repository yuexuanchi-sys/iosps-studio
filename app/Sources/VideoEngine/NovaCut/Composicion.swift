import AudioToolbox
import AVFoundation
import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreMedia
import Foundation

// Constantes de parámetros de Core Image que el módulo no reexporta.
private let kCIInputNeutral = "inputNeutral"
private let kCIInputTargetNeutral = "inputTargetNeutral"

private enum ErrorDeMedioLocal: LocalizedError {
    case archivoInvalido

    var errorDescription: String? { "请选择可读取的本地素材文件。" }
}

/// Resumen del reloj de presentación de una pista de vídeo.
///
/// Los PTS pueden llegar desordenados por los B-frames, por eso el análisis se
/// hace después de ordenar y deduplicar. Un solo hueco ya es suficiente para
/// tratar el medio como VFR: dejarlo pasar acumula un frame de deriva respecto
/// al audio aunque el porcentaje total de huecos sea insignificante.
struct ResumenDePTS: Equatable {
    let cantidadDeFrames: Int
    let deltaMediano: Double
    let desvioMaximo: Double
    let huecos: Int
    let variaciones: Int

    var esVFR: Bool {
        guard cantidadDeFrames > 1, deltaMediano > 0 else { return false }
        let cantidadDeDeltas = Double(max(1, cantidadDeFrames - 1))
        return huecos > 0 || Double(variaciones) / cantidadDeDeltas > 0.05
    }

    func esCFR(para timebase: Timebase) -> Bool {
        guard cantidadDeFrames > 1, deltaMediano > 0 else { return false }
        let esperado = timebase.tiempo(1).seconds
        let tolerancia = esperado * 0.05
        return abs(deltaMediano - esperado) <= tolerancia
            && huecos == 0
            && desvioMaximo <= tolerancia
    }
}

/// Un medio con todo lo que hace falta saber de él ya resuelto.
///
/// Se prepara una sola vez al importar porque en AVFoundation moderno leer una
/// pista es asíncrono, y montar la composición tiene que ser síncrono para poder
/// hacerse en cada cambio del montaje sin parpadeos ni condiciones de carrera.
struct MedioResuelto {
    let id: UUID
    let url: URL
    /// El asset y sus pistas se guardan resueltos. Rehacer un `AVURLAsset` por cada
    /// clip y en cada reconstrucción del montaje es lo que hace que un timeline de
    /// doscientos cortes tarde segundos en responder a un simple arrastre.
    let asset: AVURLAsset
    let pistaDeVideo: AVAssetTrack?
    let pistaDeAudio: AVAssetTrack?
    let duracion: CMTime
    let tamanoNatural: CGSize
    /// Matriz que la cámara dejó grabada para orientar la imagen. Ignorarla es la
    /// causa número uno de vídeos de móvil que salen tumbados en la exportación.
    let transformacionPreferida: CGAffineTransform
    let fps: Double
    let esVFR: Bool
    /// Intermediario CFR opcional para el montaje. El asset original se conserva
    /// arriba para el monitor de origen, relink e intercambio.
    let assetDeMontaje: AVURLAsset?
    let pistaDeVideoDeMontaje: AVAssetTrack?
    let pistaDeAudioDeMontaje: AVAssetTrack?
    let duracionDeMontaje: CMTime?
    let timebaseDeMontaje: Timebase?

    init(
        id: UUID,
        url: URL,
        asset: AVURLAsset,
        pistaDeVideo: AVAssetTrack?,
        pistaDeAudio: AVAssetTrack?,
        duracion: CMTime,
        tamanoNatural: CGSize,
        transformacionPreferida: CGAffineTransform,
        fps: Double,
        esVFR: Bool = false,
        assetDeMontaje: AVURLAsset? = nil,
        pistaDeVideoDeMontaje: AVAssetTrack? = nil,
        pistaDeAudioDeMontaje: AVAssetTrack? = nil,
        duracionDeMontaje: CMTime? = nil,
        timebaseDeMontaje: Timebase? = nil
    ) {
        self.id = id
        self.url = url
        self.asset = asset
        self.pistaDeVideo = pistaDeVideo
        self.pistaDeAudio = pistaDeAudio
        self.duracion = duracion
        self.tamanoNatural = tamanoNatural
        self.transformacionPreferida = transformacionPreferida
        self.fps = fps
        self.esVFR = esVFR
        self.assetDeMontaje = assetDeMontaje
        self.pistaDeVideoDeMontaje = pistaDeVideoDeMontaje
        self.pistaDeAudioDeMontaje = pistaDeAudioDeMontaje
        self.duracionDeMontaje = duracionDeMontaje
        self.timebaseDeMontaje = timebaseDeMontaje
    }

    var tieneVideo: Bool { pistaDeVideo != nil }
    var tieneAudio: Bool { pistaDeAudio != nil }
    var estaConformado: Bool {
        assetDeMontaje != nil
            && pistaDeVideoDeMontaje != nil
            && (!tieneAudio || pistaDeAudioDeMontaje != nil)
            && timebaseDeMontaje != nil
    }
    var assetParaMontaje: AVURLAsset { assetDeMontaje ?? asset }
    var pistaDeVideoParaMontaje: AVAssetTrack? { pistaDeVideoDeMontaje ?? pistaDeVideo }
    var pistaDeAudioParaMontaje: AVAssetTrack? { pistaDeAudioDeMontaje ?? pistaDeAudio }
    var duracionParaMontaje: CMTime { duracionDeMontaje ?? duracion }

    /// Tamaño ya orientado, que es el que ve el espectador.
    var tamanoVisible: CGSize {
        let t = tamanoNatural.applying(transformacionPreferida)
        return CGSize(width: abs(t.width), height: abs(t.height))
    }

    static func cargar(
        id: UUID, url: URL, isolation: isolated (any Actor)? = #isolation
    ) async throws -> MedioResuelto {
        guard url.isFileURL, !url.hasDirectoryPath else { throw ErrorDeMedioLocal.archivoInvalido }
        let asset = AVURLAsset(url: url, options: [
            AVURLAssetPreferPreciseDurationAndTimingKey: true,
            AVURLAssetReferenceRestrictionsKey: NSNumber(value: AVAssetReferenceRestrictions.forbidAll.rawValue),
        ])
        let duracion = try await asset.load(.duration)
        let video = try await asset.loadTracks(withMediaType: .video).first
        let audio = try await asset.loadTracks(withMediaType: .audio).first

        var tamano = CGSize.zero
        var transformacion = CGAffineTransform.identity
        var fps = 0.0
        var esVFR = false
        if let video {
            tamano = try await video.load(.naturalSize)
            transformacion = try await video.load(.preferredTransform)
            fps = Double(try await video.load(.nominalFrameRate))
            esVFR = await Self.esCadenciaVFR(pista: video)
        }
        return MedioResuelto(
            id: id, url: url, asset: asset,
            pistaDeVideo: video, pistaDeAudio: audio,
            duracion: duracion, tamanoNatural: tamano,
            transformacionPreferida: transformacion, fps: fps, esVFR: esVFR
        )
    }

    /// Detección VFR por reloj de PTS, no por metadatos. El truco clásico de
    /// comparar la duración mínima de frame contra la nominal no ve las
    /// grabaciones con caídas de frames (Screen Recording de macOS graba a 60
    /// y suelta fotogramas bajo carga: la duración mínima sigue siendo 1/60 y
    /// nadie nota nada). Se leen todos los tiempos de presentación —solo
    /// demultiplexa, no decodifica— para no perder un hueco que esté después de
    /// la ventana inicial.
    static func esCadenciaVFR(
        pista: AVAssetTrack, isolation: isolated (any Actor)? = #isolation
    ) async -> Bool {
        guard let marcas = await marcasDePresentacion(pista: pista), !marcas.isEmpty else {
            // Si no se puede inspeccionar el reloj, no se debe convertir esa
            // falta de evidencia en una falsa garantía de sincronía.
            return true
        }
        // Un clip corto con marcas regulares es CFR: con pocos frames un hueco
        // se sigue viendo. Tratarlo como VFR mandaba cualquier clip de un
        // segundo al conformado, que necesita el escalador por hardware.
        return resumenDePTS(marcas)?.esVFR ?? false
    }

    /// Lee los PTS sin decodificar imágenes. El resultado se ordena porque los
    /// samples comprimidos pueden entregarse en orden de decode y no de
    /// presentación.
    static func marcasDePresentacion(
        pista: AVAssetTrack,
        isolation: isolated (any Actor)? = #isolation
    ) async -> [Double]? {
        guard let asset = pista.asset,
              let lector = try? AVAssetReader(asset: asset) else { return nil }
        let salida = AVAssetReaderTrackOutput(track: pista, outputSettings: nil)
        guard lector.canAdd(salida) else { return nil }
        lector.add(salida)
        guard lector.startReading() else { return nil }

        var pts = [Double]()
        while lector.status == .reading, let buffer = salida.copyNextSampleBuffer() {
            let tiempo = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(buffer))
            if tiempo.isFinite { pts.append(tiempo) }
            if pts.count.isMultiple(of: 256) {
                if Task.isCancelled {
                    lector.cancelReading()
                    return nil
                }
                await Task.yield()
            }
        }
        let lecturaCompleta = lector.status == .completed
        lector.cancelReading()
        return lecturaCompleta ? pts : nil
    }

    /// Resume una lista de PTS para que la detección y la validación del
    /// intermediario compartan exactamente las mismas reglas.
    static func resumenDePTS(_ pts: [Double]) -> ResumenDePTS? {
        let ordenados = pts.filter(\.isFinite).sorted()
        guard ordenados.count > 1 else { return nil }

        var unicos = [Double]()
        unicos.reserveCapacity(ordenados.count)
        for tiempo in ordenados {
            if let ultimo = unicos.last, tiempo - ultimo <= 1e-6 { continue }
            unicos.append(tiempo)
        }
        guard unicos.count > 1 else { return nil }

        var deltas = [Double]()
        deltas.reserveCapacity(unicos.count - 1)
        for indice in 1..<unicos.count {
            let delta = unicos[indice] - unicos[indice - 1]
            if delta > 0, delta.isFinite { deltas.append(delta) }
        }
        guard !deltas.isEmpty else { return nil }

        let mediana = deltas.sorted()[deltas.count / 2]
        guard mediana > 0, mediana.isFinite else { return nil }
        let huecos = deltas.filter { $0 > mediana * 1.5 }.count
        let variaciones = deltas.filter { abs($0 - mediana) > mediana * 0.02 }.count
        let desvioMaximo = deltas.map { abs($0 - mediana) }.max() ?? .infinity
        return ResumenDePTS(
            cantidadDeFrames: unicos.count,
            deltaMediano: mediana,
            desvioMaximo: desvioMaximo,
            huecos: huecos,
            variaciones: variaciones
        )
    }

    /// Captura una imagen pequeña para identificar el medio sin decodificarlo en
    /// cada repintado de la biblioteca o del timeline.
    static func miniatura(
        _ medio: MedioResuelto, isolation: isolated (any Actor)? = #isolation
    ) async -> CGImage? {
        guard medio.tieneVideo else { return nil }
        let generador = AVAssetImageGenerator(asset: medio.asset)
        generador.appliesPreferredTrackTransform = true
        generador.maximumSize = CGSize(width: 320, height: 180)
        let segundo = max(0, min(medio.duracion.seconds / 2, medio.duracion.seconds - 0.001))
        guard segundo.isFinite else { return nil }
        return try? await generador.image(
            at: CMTime(seconds: segundo, preferredTimescale: 600)
        ).image
    }

    /// Reduce el audio a picos PCM mono para dibujar una forma de onda ligera.
    /// Lee a 8 kHz y por bloques, por lo que no carga el archivo entero en memoria.
    static func formaDeOnda(url: URL, puntos: Int = 160) async -> [Float]? {
        guard url.isFileURL, puntos > 0 else { return nil }
        let asset = AVURLAsset(url: url, options: [
            AVURLAssetReferenceRestrictionsKey: NSNumber(value: AVAssetReferenceRestrictions.forbidAll.rawValue),
        ])
        guard let pista = (try? await asset.loadTracks(withMediaType: .audio))?.first,
              let lector = try? AVAssetReader(asset: asset) else { return nil }

        let frecuencia = 8_000.0
        guard let duracion = (try? await asset.load(.duration))?.seconds else { return nil }
        guard duracion.isFinite, duracion > 0 else { return nil }

        let ajustes: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
            AVNumberOfChannelsKey: 1,
            AVSampleRateKey: frecuencia,
        ]
        let salida = AVAssetReaderTrackOutput(track: pista, outputSettings: ajustes)
        guard lector.canAdd(salida) else { return nil }
        lector.add(salida)
        guard lector.startReading() else { return nil }

        var picos = [Float](repeating: 0, count: puntos)
        defer { lector.cancelReading() }
        while let buffer = salida.copyNextSampleBuffer() {
            guard !Task.isCancelled else { return nil }
            let inicio = CMSampleBufferGetPresentationTimeStamp(buffer).seconds
            guard inicio.isFinite, let bloque = CMSampleBufferGetDataBuffer(buffer) else { continue }
            let bytes = CMBlockBufferGetDataLength(bloque)
            guard bytes >= 2 else { continue }
            var datos = [UInt8](repeating: 0, count: bytes)
            let estado = datos.withUnsafeMutableBytes { destino in
                CMBlockBufferCopyDataBytes(
                    bloque,
                    atOffset: 0,
                    dataLength: bytes,
                    destination: destino.baseAddress!
                )
            }
            guard estado == kCMBlockBufferNoErr else { continue }

            for offset in stride(from: 0, to: bytes - 1, by: 2) {
                let bits = UInt16(datos[offset]) | (UInt16(datos[offset + 1]) << 8)
                let muestra = abs(Float(Int16(bitPattern: bits))) / 32_768
                let tiempo = inicio + Double(offset / 2) / frecuencia
                let fraccion = max(0, min(1, tiempo / duracion))
                let punto = min(puntos - 1, Int(fraccion * Double(puntos)))
                picos[punto] = max(picos[punto], muestra)
            }
        }

        return lector.status == .completed ? picos : nil
    }
}

private enum CompositorError: LocalizedError {
    case sinInstruccion
    case sinFrame
    case sinBuffer

    var errorDescription: String? {
        switch self {
        case .sinInstruccion: "无法读取画面合成指令。"
        case .sinFrame: "无法读取原始画面。"
        case .sinBuffer: "无法分配画面合成缓冲区。"
        }
    }
}

/// Captura un frame del montaje tal y como se ve en el monitor.
///
/// El reproductor instala siempre un `AVPlayerItem` sobre la composición del
/// render, así que el `asset` del item nunca es un `AVURLAsset`: la única vía
/// de obtener el frame real —con su color, encuadre y capas aplicados— es
/// regenerarlo desde la propia composición con su `videoComposition`, que
/// activa el compositor custom igual que en la reproducción.
enum CapturadorDeFrames {
    static func capturarFrame(
        de composicion: AVComposition,
        videoComposition: AVMutableVideoComposition?,
        en segundo: Double,
        maximo: CGSize? = nil,
        isolation: isolated (any Actor)? = #isolation
    ) async -> CGImage? {
        guard segundo.isFinite, segundo >= 0 else { return nil }
        let generador = AVAssetImageGenerator(asset: composicion)
        generador.videoComposition = videoComposition
        generador.appliesPreferredTrackTransform = true
        if let maximo { generador.maximumSize = maximo }
        // Tolerancia cero: el frame que se pide es el que se ve en el cabezal.
        // La tolerancia por defecto (~1 s) devolvería otro fotograma y la forma
        // de onda mentiría sobre lo que está en pantalla.
        generador.requestedTimeToleranceBefore = .zero
        generador.requestedTimeToleranceAfter = .zero
        return try? await generarImagen(
            con: generador, en: CMTime(seconds: segundo, preferredTimescale: 600), isolation: isolation
        ).image
    }

    static func generarImagen(
        con generador: AVAssetImageGenerator,
        en tiempo: CMTime,
        isolation: isolated (any Actor)? = #isolation
    ) async throws -> (image: CGImage, actualTime: CMTime) {
        // El callback de AVFoundation sólo devuelve la imagen y su tiempo. La
        // composición y su generador permanecen en el dominio del solicitante.
        let resultado: Result<(CGImage, CMTime), any Error> = await withCheckedContinuation(isolation: isolation) { continuation in
            generador.generateCGImageAsynchronously(for: tiempo) { imagen, tiempoReal, error in
                if let imagen {
                    continuation.resume(returning: .success((imagen, tiempoReal)))
                } else {
                    continuation.resume(returning: .failure(error ?? CompositorError.sinFrame))
                }
            }
        }
        return try withExtendedLifetime(generador) { try resultado.get() }
    }
}

/// La instrucción de composición con el color y la LUT que hay que aplicar al tramo.
///
/// `AVMutableVideoCompositionInstruction` no lleva ni color ni LUT; el compositor
/// custom necesita saber qué corrección aplica cada tramo, y esa información viaja
/// en esta subclase. Sin color ni LUT, se comporta exactamente como la instrucción
/// normal.
final class InstruccionConColor: AVMutableVideoCompositionInstruction {
    /// Corrección del clip que manda en el tramo, o `nil` para neutro.
    var colorDeClip: ColorDeClip?
    /// Ruta al archivo `.cube` del clip que manda en el tramo, o `nil`.
    var lutDeClip: String?
    var intensidadDeLUT: Double = 1
    var sobreposiciones: [SobreposicionDeVideo] = []
    /// Efectos por capa, indexados por el trackID de su pista de composición:
    /// máscara, modo de fusión, viñeta y desenfoque de cada clip del tramo.
    var efectosPorCapa: [Int32: EfectosDeCapa] = [:]
}

/// Efectos de una capa dentro de un tramo de instrucción.
struct EfectosDeCapa {
    var modoDeFusion: ModoDeFusion = .normal
    var mascara: MascaraDeClip? = nil
    var croma: ChromaKeyDeClip? = nil
    var vignette: Double = 0
    var radioDeVignette: Double = 0.75
    var desenfoque: Double = 0
    var matrizDeFondo: CGAffineTransform?
    var color: ColorDeClip?
    var lut: String?
    var intensidadDeLUT: Double = 1
    var transicion: TransicionDeCapa?

    var tieneEfectos: Bool {
        modoDeFusion != .normal || mascara?.activa == true || croma?.esNeutro == false
            || vignette > 0.001 || desenfoque > 0.001 || matrizDeFondo != nil
            || color?.esNeutro == false || lut != nil || transicion != nil
    }
}

struct TransicionDeCapa {
    let tipo: TipoDeTransicion
    let rango: CMTimeRange
    let entrante: Bool

    func progreso(en tiempo: CMTime) -> Double {
        max(0, min(1, CMTimeSubtract(tiempo, rango.start).seconds / rango.duration.seconds))
    }
}

struct SobreposicionDeVideo {
    let imagen: CIImage
    let rango: CMTimeRange
    let fundido: Double

    func opacidad(en tiempo: CMTime) -> Float {
        guard CMTimeRangeContainsTime(rango, time: tiempo) else { return 0 }
        guard fundido > 0 else { return 1 }
        let entrada = CMTimeSubtract(tiempo, rango.start).seconds
        let salida = CMTimeSubtract(rango.end, tiempo).seconds
        return Float(max(0, min(1, min(entrada, salida) / fundido)))
    }
}

/// Componedor de capas y corrección de color por clip con `CIFilter`.
///
/// Es la única vía que aplica el color **igual en reproducción y exportación**:
/// el `customVideoCompositorClass` lo usa AVPlayer en directo y AVAssetExportSession
/// al exportar, con el mismo código. Sin esto, el color del monitor y el del
/// archivo divergirían —el fallo de los fundidos otra vez—.
///
/// Con un compositor custom activo, AVFoundation **no** compone las capas: le
/// entrega los frames de origen en bruto y el compositor debe hacerlo todo. El
/// compositor anterior tomaba solo la primera pista —cualquier clip con color
/// en el montaje hacía desaparecer las capas inferiores de todos los segmentos
/// (verificado con un experimento de dos vídeos superpuestos)—. Este compone de
/// abajo arriba con la transformación, el recorte y la opacidad de cada
/// `layerInstruction`, evaluadas en el tiempo de la petición, y aplica la
/// cadena de color sobre el compuesto.
final class CompositorDeColor: NSObject, AVVideoCompositing {

    // El contexto trabaja sin gestión de color: AVFoundation entrega BGRA en
    // bruto y el compositor nativo compone en bruto. Si Core Image convierte al
    // espacio de trabajo, los colores saturados salen con un tinte (verificado
    // comparando contra el compositor nativo) y el monitor mentiría.
    private let contexto = CIContext(options: [
        .cacheIntermediates: false,
        .workingColorSpace: NSNull(),
        .outputColorSpace: NSNull(),
    ])

    // MARK: AVVideoCompositing

    var sourcePixelBufferAttributes: [String: any Sendable]? {
        [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
    }

    var requiredPixelBufferAttributesForRenderContext: [String: any Sendable] {
        [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
    }

    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) {}

    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        guard let instruccion = request.videoCompositionInstruction as? AVMutableVideoCompositionInstruction else {
            // Una instrucción que no podemos leer: se entrega el primer frame o
            // se falla con error — nunca en silencio.
            if let trackID = request.sourceTrackIDs.first?.int32Value,
               let frame = request.sourceFrame(byTrackID: trackID) {
                request.finish(withComposedVideoFrame: frame)
            } else {
                request.finish(with: CompositorError.sinInstruccion)
            }
            return
        }
        // El color viaja en la subclase de la casa; una instrucción plana se
        // compone igual, solo sin cadena de color.
        let color = (instruccion as? InstruccionConColor)?.colorDeClip
        let lut = (instruccion as? InstruccionConColor)?.lutDeClip
        let intensidad = (instruccion as? InstruccionConColor)?.intensidadDeLUT ?? 1
        let sobreposiciones = (instruccion as? InstruccionConColor)?.sobreposiciones ?? []
        let efectosPorCapa = (instruccion as? InstruccionConColor)?.efectosPorCapa ?? [:]

        // El contrato de `AVVideoCompositing` exige terminar con `finish(...)` en
        // **cada** petición: un solo `return` sin finish deja la exportación
        // esperando un frame para siempre, sin error.
        let tiempo = request.compositionTime
        let inicioDeLaInstruccion = instruccion.timeRange.start

        // Atajo barato: una sola capa sin efectos es el propio frame de origen,
        // y el render con Core Image no aporta nada.
        if instruccion.layerInstructions.count == 1,
           let unica = instruccion.layerInstructions.first,
           unica.trackID == request.sourceTrackIDs.first?.int32Value,
           Self.transformacionDe(unica, en: tiempo, inicioDeLaInstruccion: inicioDeLaInstruccion).isIdentity,
           Self.opacidadDe(unica, en: tiempo, inicioDeLaInstruccion: inicioDeLaInstruccion) == 1,
           Self.recorteDe(unica, en: tiempo, inicioDeLaInstruccion: inicioDeLaInstruccion).isNull,
           color?.esNeutro != false,
           lut == nil,
           sobreposiciones.isEmpty,
           !(efectosPorCapa[unica.trackID]?.tieneEfectos ?? false) {
            if let frame = request.sourceFrame(byTrackID: unica.trackID) {
                request.finish(withComposedVideoFrame: frame)
                return
            }
        }

        // Fondo de la instrucción, como hace el compositor nativo.
        let rectDeRender = CGRect(origin: .zero, size: request.renderContext.size)
        let fondo: CIImage = {
            let cg = instruccion.backgroundColor ?? CGColor(red: 0, green: 0, blue: 0, alpha: 1)
            return CIImage(color: CIColor(cgColor: cg))
                .cropped(to: rectDeRender)
        }()

        // Las capas van de arriba abajo en la lista de la instrucción; se
        // componen de abajo arriba.
        var compuesta = fondo
        let tamanoDeRender = request.renderContext.size
        for capa in instruccion.layerInstructions.reversed() {
            guard request.sourceTrackIDs.contains(where: { $0.int32Value == capa.trackID }),
                  let frame = request.sourceFrame(byTrackID: capa.trackID) else { continue }
            let original = CIImage(cvPixelBuffer: frame)
            var imagen = original

            let recorte = Self.recorteDe(capa, en: tiempo, inicioDeLaInstruccion: inicioDeLaInstruccion)
            if !recorte.isNull, !recorte.isEmpty {
                imagen = imagen.cropped(to: recorte)
            }
            let transformacion = Self.transformacionDe(capa, en: tiempo, inicioDeLaInstruccion: inicioDeLaInstruccion)
            if !transformacion.isIdentity {
                imagen = imagen.transformed(by: transformacion)
            }

            // Efectos de la capa: desenfoque, viñeta y máscara se aplican antes
            // de mezclar; el modo de fusión decide cómo se compone con las de
            // debajo en vez del «encima» de siempre.
            let efectos = efectosPorCapa[capa.trackID] ?? EfectosDeCapa()
            if efectos.desenfoque > 0.001 {
                let radio = efectos.desenfoque * min(tamanoDeRender.width, tamanoDeRender.height)
                imagen = imagen.applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: radio])
            }
            if efectos.vignette > 0.001 {
                let radio = efectos.radioDeVignette * min(tamanoDeRender.width, tamanoDeRender.height) / 2
                imagen = imagen.applyingFilter("CIVignette", parameters: [
                    kCIInputRadiusKey: max(0.5, radio),
                    kCIInputIntensityKey: efectos.vignette,
                ])
            }
            if let mascara = efectos.mascara, mascara.activa {
                imagen = Self.aplicar(mascara, a: imagen, tamano: tamanoDeRender)
            }
            if let croma = efectos.croma, !croma.esNeutro {
                imagen = Self.aplicar(croma, a: imagen)
            }

            if let matriz = efectos.matrizDeFondo {
                let fondoDifuminado = original.transformed(by: matriz)
                    .clampedToExtent()
                    .applyingGaussianBlur(sigma: min(tamanoDeRender.width, tamanoDeRender.height) * 0.025)
                    .cropped(to: rectDeRender)
                imagen = imagen.composited(over: fondoDifuminado)
            }
            if let color = efectos.color, !color.esNeutro {
                imagen = Self.aplicar(color, a: imagen)
            }
            if let ruta = efectos.lut {
                imagen = Self.aplicar(lut: ruta, intensidad: efectos.intensidadDeLUT, a: imagen)
            }

            var opacidad = Self.opacidadDe(capa, en: tiempo, inicioDeLaInstruccion: inicioDeLaInstruccion)
            if let transicion = efectos.transicion {
                let progreso = transicion.progreso(en: tiempo)
                switch transicion.tipo {
                case .disolucion:
                    if transicion.entrante { opacidad *= Float(progreso) }
                case .fundidoNegro, .fundidoBlanco:
                    if !transicion.entrante {
                        compuesta = CIImage(color: transicion.tipo == .fundidoNegro ? .black : .white)
                            .cropped(to: rectDeRender)
                    }
                    opacidad *= Float(transicion.entrante ? max(0, 2 * progreso - 1) : max(0, 1 - 2 * progreso))
                case .empuje, .empujeDerecha:
                    let direction: CGFloat = transicion.tipo == .empuje ? 1 : -1
                    let desplazamiento = direction * tamanoDeRender.width * (transicion.entrante ? 1 - progreso : -progreso)
                    imagen = imagen.transformed(by: CGAffineTransform(translationX: desplazamiento, y: 0))
                case .barrido, .barridoDerecha:
                    if transicion.entrante {
                        guard progreso > 0 else { continue }
                        let width = tamanoDeRender.width * progreso
                        let start = transicion.tipo == .barrido ? 0 : tamanoDeRender.width - width
                        imagen = imagen.cropped(to: CGRect(
                            x: start, y: 0, width: width, height: tamanoDeRender.height
                        ))
                    }
                }
            }
            if opacidad < 1 {
                // El compositor nativo mezcla el frame opaco con el peso de su
                // opacidad: out = frame·α + fondo·(1−α). Los frames llegan
                // opacos (alfa 255, verificado), así que basta escalar el alfa
                // y componer: `composited(over:)` hace justo esa matemática.
                // El round-trip de premultiplicación doblaba el fundido.
                imagen = imagen.applyingFilter("CIColorMatrix", parameters: [
                    "inputAVector": CIVector(x: 0, y: 0, z: 0, w: CGFloat(opacidad)),
                ])
            }

            if let filtro = efectos.modoDeFusion.filtroCI {
                // El modo de fusión mezcla con lo ya compuesto en vez de
                // ponerse encima. La opacidad ya viaja en el alfa del frame.
                compuesta = imagen.applyingFilter(filtro, parameters: [
                    kCIInputBackgroundImageKey: compuesta,
                ])
            } else {
                compuesta = imagen.composited(over: compuesta)
            }
        }

        if let color, !color.esNeutro {
            compuesta = Self.aplicar(color, a: compuesta)
        }
        if let rutaDeLut = lut {
            compuesta = Self.aplicar(lut: rutaDeLut, intensidad: intensidad, a: compuesta)
        }
        // Draw the same timed overlays for AVPlayer and file export.
        for sobreposicion in sobreposiciones {
            let opacidad = sobreposicion.opacidad(en: tiempo)
            guard opacidad > 0 else { continue }
            var imagen = sobreposicion.imagen
            if opacidad < 1 {
                imagen = imagen.applyingFilter("CIColorMatrix", parameters: [
                    "inputAVector": CIVector(x: 0, y: 0, z: 0, w: CGFloat(opacidad)),
                ])
            }
            compuesta = imagen.composited(over: compuesta)
        }

        guard let buffer = request.renderContext.newPixelBuffer() else {
            request.finish(with: CompositorError.sinBuffer)
            return
        }
        contexto.render(compuesta, to: buffer)
        request.finish(withComposedVideoFrame: buffer)
    }

    // MARK: Evaluación de rampas

    /// Interpola la rampa de una propiedad en el tiempo pedido.
    ///
    /// El compositor nativo interpola linealmente entre los extremos de la rampa
    /// que contiene al instante; aquí se replica esa matemática. Dos detalles:
    /// una rampa de duración cero (`setTransform(at:)` del constructor, que fija
    /// un valor constante) se devuelve tal cual, y si el getter no la encuentra
    /// en el tiempo pedido se consulta el arranque de la instrucción —que es
    /// donde el constructor las fija.
    private static func valorDeRampa<T>(
        _ tiempo: CMTime,
        inicioDeLaInstruccion: CMTime,
        _ consultar: (CMTime, UnsafeMutablePointer<T>?, UnsafeMutablePointer<T>?, UnsafeMutablePointer<CMTimeRange>?) -> Bool,
        porDefecto: T,
        interpolar: (T, T, Double) -> T
    ) -> T {
        func en(_ t: CMTime) -> T? {
            var inicio = porDefecto
            var fin = porDefecto
            var rango = CMTimeRange.zero
            guard consultar(t, &inicio, &fin, &rango) else { return nil }
            if rango.duration.seconds <= 0 { return inicio }
            let s = min(max((t.seconds - rango.start.seconds) / rango.duration.seconds, 0), 1)
            return interpolar(inicio, fin, s)
        }
        return en(tiempo) ?? en(inicioDeLaInstruccion) ?? porDefecto
    }

    private static func transformacionDe(_ capa: AVVideoCompositionLayerInstruction, en tiempo: CMTime, inicioDeLaInstruccion: CMTime) -> CGAffineTransform {
        valorDeRampa(tiempo, inicioDeLaInstruccion: inicioDeLaInstruccion, capa.getTransformRamp, porDefecto: .identity) { a, b, t in
            CGAffineTransform(
                a: a.a + (b.a - a.a) * t,
                b: a.b + (b.b - a.b) * t,
                c: a.c + (b.c - a.c) * t,
                d: a.d + (b.d - a.d) * t,
                tx: a.tx + (b.tx - a.tx) * t,
                ty: a.ty + (b.ty - a.ty) * t
            )
        }
    }

    private static func opacidadDe(_ capa: AVVideoCompositionLayerInstruction, en tiempo: CMTime, inicioDeLaInstruccion: CMTime) -> Float {
        valorDeRampa(tiempo, inicioDeLaInstruccion: inicioDeLaInstruccion, capa.getOpacityRamp, porDefecto: 1) { a, b, t in
            a + (b - a) * Float(t)
        }
    }

    private static func recorteDe(_ capa: AVVideoCompositionLayerInstruction, en tiempo: CMTime, inicioDeLaInstruccion: CMTime) -> CGRect {
        valorDeRampa(tiempo, inicioDeLaInstruccion: inicioDeLaInstruccion, capa.getCropRectangleRamp, porDefecto: .null) { a, b, t in
            CGRect(
                x: a.minX + (b.minX - a.minX) * t,
                y: a.minY + (b.minY - a.minY) * t,
                width: a.width + (b.width - a.width) * t,
                height: a.height + (b.height - a.height) * t
            )
        }
    }

    /// La corrección de color encadenada, en orden fijo.
    ///
    /// El orden importa y se declara: exposición → temperatura → contraste y
    /// saturación → altas y sombras. Cambiar el orden cambia el resultado, y un
    /// editor que lo aplique en otro orden daría un color distinto al del
    /// monitor —la regla de que reproducción y exportación tienen que coincidir—.
    static func aplicar(_ color: ColorDeClip, a imagen: CIImage) -> CIImage {
        // Exposición en EV (no lineal): ±3 EV con el deslizador a ±100.
        let controles = imagen.applyingFilter("CIColorControls", parameters: [
            kCIInputBrightnessKey: Float(color.exposicion / 100 * 3) * 0.5,
            kCIInputContrastKey: Float(color.contraste / 50 + 1),
            kCIInputSaturationKey: Float(color.saturacion / 100 + 1),
        ])
        // Temperatura en kelvin alrededor del blanco de 6500 K.
        let conTemperatura = controles.applyingFilter("CITemperatureAndTint", parameters: [
            kCIInputNeutral: CIVector(x: 6500 + color.temperatura * 30, y: 0),
            kCIInputTargetNeutral: CIVector(x: 6500, y: 0),
        ])
        // Altas y sombras: una curva de 5 puntos interpolada a una tabla RGB.
        // `CIColorCurves` espera la tabla en `inputCurvesData`, no en puntos.
        let alto = Float(color.altas / 100)
        let bajo = Float(color.sombras / 100)
        let puntos: [(Float, Float)] = [
            (0, 0 + bajo * 0.35),
            (0.25, 0.25 + bajo * 0.3),
            (0.5, 0.5),
            (0.75, 0.75 + alto * 0.3),
            (1, 1 + alto * 0.35),
        ]
        let tabla = curvaDeTabla(puntos)
        let conCurvas = conTemperatura.applyingFilter("CIColorCurves", parameters: [
            "inputCurvesData": tabla as NSData,
            "inputColorSpace": CGColorSpace(name: CGColorSpace.sRGB) as Any,
        ])

        // Curvas RGB propias del clip, si las hay. La luminancia se aplica a
        // los tres canales y luego cada canal su curva —el orden del nodo de
        // curvas de Resolve—. La tabla ya viene con ese orden de `CurvasDeClip`.
        let conCurvasPropias: CIImage
        if let curvas = color.curvas, !curvas.esIdentidad {
            conCurvasPropias = conCurvas.applyingFilter("CIColorCurves", parameters: [
                "inputCurvesData": curvas.tabla as NSData,
                "inputColorSpace": CGColorSpace(name: CGColorSpace.sRGB) as Any,
            ])
        } else {
            conCurvasPropias = conCurvas
        }

        // Ruedas de color: sombras, medios y altas por canal. Cada rueda se
        // convierte en una curva de tres puntos sobre el canal; las tres curvas
        // (R, G, B) se combinan en la tabla RGB y se aplican como las curvas.
        guard let ruedas = color.ruedas, !ruedas.esNeutro else { return conCurvasPropias }
        let tablaDeRuedas = tablaDeRuedas(ruedas)
        return conCurvasPropias.applyingFilter("CIColorCurves", parameters: [
            "inputCurvesData": tablaDeRuedas as NSData,
            "inputColorSpace": CGColorSpace(name: CGColorSpace.sRGB) as Any,
        ])
    }

    /// La tabla RGB de las ruedas de color: cada canal con su curva de tres
    /// puntos (sombras, medios, altas) desplazada sobre la diagonal.
    static func tablaDeRuedas(_ ruedas: RuedasDeColor) -> Data {
        let curvas: [[(Double, Double)]] = [
            RuedasDeColor.curvaDe(ruedas.sombrasRojo, ruedas.mediosRojo, ruedas.altasRojo),
            RuedasDeColor.curvaDe(ruedas.sombrasVerde, ruedas.mediosVerde, ruedas.altasVerde),
            RuedasDeColor.curvaDe(ruedas.sombrasAzul, ruedas.mediosAzul, ruedas.altasAzul),
        ]
        var datos = Data(capacity: 256 * 3 * MemoryLayout<Float>.size)
        for i in 0..<256 {
            let x = Double(i) / 255
            for canal in 0..<3 {
                // La y de la curva es el desplazamiento: punto + desplazamiento.
                let y = min(max(x + ColorDeClip.interpolar(curvas[canal], en: x), 0), 1)
                let f = Float(y)
                datos.append(contentsOf: withUnsafeBytes(of: f) { Array($0) })
            }
        }
        return datos
    }

    /// Aplica una LUT `.cube` con `CIColorCube`.
    ///
    /// Va **después** de la cadena primaria —el orden es parte del resultado y
    /// se declara: corrección primaria primero, LUT encima—. Las LUTs se
    /// cachean por ruta; si el archivo no se puede leer o parsear, la imagen
    /// sale sin tocar (el constructor ya avisó de que la LUT no se encontró).
    static func aplicar(lut ruta: String, intensidad: Double = 1, a imagen: CIImage) -> CIImage {
        let peso = intensidad.isFinite ? max(0, min(1, intensidad)) : 1
        guard peso > 0, let ruta = ParseadorDeCubes.rutaLocal(ruta),
              let cubo = ParseadorDeCubes.cargar(ruta: ruta) else { return imagen }
        let procesada = imagen.applyingFilter("CIColorCube", parameters: [
            "inputCubeDimension": cubo.tamano,
            "inputCubeData": cubo.datos as NSData,
        ])
        guard peso < 1 else { return procesada }
        return imagen.applyingFilter("CIDissolveTransition", parameters: [
            kCIInputTargetImageKey: procesada,
            kCIInputTimeKey: peso,
        ])
    }

    /// Recorta una imagen a la forma de la máscara, con la pluma suavizando el
    /// borde.
    ///
    /// La máscara se dibuja como un gradiente en el lienzo: blanco donde se ve,
    /// negro donde no, y una transición suave de ancho `pluma` en el borde.
    /// `CIBlendWithMask` pinta `inputImage` donde la máscara es blanca y el
    /// `backgroundImage` donde es negra: con el fondo transparente, el frame
    /// queda opaco dentro de la forma y transparente fuera, y la opacidad del
    /// clip sigue funcionando encima. Invertida, la máscara se invierte y se
    /// ve todo menos la forma.
    static func aplicar(_ mascara: MascaraDeClip, a imagen: CIImage, tamano: CGSize) -> CIImage {
        let ancho = tamano.width * mascara.tamanoX
        let alto = tamano.height * mascara.tamanoY
        let centro = CGPoint(x: tamano.width * mascara.posicionX,
                             y: tamano.height * (1 - mascara.posicionY))
        let rect = CGRect(x: centro.x - ancho / 2, y: centro.y - alto / 2,
                          width: ancho, height: alto)
        let pluma = mascara.pluma * min(ancho, alto) / 2

        let forma: CIImage
        switch mascara.forma {
        case .rectangulo:
            // Esquinas redondeadas con el radio de la pluma: a pluma cero es un
            // rectángulo de esquinas vivas, y al crecer la pluma las esquinas
            // se redondean y el borde se suaviza con el desenfoque.
            // Los generadores no aceptan el inputImage de applyingFilter.
            forma = CIFilter(name: "CIRoundedRectangleGenerator", parameters: [
                "inputExtent": CIVector(cgRect: rect),
                "inputRadius": max(0, pluma),
                kCIInputColorKey: CIColor.white,
            ])!.outputImage!
                .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: pluma])
        case .elipse:
            forma = CIFilter(name: "CIRadialGradient", parameters: [
                "inputCenter": CIVector(x: centro.x, y: centro.y),
                "inputRadius0": max(0, min(ancho, alto) / 2 - pluma),
                "inputRadius1": min(ancho, alto) / 2,
                "inputColor0": CIColor(red: 1, green: 1, blue: 1, alpha: 1),
                "inputColor1": CIColor(red: 0, green: 0, blue: 0, alpha: 0),
            ])!.outputImage!
        }

        let transparente = CIImage(color: .clear).cropped(to: CGRect(origin: .zero, size: tamano))
        if mascara.invertida {
            // La máscara invertida se construye con luminancia invertida:
            // `CIBlendWithMask` mezcla por la luminancia de la máscara, así que
            // la forma se compone sobre un fondo negro opaco (blanco dentro,
            // negro fuera) y luego se invierte el color: negro dentro, blanco
            // fuera —se ve todo menos la forma, con la pluma suavizando el
            // borde en el camino.
            let fondoNegro = CIImage(color: .black).cropped(to: CGRect(origin: .zero, size: tamano))
            let sobreNegro = forma.composited(over: fondoNegro)
            let invertida = sobreNegro.applyingFilter("CIColorInvert", parameters: [:])
            return imagen.applyingFilter("CIBlendWithMask", parameters: [
                kCIInputBackgroundImageKey: transparente,
                kCIInputMaskImageKey: invertida,
            ])
        }
        return imagen.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: transparente,
            kCIInputMaskImageKey: forma,
        ])
    }

    /// Hace transparente el color de clave (pantalla verde o azul) de la capa.
    ///
    /// La señal de clave es la dominancia del canal de la pantalla sobre los
    /// otros dos: para una clave verde, `G − (R+B)/2`. Es la fórmula clásica
    /// del chroma key porque distingue la pantalla del gris (el gris da cero)
    /// y de los colores de piel (el rojo no domina el verde). Esa señal pasa
    /// por una rampa de tolerancia que decide el alfa, y el derrame del color
    /// de clave en los bordes del sujeto se suprime restando la clave
    /// proporcionalmente a lo transparente que quedó. El resultado es una
    /// imagen con alfa real: el sujeto se puede poner sobre cualquier fondo.
    static func aplicar(_ croma: ChromaKeyDeClip, a imagen: CIImage) -> CIImage {
        // Señal de clave: exceso del canal dominante de la pantalla sobre la
        // media de los otros dos. CIColorDistance no existe en macOS, y la
        // proyección simple sobre el color de clave confundía el gris con la
        // pantalla (el gris se iba con ella); la dominancia no.
        let verdeEsClave = croma.verde >= croma.rojo && croma.verde >= croma.azul
        let azulEsClave = !verdeEsClave && croma.azul >= croma.rojo
        let vector: CIVector
        if verdeEsClave {
            // salida = −0,5·R + 1·G − 0,5·B  (en el canal R, que es el que
            // luego se lleva al alfa).
            vector = CIVector(x: -0.5, y: 1, z: -0.5, w: 0)
        } else if azulEsClave {
            vector = CIVector(x: -0.5, y: -0.5, z: 1, w: 0)
        } else {
            vector = CIVector(x: 1, y: -0.5, z: -0.5, w: 0)
        }
        let senal = imagen.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": vector,
            "inputGVector": vector,
            "inputBVector": vector,
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 0),
        ])

        // La tolerancia y el suavizado se convierten en una rampa de alfa:
        // señal alta (pantalla) → transparente; señal baja (sujeto) → opaco;
        // el suavizado es la transición entre los dos.
        let tolerancia = max(0.001, min(croma.tolerancia, 0.99))
        let inicio = tolerancia
        let fin = min(tolerancia + croma.suavizado * 0.4, 1.0)
        let conRampa = senal.applyingFilter("CIColorCurves", parameters: [
            "inputCurvesData": curvaDeTabla([
                (0, 1),
                (Float(inicio), 1),
                (Float(fin), 0),
                (1, 0),
            ]) as NSData,
            "inputColorSpace": CGColorSpace(name: CGColorSpace.sRGB) as Any,
        ])

        // El alfa sale de la luminancia de la rampa (se ve la imagen donde la
        // rampa es blanca).
        let transparente = CIImage(color: .clear).cropped(to: imagen.extent)
        let conAlfa = imagen.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: transparente,
            kCIInputMaskImageKey: conRampa,
        ])

        // Suprimir derrame: restar el color de clave atenuado a los píxeles
        // que quedaron medio transparentes (el borde del sujeto). Se resta
        // con una matriz de color y se enmascara con el alfa invertido: solo
        // toca donde la pantalla aún se cuela.
        let derrame = croma.suprimirDerrame
        guard derrame > 0.001 else { return conAlfa }
        let conResta = conAlfa.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 1, y: 0, z: 0, w: 0),
            "inputGVector": CIVector(x: 0, y: 1, z: 0, w: 0),
            "inputBVector": CIVector(x: 0, y: 0, z: 1, w: 0),
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputBiasVector": CIVector(x: -CGFloat(croma.rojo * derrame), y: -CGFloat(croma.verde * derrame), z: -CGFloat(croma.azul * derrame), w: 0),
        ])
        let alfaInvertido = conRampa.applyingFilter("CIColorInvert", parameters: [:])
        return conResta.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: conAlfa,
            kCIInputMaskImageKey: alfaInvertido,
        ])
    }

    /// Interpola los puntos de control de la curva a la tabla RGB de 256 entradas
    /// que espera `CIColorCurves` (256 × 3 floats, por canal).
    static func curvaDeTabla(_ puntos: [(Float, Float)]) -> Data {
        var datos = Data(capacity: 256 * 3 * MemoryLayout<Float>.size)
        for i in 0..<256 {
            let x = Float(i) / 255
            let y: Float
            if x <= puntos[0].0 {
                y = puntos[0].1
            } else if x >= puntos[puntos.count - 1].0 {
                y = puntos[puntos.count - 1].1
            } else {
                var indice = 1
                while indice < puntos.count - 1 && puntos[indice].0 < x { indice += 1 }
                let a = puntos[indice - 1]
                let b = puntos[indice]
                let t = (x - a.0) / max(b.0 - a.0, 1e-6)
                y = a.1 + (b.1 - a.1) * t
            }
            let v = min(max(y, 0), 1)
            datos.append(contentsOf: withUnsafeBytes(of: v) { Array($0) })
            datos.append(contentsOf: withUnsafeBytes(of: v) { Array($0) })
            datos.append(contentsOf: withUnsafeBytes(of: v) { Array($0) })
        }
        return datos
    }
}

/// Un aviso del constructor del montaje, con su gravedad.
///
/// `critico` significa que el resultado que se renderiza difiere del montaje que
/// pide el usuario (un clip que no entra, un retime sin soporte); los de ajuste
/// solo recortan metraje al final de un archivo. La exportación debe preguntar
/// cuando hay críticos: exportar un montaje con un medio offline produce huecos
/// que nadie anunció.
struct AvisoDeMontaje: Equatable {
    let mensaje: String
    let critico: Bool

    init(_ mensaje: String, critico: Bool) {
        self.mensaje = mensaje
        self.critico = critico
    }
}

/// Todo lo que hay que entregarle al reproductor o al exportador.
struct MontajeRenderizable {
    let composicion: AVMutableComposition
    let composicionDeVideo: AVMutableVideoComposition?
    let mezclaDeAudio: AVMutableAudioMix?
    let tamano: CGSize
    let avisos: [AvisoDeMontaje]
    /// Firma estructural del montaje con el que se construyó: si la siguiente
    /// reconstrucción trae la misma firma, las pistas de la composición son
    /// reutilizables y solo se rehacen las instrucciones y la mezcla.
    let firma: String
    /// Pistas de vídeo ya compuestas: sus clips renderizados (con la pista de
    /// composición de cada uno) se reutilizan en la reconstrucción incremental.
    let pistasCompuestas: [(pista: Pista, clips: [ClipRenderizado])]
    let tracksDeAudio: [UUID: AVMutableCompositionTrack]

    init(
        composicion: AVMutableComposition,
        composicionDeVideo: AVMutableVideoComposition?,
        mezclaDeAudio: AVMutableAudioMix?,
        tamano: CGSize,
        avisos: [AvisoDeMontaje],
        firma: String,
        pistasCompuestas: [(pista: Pista, clips: [ClipRenderizado])],
        tracksDeAudio: [UUID: AVMutableCompositionTrack]
    ) {
        self.composicion = composicion
        self.composicionDeVideo = composicionDeVideo
        self.mezclaDeAudio = mezclaDeAudio
        self.tamano = tamano
        self.avisos = avisos
        self.firma = firma
        self.pistasCompuestas = pistasCompuestas
        self.tracksDeAudio = tracksDeAudio
    }

    var estaVacio: Bool { composicion.tracks.isEmpty }
}

/// Paneo de una pista, aplicado con un tap de audio.
///
/// `AVMutableAudioMixInputParameters` solo sabe de volumen y rampas: no tiene
/// paneo. La vía correcta es un `MTAudioProcessingTap` enganchado al parámetro de
/// la pista, que multiplica cada canal por la ganancia de su lado. Como el tap
/// viaja dentro de `mezclaDeAudio`, **el mismo código suena en la reproducción y
/// se aplica igual en la exportación** —la regla que ya costó un fallo de
/// fundidos—, y el paneo deja de ser una función muerta.
///
/// Es una ley de balance, no de potencia constante: al extremo, el canal contrario
/// se anula del todo, que es lo que se espera al girar una perilla.
final class TapDePaneo {
#if compiler(>=6.3)
    private typealias TapOut = MTAudioProcessingTap?
#else
    private typealias TapOut = Unmanaged<MTAudioProcessingTap>?
#endif


    /// La ganancia de cada canal sale del paneo: −1 es todo a la izquierda y +1
    /// todo a la derecha, con interpolación lineal entre medias.
    static func ganancias(paneo: Double) -> (izquierda: Float, derecha: Float) {
        LeyDeBalance.ganancias(paneo: paneo)
    }

    private let izquierda: Float
    private let derecha: Float

    init(paneo: Double) {
        let g = Self.ganancias(paneo: paneo)
        izquierda = g.izquierda
        derecha = g.derecha
    }

    /// El registro de taps vivos. El callback de proceso no recibe estado propio
    /// en este SDK, así que el puntero del tap es la clave con la que se recupera
    /// el objeto —y la finalización lo libera y lo borra.
    // All registry access uses cerrojo, including AVFoundation callbacks.
    private nonisolated(unsafe) static var registro: [MTAudioProcessingTap: TapDePaneo] = [:]
    private static let cerrojo = NSLock()

    var tap: MTAudioProcessingTap? {
        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: nil,
            init: nil,
            // El registro se limpia cuando AVFoundation libera el tap —cada
            // `rebuildPreview` reemplaza el item y con él el `audioMix`—, así que
            // no puede crecer sin límite.
            finalize: { tap in
                TapDePaneo.cerrojo.lock()
                TapDePaneo.registro[tap] = nil
                TapDePaneo.cerrojo.unlock()
            },
            prepare: nil,
            unprepare: nil,
            process: { tap, numberOfFrames, flags, bufferListInOut, _, _ in
                // La última llamada trae el flag de fin de flujo y no hay muestras
                // que tocar; además, después viene la liberación.
                if flags & UInt32(kMTAudioProcessingTapFlag_EndOfStream) != 0 { return }
                let bufferList = bufferListInOut.pointee

                TapDePaneo.cerrojo.lock()
                guard let paneo = TapDePaneo.registro[tap] else {
                    TapDePaneo.cerrojo.unlock()
                    return
                }
                TapDePaneo.cerrojo.unlock()

                let abuf = bufferList.mBuffers
                guard let datos = abuf.mData else { return }
                let canales = Int(abuf.mNumberChannels)
                guard canales >= 2 else { return }
                let frames = Int(numberOfFrames)
                let floats = datos.assumingMemoryBound(to: Float.self)
                for frame in 0..<frames {
                    let base = frame * canales
                    floats[base] *= paneo.izquierda
                    floats[base + 1] *= paneo.derecha
                }
            }
        )
        var tapOut: TapOut = nil
        let status = MTAudioProcessingTapCreate(
            kCFAllocatorDefault,
            &callbacks,
            kMTAudioProcessingTapCreationFlag_PostEffects,
            &tapOut
        )
#if compiler(>=6.3)
        let tap = tapOut
#else
        let tap = tapOut?.takeRetainedValue()
#endif
        guard status == noErr, let tap else {
            // Sin tap no hay paneo, pero el audio suena: el fallo no puede dejar
            // la pista muda, así que se degrada a centro.
            return TapDePaneo(paneo: 0).tapDeGradacion
        }
        TapDePaneo.cerrojo.lock()
        TapDePaneo.registro[tap] = self
        TapDePaneo.cerrojo.unlock()
        return tap
    }

    /// Un tap de identidad para cuando la creación falla: el audio sigue sonando
    /// al centro, que es el comportamiento de una pista sin paneo.
    private var tapDeGradacion: MTAudioProcessingTap? {
        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: nil,
            init: nil,
            finalize: nil,
            prepare: nil,
            unprepare: nil,
            process: { _, _, _, _, _, _ in }
        )
        var tapOut: TapOut = nil
        let status = MTAudioProcessingTapCreate(
            kCFAllocatorDefault,
            &callbacks,
            kMTAudioProcessingTapCreationFlag_PostEffects,
            &tapOut
        )
#if compiler(>=6.3)
        let tap = tapOut
#else
        let tap = tapOut?.takeRetainedValue()
#endif
        guard status == noErr, let tap else {
            return nil
        }
        return tap
    }
}

struct ClipRenderizado {
    let original: Clip
    let render: Clip
    let pista: AVMutableCompositionTrack
}

/// Convierte la línea de tiempo en algo que AVFoundation sabe reproducir.
///
/// Cada pista del montaje es una pista de la composición, y el orden manda: una
/// pista de vídeo superior tapa a la de debajo, igual que en cualquier NLE. Los
/// fundidos, la opacidad, el encuadre y la ganancia se resuelven con rampas de la
/// propia composición, así que no hay que renderizar nada para verlos.
enum ConstructorDeMontaje {

    static func construir(
        _ linea: LineaDeTiempo,
        medios: [UUID: MedioResuelto],
        tamanoDeSalida: CGSize? = nil,
        reutilizando previo: MontajeRenderizable? = nil,
        formasDeOnda: [UUID: [Float]] = [:]
    ) -> MontajeRenderizable {
        let fuentes = medios.values
            .sorted { $0.id.uuidString < $1.id.uuidString }
            .map { "\($0.id):\($0.assetParaMontaje.url.path)" }
            .joined(separator: "|")
        let firma = linea.firmaDeComposicion + "|" + fuentes
        // La reconstrucción incremental reutiliza las pistas cuando la
        // estructura no cambió: solo se rehacen las instrucciones y la mezcla,
        // que es donde viven los atributos (color, ganancia, keyframes…).
        let incremental = previo.flatMap { $0.firma == firma ? $0 : nil }
        let composicion = incremental?.composicion ?? AVMutableComposition()
        var avisos: [AvisoDeMontaje] = []
        let timebase = linea.timebase

        let tamano = tamanoDeSalida ?? tamanoSugerido(linea, medios: medios)

        // Un timeline de frames enteros no puede inventar los PTS variables de un
        // móvil. Se permite previsualizar y exportar bajo decisión explícita, pero
        // el riesgo debe aparecer antes de que el usuario confíe en la sincronía.
        var vfrAdvertidos: Set<UUID> = []
        for (_, clip) in linea.todosLosClips where !clip.esAjuste && !clip.esTitulo {
            guard let medio = medios[clip.mediaID], medio.esVFR, !medio.estaConformado,
                   vfrAdvertidos.insert(clip.mediaID).inserted else { continue }
            avisos.append(AvisoDeMontaje(
                "「\(clip.nombre)」是可变帧率素材，导出前需要完成帧率转换以保持音画同步。",
                critico: true
            ))
        }

        // El "solo" de una pista silencia a las demás de su tipo. Es la convención
        // de todas las mesas de mezclas y de todos los editores.
        let haySoloDeAudio = linea.pistas.contains { $0.tipo == .audio && $0.solo }
        let haySoloDeVideo = linea.pistas.contains { $0.tipo == .video && $0.solo }

        // Las pistas de vídeo se recorren de abajo arriba para que el índice de capa
        // coincida con la altura visual. El filtro de visible/solo se aplica aquí
        // para que las instrucciones (que deciden el color del tramo) vean las
        // mismas pistas que la inserción.
        let pistasDeVideo = linea.pistas
            .filter { $0.tipo == .video }
            .reversed()
            .filter { $0.visible && (!haySoloDeVideo || $0.solo) }
        let pistasDeAudio = linea.pistas.filter { $0.tipo == .audio }
        // El diálogo que dispara el ducking: por defecto la primera pista de
        // audio (la convención de voz), pero cada pista puede elegir su propia
        // fuente de sidechain con `fuenteDeDucking`.
        func rangosDe(_ pista: Pista) -> [(inicio: Int64, fin: Int64)] {
            let fuente: Pista?
            if let id = pista.fuenteDeDucking, let encontrada = pistasDeAudio.first(where: { $0.id == id }) {
                fuente = encontrada
            } else {
                fuente = pistasDeAudio.first { $0.id != pista.id && !$0.silenciada }
            }
            guard let fuente, fuente.id != pista.id, !fuente.silenciada,
                  !haySoloDeAudio || fuente.solo else { return [] }
            let rangos = fuente.clips.flatMap { clip -> [(inicio: Int64, fin: Int64)] in
                guard clip.habilitado, let medio = medios[clip.mediaID], medio.tieneAudio,
                      clip.ganancia + fuente.volumenDB > -60 else { return [] }
                guard let picos = formasDeOnda[clip.mediaID] else { return [(clip.inicio, clip.fin)] }
                return rangosAudibles(
                    clip, picos: picos, duracionDelMedio: timebase.frames(medio.duracion),
                    nivelDePista: fuente.volumenDB
                )
            }
            return unirRangos(rangos)
        }

        var pistasDeVideoCompuestas: [(pista: Pista, clips: [ClipRenderizado])] = []
        var parametrosDeAudio: [AVMutableAudioMixInputParameters] = []

        // MARK: Vídeo

        if let incremental {
            // Las pistas de la composición se reutilizan, pero los clips
            // renderizados se rehacen con el montaje actual: las instrucciones
            // leen de ellos los atributos (color, keyframes, fundidos), que es
            // justo lo que puede haber cambiado. La firma garantiza el mismo
            // orden de clips, así que cada uno recupera su pista.
            for (indicePista, entrada) in incremental.pistasCompuestas.enumerated() {
                // La pista fresca del montaje actual (la guardada en el render
                // anterior llevaría los clips viejos).
                guard let pista = pistasDeVideo.first(where: { $0.id == entrada.pista.id }) else { continue }
                let visible = pista.visible && (!haySoloDeVideo || pista.solo)
                let clips = pista.clips.filter { $0.habilitado && visible }.sorted { $0.inicio < $1.inicio }
                var renderizados: [ClipRenderizado] = []
                for clip in clips {
                    if clip.esAjuste || clip.esTitulo { continue }
                    guard let anterior = entrada.clips.first(where: { $0.original.id == clip.id }) else { continue }
                    var render = clip
                    render.duracion = anterior.render.duracion
                    renderizados.append(ClipRenderizado(
                        original: clip, render: render,
                        pista: anterior.pista
                    ))
                }
                if !renderizados.isEmpty {
                    if pistasDeVideoCompuestas.indices.contains(indicePista) {
                        pistasDeVideoCompuestas[indicePista] = (pista, renderizados)
                    } else {
                        pistasDeVideoCompuestas.append((pista, renderizados))
                    }
                }
            }
        } else {
        for pista in pistasDeVideo {
            let visible = pista.visible && (!haySoloDeVideo || pista.solo)
            let clips = pista.clips.filter { $0.habilitado && visible }.sorted { $0.inicio < $1.inicio }
            guard !clips.isEmpty else { continue }

            var renderizados: [ClipRenderizado] = []
            for (indice, clip) in clips.enumerated() {
                // Una pista de ajuste no genera material: solo manda su color
                // (y su LUT) sobre lo que hay debajo, en las instrucciones.
                if clip.esAjuste { continue }
                // Un título tampoco: se quema encima del vídeo con la misma
                // herramienta de post-proceso que los subtítulos.
                if clip.esTitulo { continue }
                guard let medio = medios[clip.mediaID] else {
                    avisos.append(AvisoDeMontaje("找不到「\(clip.nombre)」的源文件", critico: true))
                    continue
                }
                guard medio.tieneVideo,
                      let destino = composicion.addMutableTrack(
                        withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid
                      ) else { continue }
                var render = clipParaRenderizar(clip, en: clips, indice: indice, esVideo: true)
                let ok: Bool
                if let multicam = clip.multicam {
                    ok = insertarMulticam(clip, multicam: multicam, de: linea, medios: medios,
                                          tipo: .video, en: destino, timebase: timebase, avisos: &avisos)
                } else {
                    ok = insertar(clip, de: medio, tipo: .video, en: destino, timebase: timebase, avisos: &avisos)
                }
                if !ok {
                    composicion.removeTrack(destino)
                    continue
                }
                if render.duracion > clip.duracion,
                   !extenderCola(clip, hasta: render.fin, de: medio, en: destino, timebase: timebase) {
                    render.duracion = clip.duracion
                }
                renderizados.append(ClipRenderizado(original: clip, render: render, pista: destino))
            }
            if !renderizados.isEmpty { pistasDeVideoCompuestas.append((pista, renderizados)) }
        }
        }

        // Una LUT que no existe se avisa, no se traga: el compositor aplicará la
        // imagen sin ella y el usuario tiene que saberlo antes de exportar.
        for pista in pistasDeVideo {
            for clip in pista.clips where clip.habilitado {
                if let lut = clip.lutDeColor, !lut.isEmpty,
                   ParseadorDeCubes.rutaLocal(lut) == nil {
                    avisos.append(AvisoDeMontaje(
                        "找不到「\(clip.nombre)」的滤镜：\(lut)", critico: false
                    ))
                }
            }
        }

        // MARK: Audio

        var tracksDeAudio: [UUID: AVMutableCompositionTrack] = [:]
        for pista in pistasDeAudio {
            let suena = !pista.silenciada && (!haySoloDeAudio || pista.solo)
            let tramosParaDucking = suena && pista.duckingActivo ? rangosDe(pista) : []
            let clips = pista.clips.filter { $0.habilitado }.sorted { $0.inicio < $1.inicio }
            guard !clips.isEmpty else { continue }

            for (indice, clip) in clips.enumerated() {
                guard let medio = medios[clip.mediaID], medio.tieneAudio else { continue }
                let destino: AVMutableCompositionTrack
                let render = clipParaRenderizar(clip, en: clips, indice: indice)
                if let incremental {
                    guard let existente = incremental.tracksDeAudio[clip.id] else { continue }
                    destino = existente
                } else {
                    guard let creada = composicion.addMutableTrack(
                        withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid
                    ) else { continue }
                    destino = creada
                    let ok: Bool
                    if let multicam = clip.multicam {
                        ok = insertarMulticam(render, multicam: multicam, de: linea, medios: medios,
                                              tipo: .audio, en: destino, timebase: timebase, avisos: &avisos)
                    } else {
                        ok = insertar(render, de: medio, tipo: .audio, en: destino, timebase: timebase, avisos: &avisos)
                    }
                    guard ok else {
                        composicion.removeTrack(destino)
                        continue
                    }
                }
                tracksDeAudio[clip.id] = destino

                let parametros = AVMutableAudioMixInputParameters(track: destino)
                if !suena {
                    parametros.setVolume(0, at: .zero)
                } else {
                    let nivelDePista = Float(pow(10.0, pista.volumenDB / 20.0))
                    aplicarVolumen(
                        [render],
                        a: parametros,
                        timebase: timebase,
                        nivelDePista: nivelDePista,
                        ducking: tramosParaDucking
                    )
                    // El procesamiento de la pista viaja en el mismo parámetro
                    // de mezcla que el volumen, así que la reproducción y la
                    // exportación aplican el mismo código (la regla de la casa).
                    // Puerta → EQ → multibanda → compresor → limiter → reverb →
                    // retardo → paneo en una sola cadena; sin procesamiento, el
                    // tap de paneo de siempre.
                    let cadena = pista.tieneProcesamientoDeAudio
                    let paneoActivo = pista.paneo.map { abs($0) > 0.01 } ?? false
                    if cadena {
                        parametros.audioTapProcessor = TapDeMezcla(cadena: CadenaDeMezcla(
                            frecuencia: Self.frecuenciaDeMuestreo(de: destino),
                            canales: Self.numeroDeCanales(de: destino),
                            bandas: pista.ecualizacion ?? [],
                            compresor: pista.compresor,
                            limitador: pista.limitador,
                            paneo: pista.paneo,
                            claveDeMedidor: pista.id.uuidString,
                            puerta: pista.puertaDeRuido,
                            multibanda: pista.multibanda,
                            reverb: pista.reverb,
                            retardo: pista.retardo
                        )).tap
                    } else if paneoActivo, let paneo = pista.paneo {
                        parametros.audioTapProcessor = TapDePaneo(paneo: paneo).tap
                    }
                    // Sin procesamiento ni paneo no hay tap: un tap de identidad
                    // añadido a todas las pistas silenciaba la exportación
                    // (verificado sobre archivos reales). El medidor en vivo de
                    // esas pistas queda vacío, que es honesto.
                }
                parametrosDeAudio.append(parametros)
            }
        }

        // MARK: Instrucciones de vídeo

        var composicionDeVideo: AVMutableVideoComposition?
        let hayAjustes = pistasDeVideo.contains { pista in pista.clips.contains(where: \.esAjuste) }
        let hayTitulos = pistasDeVideo.contains { pista in pista.clips.contains(where: \.esTitulo) }
        if !pistasDeVideoCompuestas.isEmpty || hayAjustes || hayTitulos {
            composicionDeVideo = construirInstrucciones(
                pistasDeVideoCompuestas, pistasDeVideo: pistasDeVideo,
                linea: linea, medios: medios, tamano: tamano,
                subtitulos: linea.subtitulos ?? [],
                estilos: linea.estilosDeSubtitulo,
                palabrasDelMontaje: linea.palabrasDelMontaje()
            )
        }

        var mezcla: AVMutableAudioMix?
        if !parametrosDeAudio.isEmpty {
            let m = AVMutableAudioMix()
            m.inputParameters = parametrosDeAudio
            mezcla = m
        }

        return MontajeRenderizable(
            composicion: composicion,
            composicionDeVideo: composicionDeVideo,
            mezclaDeAudio: mezcla,
            tamano: tamano,
            avisos: avisos,
            firma: firma,
            pistasCompuestas: pistasDeVideoCompuestas,
            tracksDeAudio: tracksDeAudio
        )
    }

    /// La cadencia de muestreo real de la pista de composición: los coeficientes
    /// del EQ dependen de ella, y usar 48 k cuando el material es de 44,1 k
    /// desplazaría las frecuencias.
    private static func frecuenciaDeMuestreo(de pista: AVAssetTrack) -> Double {
        if !pista.formatDescriptions.isEmpty,
           let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(pista.formatDescriptions[0] as! CMAudioFormatDescription) {
            return asbd.pointee.mSampleRate > 0 ? asbd.pointee.mSampleRate : 48_000
        }
        return 48_000
    }

    private static func numeroDeCanales(de pista: AVAssetTrack) -> Int {
        for descripcion in pista.formatDescriptions {
            let audio = descripcion as! CMAudioFormatDescription
            guard let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(audio) else { continue }
            return max(1, Int(asbd.pointee.mChannelsPerFrame))
        }
        return 2
    }

    // MARK: - Inserción

    private static func transicionEntre(_ anterior: Clip, _ siguiente: Clip) -> Transicion? {
        guard anterior.fin == siguiente.inicio, anterior.habilitado, siguiente.habilitado,
              !anterior.esAjuste, !siguiente.esAjuste, !anterior.esTitulo, !siguiente.esTitulo,
              anterior.multicam == nil, siguiente.multicam == nil,
              let salida = anterior.transicionSalida,
              let entrada = siguiente.transicionEntrada else { return nil }
        let duracion = min(salida.duracion, entrada.duracion, anterior.duracion, siguiente.duracion)
        guard duracion > 0 else { return nil }
        return Transicion(tipo: salida.tipo, duracion: duracion)
    }

    private static func clipParaRenderizar(_ clip: Clip, en clips: [Clip], indice: Int, esVideo: Bool = false) -> Clip {
        var render = clip

        if !esVideo, indice > 0 {
            let anterior = clips[indice - 1]
            if let transicion = transicionEntre(anterior, clip) {
                render.entradaFundido = max(render.entradaFundido, transicion.duracion)
            }
        }

        if indice + 1 < clips.count {
            let siguiente = clips[indice + 1]
            if let transicion = transicionEntre(clip, siguiente) {
                render.duracion += transicion.duracion
                if !esVideo { render.salidaFundido = max(render.salidaFundido, transicion.duracion) }
            }
        }
        return render
    }

    private static func extenderCola(
        _ clip: Clip,
        hasta fin: Int64,
        de medio: MedioResuelto,
        en destino: AVMutableCompositionTrack,
        timebase: Timebase
    ) -> Bool {
        guard let fuente = medio.pistaDeVideoParaMontaje else { return false }
        let inicio = timebase.tiempo(clip.fin)
        let duracion = timebase.tiempo(fin - clip.fin)
        let rango = fuente.timeRange
        let salida = timebase.tiempo(clip.salidaEnOrigen)
        let disponible = CMTimeSubtract(rango.end, salida)
        let longitud = timebase.tiempo(1)
        let usarCola = clip.duracionEnOrigen > 0 && CMTimeCompare(disponible, duracion) >= 0
        let ultimaMuestra = clip.duracionEnOrigen > 0 ? CMTimeSubtract(salida, longitud) : salida
        let origen = usarCola ? salida : max(rango.start, min(
            ultimaMuestra, CMTimeSubtract(rango.end, longitud)
        ))
        let cantidad = usarCola ? duracion : min(longitud, CMTimeSubtract(rango.end, origen))
        guard cantidad.isNumeric, cantidad.seconds > 0 else { return false }
        do {
            try destino.insertTimeRange(CMTimeRange(start: origen, duration: cantidad), of: fuente, at: inicio)
            if cantidad != duracion {
                // A clip ending at its source boundary still has a transition handle.
                destino.scaleTimeRange(CMTimeRange(start: inicio, duration: cantidad), toDuration: duracion)
            }
            return true
        } catch {
            return false
        }
    }

    /// Inserta los tramos de ángulo de un clip multicámara en su pista.
    ///
    /// Cada corte del clip es un tramo de una fuente distinta, y todos entran
    /// en la misma pista de composición: para AVFoundation una pista puede
    /// tener varios rangos de orígenes distintos. El audio enlazado hace el
    /// mismo recorrido, así que el corte de ángulo cambia imagen y sonido a la
    /// vez. El retime se deja fuera a propósito: estirar cada tramo con
    /// `scaleTimeRange` sobre un montón de orígenes es pedirle al motor una
    /// pieza que todavía no se ha validado.
    private static func insertarMulticam(
        _ clip: Clip,
        multicam: MulticamDeClip,
        de linea: LineaDeTiempo,
        medios: [UUID: MedioResuelto],
        tipo: AVMediaType,
        en destino: AVMutableCompositionTrack,
        timebase: Timebase,
        avisos: inout [AvisoDeMontaje]
    ) -> Bool {
        guard clip.velocidad == 1, clip.rampasDeVelocidad == nil else {
            avisos.append(AvisoDeMontaje("「\(clip.nombre)」是多机位片段，目前只能按原速播放", critico: true))
            return false
        }
        guard let grupo = linea.gruposMulticam?.first(where: { $0.id == multicam.grupoID }) else {
            avisos.append(AvisoDeMontaje("找不到「\(clip.nombre)」的多机位素材组", critico: true))
            return false
        }
        let segmentos = multicam.segmentos(duracion: clip.duracion)
        guard !segmentos.isEmpty else {
            avisos.append(AvisoDeMontaje("「\(clip.nombre)」没有可用的机位", critico: true))
            return false
        }

        var alguno = false
        for segmento in segmentos {
            guard let medio = medios[segmento.mediaID] else {
                avisos.append(AvisoDeMontaje("找不到「\(clip.nombre)」的机位 \(segmento.mediaID)", critico: true))
                continue
            }
            let desfase = grupo.desfases[segmento.mediaID] ?? 0
            if insertarSegmento(segmento, del: clip, de: medio, desfase: desfase,
                                tipo: tipo, en: destino, timebase: timebase, avisos: &avisos) {
                alguno = true
            }
        }
        return alguno
    }

    /// Un tramo de ángulo dentro de la pista de composición.
    ///
    /// El clip multicámara vive en el tiempo del grupo: su ventana es el
    /// tramo [inicio, fin) de la línea de tiempo, y cada ángulo muestra en el
    /// instante de grupo `t` su material en `t − desfase` (el ángulo que
    /// arranca `desfase` frames después tiene su comienzo ahí). Por eso
    /// `entradaEnOrigen` no participa: recortar el clip mueve su ventana, no
    /// el origen de cada cámara.
    private static func insertarSegmento(
        _ segmento: (desde: Int64, hasta: Int64, mediaID: UUID),
        del clip: Clip,
        de medio: MedioResuelto,
        desfase: Int64,
        tipo: AVMediaType,
        en destino: AVMutableCompositionTrack,
        timebase: Timebase,
        avisos: inout [AvisoDeMontaje]
    ) -> Bool {
        guard let origen = (tipo == .video ? medio.pistaDeVideoParaMontaje : medio.pistaDeAudioParaMontaje) else { return false }

        let grupoT = clip.inicio + segmento.desde
        let entradaOrigen = grupoT - desfase
        guard entradaOrigen >= 0 else {
            avisos.append(AvisoDeMontaje("「\(clip.nombre)」的起点早于机位素材", critico: true))
            return false
        }
        let entrada = timebase.tiempo(entradaOrigen)
        var duracionDeOrigen = timebase.tiempo(segmento.hasta - segmento.desde)
        let disponible = CMTimeSubtract(medio.duracionParaMontaje, entrada)
        if CMTimeCompare(duracionDeOrigen, disponible) > 0 {
            duracionDeOrigen = disponible
            avisos.append(AvisoDeMontaje("「\(clip.nombre)」超出了机位素材的时长", critico: false))
        }
        guard CMTimeCompare(duracionDeOrigen, .zero) > 0 else { return false }

        let rangoDeOrigen = CMTimeRange(start: entrada, duration: duracionDeOrigen)
        do {
            try destino.insertTimeRange(rangoDeOrigen, of: origen, at: timebase.tiempo(grupoT))
        } catch {
            avisos.append(AvisoDeMontaje("无法合成「\(clip.nombre)」：\(error.localizedDescription)", critico: true))
            return false
        }
        return true
    }

    private static func insertar(
        _ clip: Clip,
        de medio: MedioResuelto,
        tipo: AVMediaType,
        en destino: AVMutableCompositionTrack,
        timebase: Timebase,
        avisos: inout [AvisoDeMontaje]
    ) -> Bool {
        guard let origen = (tipo == .video ? medio.pistaDeVideoParaMontaje : medio.pistaDeAudioParaMontaje) else { return false }

        if clip.velocidad < 0 {
            avisos.append(AvisoDeMontaje("「\(clip.nombre)」的倒放需要预先渲染", critico: true))
            return false
        }

        // Con rampas de velocidad el clip se parte en tramos, cada uno con su
        // trozo de origen y su duración en el montaje; sin ellas es un solo
        // tramo a velocidad constante.
        let piezas = clip.piezasDeVelocidad()
        var alguno = false
        var posicionDeOrigen = clip.entradaEnOrigen
        for pieza in piezas {
            let ok = insertarPieza(
                pieza, del: clip, de: medio, origen: origen,
                posicionDeOrigen: &posicionDeOrigen, tipo: tipo,
                en: destino, timebase: timebase, avisos: &avisos
            )
            alguno = alguno || ok
        }
        return alguno
    }

    /// Inserta un tramo de un clip en la composición y lo estira (o congela).
    private static func insertarPieza(
        _ pieza: (desde: Int64, hasta: Int64, consumo: Int64),
        del clip: Clip,
        de medio: MedioResuelto,
        origen: AVAssetTrack,
        posicionDeOrigen: inout Int64,
        tipo: AVMediaType,
        en destino: AVMutableCompositionTrack,
        timebase: Timebase,
        avisos: inout [AvisoDeMontaje]
    ) -> Bool {
        if tipo == .audio, pieza.consumo == 0 { return false }
        // Un congelado (velocidad 0) no consume material: se inserta un solo
        // frame de origen y se estira a la duración del tramo.
        let framesDeOrigen: Int64 = pieza.consumo == 0 ? 1 : pieza.consumo
        let entrada = timebase.tiempo(posicionDeOrigen)
        var duracionDeOrigen = timebase.tiempo(framesDeOrigen)
        let disponible = CMTimeSubtract(medio.duracionParaMontaje, entrada)
        if CMTimeCompare(duracionDeOrigen, disponible) > 0 {
            duracionDeOrigen = disponible
            avisos.append(AvisoDeMontaje("「\(clip.nombre)」超出了源文件的时长", critico: false))
        }
        posicionDeOrigen += pieza.consumo
        guard CMTimeCompare(duracionDeOrigen, .zero) > 0 else { return false }

        let rangoDeOrigen = CMTimeRange(start: entrada, duration: duracionDeOrigen)
        let inicio = timebase.tiempo(clip.inicio + pieza.desde)
        let duracionDelTramo = timebase.tiempo(pieza.hasta - pieza.desde)

        do {
            try destino.insertTimeRange(rangoDeOrigen, of: origen, at: inicio)
        } catch {
            avisos.append(AvisoDeMontaje("无法合成「\(clip.nombre)」：\(error.localizedDescription)", critico: true))
            return false
        }

        // El tramo se estira a su duración en el montaje, que es como
        // AVFoundation hace el retime. Un congelado estira un frame a todo el
        // tramo: es exactamente lo que hace el freeze frame de cualquier NLE.
        if CMTimeCompare(duracionDelTramo, duracionDeOrigen) != 0 && duracionDelTramo.seconds > 0 {
            let rangoInsertado = CMTimeRange(start: inicio, duration: duracionDeOrigen)
            destino.scaleTimeRange(rangoInsertado, toDuration: duracionDelTramo)
        }
        return true
    }

    // MARK: - Audio

    static func rangosAudibles(
        _ clip: Clip,
        picos: [Float],
        duracionDelMedio: Int64,
        nivelDePista: Double
    ) -> [(inicio: Int64, fin: Int64)] {
        guard !picos.isEmpty, duracionDelMedio > 0 else { return [] }
        let framesPorPico = Double(duracionDelMedio) / Double(picos.count)
        let umbral = Float(pow(10, (-36 - nivelDePista - clip.ganancia) / 20))
        let audibles = picos.indices.filter { picos[$0] >= umbral }
        var inicioDeOrigen = Double(clip.entradaEnOrigen)
        var rangos: [(inicio: Int64, fin: Int64)] = []
        for pieza in clip.piezasDeVelocidad() where pieza.consumo > 0 {
            let finDeOrigen = inicioDeOrigen + Double(pieza.consumo)
            let escala = Double(pieza.hasta - pieza.desde) / Double(pieza.consumo)
            for indice in audibles {
                let desde = max(inicioDeOrigen, Double(indice) * framesPorPico)
                let hasta = min(finDeOrigen, Double(indice + 1) * framesPorPico)
                guard desde < hasta else { continue }
                let base = clip.inicio + pieza.desde
                rangos.append((
                    base + Int64(((desde - inicioDeOrigen) * escala).rounded(.down)),
                    base + Int64(((hasta - inicioDeOrigen) * escala).rounded(.up))
                ))
            }
            inicioDeOrigen = finDeOrigen
        }
        return unirRangos(rangos)
    }

    private static func unirRangos(_ rangos: [(inicio: Int64, fin: Int64)]) -> [(inicio: Int64, fin: Int64)] {
        var unidos: [(inicio: Int64, fin: Int64)] = []
        for rango in rangos.sorted(by: { $0.inicio < $1.inicio }) {
            if let anterior = unidos.last, rango.inicio <= anterior.fin {
                unidos[unidos.count - 1].fin = max(anterior.fin, rango.fin)
            } else {
                unidos.append(rango)
            }
        }
        return unidos
    }

    /// Ganancia, fundidos y ducking como rampas explícitas y contiguas.
    ///
    /// AVFoundation interpola linealmente entre los puntos de control de
    /// `setVolume`: un «sostener» construido con dos puntos —inicio con el
    /// nivel, fin con silencio— se convierte en una bajada en toda la duración
    /// del clip, tanto en la lectura de mezcla como en la exportación. La
    /// única forma de que el renderizador haga lo que pide el montaje es
    /// expresar hasta el tramo constante como una rampa v→v con su propio
    /// `timeRange`, y sin solapes: la API rechaza rampas que se pisen.
    private static func aplicarVolumen(
        _ clips: [Clip],
        a parametros: AVMutableAudioMixInputParameters,
        timebase: Timebase,
        nivelDePista: Float,
        ducking: [(inicio: Int64, fin: Int64)] = []
    ) {
        var anteriorFin: Int64 = 0
        for clip in clips {
            let inicio = timebase.tiempo(clip.inicio)
            let fin = timebase.tiempo(clip.fin)
            let nivelInicial = nivelDePista * Float(pow(10.0, clip.gananciaEn(frame: 0) / 20.0))
            let nivelFinal = nivelDePista * Float(pow(10.0, clip.gananciaEn(frame: clip.duracion) / 20.0))

            let entrada = min(clip.entradaFundido, clip.duracion)
            let salida = min(clip.salidaFundido, clip.duracion - entrada)
            // Sin fundido de salida, el último frame deja de sonar: la rampa
            // de un frame evita que el renderizador sostenga el nivel tras el
            // clip, que es lo que pasaba con un punto de silencio al final.
            let centroInicio = clip.inicio + entrada
            let centroFin = clip.fin - salida - (salida > 0 ? 0 : 1)

            // Silencio antes del clip: la cola del anterior ya acabó en cero,
            // y esta rampa evita que el renderizador arranque a otro nivel.
            if clip.inicio > anteriorFin {
                rampa(parametros, de: 0, a: 0, desde: timebase.tiempo(anteriorFin), hasta: inicio)
            }

            if entrada > 0 {
                rampa(parametros, de: 0, a: nivelInicial, desde: inicio, hasta: timebase.tiempo(centroInicio))
            }

            // Tramo central: envolvente del clip entre los dos fundidos, partida
            // en piezas por los keyframes de ganancia y por los tramos de ducking.
            let piezasDeGanancia = piezasDeGanancia(
                desde: centroInicio, hasta: centroFin,
                nivelDePista: nivelDePista, clip: clip
            )
            let piezas = piezasCentrales(
                piezasDeGanancia,
                nivelInicial: nivelInicial,
                ducking: ducking, timebase: timebase
            )
            for pieza in piezas {
                rampa(
                    parametros,
                    de: pieza.vInicio, a: pieza.vFin,
                    desde: timebase.tiempo(pieza.desde), hasta: timebase.tiempo(pieza.hasta)
                )
            }

            rampa(parametros, de: nivelFinal, a: 0, desde: timebase.tiempo(centroFin), hasta: fin)
            anteriorFin = clip.fin
        }
    }

    /// El tramo central del clip como rampas entre keyframes de ganancia.
    ///
    /// Cada keyframe dentro del tramo es un borde de rampa, y cada segmento va
    /// del valor de `gananciaEn` de su inicio al de su fin —la misma
    /// interpolación lineal que usa el modelo, así la envolvente que suena es
    /// exactamente la que se dibuja. Sin keyframes, el resultado es la única
    /// rampa lineal del tramo, como antes.
    static func piezasDeGanancia(
        desde: Int64, hasta: Int64,
        nivelDePista: Float,
        clip: Clip
    ) -> [(desde: Int64, hasta: Int64, vInicio: Float, vFin: Float)] {
        guard hasta > desde else { return [] }

        var bordes: [Int64] = [desde, hasta]
        for keyframe in clip.keyframes ?? [] {
            let frame = clip.inicio + keyframe.frame
            if frame > desde && frame < hasta { bordes.append(frame) }
        }
        bordes.sort()

        var piezas: [(desde: Int64, hasta: Int64, vInicio: Float, vFin: Float)] = []
        for i in 0..<(bordes.count - 1) {
            let a = bordes[i]
            let b = bordes[i + 1]
            guard b > a else { continue }
            piezas.append((
                a, b,
                nivelDePista * Float(pow(10.0, clip.gananciaEn(frame: a - clip.inicio) / 20.0)),
                nivelDePista * Float(pow(10.0, clip.gananciaEn(frame: b - clip.inicio) / 20.0))
            ))
        }
        return piezas
    }

    /// El tramo central del clip, con los hundimientos del ducking recortados.
    ///
    /// Cada rango de diálogo convierte una parte del tramo en tres piezas
    /// contiguas: bajada al nivel atenuado, estancia y subida de vuelta. El
    /// nivel del hundimiento se toma del arranque del clip, como hacía el
    /// mezclador anterior; si el tramo central ya es una rampa por keyframes,
    /// el ducking se dibuja sobre ella por piezas.
    private static func piezasCentrales(
        _ piezasDeGanancia: [(desde: Int64, hasta: Int64, vInicio: Float, vFin: Float)],
        nivelInicial: Float,
        ducking: [(inicio: Int64, fin: Int64)],
        timebase: Timebase
    ) -> [(desde: Int64, hasta: Int64, vInicio: Float, vFin: Float)] {
        guard let primero = piezasDeGanancia.first, let ultimo = piezasDeGanancia.last else { return [] }
        // El tramo central del clip, que es la ventana de los hundimientos.
        let desde = primero.desde
        let hasta = ultimo.hasta
        var piezas = piezasDeGanancia

        for rango in ducking where rango.fin > desde && rango.inicio < hasta {
            let comienzo = max(rango.inicio, desde)
            let finDucking = min(rango.fin, hasta)
            guard finDucking > comienzo else { continue }
            let transicion = min(Int64(timebase.fps * 0.12), (finDucking - comienzo) / 2)
            guard transicion > 0 else { continue }

            let atenuado = nivelInicial * 0.25
            var nuevas: [(desde: Int64, hasta: Int64, vInicio: Float, vFin: Float)] = []
            for pieza in piezas {
                if pieza.hasta <= comienzo || pieza.desde >= finDucking {
                    nuevas.append(pieza)
                    continue
                }
                if pieza.desde < comienzo {
                    nuevas.append((pieza.desde, comienzo, pieza.vInicio, pieza.vInicio))
                }
                nuevas.append((comienzo, comienzo + transicion, nivelInicial, atenuado))
                nuevas.append((comienzo + transicion, finDucking - transicion, atenuado, atenuado))
                nuevas.append((finDucking - transicion, finDucking, atenuado, nivelInicial))
                if pieza.hasta > finDucking {
                    nuevas.append((finDucking, pieza.hasta, pieza.vFin, pieza.vFin))
                }
            }
            piezas = nuevas.filter { $0.hasta > $0.desde }
        }
        return piezas
    }

    private static func rampa(
        _ parametros: AVMutableAudioMixInputParameters,
        de vInicio: Float, a vFin: Float,
        desde: CMTime, hasta: CMTime
    ) {
        let duracion = CMTimeSubtract(hasta, desde)
        guard duracion.seconds > 0 else { return }
        parametros.setVolumeRamp(
            fromStartVolume: vInicio, toEndVolume: vFin,
            timeRange: CMTimeRange(start: desde, duration: duracion)
        )
    }

    // MARK: - Instrucciones de vídeo

    private static func construirInstrucciones(
        _ pistas: [(pista: Pista, clips: [ClipRenderizado])],
        pistasDeVideo: [Pista],
        linea: LineaDeTiempo,
        medios: [UUID: MedioResuelto],
        tamano: CGSize,
        subtitulos: [Subtitulo],
        estilos: [EstiloDeSubtitulo],
        palabrasDelMontaje: [PalabraDelMontaje]
    ) -> AVMutableVideoComposition {
        let timebase = linea.timebase
        let titulos = pistasDeVideo.reversed().flatMap { $0.clips.filter(\.esTitulo) }
        let capasSuperpuestas = sobreposiciones(
            subtitulos: subtitulos, estilos: estilos, palabras: palabrasDelMontaje,
            titulos: titulos, tamano: tamano, timebase: timebase
        )

        // Los cortes de todas las pistas definen los tramos en los que la escena no
        // cambia. Dentro de cada tramo la lista de capas es fija, que es justo lo
        // que exige una instrucción de composición.
        var fronteras: Set<Int64> = [0, linea.duracion]
        for pista in pistasDeVideo {
            for ajuste in pista.clips where ajuste.esAjuste && ajuste.habilitado {
                fronteras.insert(ajuste.inicio)
                fronteras.insert(ajuste.fin)
            }
        }
        for (_, clips) in pistas {
            for clipRenderizado in clips where clipRenderizado.render.habilitado {
                let clip = clipRenderizado.render
                fronteras.insert(clip.inicio)
                fronteras.insert(clip.fin)
                for keyframe in clipRenderizado.original.keyframes ?? [] {
                    let frame = clipRenderizado.original.inicio + keyframe.frame
                    if frame > clip.inicio && frame < clip.fin { fronteras.insert(frame) }
                }
                // Cada corte de ángulo cambia el origen en ese tramo, y un
                // tramo no puede llevar dos fuentes en la misma instrucción.
                for corte in clipRenderizado.original.multicam?.cortes ?? [] {
                    let frame = clipRenderizado.original.inicio + corte.frame
                    if frame > clip.inicio && frame < clip.fin { fronteras.insert(frame) }
                }
            }
        }
        let cortes = fronteras.sorted()
        var instrucciones: [AVMutableVideoCompositionInstruction] = []

        for i in 0..<max(0, cortes.count - 1) {
            let desde = cortes[i]
            let hasta = cortes[i + 1]
            guard hasta > desde else { continue }

            var capas: [AVMutableVideoCompositionLayerInstruction] = []
            var efectosPorCapa: [Int32: EfectosDeCapa] = [:]
            let ajuste = pistasDeVideo.reversed().lazy.compactMap { pista in
                pista.clips.first { $0.esAjuste && $0.habilitado && $0.inicio <= desde && $0.fin >= hasta }
            }.first
            let relleno = linea.relleno ?? .desenfoque
            let lienzoExplicito = linea.encuadre != nil || linea.relleno != nil
            var tienePistaBase = false
            for (_, clips) in pistas {
                let activos = clips.filter { $0.render.habilitado && $0.render.inicio <= desde && $0.render.fin >= hasta }
                guard !activos.isEmpty else { continue }
                let esPistaBase = !tienePistaBase
                var transicion: Transicion?
                var rangoDeTransicion: CMTimeRange?
                if activos.count == 2 {
                    let saliente = activos[0].original
                    let entrante = activos[1].original
                    if let efecto = transicionEntre(saliente, entrante) {
                        transicion = efecto
                        rangoDeTransicion = CMTimeRange(
                            start: timebase.tiempo(entrante.inicio),
                            duration: timebase.tiempo(efecto.duracion)
                        )
                    }
                }
                for (indice, renderizado) in activos.enumerated() {
                    let clip = renderizado.original
                    let medioID = clip.multicam?.medioActivo(en: max(0, desde - clip.inicio)) ?? clip.mediaID
                    guard let medio = medios[medioID] else { continue }
                    let transformacion = clip.transformacionEn(frame: max(0, desde - clip.inicio))
                    let capa = AVMutableVideoCompositionLayerInstruction(assetTrack: renderizado.pista)
                    let cubrir = relleno == .cubrir
                    capa.setTransform(
                        matrizDe(clip, transformacion: transformacion, medio: medio, tamanoDeSalida: tamano, cubrir: cubrir),
                        at: timebase.tiempo(desde)
                    )
                    aplicarOpacidad(renderizado.render, transformacion: transformacion, a: capa, tramo: (desde, hasta), timebase: timebase)
                    aplicarRecorte(transformacion: transformacion, a: capa, medio: medio, tamano: tamano, en: timebase.tiempo(desde))
                    capas.append(capa)
                    let orientada = medio.tamanoVisible
                    let tieneBordes = abs(orientada.width * tamano.height - orientada.height * tamano.width) > 1
                    let matrizDeFondo = lienzoExplicito && esPistaBase && !cubrir && tieneBordes
                        ? matrizDe(clip, transformacion: .init(), medio: medio, tamanoDeSalida: tamano, cubrir: true)
                        : nil
                    let efecto = transicion.flatMap { transicion in
                        rangoDeTransicion.map { TransicionDeCapa(tipo: transicion.tipo, rango: $0, entrante: indice == 1) }
                    }
                    efectosPorCapa[renderizado.pista.trackID] = EfectosDeCapa(
                        modoDeFusion: clip.modoDeFusion,
                        mascara: clip.mascara,
                        croma: clip.croma,
                        vignette: clip.color.vignette,
                        radioDeVignette: clip.color.radioDeVignette,
                        desenfoque: clip.color.desenfoque,
                        matrizDeFondo: matrizDeFondo,
                        color: clip.color,
                        lut: clip.lutDeColor,
                        intensidadDeLUT: clip.intensidadDeLUT ?? 1,
                        transicion: efecto
                    )
                    tienePistaBase = true
                }
            }

            let instruccion = InstruccionConColor()
            instruccion.timeRange = CMTimeRange(
                start: timebase.tiempo(desde),
                duration: timebase.tiempo(hasta - desde)
            )
            // Las capas van de arriba abajo en la lista, así que se invierte: la
            // pista superior del montaje tiene que quedar la primera.
            instruccion.layerInstructions = capas.reversed()
            instruccion.backgroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
            instruccion.colorDeClip = ajuste?.color
            instruccion.lutDeClip = ajuste?.lutDeColor
            instruccion.intensidadDeLUT = ajuste?.intensidadDeLUT ?? 1
            instruccion.efectosPorCapa = efectosPorCapa
            instruccion.sobreposiciones = capasSuperpuestas.filter {
                CMTimeCompare($0.rango.start, instruccion.timeRange.end) < 0
                    && CMTimeCompare($0.rango.end, instruccion.timeRange.start) > 0
            }
            instrucciones.append(instruccion)
        }

        let composicion = AVMutableVideoComposition()
        composicion.renderSize = tamano
        composicion.frameDuration = timebase.tiempo(1)
        if instrucciones.isEmpty {
            // Solo títulos (o subtítulos) y ninguna capa de vídeo: AVFoundation
            // exige al menos una instrucción para pintar el fondo.
            let sola = InstruccionConColor()
            sola.timeRange = CMTimeRange(
                start: .zero,
                duration: CMTime(seconds: max(0.01, linea.duracion > 0 ? timebase.segundos(linea.duracion) : 1), preferredTimescale: 600)
            )
            sola.layerInstructions = []
            sola.backgroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
            sola.sobreposiciones = capasSuperpuestas
            instrucciones.append(sola)
        }
        composicion.instructions = instrucciones
        // El compositor custom se activa con color, LUT o efectos de capa
        // (máscara, modo de fusión, viñeta, desenfoque): sin nada de eso,
        // AVFoundation usa su mezcla nativa y no hay coste.
        if instrucciones.contains(where: {
            let conColor = $0 as? InstruccionConColor
            let conEfectos = conColor?.efectosPorCapa.values.contains(where: \.tieneEfectos) ?? false
            return conColor?.colorDeClip?.esNeutro == false
                || conColor?.colorDeClip?.tieneAjustes == true
                || conColor?.lutDeClip != nil
                || conColor?.sobreposiciones.isEmpty == false
                || conEfectos
        }) {
            composicion.customVideoCompositorClass = CompositorDeColor.self
        }
        return composicion
    }

    private static func sobreposiciones(
        subtitulos: [Subtitulo],
        estilos: [EstiloDeSubtitulo],
        palabras: [PalabraDelMontaje],
        titulos: [Clip],
        tamano: CGSize,
        timebase: Timebase
    ) -> [SobreposicionDeVideo] {
        var capas = titulos.compactMap { clip -> SobreposicionDeVideo? in
            guard clip.habilitado, clip.duracion > 0, let titulo = clip.titulo,
                  let imagen = imagenDeTitulo(titulo, tamano: tamano) else { return nil }
            return SobreposicionDeVideo(
                imagen: imagen,
                rango: CMTimeRange(start: timebase.tiempo(clip.inicio), duration: timebase.tiempo(clip.duracion)),
                fundido: min(timebase.segundos(titulo.fundido), timebase.segundos(clip.duracion) / 2)
            )
        }
        for subtitulo in subtitulos where subtitulo.fin > subtitulo.inicio {
            let estilo = SubtitulosService.estilo(para: subtitulo, estilos: estilos)
            guard let raster = SubtitleOverlay.render(subtitulo.texto, estilo: estilo, tamano: tamano) else { continue }
            let palabrasActivas = estilo.modoDeResalte == .ninguno ? [] : palabras.filter {
                $0.hasta > subtitulo.inicio && $0.desde < subtitulo.fin
            }
            var limites: Set<Int64> = [subtitulo.inicio, subtitulo.fin]
            for palabra in palabrasActivas {
                limites.insert(max(subtitulo.inicio, palabra.desde))
                limites.insert(min(subtitulo.fin, palabra.hasta))
            }
            let ordenados = limites.sorted()
            for (desde, hasta) in zip(ordenados, ordenados.dropFirst()) {
                let palabra = palabrasActivas.first { $0.desde <= desde && $0.hasta > desde }
                var estiloActivo = estilo
                if palabra != nil, estilo.modoDeResalte == .linea { estiloActivo.color = estilo.colorDeResalte }
                let activa = palabra == nil ? raster : SubtitleOverlay.render(
                    subtitulo.texto, estilo: estiloActivo, tamano: tamano,
                    resaltar: estilo.modoDeResalte == .palabra ? palabra?.texto : nil
                ) ?? raster
                capas.append(SobreposicionDeVideo(
                    imagen: CIImage(cgImage: activa.image).transformed(by: CGAffineTransform(
                        translationX: activa.frame.minX, y: activa.frame.minY
                    )),
                    rango: CMTimeRange(start: timebase.tiempo(desde), duration: timebase.tiempo(hasta - desde)),
                    fundido: 0
                ))
            }
        }
        return capas
    }

    private static func imagenDeTitulo(_ titulo: TituloDeClip, tamano: CGSize) -> CIImage? {
        let centro = CGPoint(x: tamano.width * titulo.posicionX,
                             y: tamano.height * (1 - titulo.posicionY))
        func centrada(_ imagen: CIImage) -> CIImage {
            imagen.transformed(by: CGAffineTransform(
                translationX: centro.x - imagen.extent.midX,
                y: centro.y - imagen.extent.midY
            ))
        }
        switch titulo.forma {
        case .texto:
            let estilo = EstiloDeSubtitulo(
                nombre: "title", fuente: titulo.fuente, cuerpo: titulo.tamano, color: titulo.color,
                contorno: titulo.contorno, opacidadDeFondo: 0, posicion: 0.5, margen: 0.03
            )
            guard let raster = SubtitleOverlay.render(titulo.texto, estilo: estilo, tamano: tamano) else { return nil }
            return centrada(CIImage(cgImage: raster.image))
        case .imagen:
            guard let ruta = titulo.rutaDeImagen, ruta.hasPrefix("/"),
                  let imagen = CIImage(contentsOf: URL(fileURLWithPath: ruta), options: [.applyOrientationProperty: true]),
                  imagen.extent.width > 0, imagen.extent.height > 0 else { return nil }
            let factor = min(
                tamano.width * titulo.ancho / imagen.extent.width,
                tamano.height * titulo.alto / imagen.extent.height
            )
            return centrada(imagen.transformed(by: CGAffineTransform(scaleX: factor, y: factor)))
        case .rectangulo, .elipse, .linea:
            let ancho = ceil(tamano.width * titulo.ancho)
            let alto = titulo.forma == .linea ? ceil(max(4, titulo.contorno)) : ceil(tamano.height * titulo.alto)
            guard ancho > 0, alto > 0, ancho <= tamano.width, alto <= tamano.height,
                  let contexto = CGContext(
                    data: nil, width: Int(ancho), height: Int(alto), bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else { return nil }
            let color = CGColor(red: titulo.rojo, green: titulo.verde, blue: titulo.azul, alpha: 1)
            let borde = titulo.forma == .linea ? 0 : max(0, min(titulo.contorno, min(ancho, alto) / 2))
            let rect = CGRect(x: 0, y: 0, width: ancho, height: alto).insetBy(dx: borde / 2, dy: borde / 2)
            let forma = titulo.forma == .elipse
                ? CGPath(ellipseIn: rect, transform: nil)
                : CGPath(rect: rect, transform: nil)
            contexto.addPath(forma)
            if borde > 0 {
                contexto.setStrokeColor(color)
                contexto.setLineWidth(borde)
                contexto.strokePath()
            } else {
                contexto.setFillColor(color)
                contexto.fillPath()
            }
            return contexto.makeImage().map { centrada(CIImage(cgImage: $0)) }
        }
    }

    private static func aplicarOpacidad(
        _ clip: Clip,
        transformacion: TransformacionDeClip,
        a capa: AVMutableVideoCompositionLayerInstruction,
        tramo: (Int64, Int64),
        timebase: Timebase
    ) {
        let nivel = Float(max(0, min(100, transformacion.opacidad)) / 100)
        let (desde, hasta) = tramo

        let finDeEntrada = clip.inicio + clip.entradaFundido
        let inicioDeSalida = clip.fin - clip.salidaFundido

        if clip.entradaFundido > 0 && desde < finDeEntrada {
            let corte = min(hasta, finDeEntrada)
            capa.setOpacityRamp(
                fromStartOpacity: Float(desde - clip.inicio) / Float(clip.entradaFundido) * nivel,
                toEndOpacity: Float(corte - clip.inicio) / Float(clip.entradaFundido) * nivel,
                timeRange: CMTimeRange(start: timebase.tiempo(desde), duration: timebase.tiempo(corte - desde))
            )
        } else if clip.salidaFundido > 0 && hasta > inicioDeSalida {
            let arranque = max(desde, inicioDeSalida)
            capa.setOpacityRamp(
                fromStartOpacity: Float(clip.fin - arranque) / Float(clip.salidaFundido) * nivel,
                toEndOpacity: Float(clip.fin - hasta) / Float(clip.salidaFundido) * nivel,
                timeRange: CMTimeRange(start: timebase.tiempo(arranque), duration: timebase.tiempo(hasta - arranque))
            )
        } else {
            capa.setOpacity(nivel, at: timebase.tiempo(desde))
        }
    }

    private static func aplicarRecorte(
        transformacion: TransformacionDeClip,
        a capa: AVMutableVideoCompositionLayerInstruction,
        medio: MedioResuelto,
        tamano: CGSize,
        en tiempo: CMTime
    ) {
        let t = transformacion
        guard t.recorteIzquierda > 0 || t.recorteDerecha > 0 || t.recorteArriba > 0 || t.recorteAbajo > 0
        else { return }
        // El recorte se expresa en porcentaje sobre el lienzo de salida, que es lo
        // que el usuario ve; traducirlo a píxeles del original sería impredecible
        // en cuanto se mezclan resoluciones.
        let x = tamano.width * t.recorteIzquierda / 100
        let y = tamano.height * t.recorteAbajo / 100
        let ancho = tamano.width * (100 - t.recorteIzquierda - t.recorteDerecha) / 100
        let alto = tamano.height * (100 - t.recorteArriba - t.recorteAbajo) / 100
        guard ancho > 0, alto > 0 else { return }
        capa.setCropRectangle(CGRect(x: x, y: y, width: ancho, height: alto), at: tiempo)
    }

    /// Matriz final del clip: orientación de cámara, encaje en el lienzo y encuadre.
    ///
    /// El orden importa y es el que arregla el caso que más se rompe en la práctica,
    /// un vertical de móvil junto a un horizontal de cámara: primero se endereza la
    /// imagen con lo que dijo la cámara, después se encaja en el lienzo del
    /// proyecto, y solo al final se aplica lo que haya pedido quien monta.
    private static func matrizDe(
        _ clip: Clip,
        transformacion: TransformacionDeClip,
        medio: MedioResuelto,
        tamanoDeSalida: CGSize,
        cubrir: Bool = false
    ) -> CGAffineTransform {
        let orientada = medio.tamanoVisible
        guard orientada.width > 0, orientada.height > 0 else { return .identity }

        var matriz = medio.transformacionPreferida
        // `preferredTransform` puede dejar la imagen en coordenadas negativas; se
        // recoloca en el origen antes de escalar.
        let caja = CGRect(origin: .zero, size: medio.tamanoNatural).applying(medio.transformacionPreferida)
        matriz = matriz.concatenating(CGAffineTransform(translationX: -caja.minX, y: -caja.minY))

        // Encaje "contener": la imagen entra entera y sobra fondo, en vez de
        // recortar sin avisar por los lados.
        let horizontal = tamanoDeSalida.width / orientada.width
        let vertical = tamanoDeSalida.height / orientada.height
        let factor = cubrir ? max(horizontal, vertical) : min(horizontal, vertical)
        let escalada = CGSize(width: orientada.width * factor, height: orientada.height * factor)
        matriz = matriz
            .concatenating(CGAffineTransform(scaleX: factor, y: factor))
            .concatenating(CGAffineTransform(
                translationX: (tamanoDeSalida.width - escalada.width) / 2,
                y: (tamanoDeSalida.height - escalada.height) / 2
            ))

        let t = transformacion
        if t.esIdentidad { return matriz }

        // Escala y giro alrededor del centro del lienzo, no de la esquina, que es
        // lo que espera cualquiera que haya usado un editor.
        let centroX = tamanoDeSalida.width / 2
        let centroY = tamanoDeSalida.height / 2
        let usuario = CGAffineTransform(translationX: -centroX, y: -centroY)
            .concatenating(CGAffineTransform(scaleX: t.escala / 100, y: t.escala / 100))
            .concatenating(CGAffineTransform(rotationAngle: -t.rotacion * .pi / 180))
            .concatenating(CGAffineTransform(translationX: centroX + t.posicionX, y: centroY - t.posicionY))

        return matriz.concatenating(usuario)
    }

    // MARK: - Tamaño

    /// Resolución del proyecto: la del primer clip de vídeo del montaje.
    ///
    /// Es lo que hacen Premiere y Resolve al crear una secuencia arrastrando un
    /// clip, y evita la pregunta de configuración que nadie sabe contestar antes de
    /// haber visto el material.
    static func tamanoSugerido(_ linea: LineaDeTiempo, medios: [UUID: MedioResuelto]) -> CGSize {
        if let encuadre = linea.encuadre { return encuadre.tamano }
        for pista in linea.pistas where pista.tipo == .video {
            for clip in pista.clips.sorted(by: { $0.inicio < $1.inicio }) {
                if let medio = medios[clip.mediaID], medio.tieneVideo {
                    let t = medio.tamanoVisible
                    if t.width > 0 && t.height > 0 { return t }
                }
            }
        }
        return CGSize(width: 1920, height: 1080)
    }
}
