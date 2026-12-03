// Adapted from MIT-licensed NovaCut (722178133bc8d82592ddc093382511e3e8e591b2).
import Foundation

struct MedioPendiente: Sendable {
    let id: UUID
    let nombre: String
    let bytes: Int64

    init(id: UUID, nombre: String, bytes: Int64 = 0) {
        self.id = id
        self.nombre = nombre
        self.bytes = bytes
    }
}

struct ResultadoDeRevinculacion: Sendable {
    let encontrados: [UUID: URL]
    let sinEncontrar: [String]
    let archivosExaminados: Int
    let truncado: Bool
}

enum Revinculacion {
    static func buscar(
        _ pendientes: [MedioPendiente],
        en raiz: URL,
        maximoDeArchivos: Int = 200_000
    ) -> ResultadoDeRevinculacion {
        guard !pendientes.isEmpty else {
            return ResultadoDeRevinculacion(encontrados: [:], sinEncontrar: [], archivosExaminados: 0, truncado: false)
        }
        var buscados: [String: [MedioPendiente]] = [:]
        for pendiente in pendientes {
            buscados[pendiente.nombre.lowercased(), default: []].append(pendiente)
        }

        var candidatos: [String: [(url: URL, bytes: Int64, profundidad: Int)]] = [:]
        var examinados = 0
        var truncado = false
        let claves: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey, .nameKey]
        let recorrido = FileManager.default.enumerator(
            at: raiz,
            includingPropertiesForKeys: claves,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )
        while let archivo = recorrido?.nextObject() as? URL {
            if examinados >= maximoDeArchivos {
                truncado = true
                break
            }
            guard let valores = try? archivo.resourceValues(forKeys: Set(claves)),
                  valores.isRegularFile == true else { continue }
            examinados += 1
            let nombre = (valores.name ?? archivo.lastPathComponent).lowercased()
            guard buscados[nombre] != nil else { continue }
            candidatos[nombre, default: []].append(
                (archivo, Int64(valores.fileSize ?? 0), archivo.pathComponents.count)
            )
        }

        var encontrados: [UUID: URL] = [:]
        var sinEncontrar: [String] = []
        for pendiente in pendientes {
            let posibles = candidatos[pendiente.nombre.lowercased()] ?? []
            guard let elegido = posibles.min(by: { izquierda, derecha in
                let coincideIzquierda = pendiente.bytes > 0 && izquierda.bytes == pendiente.bytes
                let coincideDerecha = pendiente.bytes > 0 && derecha.bytes == pendiente.bytes
                if coincideIzquierda != coincideDerecha { return coincideIzquierda }
                if izquierda.profundidad != derecha.profundidad { return izquierda.profundidad < derecha.profundidad }
                return izquierda.url.path < derecha.url.path
            }) else {
                sinEncontrar.append(pendiente.nombre)
                continue
            }
            encontrados[pendiente.id] = elegido.url
        }
        return ResultadoDeRevinculacion(
            encontrados: encontrados,
            sinEncontrar: sinEncontrar,
            archivosExaminados: examinados,
            truncado: truncado
        )
    }

    static func resumen(_ resultado: ResultadoDeRevinculacion) -> String {
        let encontrados = resultado.encontrados.count
        var texto = "已重新连接 \(encontrados) 个素材"
        if !resultado.sinEncontrar.isEmpty {
            let muestra = resultado.sinEncontrar.prefix(3).joined(separator: "、")
            texto += " · \(resultado.sinEncontrar.count) 个素材仍未找到：\(muestra)"
        }
        if resultado.truncado {
            texto += " · 文件夹内素材过多，搜索提前结束"
        }
        return texto
    }
}
