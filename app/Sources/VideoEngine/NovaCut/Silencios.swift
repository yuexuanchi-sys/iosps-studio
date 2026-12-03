// Adapted from MIT-licensed NovaCut (722178133bc8d82592ddc093382511e3e8e591b2).
import Foundation

struct TramoDeSilencio: Hashable, Sendable {
    var desde: Double
    var hasta: Double

    var duracion: Double { hasta - desde }
}

enum DetectorDeSilencios {

    static let umbralPorDefecto = -25.0

    static let histeresisPorDefecto = 8.0

    static func silencios(
        curva: [Double],
        pasoEnSegundos: Double,
        integrada: Double,
        umbralRelativo: Double = umbralPorDefecto,
        histeresis: Double = histeresisPorDefecto,
        minimoEnSegundos: Double = 0.5,
        guardaEnSegundos: Double = 0.12
    ) -> [TramoDeSilencio] {
        guard !curva.isEmpty, pasoEnSegundos > 0, integrada.isFinite else { return [] }

        let entrar = integrada + umbralRelativo
        let salir = entrar + histeresis

        var crudos: [TramoDeSilencio] = []
        var inicio: Int?

        for (indice, nivel) in curva.enumerated() {
            if inicio == nil {
                if nivel < entrar { inicio = indice }
            } else if nivel > salir {
                crudos.append(TramoDeSilencio(
                    desde: Double(inicio!) * pasoEnSegundos,
                    hasta: Double(indice) * pasoEnSegundos
                ))
                inicio = nil
            }
        }
        if let abierto = inicio {
            crudos.append(TramoDeSilencio(
                desde: Double(abierto) * pasoEnSegundos,
                hasta: Double(curva.count) * pasoEnSegundos
            ))
        }

        let duracionTotal = Double(curva.count) * pasoEnSegundos

        return crudos.compactMap { tramo in
            let porDelante = tramo.desde <= 0 ? 0 : guardaEnSegundos
            let porDetras = tramo.hasta >= duracionTotal ? 0 : guardaEnSegundos

            let recortado = TramoDeSilencio(
                desde: tramo.desde + porDelante,
                hasta: tramo.hasta - porDetras
            )
            guard recortado.duracion >= minimoEnSegundos else { return nil }
            return recortado
        }
    }
}
