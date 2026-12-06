import CoreGraphics
import Foundation

/// Una LUT `.cube` ya convertida a los datos que espera `CIColorCube`.
struct CuboDeLUT {
    /// `LUT_3D_SIZE`: arista del cubo (33, 17, 65…).
    let tamano: Int
    /// N³ entradas RGBA en coma flotante, con el índice azul variando más rápido
    /// —el orden del estándar `.cube`, que es el que espera Core Image—.
    let datos: Data
}
/// Lee y convierte archivos `.cube` —el formato de LUTs de DaVinci, Premiere y
/// compañía— a los datos de `CIColorCube`.
///
/// El formato: `LUT_3D_SIZE N` seguido de N³ líneas «r g b», con comentarios `#`
/// y `DOMAIN_MIN`/`DOMAIN_MAX` opcionales. Es lógica pura a propósito: se
/// verifica sin abrir la aplicación ni decodificar nada.
enum ParseadorDeCubes {

    /// Las LUTs no cambian dentro de una sesión; se cachean por ruta.
    // Every cache access uses cerrojo.
    private nonisolated(unsafe) static var cache: [String: CuboDeLUT] = [:]
    private static let cerrojo = NSLock()

    static func rutaLocal(_ referencia: String) -> String? {
        guard !referencia.isEmpty else { return nil }
        if referencia.hasPrefix("/") {
            return FileManager.default.isReadableFile(atPath: referencia) ? referencia : nil
        }
        guard referencia == (referencia as NSString).lastPathComponent,
              (referencia as NSString).pathExtension.lowercased() == "cube" else { return nil }
        let stem = (referencia as NSString).deletingPathExtension
        if let builtin = Bundle.main.url(forResource: stem, withExtension: "cube", subdirectory: "LUTs") {
            return builtin.path
        }
        if let gtg = Bundle.main.url(forResource: stem, withExtension: "cube", subdirectory: "AssetPacks/gtg-color-grading") {
            return gtg.path
        }
        return nil
    }

    static func cargar(ruta: String) -> CuboDeLUT? {
        cerrojo.lock()
        if let cubo = cache[ruta] {
            cerrojo.unlock()
            return cubo
        }
        cerrojo.unlock()

        guard let contenido = try? String(contentsOfFile: ruta, encoding: .utf8),
              let cubo = parsear(contenido: contenido) else { return nil }
        cerrojo.lock()
        cache[ruta] = cubo
        cerrojo.unlock()
        return cubo
    }

    /// Lógica pura, testeable sin archivos.
    static func parsear(contenido: String) -> CuboDeLUT? {
        var tamano3D: Int?
        var tamano1D: Int?
        var minimo = (0.0, 0.0, 0.0)
        var maximo = (1.0, 1.0, 1.0)
        var valores: [Double] = []

        for linea in contenido.components(separatedBy: .newlines) {
            let limpia = linea.trimmingCharacters(in: .whitespaces)
            if limpia.isEmpty || limpia.hasPrefix("#") { continue }
            let partes = limpia.split(separator: " ", omittingEmptySubsequences: true)
            guard !partes.isEmpty else { continue }
            switch partes[0] {
            case "LUT_3D_SIZE" where partes.count == 2:
                tamano3D = Int(partes[1])
            case "LUT_1D_SIZE" where partes.count == 2:
                tamano1D = Int(partes[1])
            case "DOMAIN_MIN" where partes.count == 4:
                minimo = (Double(partes[1]) ?? 0, Double(partes[2]) ?? 0, Double(partes[3]) ?? 0)
            case "DOMAIN_MAX" where partes.count == 4:
                maximo = (Double(partes[1]) ?? 1, Double(partes[2]) ?? 1, Double(partes[3]) ?? 1)
            default:
                if partes.count >= 3,
                   let r = Double(partes[0]),
                   let g = Double(partes[1]),
                   let b = Double(partes[2]) {
                    valores.append(r)
                    valores.append(g)
                    valores.append(b)
                }
            }
        }

        if let n = tamano3D, n > 0 {
            let esperadas = n * n * n * 3
            guard valores.count >= esperadas else { return nil }
            let trimmed = Array(valores.prefix(esperadas))
            if n == 65 {
                return remuestrearCubo3D(trimmed, desde: 65, hasta: 33, minimo: minimo, maximo: maximo)
            }
            guard n <= 64 else { return nil }
            return CuboDeLUT(
                tamano: n,
                datos: datosRGBA(trimmed, tamano: n, minimo: minimo, maximo: maximo)
            )
        }
        if let n = tamano1D, n > 0, !valores.isEmpty {
            return cuboDeUnaDimension(Array(valores.prefix(n * 3)), tamano: n, minimo: minimo, maximo: maximo)
        }
        return nil
    }

    /// Una LUT 1D aplica una curva a cada canal por separado: se expande a un
    /// cubo donde la entrada (r, g, b) vale (fR[r], fG[g], fB[b]), interpolando
    /// linealmente entre puntos de la curva.
    private static func cuboDeUnaDimension(_ valores: [Double], tamano: Int, minimo: (Double, Double, Double), maximo: (Double, Double, Double)) -> CuboDeLUT? {
        guard valores.count >= tamano * 3 else { return nil }

        func curva(_ canal: Int) -> [(entrada: Double, salida: Double)] {
            (0..<tamano).map { i in
                let v = valores[i * 3 + canal]
                let salida: Double
                switch canal {
                case 0: salida = min(max(v, minimo.0), maximo.0)
                case 1: salida = min(max(v, minimo.1), maximo.1)
                default: salida = min(max(v, minimo.2), maximo.2)
                }
                return (Double(i) / Double(tamano - 1), salida)
            }
        }
        let rojos = curva(0)
        let verdes = curva(1)
        let azules = curva(2)

        func aplicar(_ curva: [(entrada: Double, salida: Double)], _ x: Double) -> Double {
            if x <= curva[0].entrada { return curva[0].salida }
            if x >= curva[curva.count - 1].entrada { return curva[curva.count - 1].salida }
            for i in 1..<curva.count where x <= curva[i].entrada {
                let a = curva[i - 1]
                let b = curva[i]
                let t = (x - a.entrada) / max(b.entrada - a.entrada, 1e-9)
                return a.salida + (b.salida - a.salida) * t
            }
            return curva[curva.count - 1].salida
        }

        var datos = Data(capacity: tamano * tamano * tamano * 4 * MemoryLayout<Float>.size)
        for indice in 0..<(tamano * tamano * tamano) {
            let b = Double(indice % tamano) / Double(tamano - 1)
            let g = Double((indice / tamano) % tamano) / Double(tamano - 1)
            let r = Double(indice / (tamano * tamano)) / Double(tamano - 1)
            let rg = Float(aplicar(rojos, r))
            let gg = Float(aplicar(verdes, g))
            let bg = Float(aplicar(azules, b))
            datos.append(contentsOf: withUnsafeBytes(of: rg) { Array($0) })
            datos.append(contentsOf: withUnsafeBytes(of: gg) { Array($0) })
            datos.append(contentsOf: withUnsafeBytes(of: bg) { Array($0) })
            datos.append(contentsOf: withUnsafeBytes(of: Float(1)) { Array($0) })
        }
        return CuboDeLUT(tamano: tamano, datos: datos)
    }

    /// Convierte las entradas (r g b) del archivo a RGBA en coma flotante, con
    /// el alfa a 1 y el dominio recortado a 0…1 (Core Image los exige).
    private static func datosRGBA(_ valores: [Double], tamano: Int, minimo: (Double, Double, Double), maximo: (Double, Double, Double)) -> Data {
        let escalaR = maximo.0 - minimo.0 > 0 ? 1.0 / (maximo.0 - minimo.0) : 1.0
        let escalaG = maximo.1 - minimo.1 > 0 ? 1.0 / (maximo.1 - minimo.1) : 1.0
        let escalaB = maximo.2 - minimo.2 > 0 ? 1.0 / (maximo.2 - minimo.2) : 1.0

        var datos = Data(capacity: valores.count / 3 * 4 * MemoryLayout<Float>.size)
        var i = 0
        while i + 2 < valores.count {
            let r = Float(min(max((valores[i] - minimo.0) * escalaR, 0), 1))
            let g = Float(min(max((valores[i + 1] - minimo.1) * escalaG, 0), 1))
            let b = Float(min(max((valores[i + 2] - minimo.2) * escalaB, 0), 1))
            datos.append(contentsOf: withUnsafeBytes(of: r) { Array($0) })
            datos.append(contentsOf: withUnsafeBytes(of: g) { Array($0) })
            datos.append(contentsOf: withUnsafeBytes(of: b) { Array($0) })
            datos.append(contentsOf: withUnsafeBytes(of: Float(1)) { Array($0) })
            i += 3
        }
        return datos
    }

    private static func remuestrearCubo3D(
        _ valores: [Double],
        desde dim: Int,
        hasta objetivo: Int,
        minimo: (Double, Double, Double),
        maximo: (Double, Double, Double)
    ) -> CuboDeLUT {
        let escalaR = maximo.0 - minimo.0 > 0 ? 1.0 / (maximo.0 - minimo.0) : 1.0
        let escalaG = maximo.1 - minimo.1 > 0 ? 1.0 / (maximo.1 - minimo.1) : 1.0
        let escalaB = maximo.2 - minimo.2 > 0 ? 1.0 / (maximo.2 - minimo.2) : 1.0
        func muestra(_ r: Int, _ g: Int, _ b: Int, _ ch: Int) -> Double {
            let raw = valores[(r + dim * (g + dim * b)) * 3 + ch]
            switch ch {
            case 0: return min(max((raw - minimo.0) * escalaR, 0), 1)
            case 1: return min(max((raw - minimo.1) * escalaG, 0), 1)
            default: return min(max((raw - minimo.2) * escalaB, 0), 1)
            }
        }
        var datos = Data(capacity: objetivo * objetivo * objetivo * 4 * MemoryLayout<Float>.size)
        let paso = Double(dim - 1) / Double(objetivo - 1)
        for bi in 0..<objetivo {
            let bf = Double(bi) * paso
            let b0 = Int(bf.rounded(.down))
            let b1 = min(dim - 1, b0 + 1)
            let bt = bf - Double(b0)
            for gi in 0..<objetivo {
                let gf = Double(gi) * paso
                let g0 = Int(gf.rounded(.down))
                let g1 = min(dim - 1, g0 + 1)
                let gt = gf - Double(g0)
                for ri in 0..<objetivo {
                    let rf = Double(ri) * paso
                    let r0 = Int(rf.rounded(.down))
                    let r1 = min(dim - 1, r0 + 1)
                    let rt = rf - Double(r0)
                    for ch in 0..<3 {
                        let c00 = muestra(r0, g0, b0, ch) * (1 - rt) + muestra(r1, g0, b0, ch) * rt
                        let c10 = muestra(r0, g1, b0, ch) * (1 - rt) + muestra(r1, g1, b0, ch) * rt
                        let c01 = muestra(r0, g0, b1, ch) * (1 - rt) + muestra(r1, g0, b1, ch) * rt
                        let c11 = muestra(r0, g1, b1, ch) * (1 - rt) + muestra(r1, g1, b1, ch) * rt
                        let c0 = c00 * (1 - gt) + c10 * gt
                        let c1 = c01 * (1 - gt) + c11 * gt
                        let val = Float(min(max(c0 * (1 - bt) + c1 * bt, 0), 1))
                        datos.append(contentsOf: withUnsafeBytes(of: val) { Array($0) })
                    }
                    datos.append(contentsOf: withUnsafeBytes(of: Float(1)) { Array($0) })
                }
            }
        }
        return CuboDeLUT(tamano: objetivo, datos: datos)
    }
}
