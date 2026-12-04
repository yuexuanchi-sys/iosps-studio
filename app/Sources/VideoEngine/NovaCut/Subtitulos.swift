import AppKit
import CoreText
import Foundation

enum SubtitulosService {
    static func buscar(_ subtitulos: [Subtitulo], consulta: String) -> [Subtitulo] {
        let texto = consulta.trimmingCharacters(in: .whitespacesAndNewlines)
        return subtitulos.filter { texto.isEmpty || $0.texto.range(of: texto, options: .caseInsensitive) != nil }
            .sorted { $0.inicio < $1.inicio }
    }

    static func desplazar(_ subtitulos: [Subtitulo], frames: Int64) throws -> [Subtitulo] {
        try subtitulos.map { original in
            let (inicio, desbordeInicio) = original.inicio.addingReportingOverflow(frames)
            let (fin, desbordeFin) = original.fin.addingReportingOverflow(frames)
            guard !desbordeInicio, !desbordeFin, original.inicio >= 0, original.fin > original.inicio,
                  inicio >= 0, fin > inicio else { throw SubtitulosError.desplazamientoInvalido }
            var nuevo = original
            nuevo.inicio = inicio
            nuevo.fin = fin
            return nuevo
        }
    }

    static func leerSRT(_ datos: Data, timebase: Timebase) throws -> [Subtitulo] {
        let encoding: String.Encoding = datos.starts(with: [0xFF, 0xFE]) || datos.starts(with: [0xFE, 0xFF])
            ? .utf16 : .utf8
        guard let decoded = String(data: datos, encoding: encoding) else { throw SubtitulosError.codificacion }
        let text = decoded.hasPrefix("\u{FEFF}") ? String(decoded.dropFirst()) : decoded
        let blocks = normalizarLineas(text).split(whereSeparator: { $0.trimmingCharacters(in: .whitespaces).isEmpty })
        guard !blocks.isEmpty else { throw SubtitulosError.vacio }

        let frameNumerator = Int64(timebase.numerador)
        let frameDenominator = Int64(timebase.denominador) * 1000
        return try blocks.enumerated().map { index, block in
            let cueNumber = index + 1
            guard let firstLine = block.first else { throw SubtitulosError.tiempoInvalido(cueNumber) }
            let hasIndex = esNumero(firstLine.trimmingCharacters(in: .whitespaces))
            let timingIndex = hasIndex ? block.index(after: block.startIndex) : block.startIndex
            guard timingIndex < block.endIndex else { throw SubtitulosError.tiempoInvalido(cueNumber) }
            let timestamps = block[timingIndex].components(separatedBy: "-->")
            guard timestamps.count == 2,
                  let startTime = milisegundos(timestamps[0]),
                  let endTime = milisegundos(timestamps[1]),
                  endTime > startTime,
                  let start = escalar(startTime, numerador: frameNumerator, denominador: frameDenominator),
                  let roundedEnd = escalar(endTime, numerador: frameNumerator, denominador: frameDenominator),
                  start < Int64.max else { throw SubtitulosError.tiempoInvalido(cueNumber) }
            let lines = block.suffix(from: block.index(after: timingIndex))
            guard !lines.isEmpty, !lines.contains(where: { $0.utf8.contains(0) }) else {
                throw SubtitulosError.textoInvalido(cueNumber)
            }
            // A cue shorter than a frame still appears once on the editing timeline.
            return Subtitulo(inicio: start, fin: max(roundedEnd, start + 1), texto: lines.joined(separator: "\n"))
        }
    }

    static func leerSRT(_ texto: String, timebase: Timebase) -> [Subtitulo] {
        (try? leerSRT(Data(texto.utf8), timebase: timebase)) ?? []
    }

    static func escribirSRTValidado(_ subtitulos: [Subtitulo], timebase: Timebase) throws -> String {
        let numerator = Int64(timebase.denominador) * 1000
        let denominator = Int64(timebase.numerador)
        let cues = try subtitulos.sorted { $0.inicio < $1.inicio }.enumerated().map { index, cue in
            let cueNumber = index + 1
            guard cue.inicio >= 0, cue.fin > cue.inicio,
                  let start = escalar(cue.inicio, numerador: numerator, denominador: denominator),
                  let end = escalar(cue.fin, numerador: numerator, denominador: denominator),
                  end > start else { throw SubtitulosError.tiempoInvalido(cueNumber) }
            let lines = normalizarLineas(cue.texto)
            guard !lines.contains(where: { $0.trimmingCharacters(in: .whitespaces).isEmpty || $0.utf8.contains(0) }) else {
                throw SubtitulosError.textoInvalido(cueNumber)
            }
            return "\(cueNumber)\n\(reloj(start)) --> \(reloj(end))\n\(lines.joined(separator: "\n"))"
        }
        return cues.joined(separator: "\n\n") + (cues.isEmpty ? "" : "\n")
    }

    static func escribirSRT(_ subtitulos: [Subtitulo], timebase: Timebase) -> String {
        (try? escribirSRTValidado(subtitulos, timebase: timebase)) ?? ""
    }

    private static func normalizarLineas(_ texto: String) -> [String] {
        texto.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n")
    }

    private static func esNumero<T: StringProtocol>(_ texto: T) -> Bool {
        !texto.isEmpty && texto.utf8.allSatisfy { (48...57).contains($0) }
    }

    private static func milisegundos(_ texto: String) -> Int64? {
        let clock = texto.trimmingCharacters(in: .whitespaces).split(separator: ":", omittingEmptySubsequences: false)
        guard clock.count == 3, clock[0].count >= 2, clock[1].count == 2 else { return nil }
        let seconds = clock[2].split(omittingEmptySubsequences: false, whereSeparator: { $0 == "," || $0 == "." })
        guard (1...2).contains(seconds.count), seconds[0].count == 2 else { return nil }
        let fraction: Substring = seconds.count == 2 ? seconds[1] : "0"
        guard fraction.count <= 3, [clock[0], clock[1], seconds[0], fraction].allSatisfy({ esNumero($0) }),
              let hours = Int64(clock[0]), let minutes = Int64(clock[1]), minutes < 60,
              let wholeSeconds = Int64(seconds[0]), wholeSeconds < 60,
              let decimal = Int64(String(fraction).padding(toLength: 3, withPad: "0", startingAt: 0)) else { return nil }
        let (hourMilliseconds, hourOverflow) = hours.multipliedReportingOverflow(by: 3_600_000)
        let (value, totalOverflow) = hourMilliseconds.addingReportingOverflow(minutes * 60_000 + wholeSeconds * 1000 + decimal)
        return hourOverflow || totalOverflow ? nil : value
    }

    private static func escalar(_ valor: Int64, numerador: Int64, denominador: Int64) -> Int64? {
        guard valor >= 0, numerador > 0, denominador > 0 else { return nil }
        let divisor = UInt64(denominador)
        let product = UInt64(valor).multipliedFullWidth(by: UInt64(numerador))
        guard product.high < divisor else { return nil }
        let (quotient, remainder) = divisor.dividingFullWidth(product)
        guard quotient <= UInt64(Int64.max) else { return nil }
        let (rounded, overflow) = Int64(quotient).addingReportingOverflow(remainder >= (divisor + 1) / 2 ? 1 : 0)
        return overflow ? nil : rounded
    }

    private static func reloj(_ milis: Int64) -> String {
        String(format: "%02lld:%02lld:%02lld,%03lld", milis / 3_600_000, (milis / 60_000) % 60,
               (milis / 1000) % 60, milis % 1000)
    }

    static let estilosPredefinidos = [
        EstiloDeSubtitulo(nombre: "default", fuente: "PingFangSC-Semibold", cuerpo: 48, contorno: 2.4, opacidadDeFondo: 0),
        EstiloDeSubtitulo(nombre: "cream", fuente: "PingFangSC-Medium", cuerpo: 46,
                         color: ColorDeSubtitulo(rojo: 0.19, verde: 0.10, azul: 0.06),
                         fondo: ColorDeSubtitulo(rojo: 1, verde: 0.93, azul: 0.79), opacidadDeFondo: 0.92),
        EstiloDeSubtitulo(nombre: "cinema", fuente: "STSongti-SC-Regular", cuerpo: 46, contorno: 1,
                         opacidadDeFondo: 0.65, margen: 0.1),
        EstiloDeSubtitulo(nombre: "birthday", fuente: "STKaitiSC-Regular", cuerpo: 92,
                         color: ColorDeSubtitulo(rojo: 1, verde: 0.86, azul: 0.50), contorno: 2,
                         colorDeContorno: ColorDeSubtitulo(rojo: 0.36, verde: 0.09, azul: 0.17),
                         fondo: ColorDeSubtitulo(rojo: 0.33, verde: 0.08, azul: 0.15),
                         opacidadDeFondo: 0.75, posicion: 0.5),
    ]

    static func nombreDeEstilo(_ nombre: String) -> String {
        switch nombre {
        case "default": "经典白字黑边"
        case "cream": "温暖奶油底框"
        case "cinema": "电影感双语"
        case "birthday": "生日片头大标题"
        default: "自定义样式"
        }
    }

    static func estilo(para subtitulo: Subtitulo, estilos: [EstiloDeSubtitulo]) -> EstiloDeSubtitulo {
        if let stored = estilos.first(where: { $0.nombre == subtitulo.estilo }), stored != .porDefecto {
            return stored
        }
        return estilosPredefinidos.first { $0.nombre == subtitulo.estilo } ?? estilosPredefinidos[0]
    }
}

enum SubtitulosError: LocalizedError {
    case desplazamientoInvalido
    case codificacion
    case vacio
    case tiempoInvalido(Int)
    case textoInvalido(Int)

    var errorDescription: String? {
        switch self {
        case .desplazamientoInvalido: "校时会使字幕早于视频起点或超出有效范围，字幕时间未更改。"
        case .codificacion: "无法读取字幕编码，请将 SRT 保存为 UTF-8 后重试。"
        case .vacio: "SRT 文件中没有字幕。"
        case let .tiempoInvalido(index): "第 \(index) 条字幕的时间范围无效。请使用「时:分:秒,毫秒」，并确保结束时间晚于开始时间。"
        case let .textoInvalido(index): "第 \(index) 条字幕缺少文字、含有空行或无法写入 SRT 的字符。"
        }
    }
}

enum SubtitleOverlay {
    struct Fuente: Identifiable, Sendable {
        let id: String
        let nombre: String
    }

    static let fuentes = [
        Fuente(id: "PingFangSC-Semibold", nombre: "苹方（半粗体）"),
        Fuente(id: "PingFangSC-Medium", nombre: "苹方（中黑）"),
        Fuente(id: "STHeitiSC-Medium", nombre: "黑体"),
        Fuente(id: "STKaitiSC-Regular", nombre: "楷体"),
        Fuente(id: "STSongti-SC-Regular", nombre: "宋体"),
    ]

    // Checking the installed catalog avoids letting Core Text request a system font download.
    private static let fuentesInstaladas = Set((CTFontManagerCopyAvailablePostScriptNames() as? [String]) ?? [])

    static func fuenteDisponible(_ nombre: String) -> Bool {
        fuentesInstaladas.contains(nombre)
    }

    static func fuenteLocal(_ preferida: String, tamano: CGFloat) -> CTFont {
        let candidates = [preferida, "PingFangSC-Regular", "PingFangTC-Regular", "HiraginoSansGB-W3", "STHeitiSC-Medium"]
        let fontName = candidates.first(where: fuenteDisponible) ?? NSFont.systemFont(ofSize: tamano, weight: .semibold).fontName
        return CTFontCreateWithName(fontName as CFString, tamano, nil)
    }

    static func render(
        _ texto: String,
        estilo: EstiloDeSubtitulo,
        tamano: CGSize,
        resaltar: String? = nil
    ) -> (image: CGImage, frame: CGRect)? {
        guard !texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              tamano.width >= 16, tamano.height >= 16, tamano.width <= 16_384, tamano.height <= 16_384 else { return nil }
        let shortSide = min(tamano.width, tamano.height)
        let scale = shortSide / 1080
        let margin = shortSide * limitado(estilo.margen, a: 0.01...0.25, porDefecto: 0.08)
        let fontSize = limitado(estilo.cuerpo, a: 12...160, porDefecto: 48) * scale
        let outline = limitado(estilo.contorno, a: 0...12, porDefecto: 0) * scale
        let paddingX = max(1, ceil(max(outline + 2 * scale, fontSize * 0.48)))
        let paddingY = max(1, ceil(max(outline + 3 * scale, fontSize * 0.26)))
        let maxTextWidth = floor(tamano.width - 2 * (margin + paddingX))
        let maxTextHeight = floor(tamano.height - 2 * (margin + paddingY))
        guard maxTextWidth > 0, maxTextHeight > 0 else { return nil }

        let font = fuenteLocal(estilo.fuente, tamano: fontSize)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = 5 * scale
        let foreground = NSAttributedString.Key(rawValue: kCTForegroundColorAttributeName as String)
        let attributed = NSMutableAttributedString(string: texto, attributes: [
            NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
            NSAttributedString.Key(rawValue: kCTLanguageAttributeName as String): "zh-Hans",
            .paragraphStyle: paragraph,
            foreground: color(estilo.color),
            NSAttributedString.Key(rawValue: kCTStrokeColorAttributeName as String): color(estilo.colorDeContorno),
            NSAttributedString.Key(rawValue: kCTStrokeWidthAttributeName as String): NSNumber(value: Double(-100 * outline / fontSize)),
        ])
        if let resaltar, !resaltar.isEmpty, let range = texto.range(of: resaltar) {
            attributed.addAttribute(foreground, value: color(estilo.colorDeResalte), range: NSRange(range, in: texto))
        }
        let framesetter = CTFramesetterCreateWithAttributedString(attributed as CFAttributedString)
        let measured = CTFramesetterSuggestFrameSizeWithConstraints(
            framesetter, CFRange(location: 0, length: 0), nil,
            CGSize(width: maxTextWidth, height: maxTextHeight), nil
        )
        let textWidth = min(maxTextWidth, max(1, ceil(measured.width) + 2))
        let textHeight = min(maxTextHeight, max(1, ceil(measured.height) + 3))
        let width = textWidth + paddingX * 2
        let height = textHeight + paddingY * 2
        guard let context = CGContext(
            data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        let opacity = limitado(estilo.opacidadDeFondo, a: 0...1, porDefecto: 0)
        if opacity > 0 {
            context.setFillColor(color(estilo.fondo, alpha: opacity))
            let box = CGRect(x: 0, y: 0, width: width, height: height)
            let radius = min(height / 2, 10 * scale)
            context.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.fillPath()
        }
        context.textMatrix = .identity
        let textRect = CGRect(x: paddingX, y: paddingY, width: textWidth, height: textHeight)
        let frame = CTFramesetterCreateFrame(
            framesetter, CFRange(location: 0, length: 0), CGPath(rect: textRect, transform: nil), nil
        )
        CTFrameDraw(frame, context)
        guard let image = context.makeImage() else { return nil }

        let position = limitado(estilo.posicion, a: 0...1, porDefecto: 0)
        let availableHeight = max(0, tamano.height - 2 * margin - height)
        return (image, CGRect(x: (tamano.width - width) / 2, y: margin + availableHeight * position,
                              width: width, height: height))
    }

    private static func limitado(_ valor: Double, a intervalo: ClosedRange<Double>, porDefecto: Double) -> CGFloat {
        guard valor.isFinite else { return CGFloat(porDefecto) }
        return CGFloat(min(intervalo.upperBound, max(intervalo.lowerBound, valor)))
    }

    private static func color(_ color: ColorDeSubtitulo, alpha: CGFloat = 1) -> CGColor {
        CGColor(red: limitado(color.rojo, a: 0...1, porDefecto: 0),
                green: limitado(color.verde, a: 0...1, porDefecto: 0),
                blue: limitado(color.azul, a: 0...1, porDefecto: 0), alpha: alpha)
    }
}
