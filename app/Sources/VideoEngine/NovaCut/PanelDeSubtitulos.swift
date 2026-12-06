import SwiftUI

struct PanelDeSubtitulos: View {
    @ObservedObject var editor: EditorState
    @Environment(\.dismiss) private var cerrar
    @State private var consulta = ""
    @State private var milisegundos = "0"
    @State private var aviso: String?

    private var todos: [Subtitulo] { editor.montaje.subtitulos ?? [] }
    private var visibles: [Subtitulo] { SubtitulosService.buscar(todos, consulta: consulta) }
    private var desplazamiento: Int64? {
        guard let valor = Double(milisegundos.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: ",", with: ".")), valor.isFinite else { return nil }
        let frames = (valor / 1000 * editor.timebase.fps).rounded()
        guard frames > Double(Int64.min), frames < Double(Int64.max) else { return nil }
        return Int64(frames)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Capsule()
                    .fill(Color.accentColor)
                    .frame(width: 3.5, height: 18)
                    .accessibilityHidden(true)
                Text("字幕工作台").font(.title2.bold())
                Spacer()
                Button("撤销") { editor.undo() }
                    .disabled(!editor.canUndo)
                    .accessibilityIdentifier("novacut-subtitle-undo")
                Button("重做") { editor.redo() }
                    .disabled(!editor.canRedo)
                    .accessibilityIdentifier("novacut-subtitle-redo")
                Button("关闭") { cerrar() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("novacut-subtitle-close")
            }

            HStack {
                TextField("搜索字幕文字", text: $consulta)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("novacut-subtitle-search")
                if !consulta.isEmpty {
                    Button("清除搜索") { consulta = "" }
                        .accessibilityIdentifier("novacut-subtitle-clear-search")
                }
                Text("显示 \(visibles.count) / \(todos.count) 条").monospacedDigit().foregroundStyle(.secondary)
                Spacer()
                Button("导入字幕…") {
                    ejecutarArchivo {
                        editor.importarSubtitulos()
                        consulta = ""
                    }
                }
                .accessibilityIdentifier("novacut-subtitle-import")
                Button("导出字幕…") { ejecutarArchivo { editor.exportarSubtitulos() } }
                    .disabled(todos.isEmpty)
                    .accessibilityIdentifier("novacut-subtitle-export")
            }

            GroupBox("整轨校时") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        TextField("偏移量（毫秒）", text: $milisegundos)
                            .frame(width: 100)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("novacut-subtitle-shift")
                        Text("毫秒")
                        Button("应用偏移") { if let frames = desplazamiento { aplicar(frames) } }
                            .disabled(todos.isEmpty || desplazamiento == nil || desplazamiento == 0)
                            .accessibilityIdentifier("novacut-subtitle-apply-shift")
                        Spacer()
                        Button("首条字幕对齐播放头") {
                            guard let primero = todos.map(\.inicio).min() else { return }
                            let (frames, desborde) = editor.cabezal.subtractingReportingOverflow(primero)
                            if desborde { aviso = "字幕超出可对齐的时间范围。" } else { aplicar(frames) }
                        }
                        .disabled(todos.isEmpty)
                        .accessibilityIdentifier("novacut-subtitle-align")
                    }
                    if let frames = desplazamiento {
                        Text("负数提前，正数推迟。当前偏移 \(frames) 帧，对全部字幕生效。")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("请输入有效的毫秒数。").font(.caption).foregroundStyle(.orange)
                    }
                }
                .padding(4)
            }

            if let aviso {
                Text(aviso).font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("novacut-subtitle-notice")
            }

            HStack {
                Button("在播放头添加字幕") {
                    consulta = ""
                    let previousCount = todos.count
                    editor.agregarSubtitulo()
                    aviso = todos.count == previousCount ? editor.status : nil
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("novacut-subtitle-add")
                Spacer()
                Text(editor.timebase.timecode(editor.cabezal)).monospacedDigit().foregroundStyle(.secondary)
            }

            if visibles.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "captions.bubble").font(.largeTitle).accessibilityHidden(true)
                    Text(todos.isEmpty ? "在播放头添加字幕，或导入本地字幕文件。" : "没有符合搜索条件的字幕。")
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(visibles) { cue in
                            FilaDeSubtitulo(cue: cue, editor: editor) {
                                editor.seek(toFrame: cue.inicio)
                                cerrar()
                            }
                        }
                    }
                }
            }
        }
        .padding(18)
        .frame(minWidth: 620, idealWidth: 700, minHeight: 420, idealHeight: 500)
    }

    private func ejecutarArchivo(_ accion: () -> Void) {
        let previous = editor.status
        accion()
        if editor.status != previous { aviso = editor.status }
    }

    private func aplicar(_ frames: Int64) {
        if frames == 0 { aviso = "首条字幕已对齐播放头。"; return }
        if editor.desplazarSubtitulos(frames: frames) { milisegundos = "0" }
        aviso = editor.status
    }
}

private struct FilaDeSubtitulo: View {
    let cue: Subtitulo
    @ObservedObject var editor: EditorState
    let ir: () -> Void
    @State private var panel: Panel?
    @State private var borrador = ""
    @State private var estiloBorrador = EstiloDeSubtitulo.porDefecto
    @State private var elegirEstilo = "default"

    private enum Panel {
        case texto
        case estilo
    }

    private var estiloActual: EstiloDeSubtitulo {
        SubtitulosService.estilo(para: cue, estilos: editor.montaje.estilosDeSubtitulo)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(editor.timebase.timecode(cue.inicio)) – \(editor.timebase.timecode(cue.fin))")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Spacer()
                Button("跳到画面", action: ir)
                    .accessibilityIdentifier("novacut-subtitle-jump")
                Button("改文字") {
                    borrador = cue.texto
                    panel = .texto
                }
                .disabled(panel == .texto)
                .accessibilityIdentifier("novacut-subtitle-edit")
                Button("样式") { abrirEstilo() }
                    .disabled(panel == .estilo)
                    .accessibilityIdentifier("novacut-subtitle-style")
                Button {
                    editor.eliminarSubtitulo(cue.id)
                } label: {
                    Image(systemName: "trash")
                }
                .help("删除这条字幕")
                .accessibilityLabel("删除这条字幕")
                .accessibilityIdentifier("novacut-subtitle-delete")
            }

            switch panel {
            case .texto:
                TextEditor(text: $borrador)
                    .font(.body)
                    .frame(height: 72)
                    .padding(4)
                    .background(.background, in: RoundedRectangle(cornerRadius: 6))
                    .accessibilityLabel("字幕文字")
                    .accessibilityIdentifier("novacut-subtitle-text")
                HStack {
                    Button("保存文字") {
                        editor.editarSubtitulo(cue.id, texto: borrador)
                        panel = nil
                    }
                    .disabled(borrador.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("novacut-subtitle-save-text")
                    Button("取消") { panel = nil }
                        .accessibilityIdentifier("novacut-subtitle-cancel-text")
                }
            case .estilo:
                editorDeEstilo
            case nil:
                Text(cue.texto).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(10)
        .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(.primary.opacity(0.10), lineWidth: 0.75)
                .allowsHitTesting(false)
        }
    }

    private var editorDeEstilo: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker("样式", selection: Binding(get: { elegirEstilo }, set: seleccionarEstilo)) {
                    ForEach(SubtitulosService.estilosPredefinidos, id: \.nombre) { style in
                        Text(SubtitulosService.nombreDeEstilo(style.nombre)).tag(style.nombre)
                    }
                    Text("自定义样式").tag("custom")
                }
                .accessibilityIdentifier("novacut-subtitle-style-preset")
                Picker("字体", selection: atributo(\.fuente)) {
                    ForEach(SubtitleOverlay.fuentes) { fuente in
                        Text(fuente.nombre).tag(fuente.id).disabled(!SubtitleOverlay.fuenteDisponible(fuente.id))
                    }
                    if !SubtitleOverlay.fuentes.contains(where: { $0.id == estiloBorrador.fuente }) {
                        Text("工程原字体").tag(estiloBorrador.fuente)
                    }
                }
                .accessibilityIdentifier("novacut-subtitle-font")
            }
            if !SubtitleOverlay.fuenteDisponible(estiloBorrador.fuente) {
                Text("本机缺少这款字体，字幕将使用本机的简体中文字体。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Picker("安全区位置", selection: atributo(\.posicion)) {
                Text("顶部").tag(1.0)
                Text("居中").tag(0.5)
                Text("底部").tag(0.0)
                if ![0, 0.5, 1].contains(estiloBorrador.posicion) {
                    Text("工程原位置").tag(estiloBorrador.posicion)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("novacut-subtitle-position")
            HStack(spacing: 12) {
                Slider(value: atributo(\.cuerpo), in: 18...144, step: 1) { Text("字号") }
                    .accessibilityIdentifier("novacut-subtitle-font-size")
                Slider(value: atributo(\.contorno), in: 0...10, step: 0.2) { Text("描边") }
                    .accessibilityIdentifier("novacut-subtitle-stroke")
                Slider(value: atributo(\.opacidadDeFondo), in: 0...1, step: 0.05) { Text("底框") }
                    .accessibilityIdentifier("novacut-subtitle-background")
            }
            HStack {
                VistaPreviaDeSubtitulos(subtitulos: [cue], estilos: [estiloBorradorParaVistaPrevia], tamano: CGSize(width: 1920, height: 1080))
                    .frame(width: 160, height: 90)
                    .background(.black, in: RoundedRectangle(cornerRadius: 5))
                    .accessibilityHidden(true)
                Spacer()
                Button("应用样式") {
                    var style = estiloBorrador
                    style.nombre = elegirEstilo == "custom" ? "custom-\(cue.id.uuidString)" : elegirEstilo
                    editor.aplicarEstiloDeSubtitulo(cue.id, estilo: style)
                    panel = nil
                }
                .accessibilityIdentifier("novacut-subtitle-save-style")
                Button("取消") { panel = nil }
                    .accessibilityIdentifier("novacut-subtitle-cancel-style")
            }
        }
    }

    private var estiloBorradorParaVistaPrevia: EstiloDeSubtitulo {
        var style = estiloBorrador
        style.nombre = cue.estilo
        return style
    }

    private func abrirEstilo() {
        estiloBorrador = estiloActual
        elegirEstilo = SubtitulosService.estilosPredefinidos.first(where: { $0 == estiloActual })?.nombre ?? "custom"
        panel = .estilo
    }

    private func seleccionarEstilo(_ nombre: String) {
        elegirEstilo = nombre
        if let preset = SubtitulosService.estilosPredefinidos.first(where: { $0.nombre == nombre }) {
            estiloBorrador = preset
        }
    }

    private func atributo<Value>(_ atributo: WritableKeyPath<EstiloDeSubtitulo, Value>) -> Binding<Value> {
        Binding {
            estiloBorrador[keyPath: atributo]
        } set: { value in
            estiloBorrador[keyPath: atributo] = value
            elegirEstilo = "custom"
        }
    }
}

struct VistaPreviaDeSubtitulos: View {
    let subtitulos: [Subtitulo]
    let estilos: [EstiloDeSubtitulo]
    let tamano: CGSize

    var body: some View {
        GeometryReader { geometry in
            if tamano.width > 0, tamano.height > 0 {
                let scale = min(geometry.size.width / tamano.width, geometry.size.height / tamano.height)
                let offsetX = (geometry.size.width - tamano.width * scale) / 2
                let offsetY = (geometry.size.height - tamano.height * scale) / 2
                ForEach(subtitulos) { cue in
                    let style = SubtitulosService.estilo(para: cue, estilos: estilos)
                    if let rendered = SubtitleOverlay.render(cue.texto, estilo: style, tamano: tamano) {
                        Image(rendered.image, scale: 1, label: Text(cue.texto))
                            .resizable()
                            .frame(width: rendered.frame.width * scale, height: rendered.frame.height * scale)
                            .position(x: offsetX + rendered.frame.midX * scale,
                                      y: offsetY + (tamano.height - rendered.frame.midY) * scale)
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}
