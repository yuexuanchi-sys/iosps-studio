// Adapted from MIT-licensed NovaCut (722178133bc8d82592ddc093382511e3e8e591b2).
import AVFoundation
import Foundation

struct ResultadoDeLimpiezaDeProxies {
    let archivosEliminados: Int
    let bytesLiberados: Int64
}

struct UsoDeCacheDeProxies {
    let archivos: Int
    let bytesTotales: Int64
    let bytesEnUso: Int64

    var bytesDesalojables: Int64 { bytesTotales - bytesEnUso }
}

struct ResultadoDeDesalojoDeProxies {
    let archivosEliminados: Int
    let bytesLiberados: Int64
    let bytesRestantes: Int64
    let excedeElLimite: Bool
}

enum ProxyService {
    private static var carpeta: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("IOSPS/NovaCut/Proxies", isDirectory: true)
    }

    static func huella(de origen: URL) -> UInt64? {
        guard let valores = try? origen.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]),
              let bytes = valores.fileSize else { return nil }
        let modificado = valores.contentModificationDate?.timeIntervalSince1970.bitPattern ?? 0
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        func mezclar(_ valor: UInt64) {
            withUnsafeBytes(of: valor.littleEndian) { crudos in
                for byte in crudos {
                    hash ^= UInt64(byte)
                    hash = hash &* 0x0000_0100_0000_01b3
                }
            }
        }
        mezclar(UInt64(bitPattern: Int64(bytes)))
        mezclar(modificado)
        for byte in origen.standardizedFileURL.path.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return hash
    }

    static func nombre(id: UUID, huella: UInt64?) -> String {
        guard let huella else { return "\(id.uuidString).mp4" }
        return "\(id.uuidString)~\(String(format: "%016llx", huella)).mp4"
    }

    static func idDeProxy(_ url: URL) -> UUID? {
        guard url.pathExtension.lowercased() == "mp4" else { return nil }
        let nombre = url.deletingPathExtension().lastPathComponent
        return UUID(uuidString: String(nombre.prefix(while: { $0 != "~" })))
    }

    static func crear(
        id: UUID, origen: URL, asset: AVAsset, isolation: isolated (any Actor)? = #isolation
    ) async throws -> URL {
        try Task.checkCancellation()
        let esperado = nombre(id: id, huella: huella(de: origen))
        let destino = carpeta.appendingPathComponent(esperado)
        if FileManager.default.fileExists(atPath: destino.path),
           (try? await AVURLAsset(url: destino).load(.isPlayable)) == true {
            try Task.checkCancellation()
            marcarUso(destino)
            return destino
        }
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)

        let temporal = EscrituraAtomica.temporal(para: destino)
        defer { try? FileManager.default.removeItem(at: temporal) }

        guard let exportador = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetMediumQuality) else {
            throw ProxyError.noDisponible
        }
        exportador.shouldOptimizeForNetworkUse = false
        if #available(macOS 15.0, *) {
            try await exportador.export(to: temporal, as: .mp4)
        } else {
            exportador.outputURL = temporal
            exportador.outputFileType = .mp4
            await exportador.export()
            guard exportador.status == .completed else {
                if exportador.status == .cancelled || Task.isCancelled { throw ProxyError.cancelled }
                throw exportador.error ?? ProxyError.fallo
            }
        }
        try Task.checkCancellation()
        try EscrituraAtomica.instalar(temporal, en: destino)
        retirarVersionesAnteriores(id: id, excepto: destino, en: carpeta)
        return destino
    }

    @discardableResult
    static func retirarVersionesAnteriores(id: UUID, excepto vigente: URL, en carpeta: URL) -> Int {
        var retirados = 0
        for entrada in inventario(en: carpeta)
        where entrada.id == id && entrada.url.lastPathComponent != vigente.lastPathComponent {
            if (try? FileManager.default.removeItem(at: entrada.url)) != nil { retirados += 1 }
        }
        return retirados
    }

    static func limpiar(conservando ids: Set<UUID>) -> ResultadoDeLimpiezaDeProxies {
        limpiar(conservando: ids, en: carpeta)
    }

    static func uso(conservando ids: Set<UUID>) -> UsoDeCacheDeProxies {
        uso(conservando: ids, en: carpeta)
    }

    static func uso(conservando ids: Set<UUID>, en carpeta: URL) -> UsoDeCacheDeProxies {
        let entradas = inventario(en: carpeta)
        return UsoDeCacheDeProxies(
            archivos: entradas.count,
            bytesTotales: entradas.reduce(0) { $0 + $1.bytes },
            bytesEnUso: entradas.filter { ids.contains($0.id) }.reduce(0) { $0 + $1.bytes }
        )
    }

    @discardableResult
    static func aplicarLimite(bytes limite: Int64, conservando ids: Set<UUID>) -> ResultadoDeDesalojoDeProxies {
        aplicarLimite(bytes: limite, conservando: ids, en: carpeta)
    }

    @discardableResult
    static func aplicarLimite(
        bytes limite: Int64,
        conservando ids: Set<UUID>,
        en carpeta: URL
    ) -> ResultadoDeDesalojoDeProxies {
        var entradas = inventario(en: carpeta)
        var restantes = entradas.reduce(0) { $0 + $1.bytes }
        guard limite > 0 else {
            return ResultadoDeDesalojoDeProxies(
                archivosEliminados: 0, bytesLiberados: 0, bytesRestantes: restantes, excedeElLimite: false
            )
        }
        entradas.sort { ($0.acceso, $0.url.lastPathComponent) < ($1.acceso, $1.url.lastPathComponent) }

        var eliminados = 0
        var liberados: Int64 = 0
        for entrada in entradas where restantes > limite {
            guard !ids.contains(entrada.id) else { continue }
            guard (try? FileManager.default.removeItem(at: entrada.url)) != nil else { continue }
            eliminados += 1
            liberados += entrada.bytes
            restantes -= entrada.bytes
        }
        return ResultadoDeDesalojoDeProxies(
            archivosEliminados: eliminados,
            bytesLiberados: liberados,
            bytesRestantes: restantes,
            excedeElLimite: restantes > limite
        )
    }

    static func marcarUso(_ url: URL) {
        var valores = URLResourceValues()
        valores.contentAccessDate = Date()
        var url = url
        try? url.setResourceValues(valores)
    }

    static func enGigabytes(_ bytes: Int64) -> String {
        let gb = Double(bytes) / 1_000_000_000
        return gb < 0.1
            ? String(format: "%.0f 兆字节", Double(bytes) / 1_000_000)
            : String(format: "%.2f 吉字节", gb)
    }

    private struct EntradaDeCache {
        let id: UUID
        let url: URL
        let bytes: Int64
        let acceso: Date
    }

    private static func inventario(en carpeta: URL) -> [EntradaDeCache] {
        let claves: [URLResourceKey] = [.fileSizeKey, .contentAccessDateKey, .contentModificationDateKey]
        guard let archivos = try? FileManager.default.contentsOfDirectory(
            at: carpeta, includingPropertiesForKeys: claves, options: [.skipsHiddenFiles]
        ) else { return [] }
        return archivos.compactMap { archivo in
            guard let id = idDeProxy(archivo),
                  let valores = try? archivo.resourceValues(forKeys: Set(claves)) else { return nil }
            return EntradaDeCache(
                id: id,
                url: archivo,
                bytes: Int64(valores.fileSize ?? 0),
                acceso: valores.contentAccessDate ?? valores.contentModificationDate ?? .distantPast
            )
        }
    }

    static func limpiar(conservando ids: Set<UUID>, en carpeta: URL) -> ResultadoDeLimpiezaDeProxies {
        guard let archivosEnCache = try? FileManager.default.contentsOfDirectory(
            at: carpeta,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return ResultadoDeLimpiezaDeProxies(archivosEliminados: 0, bytesLiberados: 0)
        }

        var eliminados = 0
        var bytesLiberados: Int64 = 0
        for archivo in archivosEnCache {
            guard let id = idDeProxy(archivo), !ids.contains(id) else { continue }
            let bytes = (try? archivo.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
            guard (try? FileManager.default.removeItem(at: archivo)) != nil else { continue }
            eliminados += 1
            bytesLiberados += bytes
        }
        return ResultadoDeLimpiezaDeProxies(
            archivosEliminados: eliminados,
            bytesLiberados: bytesLiberados
        )
    }
}

enum ProxyError: LocalizedError {
    case noDisponible
    case cancelled
    case fallo

    var errorDescription: String? {
        switch self {
        case .noDisponible: "系统无法为此素材创建低分辨率预览。"
        case .cancelled: "已取消生成预览缓存。"
        case .fallo: "无法生成预览缓存。"
        }
    }
}
