// Adapted from MIT-licensed NovaCut (722178133bc8d82592ddc093382511e3e8e591b2).
import Foundation

struct MedioParaExportar {
    var nombre: String
    var url: URL
    var duracionSegundos: Double
    var tamano: CGSize?
    var fps: Double?
}
enum EDLDeEditorcito {

    static func exportar(montaje: LineaDeTiempo, medios: [UUID: MedioParaExportar], titulo: String) -> String {
        var lineas: [String] = []
        lineas.append("TITLE: \(titulo)")
        lineas.append("FCM: \(montaje.timebase.dropFrame ? "DROP FRAME" : "NON-DROP FRAME")")
        lineas.append("")

        var numero = 0
        var reelesUsados: [String: String] = [:]
        let pistasDeAudio = montaje.pistas.enumerated().filter { $0.element.tipo == .audio }

        func reelPara(_ medio: MedioParaExportar?) -> String {
            guard let medio else { return "AX" }
            let clave = medio.url.absoluteString
            if let existente = reelesUsados[clave] { return existente }
            let crudo = medio.nombre.uppercased().filter { $0.isLetter || $0.isNumber }
            var base = crudo.isEmpty ? "AX" : String(crudo.prefix(7))
            let yaUsado = reelesUsados.values.contains(base)
            if yaUsado {
                var sufijo = 2
                while reelesUsados.values.contains(String(base.prefix(6)) + String(sufijo)) {
                    sufijo += 1
                }
                base = String(base.prefix(6)) + String(sufijo)
            }
            reelesUsados[clave] = base
            return base
        }

        for pista in montaje.pistas {
            for clip in pista.clips.sorted(by: { $0.inicio < $1.inicio }) {
                guard clip.habilitado else { continue }
                let medio = clip.esAjuste || clip.esTitulo ? nil : medios[clip.mediaID]

                numero += 1
                let reel = reelPara(medio)
                let canal: String
                switch pista.tipo {
                case .video: canal = "V"
                case .audio:
                    let indice = (pistasDeAudio.firstIndex { $0.element.id == pista.id } ?? -1) + 1
                    canal = "A\(max(1, indice))"
                }

                let fuenteIn = montaje.timebase.timecode(clip.entradaEnOrigen)
                let fuenteOut = montaje.timebase.timecode(clip.entradaEnOrigen + clip.duracionEnOrigen)
                let grabacionIn = montaje.timebase.timecode(clip.inicio)
                let grabacionOut = montaje.timebase.timecode(clip.fin)

                let reelColumna = reel.padding(toLength: 7, withPad: " ", startingAt: 0)
                let canalColumna = canal.padding(toLength: 3, withPad: " ", startingAt: 0)
                lineas.append("\(String(format: "%03d", numero))  \(reelColumna)   \(canalColumna)  C      \(fuenteIn) \(fuenteOut) \(grabacionIn) \(grabacionOut)")
                lineas.append("* FROM CLIP NAME: \(clip.nombre.isEmpty ? (medio?.nombre ?? "无素材") : clip.nombre)")

                if clip.velocidad != 1, clip.rampasDeVelocidad?.isEmpty != false {
                    lineas.append("* SPEED CHANGE RATE: \(Int(clip.velocidad * 100))")
                } else if clip.velocidad != 1 {
                    lineas.append("* RAMPA DE VELOCIDAD (1×…\(String(format: "%.2f", clip.velocidad))×): no representable en EDL — exportado sin retime")
                }
                if clip.transicionEntrada != nil || clip.transicionSalida != nil {
                    lineas.append("* FUNDIDO/TRANSICIÓN en un corte: no representable en EDL")
                }
                if clip.esTitulo { lineas.append("* TÍTULO (texto): no representable en EDL") }
                if clip.nido != nil { lineas.append("* CLIP ANIDADO: no representable en EDL") }
                if clip.multicam != nil { lineas.append("* MULTICÁMARA: solo viaja el montaje actual, sin ángulos") }
                if pista.silenciada { lineas.append("* PISTA SILENCIADA: el medio suena, la mezcla no se exporta") }
                lineas.append("")
            }
        }
        return lineas.joined(separator: "\n") + "\n"
    }
}

struct EventoDeEDL: Equatable {
    var numero: Int
    var reel: String
    var canal: String
    var tipo: String
    var fuenteIn: Int64
    var fuenteOut: Int64
    var grabacionIn: Int64
    var grabacionOut: Int64
    var nombre: String?
    var velocidad: Double = 1
}

struct ResultadoDeImportacionEDL {
    var titulo: String?
    var montaje: LineaDeTiempo
    var eventos: [EventoDeEDL]
    var mediosPorReel: [String: UUID]
    var nombresPorReel: [String: String]
    var avisos: [String]
}

extension EDLDeEditorcito {

    static func importar(_ texto: String, timebase: Timebase) -> ResultadoDeImportacionEDL {
        var titulo: String?
        var dropFrame: Bool?
        var eventos: [EventoDeEDL] = []
        var avisos: [String] = []

        for cruda in texto.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            let linea = cruda.trimmingCharacters(in: .whitespaces)
            if linea.isEmpty { continue }

            if linea.uppercased().hasPrefix("TITLE:") {
                titulo = String(linea.dropFirst("TITLE:".count)).trimmingCharacters(in: .whitespaces)
                continue
            }
            if linea.uppercased().hasPrefix("FCM:") {
                dropFrame = linea.uppercased().contains("NON-DROP") ? false : linea.uppercased().contains("DROP")
                continue
            }
            if linea.hasPrefix("*") {
                aplicarComentario(String(linea.dropFirst()).trimmingCharacters(in: .whitespaces), a: &eventos)
                continue
            }
            if linea.uppercased().hasPrefix("M2") {
                aplicarM2(linea, a: &eventos, timebase: timebase, avisos: &avisos)
                continue
            }
            if let evento = leerEvento(linea, timebase: timebase) {
                if evento.tipo != "C" {
                    avisos.append("条目 \(evento.numero) 的「\(evento.tipo)」转场已作为直接切换导入。")
                }
                eventos.append(evento)
            } else if linea.first?.isNumber == true {
                avisos.append("已跳过无法读取的行：\(linea.prefix(40))")
            }
        }

        var base = timebase
        if let dropFrame, dropFrame != timebase.dropFrame {
            let candidata = Timebase(numerador: timebase.numerador, denominador: timebase.denominador, dropFrame: dropFrame)
            if candidata.dropFrame == dropFrame {
                base = candidata
            } else {
                avisos.append("剪辑清单使用\(dropFrame ? "丢帧" : "非丢帧")时间码，与 \(timebase.nombre) 不兼容。")
            }
        }
        return montar(eventos, timebase: base, titulo: titulo, avisos: avisos)
    }

    private static func leerEvento(_ linea: String, timebase: Timebase) -> EventoDeEDL? {
        let campos = linea.split(whereSeparator: \.isWhitespace).map(String.init)
        guard campos.count >= 8, let numero = Int(campos[0]), numero >= 0 else { return nil }
        let tiempos = campos.suffix(4).compactMap { timebase.frames(timecode: $0) }
        guard tiempos.count == 4 else { return nil }
        let tipo = campos[3].uppercased()
        guard tipo.first?.isLetter == true else { return nil }
        return EventoDeEDL(
            numero: numero,
            reel: campos[1],
            canal: campos[2].uppercased(),
            tipo: String(tipo.prefix(1)),
            fuenteIn: tiempos[0], fuenteOut: tiempos[1],
            grabacionIn: tiempos[2], grabacionOut: tiempos[3]
        )
    }

    private static func aplicarComentario(_ comentario: String, a eventos: inout [EventoDeEDL]) {
        guard !eventos.isEmpty else { return }
        let mayusculas = comentario.uppercased()
        if mayusculas.hasPrefix("FROM CLIP NAME:") {
            let nombre = String(comentario.dropFirst("FROM CLIP NAME:".count)).trimmingCharacters(in: .whitespaces)
            if !nombre.isEmpty { eventos[eventos.count - 1].nombre = nombre }
        } else if mayusculas.hasPrefix("SPEED CHANGE RATE:") {
            let valor = String(comentario.dropFirst("SPEED CHANGE RATE:".count))
                .trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: "%", with: "")
            if let porcentaje = Double(valor), porcentaje != 0, porcentaje.isFinite {
                eventos[eventos.count - 1].velocidad = porcentaje / 100
            }
        }
    }

    private static func aplicarM2(_ linea: String, a eventos: inout [EventoDeEDL], timebase: Timebase, avisos: inout [String]) {
        guard let ultimo = eventos.indices.last else { return }
        let campos = linea.split(whereSeparator: \.isWhitespace).map(String.init)
        guard campos.count >= 3, let ritmo = Double(campos[2]), ritmo.isFinite else { return }
        let nominal = Double(timebase.fpsNominal)
        guard nominal > 0 else { return }
        if ritmo == 0 {
            avisos.append("条目 \(eventos[ultimo].numero) 的定格已按原速导入。")
            return
        }
        eventos[ultimo].velocidad = ritmo / nominal
    }

    private static func montar(
        _ eventos: [EventoDeEDL],
        timebase: Timebase,
        titulo: String?,
        avisos: [String]
    ) -> ResultadoDeImportacionEDL {
        var montaje = LineaDeTiempo.nueva(timebase: timebase)
        var avisos = avisos
        var mediosPorReel: [String: UUID] = [:]
        var nombresPorReel: [String: String] = [:]

        for evento in eventos {
            let duracion = evento.grabacionOut - evento.grabacionIn
            guard duracion > 0, evento.grabacionIn >= 0 else {
                avisos.append("已跳过时长无效的条目 \(evento.numero)。")
                continue
            }
            let medio = mediosPorReel[evento.reel] ?? UUID()
            mediosPorReel[evento.reel] = medio
            if let nombre = evento.nombre, nombresPorReel[evento.reel] == nil {
                nombresPorReel[evento.reel] = nombre
            }

            var clip = Clip(
                mediaID: medio,
                nombre: evento.nombre ?? evento.reel,
                inicio: evento.grabacionIn,
                duracion: duracion,
                entradaEnOrigen: max(0, evento.fuenteIn)
            )
            clip.velocidad = evento.velocidad

            let canales = canalesDe(evento.canal)
            if canales.isEmpty {
                avisos.append("已跳过条目 \(evento.numero) 的未知通道「\(evento.canal)」。")
                continue
            }
            let enlace = canales.count > 1 ? UUID() : nil
            for canal in canales {
                var copia = clip
                copia.id = UUID()
                copia.enlace = enlace
                colocar(copia, canal: canal, en: &montaje)
            }
        }
        return ResultadoDeImportacionEDL(
            titulo: titulo,
            montaje: montaje,
            eventos: eventos,
            mediosPorReel: mediosPorReel,
            nombresPorReel: nombresPorReel,
            avisos: avisos
        )
    }

    private static func canalesDe(_ canal: String) -> [(tipo: TipoDePista, indice: Int)] {
        switch canal {
        case "V": return [(.video, 1)]
        case "B", "VA", "AV": return [(.video, 1), (.audio, 1)]
        case "A", "A1": return [(.audio, 1)]
        case "AA", "A1A2", "AA/V": return [(.audio, 1), (.audio, 2)]
        case "NONE": return []
        default:
            guard canal.hasPrefix("A"), let indice = Int(canal.dropFirst()), indice > 0, indice <= 16 else { return [] }
            return [(.audio, indice)]
        }
    }

    private static func colocar(_ clip: Clip, canal: (tipo: TipoDePista, indice: Int), en montaje: inout LineaDeTiempo) {
        let candidatas = montaje.pistas.indices.filter { montaje.pistas[$0].tipo == canal.tipo }
        let ordenadas = canal.tipo == .video ? candidatas.reversed().map { $0 } : candidatas
        let desde = min(canal.indice - 1, max(0, ordenadas.count - 1))
        for posicion in ordenadas.dropFirst(desde) {
            let ocupada = montaje.pistas[posicion].clips.contains { $0.inicio < clip.fin && clip.inicio < $0.fin }
            if !ocupada {
                montaje.pistas[posicion].clips.append(clip)
                montaje.pistas[posicion].clips.sort { $0.inicio < $1.inicio }
                return
            }
        }
        let numero = montaje.pistas.filter { $0.tipo == canal.tipo }.count + 1
        var pista = Pista(tipo: canal.tipo, nombre: "\(canal.tipo == .video ? "V" : "A")\(numero)")
        pista.clips = [clip]
        if canal.tipo == .video {
            montaje.pistas.insert(pista, at: 0)
        } else {
            montaje.pistas.append(pista)
        }
    }
}

enum FCPXMLDeEditorcito {

    static func exportar(montaje: LineaDeTiempo, medios: [UUID: MedioParaExportar], titulo: String) -> Data {
        let raiz = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<!DOCTYPE fcpxml>\n"
        let esDrop = montaje.timebase.dropFrame ? "DF" : "NDF"

        var cuerpos: [String] = []
        var audioSuelto: [String] = []
        var videoEmitido = Set<UUID>()
        var notas: [String] = []
        var refs: [UUID: String] = [:]

        let pistasDeVideo = montaje.pistas.filter { $0.tipo == .video }
        var ocupado: [(desde: Int64, hasta: Int64)] = []
        for pista in pistasDeVideo {
            for clip in pista.clips.sorted(by: { $0.inicio < $1.inicio }) {
                guard clip.habilitado else { continue }
                guard let medio = medios[clip.mediaID] else { continue }
                if clip.esTitulo {
                    notas.append("Título «\(clip.nombre)» omitido: FCPXML de títulos requiere plantillas")
                    continue
                }
                if clip.nido != nil {
                    notas.append("Clip anidado omitido: FCPXML 1.11 no transporta secuencias internas")
                    continue
                }
                if clip.multicam != nil {
                    notas.append("Multicámara exportada con el ángulo activo")
                }

                var libres = tramosLibres(desde: clip.inicio, hasta: clip.fin, ocupados: ocupado)
                if libres.isEmpty {
                    notas.append("Capa apilada «\(clip.nombre)» en \(montaje.timebase.timecode(clip.inicio)): la superior la cubre entera, se aplana")
                    if let enlace = clip.enlace, let audio = audioEnlazado(montaje: montaje, enlace: enlace, video: clip) {
                        audioSuelto.append(contenidoDeAudio(audio, medios: medios, montaje: montaje, refs: &refs))
                    }
                    continue
                }
                ocupado = fundir(ocupado, con: (desde: clip.inicio, hasta: clip.fin))

                if libres.count > 1 || libres[0].0 > clip.inicio || libres[0].1 < clip.fin {
                    notas.append("Capa apilada «\(clip.nombre)»: la superior cubre un tramo, se recorta")
                }
                for (desde, hasta) in libres {
                    var pieza = clip
                    pieza.inicio = desde
                    pieza.duracion = hasta - desde
                    if clip.velocidad != 1, clip.rampasDeVelocidad?.isEmpty != false {
                        pieza.entradaEnOrigen += Int64((Double(desde - clip.inicio) * clip.velocidad).rounded())
                    } else if clip.velocidad != 1 {
                        pieza.entradaEnOrigen += desde - clip.inicio
                    } else {
                        pieza.entradaEnOrigen += desde - clip.inicio
                    }
                    pieza.keyframes = nil
                    cuerpos.append(contenidoDeVideo(pieza, medios: medios, montaje: montaje, refs: &refs, notas: &notas))
                }
                videoEmitido.insert(clip.id)
            }
        }

        for pista in montaje.pistas where pista.tipo == .audio {
            for clip in pista.clips.sorted(by: { $0.inicio < $1.inicio }) {
                guard clip.habilitado else { continue }
                if let enlace = clip.enlace {
                    let viajaConVideo = montaje.pistas
                        .filter { $0.tipo == .video }
                        .flatMap(\.clips)
                        .contains { $0.enlace == enlace && videoEmitido.contains($0.id) }
                    if viajaConVideo { continue }
                }
                audioSuelto.append(contenidoDeAudio(clip, medios: medios, montaje: montaje, refs: &refs))
            }
        }
        cuerpos.append(contentsOf: audioSuelto)

        var recursos: [String] = []
        let formato = refDeFormato(montaje, medios: medios)
        recursos.append("<format id=\"\(formato.id)\" name=\"\(formato.nombre)\" frameDuration=\"\(formato.duracionDeFrame)\"\(formato.dimensiones)/>")
        var recursosDeMedio = Set<UUID>()
        for pista in montaje.pistas {
            for clip in pista.clips where clip.habilitado && !clip.esAjuste && !clip.esTitulo {
                guard let medio = medios[clip.mediaID], recursosDeMedio.insert(clip.mediaID).inserted else { continue }
                let r = refDe(clip.mediaID, refs: &refs)
                let duracion = String(format: "%.6f", medio.duracionSegundos) + "s"
                let conVideo = (medio.tamano?.width ?? 0) > 0
                let conAudio = true
                let atrFormato = conVideo ? " format=\"\(formato.id)\"" : ""
                let src = escape(medio.url.absoluteString)
                recursos.append("<asset id=\"\(r)\" name=\"\(escape(medio.nombre))\" uid=\"\(clip.mediaID.uuidString)\" start=\"0s\" duration=\"\(duracion)\" hasVideo=\"\(conVideo ? 1 : 0)\" hasAudio=\"\(conAudio ? 1 : 0)\"\(atrFormato)>")
                recursos.append("<media-rep kind=\"original-media\" src=\"\(src)\"/>")
                recursos.append("</asset>")
            }
        }

        let duracionSecuencia = racional(montaje.duracion, montaje.timebase)
        var xml = raiz
        xml += "<fcpxml version=\"1.11\">\n"
        xml += " <resources>\n" + recursos.map { "  \($0)" }.joined(separator: "\n") + "\n </resources>\n"
        xml += " <library>\n  <event name=\"\(escape(titulo))\">\n   <project name=\"\(escape(titulo))\" uid=\"\(UUID().uuidString)\">\n"
        xml += "    <sequence format=\"\(formato.id)\" duration=\"\(duracionSecuencia)\" tcStart=\"0s\" tcFormat=\"\(esDrop)\">\n"
        xml += "     <spine>\n"
        xml += cuerpos.map { "      \($0)" }.joined(separator: "\n") + "\n"
        xml += "     </spine>\n"
        if !notas.isEmpty {
            xml += "     <note>Exportado por Editorcito. Limitaciones: \(escape(notas.joined(separator: " · ")))</note>\n"
        }
        xml += "    </sequence>\n   </project>\n  </event>\n </library>\n"
        xml += "</fcpxml>\n"
        return Data(xml.utf8)
    }

    private static func tramosLibres(desde: Int64, hasta: Int64, ocupados: [(desde: Int64, hasta: Int64)]) -> [(Int64, Int64)] {
        var resultado: [(Int64, Int64)] = []
        var cursor = desde
        for o in ocupados where o.hasta > cursor {
            if o.desde > cursor { resultado.append((cursor, min(o.desde, hasta))) }
            cursor = max(cursor, o.hasta)
            if cursor >= hasta { break }
        }
        if cursor < hasta { resultado.append((cursor, hasta)) }
        return resultado
    }

    private static func fundir(_ ocupados: [(desde: Int64, hasta: Int64)], con nuevo: (desde: Int64, hasta: Int64)) -> [(desde: Int64, hasta: Int64)] {
        var mezclado = ocupados + [nuevo]
        mezclado.sort { $0.desde < $1.desde }
        var resultado: [(desde: Int64, hasta: Int64)] = []
        for o in mezclado {
            if let ultimo = resultado.last, o.desde <= ultimo.hasta {
                resultado[resultado.count - 1].hasta = max(ultimo.hasta, o.hasta)
            } else {
                resultado.append(o)
            }
        }
        return resultado
    }

    private static func contenidoDeVideo(_ clip: Clip, medios: [UUID: MedioParaExportar], montaje: LineaDeTiempo, refs: inout [UUID: String], notas: inout [String]) -> String {
        guard let medio = medios[clip.mediaID] else { return "" }
        let velocidad = clip.velocidad
        let atrVelocidad = velocidad != 1 ? " speed=\"\(Int((velocidad * 100).rounded()))\"" : ""
        let framesDeDuracion = velocidad != 1 ? clip.duracionEnOrigen : clip.duracion
        let duracion = racional(framesDeDuracion, montaje.timebase)
        let inicio = racional(clip.entradaEnOrigen, montaje.timebase)
        let offset = racional(clip.inicio, montaje.timebase)

        var audioXml = ""
        if let enlace = clip.enlace, let audio = audioEnlazado(montaje: montaje, enlace: enlace, video: clip) {
            audioXml = contenidoDeAudio(audio, medios: medios, montaje: montaje, comoAtributos: true, refs: &refs)
        }
        var apertura = "<asset-clip name=\"\(escape(clip.nombre.isEmpty ? medio.nombre : clip.nombre))\" ref=\"\(refDe(clip.mediaID, refs: &refs))\"" +
            " offset=\"\(offset)\" start=\"\(inicio)\" duration=\"\(duracion)\"\(atrVelocidad)"
        if !audioXml.isEmpty { apertura += "\(audioXml)>" } else { apertura += "/>" }

        if clip.rampasDeVelocidad?.isEmpty == false {
            notas.append("Rampa de velocidad en «\(clip.nombre)» exportada a velocidad constante media")
        }
        return apertura
    }

    private static func refDe(_ id: UUID, refs: inout [UUID: String]) -> String {
        if let existente = refs[id] { return existente }
        let nuevo = "medio-\(refs.count + 1)"
        refs[id] = nuevo
        return nuevo
    }

    private static func audioEnlazado(montaje: LineaDeTiempo, enlace: UUID, video: Clip) -> Clip? {
        montaje.pistas
            .first { $0.tipo == .audio }?
            .clips
            .filter { $0.enlace == enlace }
            .first { $0.solapaCon(inicio: video.inicio, fin: video.fin) }
            ?? montaje.pistas.first { $0.tipo == .audio }?.clips.first { $0.enlace == enlace }
    }

    private static func contenidoDeAudio(_ clip: Clip, medios: [UUID: MedioParaExportar], montaje: LineaDeTiempo, comoAtributos: Bool = false, refs: inout [UUID: String]) -> String {
        guard let medio = medios[clip.mediaID] else { return "" }
        let inicio = racional(clip.entradaEnOrigen, montaje.timebase)
        let duracion = racional(clip.duracionEnOrigen, montaje.timebase)
        let offset = racional(clip.inicio, montaje.timebase)
        if comoAtributos {
            return " audioStart=\"\(inicio)\" audioDuration=\"\(duracion)\""
        }
        return "<asset-clip name=\"\(escape(clip.nombre.isEmpty ? medio.nombre : clip.nombre))\" ref=\"\(refDe(clip.mediaID, refs: &refs))\"" +
            " offset=\"\(offset)\" start=\"\(inicio)\" duration=\"\(duracion)\" audioStart=\"\(inicio)\" audioDuration=\"\(duracion)\"/>"
    }

    private static func racional(_ frames: Int64, _ timebase: Timebase) -> String {
        let valor = frames * Int64(timebase.denominador)
        return "\(valor)/\(timebase.numerador)s"
    }

    private struct Formato {
        let id: String
        let nombre: String
        let duracionDeFrame: String
        let dimensiones: String
    }

    private static func refDeFormato(_ montaje: LineaDeTiempo, medios: [UUID: MedioParaExportar]) -> Formato {
        let tb = montaje.timebase
        let dimension = medios.values.first { ($0.tamano?.width ?? 0) > 0 }?.tamano
        let ancho = Int(dimension?.width ?? 1920)
        let alto = Int(dimension?.height ?? 1080)
        let nombre = "FFVideoFormat\(ancho)p\(tb.fpsNominal)"
        return Formato(
            id: "formato",
            nombre: nombre,
            duracionDeFrame: "\(tb.denominador)/\(tb.numerador)s",
            dimensiones: " width=\"\(ancho)\" height=\"\(alto)\""
        )
    }

        private static func escape(_ texto: String) -> String {
        texto
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}
