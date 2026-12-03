// Adapted from MIT-licensed NovaCut (722178133bc8d82592ddc093382511e3e8e591b2).
import AVFoundation
import Foundation
import Vision

enum DetectorDeSujeto {

    struct Muestra: Sendable {
        var frame: Int64
        var centro: (x: Double, y: Double)
        var tamano: Double
    }

    static func rastrear(
        medio: MedioResuelto,
        duracionDelClip: Int64,
        entradaEnOrigen: Int64,
        timebase: Timebase,
        paso: Int64 = 30
    ) async -> [Muestra] {
        guard medio.tieneVideo, paso > 0 else { return [] }
        let generador = AVAssetImageGenerator(asset: medio.asset)
        generador.appliesPreferredTrackTransform = true
        generador.maximumSize = CGSize(width: 360, height: 640)

        var salida: [Muestra] = []
        var seguimiento: VNTrackObjectRequest?
        var ultimoCentro: (x: Double, y: Double) = (0.5, 0.5)
        var ultimoTamano: Double = 0.1

        var frame = entradaEnOrigen
        while frame < entradaEnOrigen + duracionDelClip, !Task.isCancelled {
            let segundo = timebase.segundos(frame)
            guard let cg = try? await generador.image(
                at: CMTime(seconds: segundo, preferredTimescale: 600)
            ).image else { break }
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])

            if let actual = seguimiento {
                try? handler.perform([actual])
                if let rect = (actual.results as? [VNDetectedObjectObservation])?.first?.boundingBox {
                    let centro = (x: Double(rect.midX), y: 1 - Double(rect.midY))
                    ultimoCentro = centro
                    ultimoTamano = Double(rect.width)
                    salida.append(Muestra(frame: frame - entradaEnOrigen, centro: centro, tamano: Double(rect.width)))
                } else {
                    seguimiento = nil
                    salida.append(Muestra(frame: frame - entradaEnOrigen, centro: ultimoCentro, tamano: ultimoTamano))
                }
            } else {
                let deteccion = VNDetectFaceRectanglesRequest()
                try? handler.perform([deteccion])
                if let observacion = deteccion.results?.first {
                    let rect = observacion.boundingBox
                    let centro = (x: Double(rect.midX), y: 1 - Double(rect.midY))
                    ultimoCentro = centro
                    ultimoTamano = Double(rect.width)
                    salida.append(Muestra(frame: frame - entradaEnOrigen, centro: centro, tamano: Double(rect.width)))
                    let track = VNTrackObjectRequest(detectedObjectObservation: observacion)
                    track.trackingLevel = .accurate
                    seguimiento = track
                } else {
                    salida.append(Muestra(frame: frame - entradaEnOrigen, centro: ultimoCentro, tamano: ultimoTamano))
                }
            }
            frame += paso
        }
        return salida
    }

    static func suavizar(_ muestras: [Muestra], ventana: Int = 3) -> [Muestra] {
        guard muestras.count > 1 else { return muestras }
        let radio = max(1, ventana / 2)
        return muestras.enumerated().map { indice, muestra in
            let desde = max(0, indice - radio)
            let hasta = min(muestras.count - 1, indice + radio)
            let vecinas = muestras[desde...hasta]
            let centroX = vecinas.map { $0.centro.x }.reduce(0, +) / Double(vecinas.count)
            let centroY = vecinas.map { $0.centro.y }.reduce(0, +) / Double(vecinas.count)
            return Muestra(frame: muestra.frame, centro: (centroX, centroY), tamano: muestra.tamano)
        }
    }
}

enum ReframeVertical {

    struct Encuadre {
        var posicionY: Double
        var escala: Double
    }

    static func keyframes(de muestras: [DetectorDeSujeto.Muestra]) -> [ClipKeyframe] {
        guard !muestras.isEmpty else { return [] }
        let tamanoDeReferencia = 0.30
        return muestras.map { muestra in
            let escala = min(max(tamanoDeReferencia / max(muestra.tamano, 0.05) * 100, 100), 250)
            let posicionY = (muestra.centro.y - 0.5) * 200
            let transformacion = TransformacionDeClip(
                posicionX: 0,
                posicionY: posicionY,
                escala: escala
            )
            return ClipKeyframe(frame: muestra.frame, transformacion: transformacion, ganancia: 0)
        }
    }

    static func aplicar(
        a clip: Clip,
        muestras: [DetectorDeSujeto.Muestra],
        transformacionBase: TransformacionDeClip
    ) -> Clip {
        let claves = keyframes(de: muestras).map { clave in
            var c = clave
            c.transformacion.rotacion = transformacionBase.rotacion
            c.transformacion.opacidad = transformacionBase.opacidad
            c.transformacion.recorteIzquierda = transformacionBase.recorteIzquierda
            c.transformacion.recorteDerecha = transformacionBase.recorteDerecha
            c.transformacion.recorteArriba = transformacionBase.recorteArriba
            c.transformacion.recorteAbajo = transformacionBase.recorteAbajo
            return c
        }
        return clip.withKeyframes(claves)
    }
}
