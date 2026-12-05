// Adapted from MIT-licensed NovaCut (722178133bc8d82592ddc093382511e3e8e591b2).
import Foundation
import UniformTypeIdentifiers

struct ProyectoEditorcito: Codable {
    static let contentType = UTType(importedAs: "org.iosps.novacut-project", conformingTo: .json)

    struct MedioGuardado: Codable {
        let id: UUID
        let ruta: String
        let rutaRelativa: String?
        let duracion: Double
        let ancho: Double
        let alto: Double
        let bytes: Int64?
        let fps: Double?
        let vfr: Bool?
        let nombre: String
        let bin: String?
        let subclip: SubclipOrigen?
        var nombreDeArchivo: String? = nil
        var esFoto: Bool? = nil
    }

    let version: Int
    let nombre: String?
    let medios: [MedioGuardado]
    let montaje: LineaDeTiempo

    private struct ProyectoV1: Codable {
        struct SavedMedia: Codable {
            let id: UUID
            let path: String
            let duration: Double
            let width: Double
            let height: Double
            let fileSize: Int64?
            let frameRate: Double?
        }
        struct SavedClip: Codable {
            let id: UUID
            let mediaID: UUID
            let sourceIn: Double
            let sourceOut: Double
        }
        let version: Int
        let media: [SavedMedia]
        let clips: [SavedClip]
    }

    static func leer(_ datos: Data) throws -> ProyectoEditorcito {
        if let v2 = try? JSONDecoder().decode(ProyectoEditorcito.self, from: datos) {
            guard v2.version == 2 else { throw EditorError.invalidProject }
            return try v2.validated()
        }
        guard let v1 = try? JSONDecoder().decode(ProyectoV1.self, from: datos), v1.version == 1 else {
            throw EditorError.invalidProject
        }
        return try migrar(v1).validated()
    }

    private func validated() throws -> ProyectoEditorcito {
        let clock = montaje.timebase
        guard clock.numerador > 0, clock.denominador > 0, (1...120).contains(clock.fps),
              !montaje.pistas.isEmpty,
              Set(montaje.pistas.map(\.id)).count == montaje.pistas.count,
              Set(medios.map(\.id)).count == medios.count else {
            throw EditorError.invalidProject
        }
        let frameLimit = clock.frames(segundos: 600)
        let clips = montaje.pistas.flatMap(\.clips)
        guard Set(clips.map(\.id)).count == clips.count,
              clips.allSatisfy({ clip in
                  clip.inicio >= 0 && clip.inicio <= frameLimit &&
                  clip.duracion > 0 && clip.duracion <= frameLimit - clip.inicio &&
                  (0...frameLimit).contains(clip.entradaEnOrigen) &&
                  clip.velocidad.isFinite && (-10...10).contains(clip.velocidad)
              }),
              medios.allSatisfy({ $0.duracion.isFinite && $0.duracion > 0 && $0.ancho >= 0 && $0.alto >= 0 }) else {
            throw EditorError.invalidProject
        }
        return self
    }

    private static func migrar(_ v1: ProyectoV1) throws -> ProyectoEditorcito {
        let fps = v1.media.compactMap(\.frameRate).first { $0 > 0 } ?? 25
        var linea = LineaDeTiempo.nueva(timebase: timebaseMasCercana(a: fps))
        guard let pista = linea.pistas.first(where: { $0.tipo == .video })?.id else {
            throw EditorError.invalidProject
        }

        var cursor: Int64 = 0
        for guardado in v1.clips {
            guard guardado.sourceIn >= 0, guardado.sourceOut > guardado.sourceIn else {
                throw EditorError.invalidProject
            }
            let duracion = max(1, linea.timebase.frames(segundos: guardado.sourceOut - guardado.sourceIn))
            let siguiente = cursor.addingReportingOverflow(duracion)
            guard !siguiente.overflow else { throw EditorError.invalidProject }
            let nombre = v1.media.first { $0.id == guardado.mediaID }
                .map { URL(fileURLWithPath: $0.path).deletingPathExtension().lastPathComponent } ?? ""
            let clip = Clip(
                id: guardado.id,
                mediaID: guardado.mediaID,
                nombre: nombre,
                inicio: cursor,
                duracion: duracion,
                entradaEnOrigen: linea.timebase.frames(segundos: guardado.sourceIn)
            )
            linea.sobrescribir(clip, enPista: pista, en: cursor)
            cursor = siguiente.partialValue
        }

        return ProyectoEditorcito(
            version: 2,
            nombre: nil,
            medios: v1.media.map {
                MedioGuardado(
                    id: $0.id, ruta: $0.path, rutaRelativa: nil,
                    duracion: $0.duration, ancho: $0.width, alto: $0.height,
                    bytes: $0.fileSize, fps: $0.frameRate, vfr: nil,
                    nombre: URL(fileURLWithPath: $0.path).lastPathComponent,
                    bin: nil, subclip: nil
                )
            },
            montaje: linea
        )
    }

    static func timebaseMasCercana(a fps: Double) -> Timebase {
        guard fps.isFinite, fps > 0 else { return .p25 }
        return Timebase.habituales.min { abs($0.fps - fps) < abs($1.fps - fps) } ?? .p25
    }

    func localizar(_ medio: MedioGuardado, carpetaDelProyecto: URL?) -> URL? {
        let gestor = FileManager.default
        func esArchivo(_ url: URL) -> Bool {
            var directorio: ObjCBool = false
            return gestor.fileExists(atPath: url.path, isDirectory: &directorio) && !directorio.boolValue
        }

        if let relativa = medio.rutaRelativa, let carpeta = carpetaDelProyecto {
            let candidato = carpeta.appendingPathComponent(relativa).standardizedFileURL
            if esArchivo(candidato) { return candidato }
        }
        if medio.ruta.hasPrefix("/") {
            let original = URL(fileURLWithPath: medio.ruta)
            if esArchivo(original) { return original }
        }
        let fileName = medio.nombreDeArchivo ?? medio.nombre
        if let carpeta = carpetaDelProyecto, fileName == (fileName as NSString).lastPathComponent {
            let vecino = carpeta.appendingPathComponent(fileName)
            if esArchivo(vecino) { return vecino }
        }
        return nil
    }

    static func rutaRelativa(de archivo: URL, respectoA carpeta: URL?) -> String? {
        guard let carpeta else { return nil }
        let base = carpeta.standardizedFileURL.pathComponents
        let destino = archivo.standardizedFileURL.pathComponents
        var comunes = 0
        while comunes < base.count, comunes < destino.count, base[comunes] == destino[comunes] { comunes += 1 }
        guard comunes > 1 else { return nil }
        let subir = Array(repeating: "..", count: base.count - comunes)
        return (subir + destino[comunes...]).joined(separator: "/")
    }
}
