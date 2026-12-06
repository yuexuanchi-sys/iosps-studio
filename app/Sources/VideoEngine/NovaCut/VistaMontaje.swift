// Adapted from NovaCut VistaMontaje.swift (MIT), copyright 2026 Jesus Monje Gonzalez.
import AppKit
import Combine
import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct VistaMontaje: View {

    @ObservedObject var editor: EditorState
    let appearance: NovaCutWorkspaceView.Appearance

    @StateObject private var scrollController = TimelineScrollController()
    @State private var panOrigin: CGFloat?
    @State private var selectedSubtitleID: UUID?
    @State private var fitRequest = 0

    private static let headerWidth: CGFloat = 142
    private static let rulerHeight: CGFloat = 26
    private static let subtitleHeight: CGFloat = 32
    private static let playheadColor = Color(nsColor: .systemPink)

    private var pointsPerFrame: CGFloat { CGFloat(editor.timelineScale / max(editor.timebase.fps, 1)) }
    private var canvasWidth: CGFloat {
        CGFloat(Double(editor.duracionEnFrames) + editor.timebase.fps * 6) * pointsPerFrame
    }
    private var contentHeight: CGFloat {
        Self.rulerHeight + Self.subtitleHeight
            + editor.montaje.pistas.reduce(CGFloat.zero) { $0 + CGFloat($1.altura) + 1 } + 1
    }

    private var snapThreshold: Int64 { max(1, Int64(8 / max(pointsPerFrame, 0.0001))) }

    private func nearestRowHeight(_ height: Double) -> Double {
        [40.0, 58.0, 78.0, 104.0].min { abs($0 - height) < abs($1 - height) } ?? 58
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            GeometryReader { viewport in
                ScrollView(.vertical) {
                    HStack(spacing: 0) {
                        headers
                        Divider()
                        horizontalCanvas
                    }
                    .frame(height: max(contentHeight, viewport.size.height))
                }
            }
        }
        .background(appearance.surface)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("时间轴")
        .accessibilityIdentifier("novacut-timeline")
    }

    private var horizontalCanvas: some View {
        GeometryReader { viewport in
            let width = max(canvasWidth, viewport.size.width)
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    canvas(width: width, height: viewport.size.height)
                }
                .onChange(of: editor.playhead) { _, _ in
                    guard editor.isPlaying else { return }
                    proxy.scrollTo("playhead-anchor", anchor: .center)
                }
                .onChange(of: fitRequest) { _, _ in proxy.scrollTo("timeline-start", anchor: .leading) }
            }
            .overlay {
                if editor.duracionEnFrames == 0 {
                    VStack(spacing: 5) {
                        Image(systemName: "arrow.down.circle")
                            .font(.system(size: 19))
                            .foregroundStyle(appearance.accent)
                        Text("把素材拖到时间轴")
                            .font(.callout.weight(.semibold))
                        Text("也可在素材箱选择素材，再点「添加到时间轴」")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(appearance.panel.opacity(0.92), in: RoundedRectangle(cornerRadius: 11))
                    .overlay {
                        RoundedRectangle(cornerRadius: 11)
                            .strokeBorder(appearance.accent.opacity(0.42), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    }
                    .accessibilityIdentifier("novacut-timeline-empty")
                    .allowsHitTesting(false)
                }
            }
            .onChange(of: viewport.size.width, initial: true) { _, width in
                Task { @MainActor in editor.anchoVisibleDelMontaje = width }
            }
        }
    }

    private func canvas(width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 1) {
                ruler
                ForEach(editor.montaje.pistas) { track in
                    trackRow(track, canvasWidth: width)
                }
                subtitleRow
            }
            .frame(maxHeight: .infinity, alignment: .top)

            HStack(spacing: 0) {
                Color.clear.frame(width: 0.5).id("timeline-start")
                Color.clear.frame(width: CGFloat(editor.cabezal) * pointsPerFrame)
                Color.clear.frame(width: 1).id("playhead-anchor")
            }
            .frame(height: 1)
            .allowsHitTesting(false)

            playhead
            if let frame = editor.frameDeSuelta {
                Rectangle()
                    .fill(appearance.accent)
                    .frame(width: 2)
                    .offset(x: CGFloat(frame) * pointsPerFrame)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .contentShape(Rectangle())
        .onDrop(
            of: TimelineMediaDrop.acceptedTypes,
            delegate: TimelineMediaDrop(editor: editor, pointsPerFrame: pointsPerFrame, canvasWidth: width)
        )
        .gesture(editor.herramienta == .mano ? panCanvas : nil)
        .onHover { isInside in
            if editor.herramienta == .mano { (isInside ? NSCursor.openHand : NSCursor.arrow).set() }
        }
        .onChange(of: editor.herramienta) { _, tool in
            if tool != .mano {
                panOrigin = nil
                NSCursor.arrow.set()
            }
        }
        .overlay(alignment: .topLeading) {
            TimelineScrollProbe(control: scrollController)
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }


    private var toolbar: some View {
        HStack(spacing: 8) {
            ForEach(Herramienta.allCases) { tool in
                Button {
                    editor.herramienta = tool
                    editor.timelineHasFocus = true
                } label: {
                    Image(systemName: tool.icono)
                        .frame(width: 22, height: 20)
                        .background(
                            editor.herramienta == tool ? appearance.accent.opacity(0.25) : .clear,
                            in: RoundedRectangle(cornerRadius: 4)
                        )
                }
                .buttonStyle(.plain)
                .help("\(tool.nombre)（\(String(tool.atajo).uppercased())）")
                .accessibilityLabel(tool.nombre)
                .accessibilityHint("时间轴工具")
                .accessibilityAddTraits(editor.herramienta == tool ? [.isSelected] : [])
                .accessibilityIdentifier("novacut-timeline-tool-\(tool.rawValue)")
            }

            Divider().frame(height: 16)

            Button {
                editor.imanActivo.toggle()
                editor.timelineHasFocus = true
            } label: {
                Image(systemName: editor.imanActivo ? "magnet.fill" : "magnet")
                    .foregroundStyle(editor.imanActivo ? appearance.accent : Color.secondary)
            }
            .buttonStyle(.plain)
            .help("磁吸对齐剪切点和标记（S）")
            .accessibilityLabel(editor.imanActivo ? "关闭磁吸" : "开启磁吸")
            .accessibilityIdentifier("novacut-timeline-snapping")

            Button {
                editor.anadirMarcador()
                editor.timelineHasFocus = true
            } label: { Image(systemName: "bookmark.fill") }
                .buttonStyle(.plain).help("在播放头添加标记（M）")
                .accessibilityLabel("在播放头添加标记")
                .accessibilityIdentifier("novacut-timeline-add-marker")

            Divider().frame(height: 16)

            Text(editor.timecodeDelCabezal)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(appearance.accent)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color.white.opacity(0.06), in: Capsule())
                .overlay { Capsule().strokeBorder(appearance.accent.opacity(0.28), lineWidth: 0.75) }
                .accessibilityLabel("播放头")
                .accessibilityValue(editor.timecodeDelCabezal)
                .accessibilityIdentifier("novacut-timeline-playhead")

            Text(editor.timebase.nombre)
                .font(.caption2).foregroundStyle(.secondary)

            Spacer()

            Menu {
                Section("轨道") {
                    Button("添加视频轨") { editor.anadirPista(.video) }
                        .accessibilityIdentifier("novacut-timeline-add-video-track")
                    Button("添加音频轨") { editor.anadirPista(.audio) }
                        .accessibilityIdentifier("novacut-timeline-add-audio-track")
                    Button("添加调色轨") { editor.anadirPistaDeAjuste() }
                        .help("调色和滤镜将应用到下方画面")
                        .accessibilityIdentifier("novacut-timeline-add-adjustment-track")
                }
                Section("轨道高度") {
                    Picker("高度", selection: Binding(
                        get: { nearestRowHeight(editor.alturaDePistas) },
                        set: { editor.fijarAlturaDePistas($0) }
                    )) {
                        Text("紧凑").tag(40.0).accessibilityIdentifier("novacut-timeline-height-compact")
                        Text("标准").tag(58.0).accessibilityIdentifier("novacut-timeline-height-standard")
                        Text("宽松").tag(78.0).accessibilityIdentifier("novacut-timeline-height-expanded")
                        Text("加高").tag(104.0).accessibilityIdentifier("novacut-timeline-height-large")
                    }
                    .pickerStyle(.inline)
                    .accessibilityIdentifier("novacut-timeline-track-height")
                }
                Section("空隙") {
                    Button("填合播放头下的空隙") { editor.cerrarHuecoEnCabezal() }
                        .accessibilityIdentifier("novacut-timeline-close-current-gap")
                    Button("填合当前轨道的所有空隙") { editor.cerrarTodosLosHuecos() }
                        .accessibilityIdentifier("novacut-timeline-close-track-gaps")
                }
                Section("工程") {
                    Menu("工程帧率 · \(editor.timebase.nombre)") {
                        Picker("工程帧率", selection: Binding(
                            get: { editor.timebase },
                            set: { editor.cambiarTimebase($0) }
                        )) {
                            ForEach(Timebase.habituales, id: \.self) { rate in
                                Text(rate.nombre).tag(rate)
                                    .accessibilityIdentifier("novacut-timeline-frame-rate-\(rate.fps)")
                            }
                        }
                        .pickerStyle(.inline)
                        .accessibilityIdentifier("novacut-timeline-frame-rate-picker")
                    }
                    .accessibilityIdentifier("novacut-timeline-frame-rate-menu")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton).frame(width: 30)
            .help("轨道、空隙和工程设置")
            .accessibilityLabel("轨道与工程设置")
            .accessibilityIdentifier("novacut-timeline-options")

            Button {
                editor.ajustarMontajeALaVentana()
                fitRequest += 1
            } label: {
                Image(systemName: "arrow.left.and.right.square")
            }
            .buttonStyle(.plain)
            .help("显示整条时间轴（⇧Z）")
            .accessibilityLabel("显示整条时间轴")
            .accessibilityIdentifier("novacut-timeline-fit")

            Button { editor.acercarMontaje(0.75) } label: { Image(systemName: "minus.magnifyingglass") }
                .buttonStyle(.plain)
                .help("缩小时间轴（⌘[）")
                .accessibilityLabel("缩小时间轴")
                .accessibilityIdentifier("novacut-timeline-zoom-out")
            Slider(
                value: Binding(
                    get: { log2(max(editor.timelineScale, 0.5)) },
                    set: { editor.timelineScale = pow(2, $0) }
                ),
                in: log2(0.5)...log2(400)
            )
            .frame(width: 96)
            .help("时间轴缩放")
            .accessibilityLabel("时间轴缩放")
            .accessibilityIdentifier("novacut-timeline-zoom")
            Button { editor.acercarMontaje(1.33) } label: { Image(systemName: "plus.magnifyingglass") }
                .buttonStyle(.plain)
                .help("放大时间轴（⌘]）")
                .accessibilityLabel("放大时间轴")
                .accessibilityIdentifier("novacut-timeline-zoom-in")
        }
        .font(.system(size: 12))
        .padding(.horizontal, 10).frame(height: 30)
        .background(appearance.panel)
    }


    private var headers: some View {
        VStack(spacing: 1) {
            Color.clear.frame(width: Self.headerWidth, height: Self.rulerHeight)
            ForEach(editor.montaje.pistas) { track in
                trackHeader(track)
            }
            subtitleHeader
        }
        .frame(width: Self.headerWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(appearance.panel)
    }

    private func trackHeader(_ pista: Pista) -> some View {
        let activa = editor.pistaDeTrabajo == pista.id
        let title = trackName(pista)
        let identifier = "novacut-track-\(pista.id.uuidString)"
        return HStack(spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: 37, alignment: .leading)
                .help(title)

            Group {
                if pista.tipo == .video {
                    trackButton(
                        pista.visible ? "eye" : "eye.slash", activo: !pista.visible,
                        ayuda: pista.visible ? "隐藏视频轨" : "显示视频轨", identifier: "\(identifier)-visibility"
                    ) { editor.alternarPista(pista.id, .visible) }
                } else {
                    trackButton(
                        pista.silenciada ? "speaker.slash.fill" : "speaker.wave.2",
                        activo: pista.silenciada,
                         ayuda: pista.silenciada ? "取消静音" : "将轨道静音", identifier: "\(identifier)-mute"
                    ) { editor.alternarPista(pista.id, .silencio) }
                }
                trackButton(
                    "headphones", activo: pista.solo,
                    ayuda: "独听此轨，静音同类轨道", identifier: "\(identifier)-solo"
                ) { editor.alternarPista(pista.id, .solo) }
                if pista.tipo == .audio {
                    trackButton(
                        pista.duckingActivo ? "arrow.down.circle.fill" : "arrow.down.circle",
                        activo: pista.duckingActivo,
                         ayuda: "有人声时自动降低此轨音量", identifier: "\(identifier)-ducking"
                    ) { editor.alternarPista(pista.id, .ducking) }
                    trackButton(
                        pista.altura > 58 ? "chevron.down" : "chevron.up",
                        activo: pista.altura > 58,
                         ayuda: pista.altura > 58 ? "缩小音频轨" : "展开音频波形", identifier: "\(identifier)-height"
                    ) { editor.alternarAlturaDePista(pista.id) }
                    let conProcesamiento = pista.tieneProcesamientoDeAudio
                    trackButton(
                        "slider.horizontal.3",
                        activo: conProcesamiento,
                         ayuda: conProcesamiento
                             ? "已开启音频处理，右键调整"
                             : "音频处理，右键添加",
                        identifier: "\(identifier)-processing"
                    ) { editor.pistaActiva = pista.id }
                }
                trackButton(
                    pista.bloqueada ? "lock.fill" : "lock.open", activo: pista.bloqueada,
                     ayuda: pista.bloqueada ? "解锁轨道" : "锁定轨道以防误改", identifier: "\(identifier)-lock"
                ) { editor.alternarPista(pista.id, .bloqueo) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .frame(width: Self.headerWidth, height: pista.altura, alignment: .leading)
        .background(activa ? appearance.accent.opacity(0.16) : Color.primary.opacity(0.04))
        .overlay(alignment: .leading) {
            Rectangle().fill(activa ? appearance.accent : .clear).frame(width: 2)
        }
        .contentShape(Rectangle())
        .onTapGesture { editor.pistaActiva = pista.id }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(activa ? [.isSelected] : [])
        .accessibilityAction { editor.pistaActiva = pista.id }
        .accessibilityIdentifier("\(identifier)-header")
        .contextMenu {
            Button("选中此轨道") { editor.pistaActiva = pista.id }
                .accessibilityIdentifier("\(identifier)-select")
            Button("填合轨道空隙") {
                editor.pistaActiva = pista.id
                editor.cerrarTodosLosHuecos()
            }
            .accessibilityIdentifier("\(identifier)-close-gaps")
            if pista.tipo == .audio {
                Divider()
                Menu("音频处理") {
                    Menu("低音量降噪") {
                        Toggle("去除底噪（−50 分贝）", isOn: Binding(
                            get: { pista.puertaDeRuido != nil },
                            set: { on in editor.fijarPuertaDeRuido(on ? PuertaDeRuidoDePista() : nil, enPista: pista.id) }
                        ))
                        .accessibilityIdentifier("\(identifier)-noise-gate-toggle")
                    }
                    .accessibilityIdentifier("\(identifier)-noise-gate")
                    Menu("多段压缩") {
                        Toggle("低频、中频和高频", isOn: Binding(
                            get: { pista.multibanda != nil },
                            set: { on in editor.fijarMultibanda(on ? CompresorMultibandaDePista() : nil, enPista: pista.id) }
                        ))
                        .accessibilityIdentifier("\(identifier)-multiband-toggle")
                    }
                    .accessibilityIdentifier("\(identifier)-multiband")
                    Menu("混响") {
                        Toggle("室内混响（0.5）", isOn: Binding(
                            get: { pista.reverb != nil },
                            set: { on in editor.fijarReverb(on ? ReverbDePista() : nil, enPista: pista.id) }
                        ))
                        .accessibilityIdentifier("\(identifier)-reverb-toggle")
                    }
                    .accessibilityIdentifier("\(identifier)-reverb")
                    Menu("延迟回声") {
                        Toggle("300 毫秒回声", isOn: Binding(
                            get: { pista.retardo != nil },
                            set: { on in editor.fijarRetardo(on ? RetardoDePista() : nil, enPista: pista.id) }
                        ))
                        .accessibilityIdentifier("\(identifier)-delay-toggle")
                    }
                    .accessibilityIdentifier("\(identifier)-delay")
                    Menu("限幅") {
                        Toggle("限制峰值（低于满幅 3 分贝）", isOn: Binding(
                            get: { pista.limitador != nil },
                            set: { on in editor.fijarLimiter(on ? LimitadorDePista() : nil, enPista: pista.id) }
                        ))
                        .accessibilityIdentifier("\(identifier)-limiter-toggle")
                    }
                    .accessibilityIdentifier("\(identifier)-limiter")
                    Menu("动态压缩") {
                        Toggle("轻度（2∶1，−18 分贝）", isOn: Binding(
                            get: { pista.compresor?.ratio == 2 },
                            set: { on in editor.fijarCompresor(on ? CompresorDePista(umbralDB: -18, ratio: 2) : nil, enPista: pista.id) }
                        ))
                        .accessibilityIdentifier("\(identifier)-compressor-light")
                        Toggle("强度（4∶1，−18 分贝）", isOn: Binding(
                            get: { pista.compresor?.ratio == 4 },
                            set: { on in editor.fijarCompresor(on ? CompresorDePista(umbralDB: -18, ratio: 4) : nil, enPista: pista.id) }
                        ))
                        .accessibilityIdentifier("\(identifier)-compressor-strong")
                    }
                    .accessibilityIdentifier("\(identifier)-compressor")
                    Menu("均衡器") {
                        Toggle("提升低频（100 赫兹，+3 分贝）", isOn: Binding(
                            get: { pista.ecualizacion?.first { $0.frecuencia == 100 && $0.gananciaDB > 0 } != nil },
                            set: { on in editor.fijarEcualizacion(on ? [BandaDeEQ(frecuencia: 100, gananciaDB: 3, calidad: 0.8, tipo: .bajo)] : nil, enPista: pista.id) }
                        ))
                        .accessibilityIdentifier("\(identifier)-eq-boost-bass")
                        Toggle("降低低频（100 赫兹，−3 分贝）", isOn: Binding(
                            get: { pista.ecualizacion?.first { $0.frecuencia == 100 && $0.gananciaDB < 0 } != nil },
                            set: { on in editor.fijarEcualizacion(on ? [BandaDeEQ(frecuencia: 100, gananciaDB: -3, calidad: 0.8, tipo: .bajo)] : nil, enPista: pista.id) }
                        ))
                        .accessibilityIdentifier("\(identifier)-eq-cut-bass")
                        Toggle("提升高频（8 千赫兹，+3 分贝）", isOn: Binding(
                            get: { pista.ecualizacion?.first { $0.frecuencia == 8000 } != nil },
                            set: { on in editor.fijarEcualizacion(on ? [BandaDeEQ(frecuencia: 8000, gananciaDB: 3, calidad: 0.8, tipo: .alto)] : nil, enPista: pista.id) }
                        ))
                        .accessibilityIdentifier("\(identifier)-eq-boost-treble")
                    }
                    .accessibilityIdentifier("\(identifier)-eq")
                }
                .accessibilityIdentifier("\(identifier)-processing-menu")
            }
            Divider()
            Button("删除轨道", role: .destructive) { editor.eliminarPista(pista.id) }
                .accessibilityIdentifier("\(identifier)-remove")
        }
    }

    private func trackName(_ track: Pista) -> String {
        guard let prefix = track.nombre.first, prefix == "V" || prefix == "A",
              let number = Int(track.nombre.dropFirst()) else { return track.nombre }
        return "\(prefix == "V" ? "视频" : "音频")\(number)"
    }

    private func trackButton(
        _ icono: String,
        activo: Bool,
        ayuda: String,
        identifier: String,
        accion: @escaping () -> Void
    ) -> some View {
        Button(action: accion) {
            Image(systemName: icono)
                .font(.system(size: 10))
                .foregroundStyle(activo ? Color.orange : Color.secondary)
                .frame(width: 13, height: 22)
        }
        .buttonStyle(.plain)
        .help(ayuda)
        .accessibilityLabel(ayuda)
        .accessibilityIdentifier(identifier)
    }


    private var ruler: some View {
        let fps = editor.timebase.fps
        let intervals: [Double] = [1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 1800, 3600]
        let interval = intervals.first { $0 * editor.timelineScale >= 68 } ?? 3600
        let tickCount = Int(Double(editor.duracionEnFrames) / (interval * fps)) + 4

        return ZStack(alignment: .topLeading) {
            Rectangle().fill(Color.primary.opacity(0.07))
                .frame(height: Self.rulerHeight)

            ForEach(0..<max(1, tickCount), id: \.self) { index in
                let frame = Int64(Double(index) * interval * fps)
                VStack(alignment: .leading, spacing: 0) {
                    Text(editor.timebase.timecode(frame))
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .fixedSize()
                    Rectangle().fill(Color.primary.opacity(0.25)).frame(width: 1, height: 8)
                }
                .offset(x: CGFloat(frame) * pointsPerFrame + 2, y: 2)
                .accessibilityHidden(true)
            }

            ForEach(editor.montaje.marcadores) { marker in
                Button { editor.seek(toFrame: marker.frame) } label: {
                    Image(systemName: "bookmark.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(color(marker.etiqueta))
                }
                .buttonStyle(.plain)
                .offset(x: CGFloat(marker.frame) * pointsPerFrame - 4, y: 13)
                .help(marker.nombre)
                .accessibilityLabel(marker.nombre)
                .accessibilityIdentifier("novacut-marker-\(marker.id.uuidString)")
                .contextMenu {
                    Button("跳到标记") { editor.seek(toFrame: marker.frame) }
                        .accessibilityIdentifier("novacut-marker-seek")
                    Button("删除标记", role: .destructive) { editor.eliminarMarcador(marker.id) }
                        .accessibilityIdentifier("novacut-marker-remove")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.rulerHeight)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in scrubRuler(at: value.location.x) }
                .onEnded { value in scrubRuler(at: value.location.x) },
            including: editor.herramienta == .mano ? .subviews : .all
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("时间刻度")
        .accessibilityValue(editor.timecodeDelCabezal)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: editor.scrubProgram(toFrame: editor.cabezal + 1)
            case .decrement: editor.scrubProgram(toFrame: editor.cabezal - 1)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("novacut-timeline-ruler")
    }

    private func scrubRuler(at x: CGFloat) {
        guard editor.herramienta != .mano else { return }
        editor.timelineHasFocus = true
        selectedSubtitleID = nil
        editor.scrubProgram(toFrame: Int64(max(0, x / pointsPerFrame)))
    }

    private var panCanvas: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { value in
                guard let origin = panOrigin ?? scrollController.offset else { return }
                panOrigin = origin
                NSCursor.closedHand.set()
                scrollController.pan(from: origin, by: value.translation.width)
            }
            .onEnded { _ in
                panOrigin = nil
                NSCursor.openHand.set()
            }
    }

    private func trackRow(_ pista: Pista, canvasWidth: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(Color.primary.opacity(pista.tipo == .video ? 0.055 : 0.032))

            ForEach(pista.clips) { clip in
                TimelineClipView(editor: editor, pista: pista, clip: clip, pointsPerFrame: pointsPerFrame,
                                 snapThreshold: snapThreshold, scrollController: scrollController)
                    .offset(x: CGFloat(clip.inicio) * pointsPerFrame)
            }
        }
        .frame(maxWidth: .infinity, minHeight: pista.altura, maxHeight: pista.altura, alignment: .topLeading)
        .opacity(pista.bloqueada ? 0.55 : 1)
        .contentShape(Rectangle())
        .onDrop(
            of: TimelineMediaDrop.acceptedTypes,
            delegate: TimelineMediaDrop(
                editor: editor,
                pointsPerFrame: pointsPerFrame,
                canvasWidth: canvasWidth,
                trackID: pista.id
            )
        )
        .simultaneousGesture(
            SpatialTapGesture().onEnded { value in
                guard editor.herramienta != .mano else { return }
                selectedSubtitleID = nil
                editor.timelineHasFocus = true
                editor.pistaActiva = pista.id
                editor.seek(toFrame: Int64(max(0, value.location.x / pointsPerFrame)))
            }
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(trackName(pista))
        .accessibilityIdentifier("novacut-track-\(pista.id.uuidString)-row")
    }

    private var subtitleHeader: some View {
        HStack(spacing: 7) {
            Label("字幕", systemImage: "captions.bubble")
                .font(.system(size: 11, weight: .semibold))
            Spacer(minLength: 2)
            Button { editor.agregarSubtitulo() } label: { Image(systemName: "plus.circle") }
                .buttonStyle(.plain)
                .disabled(editor.duracionEnFrames == 0)
                .help("在播放头添加字幕")
                .accessibilityLabel("在播放头添加字幕")
                .accessibilityIdentifier("novacut-subtitle-track-add")
            Button { editor.mostrarSubtitulos = true } label: { Image(systemName: "list.bullet") }
                .buttonStyle(.plain)
                .help("打开字幕工作台")
                .accessibilityLabel("打开字幕工作台")
                .accessibilityIdentifier("novacut-subtitle-track-open")
        }
        .padding(.horizontal, 8)
        .frame(width: Self.headerWidth, height: Self.subtitleHeight)
        .background(.purple.opacity(0.08))
    }

    private var subtitleRow: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(.purple.opacity(0.045))
            ForEach(editor.montaje.subtitulos ?? []) { cue in
                TimelineSubtitleCue(
                    editor: editor, cue: cue, pointsPerFrame: pointsPerFrame,
                    selectedID: $selectedSubtitleID
                )
                .offset(x: CGFloat(cue.inicio) * pointsPerFrame)
                .zIndex(selectedSubtitleID == cue.id ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.subtitleHeight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("字幕轨")
        .accessibilityIdentifier("novacut-subtitle-track")
    }

    private var playhead: some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(appearance.accent)
                .frame(width: 2)
                .shadow(color: appearance.accent.opacity(0.45), radius: 3)
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(appearance.accent)
                .frame(width: 10, height: 10)
                .rotationEffect(.degrees(45))
                .offset(x: -4, y: -3)
        }
        .offset(x: CGFloat(editor.cabezal) * pointsPerFrame)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func color(_ etiqueta: EtiquetaDeColor) -> Color {
        switch etiqueta {
        case .ninguna: .cyan
        case .rojo: .red
        case .naranja: .orange
        case .amarillo: .yellow
        case .verde: .green
        case .azul: .blue
        case .morado: .purple
        case .rosa: .pink
        }
    }
}


@MainActor
private final class TimelineScrollController: ObservableObject {
    weak var scroll: NSScrollView?
    var offset: CGFloat? { scroll?.contentView.bounds.origin.x }

    func pan(from origin: CGFloat, by distance: CGFloat) {
        guard let scroll else { return }
        let clipView = scroll.contentView
        var proposed = clipView.bounds
        proposed.origin.x = origin - distance
        clipView.scroll(to: clipView.constrainBoundsRect(proposed).origin)
        scroll.reflectScrolledClipView(clipView)
    }
}

@MainActor
private struct TimelineScrollProbe: NSViewRepresentable {
    let control: TimelineScrollController

    func makeNSView(context: Context) -> NSView {
        NSView(frame: .zero)
    }

    func updateNSView(_ view: NSView, context: Context) {
        // The probe can be updated before SwiftUI has attached it to the scroll view.
        DispatchQueue.main.async { [weak view] in control.scroll = view?.enclosingScrollView }
    }
}

@MainActor
private struct TimelineSubtitleCue: View {
    private enum DragTarget {
        case body, leading, trailing
    }

    @ObservedObject var editor: EditorState
    let cue: Subtitulo
    let pointsPerFrame: CGFloat
    @Binding var selectedID: UUID?

    @State private var originalRange: Range<Int64>?
    @GestureState private var isDragging = false

    private var isSelected: Bool { selectedID == cue.id }
    private var width: CGFloat { max(2, CGFloat(cue.fin - cue.inicio) * pointsPerFrame) }
    private var identifier: String { "novacut-subtitle-cue-\(cue.id.uuidString)" }
    private var timing: String {
        "\(editor.timebase.timecode(cue.inicio)) – \(editor.timebase.timecode(cue.fin))"
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 4)
        Text(cue.texto)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(width: width, height: 26, alignment: .leading)
            .clipped()
            .background(Color(red: 0.39, green: 0.23, blue: 0.56), in: shape)
            .overlay { shape.strokeBorder(.white.opacity(isSelected ? 1 : 0.24), lineWidth: 1) }
            .contentShape(Rectangle())
            .onTapGesture { activate() }
            .highPriorityGesture(TapGesture(count: 2).onEnded { openEditor() })
            .gesture(drag(.body), including: editor.herramienta == .mano ? .subviews : .all)
            .overlay(alignment: .leading) { trimHandle(.leading, label: "调整字幕开始时间", suffix: "start") }
            .overlay(alignment: .trailing) { trimHandle(.trailing, label: "调整字幕结束时间", suffix: "end") }
            .padding(.top, 3)
            .help("\(cue.texto)\n\(timing)\n拖动两端调整时间，双击编辑字幕")
            .contextMenu {
                Button("编辑字幕") { openEditor() }
                    .accessibilityIdentifier("novacut-subtitle-cue-edit")
                Button("删除字幕", role: .destructive) { editor.eliminarSubtitulo(cue.id) }
                    .accessibilityIdentifier("novacut-subtitle-cue-remove")
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(cue.texto)
            .accessibilityValue(timing)
            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            .accessibilityAction { activate() }
            .accessibilityIdentifier(identifier)
            .onChange(of: isDragging) { _, active in if !active { finishDrag() } }
            .onDisappear { finishDrag() }
    }

    private func activate() {
        guard editor.herramienta != .mano else { return }
        selectedID = cue.id
        editor.timelineHasFocus = true
        editor.seek(toFrame: cue.inicio)
    }

    private func openEditor() {
        activate()
        editor.mostrarSubtitulos = true
    }

    private func trimHandle(_ target: DragTarget, label: String, suffix: String) -> some View {
        ZStack {
            Rectangle().fill(.white.opacity(0.001))
            if isSelected && width >= 18 {
                Capsule().fill(.white.opacity(0.9)).frame(width: 2, height: 12)
            }
        }
        .frame(width: min(9, width / 3), height: 26)
        .contentShape(Rectangle())
        .onHover { inside in
            if editor.herramienta != .mano { (inside ? NSCursor.resizeLeftRight : NSCursor.arrow).set() }
        }
        .highPriorityGesture(drag(target), including: editor.herramienta == .mano ? .subviews : .all)
        .help(label)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAdjustableAction { direction in
            let range = cue.inicio..<max(cue.inicio + 1, cue.fin)
            switch direction {
            case .increment: updateTiming(target, original: range, delta: 1)
            case .decrement: updateTiming(target, original: range, delta: -1)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("\(identifier)-\(suffix)")
    }

    private func drag(_ target: DragTarget) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .updating($isDragging) { _, dragging, _ in dragging = true }
            .onChanged { value in
                guard editor.herramienta != .mano, editor.duracionEnFrames > 0 else { return }
                if originalRange == nil {
                    editor.beginTrim()
                    selectedID = cue.id
                    editor.timelineHasFocus = true
                    originalRange = cue.inicio..<max(cue.inicio + 1, cue.fin)
                }
                guard let originalRange else { return }
                let delta = Int64((value.translation.width / pointsPerFrame).rounded())
                updateTiming(target, original: originalRange, delta: delta)
            }
            .onEnded { _ in finishDrag() }
    }

    private func updateTiming(_ target: DragTarget, original: Range<Int64>, delta: Int64) {
        let start = original.lowerBound
        let end = original.upperBound
        switch target {
        case .body:
            let length = end - start
            let targetStart = min(max(0, start + delta), max(0, editor.duracionEnFrames - length))
            editor.setSubtitleTiming(cue.id, start: targetStart, end: targetStart + length)
        case .leading:
            editor.setSubtitleTiming(cue.id, start: min(max(0, start + delta), end - 1), end: end)
        case .trailing:
            editor.setSubtitleTiming(cue.id, start: start, end: max(start + 1, end + delta))
        }
    }

    private func finishDrag() {
        guard originalRange != nil else { return }
        originalRange = nil
        editor.endTrim()
    }
}

@MainActor
private struct TimelineClipView: View {

    @ObservedObject var editor: EditorState
    let pista: Pista
    let clip: Clip
    let pointsPerFrame: CGFloat
    let snapThreshold: Int64
    let scrollController: TimelineScrollController

    @State private var bodyTool: Herramienta?
    @State private var bodyDelta: Int64 = 0
    @State private var trimDelta: Int64 = 0
    @State private var trimStarted = false
    @State private var movePreview: CGFloat = 0
    @State private var isHovered = false
    @State private var panOrigin: CGFloat?
    @GestureState private var isDraggingBody = false
    @GestureState private var isDraggingEdge = false

    private var ancho: CGFloat { max(2, CGFloat(clip.duracion) * pointsPerFrame) }
    private var seleccionado: Bool { editor.selectedClipID == clip.id || editor.selectedClipIDs.contains(clip.id) }
    private var offline: Bool { editor.estaOffline(clip) }
    private var identifier: String { "novacut-clip-\(clip.id.uuidString)" }
    private var canTrim: Bool {
        !pista.bloqueada && editor.herramienta != .mano && editor.herramienta != .cuchilla
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            background
            if pista.tipo == .video, let miniatura = editor.miniatura(for: clip) {
                Image(decorative: miniatura, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: ancho, height: pista.altura - 4)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                    .opacity(clip.habilitado ? 0.55 : 0.2)
                    .overlay {
                        LinearGradient(
                            colors: [.black.opacity(0.05), .black.opacity(0.58)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    .allowsHitTesting(false)
            }
            if pista.tipo == .audio, let forma = editor.formaDeOnda(for: clip) {
                WaveformView(samples: forma)
                    .padding(.horizontal, 4)
                    .padding(.top, 18)
                    .frame(width: ancho, height: pista.altura - 4, alignment: .center)
                    .opacity(clip.habilitado ? 0.8 : 0.25)
                    .allowsHitTesting(false)
            }
            if pista.tipo == .audio, clip.ganancia != 0 || (clip.keyframes?.contains { $0.ganancia != 0 } ?? false) {
                GainCurveView(clip: clip)
                    .frame(width: ancho, height: pista.altura - 4)
                    .allowsHitTesting(false)
            }
            content
            fadeIndicators
            transitionIndicators
            if seleccionado {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(Color(red: 0.96, green: 0.78, blue: 0.48), lineWidth: 1.8)
            } else if isHovered {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(.white.opacity(0.42), lineWidth: 1)
            }
        }
        .frame(width: ancho, height: pista.altura - 4)
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { value in tapClip(at: value.location.x) })
        .gesture(bodyDrag, including: editor.herramienta == .cuchilla ? .subviews : .all)
        .onHover { isHovered = $0 }
        .overlay(alignment: .leading) {
            if canTrim { trimHandle(.entrada, label: "拖动调整片段开头", suffix: "start") }
        }
        .overlay(alignment: .trailing) {
            if canTrim { trimHandle(.salida, label: "拖动调整片段结尾", suffix: "end") }
        }
        .contextMenu { menu }
        .help(description)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(description)
        .accessibilityValue(offline ? "缺少素材" : details)
        .accessibilityAddTraits(seleccionado ? [.isSelected] : [])
        .accessibilityHint("点按选中片段，右键打开编辑菜单")
        .accessibilityAction { editor.seleccionarClip(clip.id) }
        .accessibilityIdentifier(identifier)
        .offset(x: movePreview)
        .zIndex(bodyTool == nil ? 0 : 1)
        .onChange(of: isDraggingBody) { _, active in if !active { finishBodyDrag() } }
        .onChange(of: isDraggingEdge) { _, active in if !active { finishTrim() } }
        .onDisappear {
            finishBodyDrag()
            finishTrim()
        }
    }


    private var background: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(
                LinearGradient(
                    colors: clip.esAjuste
                        ? [.purple.opacity(0.65), .purple.opacity(0.35)]
                        : (offline
                           ? [.red.opacity(0.45), .red.opacity(0.25)]
                           : (pista.tipo == .video
                              ? [labelColor.opacity(0.72), labelColor.opacity(0.42)]
                              : [.green.opacity(0.55), .green.opacity(0.3)])),
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            )
            .overlay {
                RoundedRectangle(cornerRadius: 3).fill(.black.opacity(0.46))
            }
            .opacity(clip.habilitado ? 1 : 0.35)
    }

    private var displayName: String {
        clip.esAjuste ? "调色" : (editor.mediaItem(for: clip)?.name ?? clip.nombre)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 3) {
                if offline && !clip.esAjuste {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 8))
                } else if !clip.habilitado {
                    Image(systemName: "eye.slash").font(.system(size: 8))
                }
                Text(displayName)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(clip.nombre)
            }
            if ancho > 90 {
                Text(details)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.65), radius: 1)
        .padding(.horizontal, 9).padding(.top, 4)
        .frame(width: ancho, alignment: .leading)
        .clipped()
        .accessibilityHidden(true)
    }

    private var fadeIndicators: some View {
        ZStack(alignment: .topLeading) {
            if clip.entradaFundido > 0 {
                Path { p in
                    let w = CGFloat(clip.entradaFundido) * pointsPerFrame
                    p.move(to: CGPoint(x: 0, y: pista.altura - 6))
                    p.addLine(to: CGPoint(x: w, y: 0))
                    p.addLine(to: CGPoint(x: 0, y: 0))
                    p.closeSubpath()
                }
                .fill(.black.opacity(0.45))
            }
            if clip.salidaFundido > 0 {
                Path { p in
                    let w = CGFloat(clip.salidaFundido) * pointsPerFrame
                    p.move(to: CGPoint(x: ancho, y: pista.altura - 6))
                    p.addLine(to: CGPoint(x: ancho - w, y: 0))
                    p.addLine(to: CGPoint(x: ancho, y: 0))
                    p.closeSubpath()
                }
                .fill(.black.opacity(0.45))
            }
        }
        .allowsHitTesting(false)
    }

    private var transitionIndicators: some View {
        HStack {
            if clip.transicionEntrada != nil {
                Image(systemName: "arrowtriangle.right.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(3)
                    .background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 2))
                    .help("已设置入场转场")
            }
            Spacer()
            if clip.transicionSalida != nil {
                Image(systemName: "arrowtriangle.left.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(3)
                    .background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 2))
                    .help("已设置退场转场")
            }
        }
        .padding(.horizontal, 3)
        .padding(.top, 3)
        .allowsHitTesting(false)
    }

    private var labelColor: Color {
        switch clip.etiqueta {
        case .ninguna: .cyan
        case .rojo: .red
        case .naranja: .orange
        case .amarillo: .yellow
        case .verde: .green
        case .azul: .blue
        case .morado: .purple
        case .rosa: .pink
        }
    }

    private var details: String {
        var partes = [editor.timebase.timecode(clip.duracion)]
        if clip.velocidad != 1 { partes.append(String(format: "%.0f%%", clip.velocidad * 100)) }
        if clip.ganancia != 0 { partes.append(String(format: "%+.0f 分贝", clip.ganancia)) }
        return partes.joined(separator: " · ")
    }

    private var description: String {
        if clip.esAjuste {
            return "调色\n\(editor.timebase.timecode(clip.inicio)) → \(editor.timebase.timecode(clip.fin))"
        }
        let nombre = editor.mediaItem(for: clip)?.name ?? clip.nombre
        let track = pista.tipo == .video ? "视频片段" : "音频片段"
        return "\(nombre) · \(track)\n\(editor.timebase.timecode(clip.inicio)) → \(editor.timebase.timecode(clip.fin))"
            + (offline ? "\n找不到素材" : "")
    }

    private func tapClip(at x: CGFloat) {
        guard editor.herramienta != .mano else { return }
        if editor.herramienta == .cuchilla {
            guard !pista.bloqueada else { return }
            editor.cortar(en: clip.inicio + Int64(x / pointsPerFrame), pista: pista.id)
            return
        }
        let modifiers = NSEvent.modifierFlags
        editor.seleccionarClip(
            clip.id,
            extender: modifiers.contains(.shift),
            alternar: modifiers.contains(.command)
        )
    }

    private var bodyDrag: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .global)
            .updating($isDraggingBody) { _, dragging, _ in dragging = true }
            .onChanged { value in
                let tool = bodyTool ?? editor.herramienta
                guard tool != .cuchilla, !pista.bloqueada || tool == .mano else { return }
                if bodyTool == nil {
                    bodyTool = tool
                    if tool != .mano { editor.seleccionarClip(clip.id) }
                    if tool == .slip || tool == .slide { editor.beginTrim() }
                }
                let delta = Int64((value.translation.width / pointsPerFrame).rounded())
                switch tool {
                case .mano:
                    guard let origin = panOrigin ?? scrollController.offset else { return }
                    panOrigin = origin
                    scrollController.pan(from: origin, by: value.translation.width)
                    NSCursor.closedHand.set()
                case .slip:
                    bodyDelta -= editor.deslizarContenido(clip.id, delta: bodyDelta - delta)
                case .slide:
                    bodyDelta += editor.deslizarPosicion(clip.id, delta: delta - bodyDelta)
                default:
                    movePreview = max(-CGFloat(clip.inicio) * pointsPerFrame, value.translation.width)
                }
            }
            .onEnded { value in
                if let bodyTool, bodyTool != .mano, bodyTool != .slip, bodyTool != .slide {
                    commitMove(value.translation)
                }
                finishBodyDrag()
            }
    }

    private func commitMove(_ translation: CGSize) {
        let deltaFrames = Int64((translation.width / pointsPerFrame).rounded())
        editor.finishDraggingClip(
            clip.id,
            from: pista.id,
            frameDelta: deltaFrames,
            verticalOffset: translation.height,
            overwrite: NSEvent.modifierFlags.contains(.option),
            snapThreshold: snapThreshold
        )
    }

    private func finishBodyDrag() {
        if bodyTool == .slip || bodyTool == .slide { editor.endTrim() }
        if panOrigin != nil { NSCursor.openHand.set() }
        bodyTool = nil
        bodyDelta = 0
        movePreview = 0
        panOrigin = nil
    }

    private func trimHandle(_ edge: BordeDeClip, label: String, suffix: String) -> some View {
        ZStack {
            Rectangle().fill(.white.opacity(0.001))
            if (seleccionado || isHovered) && ancho >= 18 {
                Capsule().fill(.white.opacity(0.9)).frame(width: 2, height: min(16, pista.altura / 2))
            }
        }
        .frame(width: min(9, ancho / 3))
        .contentShape(Rectangle())
        .onHover { inside in (inside ? NSCursor.resizeLeftRight : NSCursor.arrow).set() }
        .highPriorityGesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .updating($isDraggingEdge) { _, dragging, _ in dragging = true }
                .onChanged { value in
                    if !trimStarted {
                        editor.seleccionarClip(clip.id)
                        editor.beginTrim()
                        trimStarted = true
                    }
                    let delta = Int64((value.translation.width / pointsPerFrame).rounded())
                    trimDelta += editor.recortar(clip.id, borde: edge, delta: delta - trimDelta)
                }
                .onEnded { _ in finishTrim() }
        )
        .help(label)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: editor.recortar(clip.id, borde: edge, delta: 1)
            case .decrement: editor.recortar(clip.id, borde: edge, delta: -1)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("\(identifier)-\(suffix)")
    }

    private func finishTrim() {
        guard trimStarted else { return }
        trimStarted = false
        trimDelta = 0
        editor.endTrim()
    }

    private let colorCommands: [(String, String, WritableKeyPath<ColorDeClip, Double>)] = [
        ("曝光 +10", "exposure", \.exposicion),
        ("对比度 +10", "contrast", \.contraste),
        ("饱和度 +10", "saturation", \.saturacion),
        ("色温 +10", "temperature", \.temperatura),
        ("高光 +10", "highlights", \.altas),
        ("阴影 +10", "shadows", \.sombras),
    ]

    @ViewBuilder
    private var menu: some View {
        Button("在播放头处分割") {
            editor.asegurarSeleccionContextual(clip.id)
            editor.cortar(en: editor.cabezal, pista: pista.id)
        }
        .accessibilityIdentifier("novacut-clip-menu-split")
        Button(editor.seleccionados().count > 1 ? "停用选中片段" : (clip.habilitado ? "停用片段" : "启用片段")) {
            editor.asegurarSeleccionContextual(clip.id)
            editor.alternarHabilitadoSeleccion()
        }
        .accessibilityIdentifier("novacut-clip-menu-enable")
        Button("添加 1 秒淡入淡出") {
            editor.asegurarSeleccionContextual(clip.id)
            editor.fundidoRapidoSeleccion()
        }
        .accessibilityIdentifier("novacut-clip-menu-fade")
        Divider()
        Button("复制片段属性") {
            editor.asegurarSeleccionContextual(clip.id)
            editor.copiarAtributos()
        }
        .disabled(editor.selectedClipID != clip.id && !editor.selectedClipIDs.contains(clip.id))
        .accessibilityIdentifier("novacut-clip-menu-copy-attributes")
        Button("粘贴片段属性") {
            editor.asegurarSeleccionContextual(clip.id)
            editor.pegarAtributos()
        }
        .disabled(editor.atributosCopiados == nil)
        .accessibilityIdentifier("novacut-clip-menu-paste-attributes")
        Button("在素材中查看当前帧") {
            editor.asegurarSeleccionContextual(clip.id)
            editor.matchFrame()
        }
        .accessibilityIdentifier("novacut-clip-menu-match-frame")
        Button("将切点移到播放头") {
            editor.asegurarSeleccionContextual(clip.id)
            editor.extendEdit()
        }
        .accessibilityIdentifier("novacut-clip-menu-extend-edit")
        if pista.tipo == .video {
            Divider()
            Button("自动适配竖屏") { editor.reframearVertical(clip.id) }
                .accessibilityIdentifier("novacut-clip-menu-reframe")
            Menu("颜色校正") {
                ForEach(colorCommands.indices, id: \.self) { index in
                    let (label, suffix, attribute) = colorCommands[index]
                    Button(label) {
                        editor.fijarColorDeClip(clip.id) { color in
                            color[keyPath: attribute] = min(max(color[keyPath: attribute] + 10, -100), 100)
                        }
                    }
                    .accessibilityIdentifier("novacut-clip-menu-color-\(suffix)")
                }
                Divider()
                Button("重置颜色") { editor.fijarColorDeClip(clip.id) { $0 = .neutro } }
                    .accessibilityIdentifier("novacut-clip-menu-color-reset")
            }
            .accessibilityIdentifier("novacut-clip-menu-color")
        }
        Divider()
        Menu("颜色标签") {
            ForEach(EtiquetaDeColor.allCases, id: \.self) { etiqueta in
                Button(etiqueta.nombre) {
                    editor.asegurarSeleccionContextual(clip.id)
                    editor.etiquetarSeleccion(etiqueta)
                }
                .accessibilityIdentifier("novacut-clip-menu-label-\(etiqueta.rawValue)")
            }
        }
        .accessibilityIdentifier("novacut-clip-menu-label")
        Menu("播放速度") {
            ForEach([0.25, 0.5, 1.0, 1.5, 2.0, 4.0], id: \.self) { speed in
                Button(speed == 1 ? "原速" : String(format: "%.2g 倍", speed)) {
                    editor.fijarVelocidad(clip.id, speed)
                }
                .accessibilityIdentifier("novacut-clip-menu-speed-\(speed)")
            }
        }
        .accessibilityIdentifier("novacut-clip-menu-speed")
        if editor.esNido(clip) {
            Button("展开嵌套片段") { editor.desanidar(clipID: clip.id) }
                .help("将嵌套中的片段放回时间轴")
                .accessibilityIdentifier("novacut-clip-menu-unnest")
        }
        Divider()
        if offline {
            Button("重新链接素材…") { editor.revincular(clip.mediaID) }
                .accessibilityIdentifier("novacut-clip-menu-relink")
        }
        Button("删除片段并保留空隙") {
            editor.asegurarSeleccionContextual(clip.id)
            editor.removeSelectedClip()
        }
        .accessibilityIdentifier("novacut-clip-menu-remove-with-gap")
        Button("删除片段并拼合", role: .destructive) {
            editor.asegurarSeleccionContextual(clip.id)
            editor.borrarConArrastre()
        }
        .accessibilityIdentifier("novacut-clip-menu-ripple-delete")
    }
}

private struct WaveformView: View {
    let samples: [Float]

    var body: some View {
        GeometryReader { geometry in
            Path { path in
                guard !samples.isEmpty else { return }
                let center = geometry.size.height / 2
                let step = geometry.size.width / CGFloat(max(1, samples.count - 1))
                for (index, sample) in samples.enumerated() {
                    let x = CGFloat(index) * step
                    let height = max(1, CGFloat(sample) * center * 0.9)
                    path.move(to: CGPoint(x: x, y: center - height))
                    path.addLine(to: CGPoint(x: x, y: center + height))
                }
            }
            .stroke(.white.opacity(0.72), lineWidth: 1)
        }
    }
}

private struct GainCurveView: View {
    let clip: Clip

    var body: some View {
        GeometryReader { geometry in
            Path { path in
                let center = geometry.size.height / 2
                let halfHeight = geometry.size.height * 0.32
                func y(_ gain: Double) -> CGFloat {
                    let fraction = gain >= 0 ? min(1, gain / 12) : max(-1, gain / 60)
                    return center - CGFloat(fraction) * halfHeight
                }
                let keyframes = (clip.keyframes ?? []).sorted { $0.frame < $1.frame }
                path.move(to: CGPoint(x: 0, y: y(clip.ganancia)))
                for keyframe in keyframes {
                    let progress = min(max(0, CGFloat(keyframe.frame) / CGFloat(max(1, clip.duracion))), 1)
                    path.addLine(to: CGPoint(x: progress * geometry.size.width, y: y(keyframe.ganancia)))
                }
                path.addLine(to: CGPoint(x: geometry.size.width, y: y(keyframes.last?.ganancia ?? clip.ganancia)))
            }
            .stroke(.yellow.opacity(0.9), lineWidth: 1.6)
        }
    }
}

@MainActor
private struct TimelineMediaDrop: DropDelegate {
    static let acceptedTypes: [UTType] = [.plainText]

    let editor: EditorState
    let pointsPerFrame: CGFloat
    let canvasWidth: CGFloat
    var trackID: UUID? = nil

    private static let mediaPrefix = "editorcito.media."

    func validateDrop(info: DropInfo) -> Bool {
        !info.hasItemsConforming(to: [.fileURL]) && info.hasItemsConforming(to: Self.acceptedTypes)
    }

    func dropEntered(info: DropInfo) {
        updateDropFrame(info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        updateDropFrame(info)
        return DropProposal(operation: .copy)
    }

    func dropExited(info: DropInfo) {
        editor.frameDeSuelta = nil
    }

    func performDrop(info: DropInfo) -> Bool {
        editor.frameDeSuelta = nil
        guard let provider = info.itemProviders(for: Self.acceptedTypes).first else { return false }
        let frame = dropFrame(info)
        let overwrite = NSEvent.modifierFlags.contains(.option)
        let prefix = Self.mediaPrefix
        provider.loadObject(ofClass: NSString.self) { [editor, trackID] object, _ in
            guard let value = object as? String, value.hasPrefix(prefix),
                  let id = UUID(uuidString: String(value.dropFirst(prefix.count))) else { return }
            Task { @MainActor in
                editor.soltarEnTimeline(
                    mediaID: id,
                    enFrame: frame,
                    superponer: overwrite,
                    enPista: trackID
                )
            }
        }
        return true
    }

    private func updateDropFrame(_ info: DropInfo) {
        let frame = dropFrame(info)
        if editor.frameDeSuelta != frame {
            editor.frameDeSuelta = frame
        }
    }

    private func dropFrame(_ info: DropInfo) -> Int64 {
        Int64((min(max(info.location.x, 0), canvasWidth) / pointsPerFrame).rounded())
    }
}
