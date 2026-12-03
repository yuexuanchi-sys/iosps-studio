// Adapted from MIT-licensed NovaCut (722178133bc8d82592ddc093382511e3e8e591b2).
import CoreVideo
import Foundation
import SwiftUI

enum FormaDeOnda {
    static func calcular(
        del pixelBuffer: CVPixelBuffer,
        puntos: Int = 256,
        niveles: Int = 256
    ) -> [[Float]]? {
        distribucionPorColumna(pixelBuffer, puntos: puntos, niveles: niveles, esRGB: false)?.first
    }
}

enum ParadeRGB {
    static func calcular(
        del pixelBuffer: CVPixelBuffer,
        puntos: Int = 256,
        niveles: Int = 256
    ) -> [[[Float]]]? {
        distribucionPorColumna(pixelBuffer, puntos: puntos, niveles: niveles, esRGB: true)
    }
}

private func distribucionPorColumna(
    _ buffer: CVPixelBuffer,
    puntos: Int,
    niveles: Int,
    esRGB: Bool
) -> [[[Float]]]? {
    guard puntos > 0, niveles > 0, CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_32BGRA,
          CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess else { return nil }
    defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
    guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
    let ancho = CVPixelBufferGetWidth(buffer)
    let alto = CVPixelBufferGetHeight(buffer)
    let bytesPorFila = CVPixelBufferGetBytesPerRow(buffer)
    guard ancho > 0, alto > 0 else { return nil }
    let columnas = min(puntos, ancho)
    let canales = esRGB ? 3 : 1
    let datos = base.assumingMemoryBound(to: UInt8.self)
    var resultado = (0..<canales).map { _ in
        Array(repeating: Array(repeating: Float(0), count: niveles), count: columnas)
    }
    let pasoVertical = max(1, alto / 128)
    func indice(_ componente: Int) -> Int { componente * (niveles - 1) / 255 }
    for columna in 0..<columnas {
        let x = (2 * columna + 1) * ancho / (2 * columnas)
        for y in stride(from: 0, to: alto, by: pasoVertical) {
            let i = y * bytesPorFila + x * 4
            let b = Int(datos[i])
            let g = Int(datos[i + 1])
            let r = Int(datos[i + 2])
            if esRGB {
                resultado[0][columna][indice(r)] += 1
                resultado[1][columna][indice(g)] += 1
                resultado[2][columna][indice(b)] += 1
            } else {
                resultado[0][columna][indice((299 * r + 587 * g + 114 * b + 500) / 1000)] += 1
            }
        }
    }
    return resultado
}

enum HistogramaDeLuminancia {

    static func calcular(
        del pixelBuffer: CVPixelBuffer,
        niveles: Int = 256
    ) -> [Float]? {
        guard CVPixelBufferGetPixelFormatType(pixelBuffer) == kCVPixelFormatType_32BGRA,
              CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let ancho = CVPixelBufferGetWidth(pixelBuffer)
        let alto = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPorFila = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard ancho > 0, alto > 0 else { return nil }

        guard niveles > 0 else { return nil }
        var histograma = [UInt64](repeating: 0, count: niveles)
        let datos = base.assumingMemoryBound(to: UInt8.self)
        let paso = max(1, Int(sqrt(Double(ancho) * Double(alto) / 120_000)))
        for y in stride(from: 0, to: alto, by: paso) {
            for x in stride(from: 0, to: ancho, by: paso) {
                let i = y * bytesPorFila + x * 4
                let b = Double(datos[i])
                let g = Double(datos[i + 1])
                let r = Double(datos[i + 2])
                let luma = Int((0.299 * r + 0.587 * g + 0.114 * b).rounded())
                histograma[luma * (niveles - 1) / 255] += 1
            }
        }
        let total = max(1, histograma.reduce(0, +))
        return histograma.map { Float(Double($0) / Double(total)) }
    }
}

enum Vectorscopio {

    static func calcular(
        del pixelBuffer: CVPixelBuffer,
        resolucion: Int = 256
    ) -> [[Float]]? {
        guard CVPixelBufferGetPixelFormatType(pixelBuffer) == kCVPixelFormatType_32BGRA,
              CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let ancho = CVPixelBufferGetWidth(pixelBuffer)
        let alto = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPorFila = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard ancho > 0, alto > 0 else { return nil }

        guard resolucion > 0 else { return nil }
        var densidad = [[Float]](repeating: [Float](repeating: 0, count: resolucion), count: resolucion)
        let datos = base.assumingMemoryBound(to: UInt8.self)
        let paso = max(1, Int(sqrt(Double(ancho) * Double(alto) / 60_000)))

        for y in stride(from: 0, to: alto, by: paso) {
            for x in stride(from: 0, to: ancho, by: paso) {
                let i = y * bytesPorFila + x * 4
                let b = Double(datos[i]) / 255
                let g = Double(datos[i + 1]) / 255
                let r = Double(datos[i + 2]) / 255
                let yl = 0.299 * r + 0.587 * g + 0.114 * b
                let u = (b - yl) / 1.4
                let v = (r - yl) / 1.4
                let columna = min(resolucion - 1, max(0, Int((0.5 + u) * Double(resolucion))))
                let nivel = min(resolucion - 1, max(0, Int((0.5 + v) * Double(resolucion))))
                densidad[columna][nivel] += 1
            }
        }
        return densidad
    }
}

struct VistaDeVectorscopio: View {
    var densidad: [[Float]]?

    var body: some View {
        Canvas { contexto, tamano in
            contexto.fill(Path(CGRect(origin: .zero, size: tamano)), with: .color(.black.opacity(0.85)))

            guard let densidad, !densidad.isEmpty else {
                contexto.draw(Text("暂无画面").font(.system(size: 11)).foregroundStyle(.secondary),
                              at: CGPoint(x: tamano.width / 2, y: tamano.height / 2))
                return
            }

            let centro = CGPoint(x: tamano.width / 2, y: tamano.height / 2)
            var ejes = Path()
            ejes.move(to: CGPoint(x: 0, y: centro.y))
            ejes.addLine(to: CGPoint(x: tamano.width, y: centro.y))
            ejes.move(to: CGPoint(x: centro.x, y: 0))
            ejes.addLine(to: CGPoint(x: centro.x, y: tamano.height))
            contexto.stroke(ejes, with: .color(.white.opacity(0.3)), lineWidth: 0.5)

            for objetivo in Self.objetivos {
                let x = centro.x + CGFloat(objetivo.u) * tamano.width
                let y = centro.y - CGFloat(objetivo.v) * tamano.height
                let circulo = Path(ellipseIn: CGRect(x: x - 5, y: y - 5, width: 10, height: 10))
                contexto.stroke(circulo, with: .color(objetivo.color.opacity(0.7)), lineWidth: 1)
            }

            let resolucion = densidad.count
            let maximo = densidad.flatMap { $0 }.max() ?? 1
            let escalaX = tamano.width / CGFloat(resolucion)
            let escalaY = tamano.height / CGFloat(resolucion)
            for u in 0..<resolucion {
                for v in 0..<resolucion where densidad[u][v] > 0 {
                    let x = CGFloat(u) * escalaX
                    let y = tamano.height - CGFloat(v) * escalaY
                    let radio = max(0.6, CGFloat(densidad[u][v]) / CGFloat(maximo) * escalaX * 2)
                    contexto.fill(
                        Path(ellipseIn: CGRect(x: x - radio, y: y - radio, width: radio * 2, height: radio * 2)),
                        with: .color(.cyan.opacity(0.8))
                    )
                }
            }
        }
        .frame(height: 140)
    }

    private static let objetivos: [(u: Double, v: Double, color: Color)] = {
        let barras: [(Double, Double, Color)] = [
            (0.701, -0.299, .red),
            (-0.587, -0.587, .green),
            (-0.114, 0.886, .blue),
            (0.114, -0.886, .yellow),
            (0.587, 0.587, .cyan),
            (-0.701, 0.299, .purple),
        ]
        return barras.map { (Double($0.0 * 0.75) / 1.4, Double($0.1 * 0.75) / 1.4, $0.2) }
    }()
}

struct VistaDeFormaDeOnda: View {
    var distribucion: [[Float]]?
    var nivelDeReferencia: Double = 100

    var body: some View {
        Canvas { contexto, tamano in
            contexto.fill(Path(CGRect(origin: .zero, size: tamano)), with: .color(.black.opacity(0.85)))

            guard let distribucion, !distribucion.isEmpty else {
                contexto.draw(Text("暂无画面").font(.system(size: 11)).foregroundStyle(.secondary),
                              at: CGPoint(x: tamano.width / 2, y: tamano.height / 2))
                return
            }

            let columnas = distribucion.count
            let niveles = distribucion[0].count
            let maximo = distribucion.flatMap { $0 }.max() ?? 1
            let escalaX = tamano.width / CGFloat(columnas)
            let escalaY = tamano.height / CGFloat(niveles)

            for columna in 0..<columnas {
                var alturaAcumulada: CGFloat = 0
                for nivel in 0..<niveles {
                    let densidad = distribucion[columna][nivel]
                    guard densidad > 0.001 else { continue }
                    let alto = max(0.5, CGFloat(densidad) / CGFloat(maximo) * escalaY * 0.8)
                    let rect = CGRect(
                        x: CGFloat(columna) * escalaX,
                        y: tamano.height - CGFloat(nivel) * escalaY - alto,
                        width: max(0.5, escalaX + 0.5),
                        height: alto
                    )
                    let sobre = nivel > Int(Double(niveles) * nivelDeReferencia / 100)
                    contexto.fill(
                        Path(rect),
                        with: .color(sobre ? .red.opacity(0.5) : .green.opacity(0.6))
                    )
                    alturaAcumulada += alto
                }
            }

            let yReferencia = tamano.height * CGFloat(nivelDeReferencia / 100)
            var linea = Path()
            linea.move(to: CGPoint(x: 0, y: yReferencia))
            linea.addLine(to: CGPoint(x: tamano.width, y: yReferencia))
            contexto.stroke(linea, with: .color(.white.opacity(0.4)), lineWidth: 0.5)
        }
        .frame(height: 140)
    }
}

struct VistaDeParadeRGB: View {
    var distribucion: [[[Float]]]?

    var body: some View {
        Canvas { contexto, tamano in
            contexto.fill(Path(CGRect(origin: .zero, size: tamano)), with: .color(.black.opacity(0.85)))
            guard let distribucion, distribucion.count == 3,
                  let columnas = distribucion.first?.count, columnas > 0 else {
                contexto.draw(Text("暂无画面").font(.system(size: 11)).foregroundStyle(.secondary),
                              at: CGPoint(x: tamano.width / 2, y: tamano.height / 2))
                return
            }
            let colores: [Color] = [.red, .green, .blue]
            let niveles = distribucion[0][0].count
            let anchoCanal = tamano.width / 3
            for canal in 0..<3 {
                let maximo = distribucion[canal].flatMap { $0 }.max() ?? 1
                let escalaX = anchoCanal / CGFloat(columnas)
                let escalaY = tamano.height / CGFloat(niveles)
                for columna in 0..<columnas {
                    var alturaAcumulada: CGFloat = 0
                    for nivel in 0..<niveles {
                        let densidad = distribucion[canal][columna][nivel]
                        guard densidad > 0.001 else { continue }
                        let alto = max(0.5, CGFloat(densidad) / CGFloat(maximo) * escalaY * 0.8)
                        let rect = CGRect(
                            x: CGFloat(canal) * anchoCanal + CGFloat(columna) * escalaX,
                            y: tamano.height - CGFloat(nivel) * escalaY - alto,
                            width: max(0.5, escalaX + 0.5),
                            height: alto
                        )
                        contexto.fill(Path(rect), with: .color(colores[canal].opacity(0.55)))
                        alturaAcumulada += alto
                    }
                }
                if canal > 0 {
                    var linea = Path()
                    linea.move(to: CGPoint(x: CGFloat(canal) * anchoCanal, y: 0))
                    linea.addLine(to: CGPoint(x: CGFloat(canal) * anchoCanal, y: tamano.height))
                    contexto.stroke(linea, with: .color(.white.opacity(0.2)), lineWidth: 0.5)
                }
            }
        }
        .frame(height: 140)
    }
}

struct VistaDeHistograma: View {
    var distribucion: [Float]?

    var body: some View {
        Canvas { contexto, tamano in
            contexto.fill(Path(CGRect(origin: .zero, size: tamano)), with: .color(.black.opacity(0.85)))
            guard let distribucion, !distribucion.isEmpty else {
                contexto.draw(Text("暂无画面").font(.system(size: 11)).foregroundStyle(.secondary),
                              at: CGPoint(x: tamano.width / 2, y: tamano.height / 2))
                return
            }
            let niveles = distribucion.count
            let maximo = distribucion.max() ?? 1
            let escalaX = tamano.width / CGFloat(niveles)
            for nivel in 0..<niveles {
                let densidad = distribucion[nivel]
                guard densidad > 0.001 else { continue }
                let alto = max(0.5, CGFloat(densidad) / CGFloat(maximo) * tamano.height * 0.92)
                let rect = CGRect(
                    x: CGFloat(nivel) * escalaX,
                    y: tamano.height - alto,
                    width: max(0.5, escalaX + 0.5),
                    height: alto
                )
                contexto.fill(Path(rect), with: .color(.white.opacity(0.7)))
            }
        }
        .frame(height: 140)
    }
}
