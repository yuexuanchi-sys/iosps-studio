// Derived from NovaCut src/ui/App.swift at 722178133bc8d82592ddc093382511e3e8e591b2.
// Copyright (c) 2026 Jesus Monje Gonzalez. Distributed under the MIT license.
import AppKit
import AVFoundation
import AVKit
import BirthdayCore
import Combine
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
import MediaIO
import SwiftUI
import TemplateKit
import UniformTypeIdentifiers

struct PlayerView: NSViewRepresentable {
    let player: AVPlayer
    var conControles: Bool = false

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.player = player
        view.controlsStyle = conControles ? .floating : .none
        view.videoGravity = .resizeAspect
        return view
    }

    func updateNSView(_ view: AVPlayerView, context: Context) {
        view.player = player
        view.controlsStyle = conControles ? .floating : .none
    }
}
public struct NovaCutWorkspaceView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var editor: EditorState

    private let filters: [FilterChoice]
    private let appearance: Appearance
    private let externalInterfaceScale: Binding<Double>?
    private let onOpenAssetLibrary: (() -> Void)?
    private let onSaveAsTemplate: (() -> Void)?

    /// Workbench colors supplied by the host, separate from media and timeline clip colors.
    public struct Appearance: Sendable {
        let surface: Color
        let panel: Color
        let canvas: Color
        let accent: Color
        let action: Color
        let reducedMotion: Bool

        public init(surface: Color, panel: Color, canvas: Color, accent: Color, action: Color, reducedMotion: Bool = false) {
            self.surface = surface
            self.panel = panel
            self.canvas = canvas
            self.accent = accent
            self.action = action
            self.reducedMotion = reducedMotion
        }

        public static var system: Self {
            Self(
                surface: Color(nsColor: .windowBackgroundColor),
                panel: Color(nsColor: .controlBackgroundColor),
                canvas: .black,
                accent: .accentColor,
                action: .accentColor,
                reducedMotion: false
            )
        }
    }

    public struct FilterChoice: Identifiable, Sendable {
        public let id: String
        public let name: String
        public let reference: String

        public init(id: String, name: String, reference: String? = nil) {
            self.id = id
            self.name = name
            self.reference = reference ?? (id + ".cube")
        }
    }

    public init(
        editor: EditorState,
        filters: [FilterChoice],
        appearance: Appearance = .system,
        interfaceScale: Binding<Double>? = nil,
        onOpenAssetLibrary: (() -> Void)? = nil,
        onSaveAsTemplate: (() -> Void)? = nil
    ) {
        self.editor = editor
        self.filters = filters
        self.appearance = appearance
        self.externalInterfaceScale = interfaceScale
        self.onOpenAssetLibrary = onOpenAssetLibrary
        self.onSaveAsTemplate = onSaveAsTemplate
    }

    private enum Workbench: String, Identifiable {
        case transition, speed, audio, export
        var id: String { rawValue }
    }

    @State private var workbench: Workbench?
    @State private var keepsGaps = false
    @State private var transitionKind = TipoDeTransicion.disolucion
    @State private var transitionSeconds = 0.5
    @State private var commandQuery = ""
    @State private var exportPreset = PresetExportacion.mp4
    @State private var shareRequest = 0

    @AppStorage("iosps.ui.interfaceScale") private var fallbackInterfaceScale = 1.0
    @State private var historiaExpandida = false
    @State private var borradorLote = AjustesLote.vacio

    private var escalaDeInterfaz: Double {
        let raw = externalInterfaceScale?.wrappedValue ?? fallbackInterfaceScale
        return min(1.5, max(0.85, raw.isFinite ? raw : 1.0))
    }

    private var escalaBinding: Binding<Double> {
        Binding(
            get: { escalaDeInterfaz },
            set: { value in
                let clamped = min(1.5, max(0.85, (value * 100.0).rounded() / 100.0))
                if let externalInterfaceScale {
                    externalInterfaceScale.wrappedValue = clamped
                } else {
                    fallbackInterfaceScale = clamped
                    UserDefaults.standard.set(clamped, forKey: "iosps.video.interfaceScale")
                }
            }
        )
    }

    private var resolvedDynamicTypeSize: DynamicTypeSize {
        switch escalaDeInterfaz {
        case ..<0.92: return .small
        case ..<1.08: return .medium
        case ..<1.20: return .large
        case ..<1.32: return .xLarge
        case ..<1.45: return .xxLarge
        default: return .xxxLarge
        }
    }

    public var body: some View {
        contenido
            .environment(\.dynamicTypeSize, resolvedDynamicTypeSize)
            .frame(
                minWidth: Self.anchoMinimoDelLienzo,
                minHeight: Self.altoMinimoDelLienzo
            )
            .background(appearance.surface)
            .tint(appearance.action)
        .onDeleteCommand { deleteSelection() }
        .dropDestination(for: URL.self) { urls, _ in
            editor.importURLs(urls)
            return true
        }
        .onChange(of: editor.selectedClipIDs) { _, _ in prepararBorradorLote() }
        .onAppear {
            prepararBorradorLote()
            editor.activateKeyboard()
        }
        .onDisappear { editor.pause() }
        .task { await editor.restoreDraft() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("novacut-workspace")
        .sheet(item: Binding(
            get: { editor.clipConCurvasAbiertas.map { CurvasSheet(id: $0) } },
            set: { if $0 == nil { editor.cerrarEditorDeCurvas() } }
        )) { sheet in
            CurvasEditorView(editor: editor, clipID: sheet.id)
        }
        .sheet(isPresented: $editor.mostrarSubtitulos) { PanelDeSubtitulos(editor: editor) }
        .sheet(isPresented: $editor.mostrarCentroDeComandos) { commandPanel }
        .sheet(item: $workbench) { panel in
            switch panel {
            case .transition: transitionPanel
            case .speed: speedPanel
            case .audio: audioPanel
            case .export: exportPanel
            }
        }
    }

    private func prepararBorradorLote() {
        let clips = editor.seleccionados().compactMap { editor.montaje.clip($0) }
        guard !clips.isEmpty else {
            borradorLote = .vacio
            return
        }
        borradorLote = .vacio
    }

    private static let anchoMinimoDelLienzo: Double = 700
    private static let altoMinimoDelLienzo: Double = 470

    private var contenido: some View {
        VStack(spacing: 0) {
            topBar
            Divider().frame(height: 1)
            VSplitView {
                HSplitView {
                    mediaPanel
                        .tint(appearance.accent)
                        .frame(minWidth: 145, idealWidth: 190, maxWidth: 460, maxHeight: .infinity, alignment: .top)
                    monitor
                        .frame(minWidth: 230, maxHeight: .infinity, alignment: .top)
                    inspector
                        .tint(appearance.accent)
                        .frame(minWidth: 175, idealWidth: 230, maxWidth: 460, maxHeight: .infinity, alignment: .top)
                }
                .frame(minHeight: 200, maxHeight: .infinity)

                timeline.frame(minHeight: 190, idealHeight: 260, maxHeight: .infinity)
            }
            .frame(maxHeight: .infinity)
            statusBar
        }
        .frame(maxHeight: .infinity)
    }

    private var controlesDeTamano: some View {
        Menu {
            Picker("全局界面缩放", selection: escalaBinding) {
                ForEach([0.85, 0.90, 1.0, 1.15, 1.25, 1.35, 1.50], id: \.self) { valor in
                    Text(valor == 1.0 ? "100%（默认）" : String(format: "%.0f %%", valor * 100))
                        .tag(valor)
                }
            }
            .pickerStyle(.inline)
            .accessibilityIdentifier("novacut-interface-size-picker")
            Divider()
            Button("放大界面") { ajustarEscala(0.1) }
                .accessibilityIdentifier("novacut-interface-enlarge")
            Button("缩小界面") { ajustarEscala(-0.1) }
                .accessibilityIdentifier("novacut-interface-reduce")
            Button("恢复 100%") { escalaBinding.wrappedValue = 1.0 }
                .accessibilityIdentifier("novacut-interface-reset")
        } label: {
            Label(String(format: "全局界面 %.0f %%", escalaDeInterfaz * 100), systemImage: "textformat.size")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help("与「设置」中的全局界面缩放同步（不影响监视器与时间轴缩放）")
        .accessibilityLabel("全局界面缩放")
        .accessibilityIdentifier("novacut-interface-size")
    }

    private func ajustarEscala(_ delta: Double) {
        escalaBinding.wrappedValue = min(max(escalaDeInterfaz + delta, 0.85), 1.5)
    }

    private var effectiveReduceMotion: Bool {
        reduceMotion || appearance.reducedMotion
    }

    private var topBar: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                barraSuperior.padding(.horizontal, 8).frame(height: max(40, (40 * escalaDeInterfaz).rounded()))
            }
            Divider()
            exportButton
                .padding(.horizontal, 10)
        }
        .frame(height: max(40, (40 * escalaDeInterfaz).rounded()))
        .background(appearance.panel)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.75)
        }
    }

    private var barraSuperior: some View {
        HStack(spacing: 4) {
            action("导入", icon: "plus", id: "import", help: "导入视频、照片或音频", editor.importMedia)
                .disabled(editor.isImporting || editor.isOpening)
            action("分割", icon: "scissors", id: "split", help: "在播放位置分割片段", editor.splitAtPlayhead)
                .disabled(editor.duracionEnFrames == 0)
            action("删除", icon: "trash", id: "delete", help: "删除选中的片段", deleteSelection)
                .disabled(editor.selectedClipID == nil)
            action("倍速", icon: "speedometer", id: "speed", active: workbench == .speed, help: "调整选中片段的播放速度或插入定格画面") {
                workbench = .speed
            }
            .disabled(!canAdjustSelectedSpeed)
            action("转场", icon: "square.on.square", id: "transitions", active: workbench == .transition, help: "给拼接处添加转场") {
                workbench = .transition
            }
            .disabled(editor.duracionEnFrames == 0)
            action("配乐", icon: "music.note", id: "audio", active: workbench == .audio, help: "添加配乐、调节音量或录制旁白") {
                workbench = .audio
            }
            action("字幕", icon: "captions.bubble", id: "subtitles", active: editor.mostrarSubtitulos, help: "添加、编辑或导入字幕") {
                editor.mostrarSubtitulos = true
            }
            if let onOpenAssetLibrary {
                action("素材库", icon: "square.grid.2x2", id: "asset-library", help: "浏览和应用 LUT、剪辑特效预设与剪辑模板", onOpenAssetLibrary)
            }
            if let onSaveAsTemplate {
                action("存为模板", icon: "square.and.arrow.down.on.square", id: "save-template", help: "将当前剪辑节奏、画幅与调色保存为可复用模板（自动使用素材占位）", onSaveAsTemplate)
            }
            action("撤销", icon: "arrow.uturn.backward", id: "undo", help: "撤销上一步", editor.undo)
                .disabled(!editor.canUndo)
            action("重做", icon: "arrow.uturn.forward", id: "redo", help: "重做刚撤销的操作", editor.redo)
                .disabled(!editor.canRedo)
            Menu("更多") {
                Button("打开工程…", action: editor.openProject).accessibilityIdentifier("novacut-open")
                Button("保存工程…", action: editor.saveProject).accessibilityIdentifier("novacut-save")
                Button("保存工程副本…", action: editor.guardarVersion).accessibilityIdentifier("novacut-save-version")
                Button("从文件夹重连素材…", action: editor.revincularDesdeCarpeta)
                    .disabled(!editor.hayMediosOffline)
                    .accessibilityIdentifier("novacut-relink")
                Divider()
                Toggle("删除时保留空隙", isOn: $keepsGaps).accessibilityIdentifier("novacut-keep-gap")
                Button("搜索命令…") { editor.mostrarCentroDeComandos = true }
                    .accessibilityIdentifier("novacut-commands")
                Button("快速体验示例", action: editor.addPracticeExample)
                    .disabled(editor.duracionEnFrames > 0)
                    .accessibilityIdentifier("novacut-example")
                Menu("专业工具") {
                    Button("生成预览代理", action: editor.generarProxies).disabled(editor.media.isEmpty)
                        .accessibilityIdentifier("novacut-generate-proxies")
                    Toggle("使用预览代理", isOn: Binding(
                        get: { editor.proxiesActivos }, set: editor.fijarProxies
                    ))
                    .accessibilityIdentifier("novacut-use-proxies")
                    Button("清理代理缓存", action: editor.limpiarProxies)
                        .accessibilityIdentifier("novacut-clear-proxies")
                    if editor.generandoProxies {
                        Button("取消生成代理", action: editor.cancelarGeneracionDeProxies)
                            .accessibilityIdentifier("novacut-cancel-proxies")
                    }
                    Divider()
                    Button("导入 EDL…", action: editor.importarEDL).accessibilityIdentifier("novacut-import-edl")
                    Button("导出 EDL…", action: editor.exportarEDL).accessibilityIdentifier("novacut-export-edl")
                    Button("导出 FCPXML…", action: editor.exportarFCPXML).accessibilityIdentifier("novacut-export-xml")
                    Button("导入其他剪辑工程…", action: editor.importarOtroProyecto)
                        .accessibilityIdentifier("novacut-import-project")
                    Button("删去音频中的静音段", action: editor.quitarSilencios)
                        .accessibilityIdentifier("novacut-remove-silence")
                    controlesDeTamano
                }
                .accessibilityIdentifier("novacut-advanced")
            }
            .tint(appearance.accent)
            .accessibilityIdentifier("novacut-more")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .fixedSize()
    }

    private func deleteSelection() {
        if keepsGaps { editor.removeSelectedClip() } else { editor.borrarConArrastre() }
    }

    private func action(_ label: String, icon: String, id: String, active: Bool = false, help: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Label(label, systemImage: icon).labelStyle(.titleAndIcon) }
            .tint(active ? appearance.action : nil)
            .help(help)
            .accessibilityIdentifier("novacut-" + id)
    }

    private var exportButton: some View {
        Button("导出", systemImage: "arrow.up.right.square") { workbench = .export }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(editor.duracionEnFrames == 0 || editor.isExporting)
            .accessibilityIdentifier("novacut-export")
    }

    private var transitionPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("添加转场").font(.headline)
            Picker("过渡效果", selection: $transitionKind) {
                ForEach(TipoDeTransicion.allCases, id: \.self) { Text($0.nombre).tag($0) }
            }
            .accessibilityIdentifier("novacut-transition-type")
            HStack {
                Text("时长")
                Slider(value: $transitionSeconds, in: 0.1...3, step: 0.1)
                    .accessibilityLabel("转场时长")
                    .accessibilityIdentifier("novacut-transition-duration")
                Text("\(transitionSeconds, format: .number.precision(.fractionLength(1))) 秒")
                    .monospacedDigit()
            }
            HStack {
                Button("关闭") { workbench = nil }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("novacut-transition-close")
                Spacer()
                Button("应用到所有拼接处") {
                    editor.applyTransitionToAll(transitionKind, seconds: transitionSeconds)
                    workbench = nil
                }
                .accessibilityIdentifier("novacut-transition-all")
                Button("应用到选中片段") {
                    if let clip = editor.selectedClip {
                        editor.fijarTransicion(clip.id, tipo: transitionKind,
                                              duracion: editor.timebase.frames(segundos: transitionSeconds))
                    }
                    workbench = nil
                }
                .buttonStyle(.borderedProminent)
                .disabled(editor.selectedClip == nil)
                .accessibilityIdentifier("novacut-transition-apply")
            }
        }
        .padding(22)
        .frame(width: 455)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("novacut-transition-panel")
    }

    private var canAdjustSelectedSpeed: Bool {
        guard let clip = editor.selectedClip, !clip.esTitulo, !clip.esAjuste,
              clip.velocidad > 0, let trackID = editor.montaje.pistaDe(clip: clip.id) else { return false }
        return editor.montaje.pista(trackID)?.bloqueada == false
    }

    private var speedPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("倍速与定格").font(.headline)
            if let clip = editor.selectedClip, canAdjustSelectedSpeed {
                Text(editor.mediaItem(for: clip)?.name ?? clip.nombre)
                    .lineLimit(2)
                    .foregroundStyle(.secondary)
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        speedControls(clip)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 280)
                Text(editor.status).font(.callout).foregroundStyle(.secondary)
                    .accessibilityIdentifier("novacut-speed-status")
            } else {
                Text("选中可变速的片段再调整倍速。").foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("完成") { workbench = nil }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("novacut-speed-close")
            }
        }
        .padding(22)
        .frame(width: 455)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("novacut-speed-panel")
    }

    @ViewBuilder
    private func speedControls(_ clip: Clip) -> some View {
        let base = editor.timebase
        Menu("常用倍速") {
            ForEach([0.25, 0.5, 1, 1.5, 2, 4], id: \.self) { rate in
                Button("\(rate, format: .number) 倍") { editor.fijarVelocidad(clip.id, rate) }
                    .accessibilityIdentifier("novacut-speed-\(rate)")
            }
        }
        .accessibilityIdentifier("novacut-speed-menu")
        Button("插入定格画面", action: editor.freezeAtPlayhead)
            .accessibilityIdentifier("novacut-freeze")
        deslizador("倍速", clip.velocidad * 100, 25...400, "%") { valor in
            editor.fijarVelocidad(clip.id, valor / 100)
        }
        if let rampas = clip.rampasDeVelocidad, !rampas.isEmpty {
            ForEach(rampas, id: \.frame) { rampa in
                HStack {
                    Text("\(base.timecode(clip.inicio + rampa.frame))").font(.system(size: 9, design: .monospaced)).foregroundStyle(.secondary)
                    Text(String(format: "%.0f %%", rampa.velocidad * 100)).font(.system(size: 9))
                    Spacer()
                    Button(role: .destructive) {
                        editor.quitarRampaDeVelocidad(clip.id, en: rampa.frame)
                    } label: { Image(systemName: "xmark.circle").font(.system(size: 9)) }
                    .buttonStyle(.plain)
                    .help("移除这个变速关键帧")
                        .accessibilityLabel("移除这个变速关键帧")
                        .accessibilityIdentifier("novacut-speed-ramp-remove-\(rampa.frame)")
                }
            }
            Button("移除全部变速关键帧") { editor.quitarRampasDeVelocidad(clip.id) }
                .controlSize(.small)
                .accessibilityIdentifier("novacut-speed-ramps-clear")
        }
        HStack {
            Button("从播放位置改变倍速") {
                editor.anadirRampaDeVelocidad(clip.id, en: editor.cabezal, velocidad: 0.5)
            }
            .help("在播放位置添加半速关键帧")
                .accessibilityIdentifier("novacut-speed-ramp-add")
            Button("从播放位置定格") {
                editor.anadirRampaDeVelocidad(clip.id, en: editor.cabezal, velocidad: 0)
            }
            .help("选中的画面从播放位置起静止")
                .accessibilityIdentifier("novacut-speed-ramp-freeze")
        }
        .controlSize(.small)
    }

    private var audioPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("配乐与旁白").font(.headline)
            Menu("添加内置配乐") {
                ForEach(["music-box", "warm-piano", "sunny-acoustic", "starry-nocturne"], id: \.self) { id in
                    Button(BuiltInMemoryTemplateCatalog.musicDisplayTitle(for: id)) { editor.addMusic(id) }
                        .accessibilityIdentifier("novacut-music-" + id)
                }
            }
            .disabled(editor.duracionEnFrames == 0)
            .accessibilityIdentifier("novacut-add-music")
            Button("添加本地配乐…", action: editor.addLocalMusic)
                .disabled(editor.duracionEnFrames == 0)
                .accessibilityIdentifier("novacut-local-music")
            Divider()
            if let source = editor.originalSoundTrack {
                audioTrack(source, label: "视频原声音量", id: "original")
            }
            if let music = editor.musicTrack {
                audioTrack(music, label: "背景音乐音量", id: "music")
                Toggle("人声清晰（说话时压低配乐）", isOn: Binding(
                    get: { music.duckingActivo }, set: editor.setVoiceClarity
                ))
                .accessibilityIdentifier("novacut-ducking")
            }
            Text(editor.status).font(.callout).foregroundStyle(.secondary)
                .accessibilityIdentifier("novacut-audio-status")
            HStack {
                Button(editor.isRecording ? "结束录音" : "录制旁白", action: editor.toggleVoiceRecording)
                    .disabled(editor.isRequestingMicrophone || editor.duracionEnFrames == 0)
                    .accessibilityIdentifier("novacut-record")
                Spacer()
                Button("完成") { workbench = nil }
                    .disabled(editor.isRecording)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("novacut-audio-close")
            }
        }
        .padding(22)
        .frame(width: 420)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("novacut-audio-panel")
    }

    private func audioTrack(_ track: Pista, label: String, id: String) -> some View {
        HStack(spacing: 12) {
            Slider(value: Binding(get: { track.volumenDB }, set: { editor.fijarVolumenPista(track.id, $0) }),
                   in: -48...12) { Text(label) }
                .accessibilityIdentifier("novacut-volume-" + id)
            Toggle("静音", isOn: Binding(get: { track.silenciada }, set: { _ in editor.alternarPista(track.id, .silencio) }))
                .accessibilityIdentifier("novacut-mute-" + id)
        }
    }

    private var exportPanel: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("导出剪辑").font(.headline)
            Picker("用途", selection: $exportPreset) {
                ForEach(PresetExportacion.allCases) { Text($0.nombre).tag($0) }
            }
            .accessibilityIdentifier("novacut-export-preset")
            HStack {
                Button("取消") { workbench = nil }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("novacut-export-cancel")
                Spacer()
                Button("选择保存位置…") {
                    let chosen = exportPreset
                    workbench = nil
                    Task { @MainActor in
                        await Task.yield()
                        editor.exportMovie(preset: chosen)
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("novacut-export-choose")
            }
        }
        .padding(22)
        .frame(width: 400)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("novacut-export-panel")
    }

    private var commandPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("搜索命令", text: $commandQuery)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("novacut-command-query")
            List {
                command("导入视频、照片或音频", id: "import", editor.importMedia)
                command("打开剪辑工程", id: "open", editor.openProject)
                command("保存剪辑工程", id: "save", editor.saveProject)
                command("在播放位置分割片段", id: "split", editor.splitAtPlayhead)
                command("删除选中片段并拼合", id: "ripple-delete", editor.borrarConArrastre)
                command("插入定格画面", id: "freeze", editor.freezeAtPlayhead)
                command("调整到完整时间轴", id: "fit", editor.ajustarMontajeALaVentana)
                command("在当前时间添加字幕", id: "subtitle", editor.agregarSubtitulo)
                command("插入片头文字", id: "title", editor.anadirTitulo)
                command("从文件夹重连素材", id: "relink", editor.revincularDesdeCarpeta)
            }
            .frame(height: 275)
            Button("关闭") { editor.mostrarCentroDeComandos = false }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("novacut-command-close")
        }
        .padding(18)
        .frame(width: 390)
    }

    @ViewBuilder
    private func command(_ label: String, id: String, _ run: @escaping () -> Void) -> some View {
        if commandQuery.isEmpty || label.localizedStandardContains(commandQuery) {
            Button(label) {
                editor.mostrarCentroDeComandos = false
                Task { @MainActor in
                    await Task.yield()
                    run()
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("novacut-command-" + id)
        }
    }

    private var mediaPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            panelTitle("素材箱", count: editor.media.count)
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索素材", text: $editor.mediaSearch)
                    .textFieldStyle(.plain)
                    .accessibilityIdentifier("novacut-media-search")
                Button { editor.anadirBin() } label: { Image(systemName: "folder.badge.plus") }
                    .buttonStyle(.plain)
                    .help("新建素材文件夹")
                    .accessibilityLabel("新建素材文件夹")
                    .accessibilityIdentifier("novacut-media-new-folder")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(appearance.panel)
            HStack(spacing: 5) {
                Menu("筛选") {
                    Picker("素材类型", selection: $editor.filtroDeMedio) {
                        ForEach(FiltroDeMedio.allCases) { filtro in
                            Text(filtro.nombre).tag(filtro)
                        }
                    }
                    .accessibilityIdentifier("novacut-media-type-filter")
                    Picker("预览代理", selection: $editor.filtroDeProxy) {
                        ForEach(FiltroDeProxy.allCases) { filtro in
                            Text(filtro.nombre).tag(filtro)
                        }
                    }
                    .accessibilityIdentifier("novacut-media-proxy-filter")
                    Toggle("仅缺失素材", isOn: $editor.soloMediosOffline)
                        .accessibilityIdentifier("novacut-media-only-missing")
                }
                .accessibilityIdentifier("novacut-media-filters")
                Spacer(minLength: 0)
                Picker("排序", selection: $editor.ordenarMedios) {
                    ForEach(OrdenDeMedios.allCases) { orden in
                        Text(orden.nombre).tag(orden)
                    }
                }
                .labelsHidden()
                .help("排序素材")
                .accessibilityLabel("排序素材")
                .accessibilityIdentifier("novacut-media-sort")
                Button {
                    editor.ordenDeMediosDescendente.toggle()
                } label: {
                    Image(systemName: editor.ordenDeMediosDescendente ? "arrow.down" : "arrow.up")
                }
                .buttonStyle(.borderless)
                .help(editor.ordenDeMediosDescendente ? "改为升序" : "改为降序")
                .accessibilityLabel(editor.ordenDeMediosDescendente ? "改为升序" : "改为降序")
                .accessibilityIdentifier("novacut-media-sort-direction")
            }
            .controlSize(.small)
            .padding(.horizontal, 8)
            .padding(.bottom, 5)
            Picker("素材文件夹", selection: $editor.selectedBin) {
                ForEach(editor.nombresDeBins, id: \.self) { nombre in
                    Text(editor.displayBinName(nombre)).tag(nombre)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("novacut-media-folder")
            .padding(.horizontal, 10)
            .padding(.bottom, 4)
            HStack {
                Button("创建多机位组", systemImage: "square.grid.2x2") {
                    editor.crearGrupoMulticamConMediosVisibles()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(editor.selectedMediaIDs.count < 2)
                .accessibilityIdentifier("novacut-media-create-multicam")
                Menu {
                    Button("普通文件夹") { editor.anadirBin() }
                        .accessibilityIdentifier("novacut-media-folder-standard")
                    Divider()
                    Button("智能筛选 · 可变帧率") { editor.anadirBinInteligente(filtro: "VFR") }
                        .accessibilityIdentifier("novacut-media-folder-vfr")
                    Button("智能筛选 · 音频") { editor.anadirBinInteligente(filtro: "Audio") }
                        .accessibilityIdentifier("novacut-media-folder-audio")
                    Button("智能筛选 · 超高清视频") { editor.anadirBinInteligente(filtro: "4k") }
                        .accessibilityIdentifier("novacut-media-folder-4k")
                } label: {
                    Image(systemName: "plus.circle")
                }
                .menuStyle(.borderlessButton)
                .help("新建素材文件夹或智能筛选")
                .accessibilityLabel("新建素材文件夹或智能筛选")
                .accessibilityIdentifier("novacut-media-new-smart-folder")
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 5)
            if !(editor.montaje.gruposMulticam?.isEmpty ?? true) {
                Menu {
                    ForEach(editor.montaje.gruposMulticam ?? []) { grupo in
                        Button("\(grupo.nombre) · \(grupo.mediaIDs.count) 个机位") {
                            editor.insertarClipMulticam(grupoID: grupo.id)
                        }
                        .accessibilityIdentifier("novacut-media-insert-multicam-\(grupo.id.uuidString)")
                    }
                } label: {
                    Label("插入多机位", systemImage: "square.grid.2x2.fill")
                }
                .menuStyle(.borderlessButton)
                .controlSize(.small)
                .fixedSize()
                .help("在播放位置插入多机位片段")
                .accessibilityIdentifier("novacut-media-insert-multicam")
                .padding(.horizontal, 10)
                .padding(.bottom, 5)
            }
            List(editor.mediosVisibles, selection: $editor.selectedMediaIDs) { item in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        if let miniatura = editor.miniatura(for: item) {
                            Image(decorative: miniatura, scale: 1)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 52, height: 30)
                                .clipped()
                                .cornerRadius(3)
                        } else {
                            Image(systemName: item.size == .zero ? "waveform" : "film.fill")
                                .foregroundStyle(.cyan)
                                .frame(width: 52, height: 30)
                        }
                        Text(item.name)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(item.name)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(item.dimensionsAndDuration) · 已用 \(editor.usosDelMedio(item.id)) 次")
                        if !item.formatDetails.isEmpty {
                            Text(item.formatDetails)
                        }
                    }
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
                .tag(item.id)
                .accessibilityIdentifier("novacut-media-\(item.id.uuidString)")
                .onTapGesture(count: 2) { editor.addToTimeline(item) }
                .draggable("editorcito.media.\(item.id.uuidString)")
                .help("拖到时间轴或双击添加")
                .contextMenu {
                    Menu("移到素材文件夹") {
                        ForEach(editor.nombresDeBins.dropFirst(), id: \.self) { nombre in
                            Button(editor.displayBinName(nombre)) { editor.moverMedio(item.id, aBin: nombre) }
                                .accessibilityIdentifier("novacut-media-move-to-folder-\(nombre)")
                        }
                    }
                    .accessibilityIdentifier("novacut-media-move-to-folder")
                    Button("从文件夹移出") { editor.moverMedio(item.id, aBin: "全部") }
                        .accessibilityIdentifier("novacut-media-remove-from-folder")
                    Divider()
                    Button("选择全部引用") { editor.seleccionarUsosDelMedio(item.id) }
                        .accessibilityIdentifier("novacut-media-select-usages")
                    Button("上一处引用") { editor.moverAlUso(item.id, haciaDelante: false) }
                        .accessibilityIdentifier("novacut-media-previous-usage")
                    Button("下一处引用") { editor.moverAlUso(item.id, haciaDelante: true) }
                        .accessibilityIdentifier("novacut-media-next-usage")
                    Button("在素材预览中打开") { editor.cargarMedioEnOrigen(item.id) }
                        .accessibilityIdentifier("novacut-media-open-preview")
                }
            }
            .listStyle(.sidebar)
            .onChange(of: editor.selectedMediaIDs) { _, ids in
                editor.timelineHasFocus = false
                guard editor.selectedMediaID.map(ids.contains) != true,
                      let item = editor.mediosVisibles.first(where: { ids.contains($0.id) }) else { return }
                editor.selectedMediaID = item.id
            }
            .onChange(of: editor.selectedMediaID, initial: true) { _, id in
                editor.cargarMedioEnOrigen(id)
            }
            if editor.media.isEmpty {
                ContentUnavailableView("还没有素材", systemImage: "film.stack", description: Text("拖入本地视频、照片或音频，也可点按「导入」选择文件。"))
            } else if editor.mediosVisibles.isEmpty {
                ContentUnavailableView("没有匹配的素材", systemImage: "magnifyingglass", description: Text("试试其他名称或素材文件夹。"))
            }
            if !editor.media.isEmpty {
                Button("添加到时间轴", systemImage: "plus.rectangle.on.rectangle", action: editor.addSelectedMedia)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(editor.selectedMedia == nil)
                    .accessibilityIdentifier("novacut-media-add-to-timeline")
                    .padding(8)
            }
        }
    }

    private var monitor: some View {
        VStack(spacing: 0) {
            Picker("预览内容", selection: $editor.monitorActual) {
                ForEach(ModoDeMonitor.allCases) { mode in Text(mode.nombre).tag(mode) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityIdentifier("novacut-monitor-mode")
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(appearance.surface)

            if editor.monitorActual == .programa {
                programaMonitor
            } else {
                origenMonitor
            }
        }
    }

    private var programaMonitor: some View {
        VStack(spacing: 0) {
            ZStack {
                appearance.canvas
                PlayerView(player: editor.player)
                    .scaleEffect(editor.zoomDeMonitor)
                    .animation(effectiveReduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85), value: editor.zoomDeMonitor)
                if editor.duracionEnFrames == 0 {
                    monitorMessage(
                        icon: "play.rectangle",
                        title: editor.media.isEmpty ? "把视频或照片拖到这里" : "把素材放到时间轴开始剪辑",
                        detail: editor.media.isEmpty ? "也可点按「导入」选择文件" : "从素材箱拖到时间轴"
                    )
                }
            }
            .clipped()
            .accessibilityIdentifier("novacut-program-monitor")

            switch editor.instrumentoDeMonitor {
            case .formaDeOnda:
                VistaDeFormaDeOnda(distribucion: editor.formaDeOnda)
            case .vectorscopio:
                VistaDeVectorscopio(densidad: editor.vectorscopio)
            case .paradeRGB:
                VistaDeParadeRGB(distribucion: editor.paradeRGB)
            case .histograma:
                VistaDeHistograma(distribucion: editor.histograma)
            case .ninguno:
                EmptyView()
            }

            if let current = editor.visorMulticam() { multicamStrip(current) }
            HStack(spacing: 6) {
                Text(editor.timecodeDelCabezal)
                    .monospacedDigit()
                    .accessibilityIdentifier("novacut-program-time")
                Slider(
                    value: Binding(get: { editor.playhead }, set: { editor.seek(to: $0) }),
                    in: 0...max(0.01, editor.timelineDuration)
                ) { dragging in
                    editor.scrubbing = dragging
                    if dragging { editor.reproducir(a: 0) }
                }
                .accessibilityLabel("播放位置")
                .accessibilityIdentifier("novacut-program-scrubber")
                Text(editor.timebase.timecode(editor.duracionEnFrames)).monospacedDigit()
                    .accessibilityIdentifier("novacut-program-duration")
            }
            .font(.system(size: 10, design: .monospaced))
            .padding(.horizontal, 8)
            .padding(.top, 5)

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button { editor.stepFrame(-1) } label: { Image(systemName: "backward.frame.fill") }
                    .help("后退一帧")
                    .accessibilityLabel("后退一帧")
                    .accessibilityIdentifier("novacut-program-step-back")
                Button { editor.togglePlayback() } label: {
                    Image(systemName: editor.isPlaying ? "pause.fill" : "play.fill").frame(width: 24)
                }
                .help(editor.isPlaying ? "暂停（空格）" : "播放（空格）")
                .accessibilityLabel(editor.isPlaying ? "暂停预览" : "播放预览")
                .accessibilityIdentifier("novacut-play")
                Button { editor.stepFrame(1) } label: { Image(systemName: "forward.frame.fill") }
                    .help("前进一帧")
                    .accessibilityLabel("前进一帧")
                    .accessibilityIdentifier("novacut-program-step-forward")
                Spacer(minLength: 0)
                Menu {
                    Picker("预览缩放", selection: $editor.zoomDeMonitor) {
                        ForEach([1.0, 1.25, 1.5, 1.75, 2.0], id: \.self) { zoom in
                            Text(zoom == 1.0 ? "适合窗口" : String(format: "%.0f%%", zoom * 100))
                                .tag(zoom)
                        }
                    }
                    .accessibilityIdentifier("novacut-program-zoom-choice")
                    Divider()
                    Picker("画面示波器", selection: Binding(
                        get: { editor.instrumentoDeMonitor },
                        set: {
                            editor.instrumentoDeMonitor = $0
                            editor.refrescarFormaDeOnda()
                        }
                    )) {
                        ForEach(InstrumentoDeMonitor.allCases) { Text($0.nombre).tag($0) }
                    }
                    .accessibilityIdentifier("novacut-program-scope")
                    Button("全屏") { NSApp.keyWindow?.toggleFullScreen(nil) }
                        .accessibilityIdentifier("novacut-program-fullscreen")
                } label: {
                    Image(systemName: "ellipsis.circle").font(.system(size: 13))
                }
                .menuStyle(.borderlessButton)
                .help("预览选项")
                .accessibilityLabel("预览选项")
                .accessibilityIdentifier("novacut-program-options")
            }
            .controlSize(.small)
            .buttonStyle(.plain)
            .padding(.horizontal, 8)
            .frame(height: 27)
        }
    }

    private func monitorMessage(icon: String, title: String, detail: String? = nil) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.title2).accessibilityHidden(true)
            Text(title).font(.callout.weight(.medium))
            if let detail { Text(detail).font(.caption).foregroundStyle(.white.opacity(0.9)) }
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.white)
        .padding(10)
    }

    private func multicamStrip(_ visor: (clip: Clip, grupo: GrupoMulticam)) -> some View {
        let activo = editor.anguloActivoDelVisor(visor)
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                ForEach(visor.grupo.mediaIDs, id: \.self) { id in
                    let esActivo = activo == id
                    let nombre = editor.media.first { $0.id == id }?.name ?? "机位"
                    Button {
                        editor.cambiarAnguloMulticam(clipID: visor.clip.id, a: id, en: editor.cabezal)
                    } label: {
                        VStack(spacing: 2) {
                            ZStack {
                                Rectangle().fill(.black)
                                if let reproductor = editor.reproductorDelAngulo(id) {
                                    PlayerView(player: reproductor)
                                } else {
                                    VStack(spacing: 4) {
                                        Image(systemName: "video.slash").foregroundStyle(.tertiary)
                                        Text("素材缺失").font(.system(size: 9)).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .frame(width: 110, height: 62)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(esActivo ? appearance.accent : Color(nsColor: .separatorColor), lineWidth: esActivo ? 2 : 1)
                            )
                            HStack(spacing: 3) {
                                Text(nombre).font(.system(size: 9)).lineLimit(1)
                                Spacer()
                                let desfase = visor.grupo.desfases[id] ?? 0
                                Text(editor.timebase.timecode(desfase))
                                    .font(.system(size: 8, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(width: 110)
                        }
                        .padding(4)
                        .background(esActivo ? appearance.accent.opacity(0.15) : Color.clear)
                        .cornerRadius(5)
                    }
                    .buttonStyle(.plain)
                    .help("从播放位置切换到此机位")
                    .accessibilityLabel("切换到机位「\(nombre)」")
                        .accessibilityIdentifier("novacut-multicam-angle-\(id.uuidString)")
                }
                Spacer()
            }

            HStack(spacing: 8) {
                let grupoID = visor.grupo.id
                let clipID = visor.clip.id
                ForEach(visor.grupo.mediaIDs, id: \.self) { id in
                    let nombre = editor.media.first { $0.id == id }?.name ?? "机位"
                    HStack(spacing: 3) {
                        Button {
                            let paso: Int64 = NSEvent.modifierFlags.contains(.option) ? 10 : 1
                            editor.ajustarDesfase(grupoID: grupoID, medioID: id, delta: -paso)
                        } label: {
                            Image(systemName: "minus.circle").font(.system(size: 11))
                        }
                        .buttonStyle(.plain)
                        .help("将「\(nombre)」提前一帧，按住选择键可调十帧")
                        .accessibilityLabel("将机位「\(nombre)」延后一帧")
                            .accessibilityIdentifier("novacut-multicam-delay-\(id.uuidString)")
                        Text(nombre).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                        Button {
                            let paso: Int64 = NSEvent.modifierFlags.contains(.option) ? 10 : 1
                            editor.ajustarDesfase(grupoID: grupoID, medioID: id, delta: paso)
                        } label: {
                            Image(systemName: "plus.circle").font(.system(size: 11))
                        }
                        .buttonStyle(.plain)
                        .help("将「\(nombre)」延后一帧，按住选择键可调十帧")
                        .accessibilityLabel("将机位「\(nombre)」提前一帧")
                            .accessibilityIdentifier("novacut-multicam-advance-\(id.uuidString)")
                    }
                }
                Spacer()
                Button {
                    editor.resincronizarGrupo(grupoID: grupoID)
                } label: {
                    Label("按音频同步", systemImage: "waveform")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("根据波形起点重新同步")
                .accessibilityLabel("重新按音频同步各机位")
                    .accessibilityIdentifier("novacut-multicam-resync")
                Button {
                    editor.aplanarMulticam(clipID: clipID)
                } label: {
                    Label("展开多机位片段", systemImage: "square.stack.3d.up.slash")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("将各机位的片段转成普通片段")
                .accessibilityLabel("将多机位剪辑转为普通片段")
                    .accessibilityIdentifier("novacut-multicam-flatten")
            }
            .font(.system(size: 9))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(appearance.surface)
        .onAppear {
            editor.prepararVisorMultiAngulo(visor)
        }
        .onDisappear {
            editor.liberarVisorMultiAngulo()
        }
        .onChange(of: visor.clip.id) {
            editor.prepararVisorMultiAngulo(visor)
        }
        .onChange(of: visor.grupo.desfases) {
            editor.sincronizarAngulosDelVisor()
        }
    }

    private var origenMonitor: some View {
        VStack(spacing: 0) {
            ZStack {
                appearance.canvas
                if let item = editor.selectedMedia {
                    if item.isPhoto, let photo = editor.miniatura(for: item) {
                        Image(decorative: photo, scale: 1).resizable().scaledToFit()
                    } else if item.size == .zero {
                        monitorMessage(icon: "waveform", title: item.name)
                    } else {
                        PlayerView(player: editor.sourcePlayer)
                    }
                } else {
                    monitorMessage(icon: "film", title: "选择素材后可标记起点和终点")
                }
            }
            .accessibilityIdentifier("novacut-source-monitor")
            HStack(spacing: 6) {
                Text(editor.timecodeDeOrigen).monospacedDigit()
                Slider(
                    value: Binding(
                        get: { Double(editor.cabezalDeOrigen) },
                        set: { editor.seekOrigen(toFrame: Int64($0.rounded())) }
                    ),
                    in: 0...Double(max(1, editor.duracionDeOrigenEnFrames))
                )
                .accessibilityLabel("素材播放位置")
                .accessibilityIdentifier("novacut-source-scrubber")
                Text(editor.timebase.timecode(editor.duracionDeOrigenEnFrames)).monospacedDigit()
            }
            .font(.system(size: 10, design: .monospaced))
            .padding(.horizontal, 8)
            .padding(.top, 5)

            HStack(spacing: 6) {
                Button { editor.stepFrameOrigen(-1) } label: { Image(systemName: "backward.frame.fill") }
                    .accessibilityLabel("素材预览后退一帧")
                    .accessibilityIdentifier("novacut-source-step-back")
                Button { editor.togglePlaybackOrigen() } label: {
                    Image(systemName: editor.isPlayingOrigen ? "pause.fill" : "play.fill").frame(width: 22)
                }
                .accessibilityLabel(editor.isPlayingOrigen ? "暂停素材" : "播放素材")
                .accessibilityIdentifier("novacut-source-play")
                Button { editor.stepFrameOrigen(1) } label: { Image(systemName: "forward.frame.fill") }
                    .accessibilityLabel("素材预览前进一帧")
                    .accessibilityIdentifier("novacut-source-step-forward")
                Spacer(minLength: 0)
                Menu("选取范围") {
                    Button("标记起点") { editor.marcarEntradaDeOrigen() }
                        .accessibilityIdentifier("novacut-source-mark-start")
                    Button("标记终点") { editor.marcarSalidaDeOrigen() }
                        .accessibilityIdentifier("novacut-source-mark-end")
                    if let id = editor.selectedMediaID, let range = editor.rangoDeOrigen(id) {
                        Text("\(editor.timebase.timecode(range.entrada)) 至 \(editor.timebase.timecode(range.salida))")
                        Button("清除范围") { editor.limpiarEntradaYSalida() }
                            .accessibilityIdentifier("novacut-source-clear-range")
                        Button("将范围另存为子片段") { editor.crearSubclip() }
                            .accessibilityIdentifier("novacut-source-subclip")
                    }
                    Divider()
                    Button("在播放位置插入") { editor.insertarEnCabezal() }
                        .accessibilityIdentifier("novacut-source-insert")
                    Button("从播放位置覆盖") { editor.sobrescribirEnCabezal() }
                        .accessibilityIdentifier("novacut-source-overwrite")
                }
                .disabled(editor.selectedMedia == nil)
                .accessibilityIdentifier("novacut-source-range")
            }
            .controlSize(.small)
            .padding(.horizontal, 8)
            .frame(height: 29)
        }
    }

    private var inspector: some View {
        VStack(alignment: .leading, spacing: 0) {
            panelTitle("属性", count: nil)
            framingControls
            if let subtitulo = editor.subtituloActivo {
                VStack(alignment: .leading, spacing: 6) {
                    Text("当前字幕").font(.system(size: 9, weight: .bold)).foregroundStyle(appearance.accent)
                    TextEditor(text: Binding(
                        get: { subtitulo.texto },
                        set: { editor.editarSubtitulo(subtitulo.id, texto: $0) }
                    ))
                    .frame(minHeight: 42, maxHeight: 90)
                    .font(.system(size: 11))
                        .accessibilityLabel("当前字幕文字")
                        .accessibilityIdentifier("novacut-active-subtitle-text")
                }
                .padding(10)
                .transition(effectiveReduceMotion ? .identity : .move(edge: .top).combined(with: .opacity))
                Divider()
            }
            if editor.seleccionados().count > 1 {
                inspectorDeLote()
            } else if let clip = editor.selectedClip {
                inspectorDeClip(clip)
            } else {
                ContentUnavailableView(
                    "还未选中片段",
                    systemImage: "slider.horizontal.3",
                    description: Text("在时间轴选中片段进行调整")
                )
            }
            Divider()
            historiaDeEdicion
        }
    }

    private var framingControls: some View {
        VStack(alignment: .leading, spacing: 4) {
            Picker("画幅", selection: Binding(
                get: { editor.montaje.encuadre ?? .horizontal }, set: editor.setFraming
            )) {
                ForEach(EncuadreDeProyecto.allCases, id: \.self) { Text($0.nombre).tag($0) }
            }
            .accessibilityIdentifier("novacut-framing")
            Picker("填充", selection: Binding(
                get: { editor.montaje.relleno ?? .desenfoque }, set: editor.setVideoFill
            )) {
                ForEach(RellenoDeEncuadre.allCases, id: \.self) { Text($0.nombre).tag($0) }
            }
            .accessibilityIdentifier("novacut-fill")
        }
        .controlSize(.small)
        .padding(.horizontal, 8)
        .padding(.bottom, 6)
    }

    private func clipFilters(_ clip: Clip) -> some View {
        Section("滤镜") {
            Picker("滤镜预设", selection: Binding(
                get: { clip.lutDeColor },
                set: { selected in editor.modificarClip(clip.id) { $0.lutDeColor = selected } }
            )) {
                Text("恢复原色").tag(Optional<String>.none)
                ForEach(filters) { option in
                    Text(option.name).tag(Optional(option.reference))
                }
            }
            .accessibilityIdentifier("novacut-filter")
            if clip.lutDeColor != nil {
                deslizador("滤镜强度", (clip.intensidadDeLUT ?? 1) * 100, 0...100, "%") { value in
                    editor.modificarClip(clip.id) { $0.intensidadDeLUT = value / 100 }
                }
                .accessibilityIdentifier("novacut-filter-intensity")
            }
        }
    }

    private func inspectorDeLote() -> some View {
        let clips = editor.seleccionados().compactMap { editor.montaje.clip($0) }
        let transformacionComun = transformacionLoteComun(clips)
        let colorComun = colorLoteComun(clips)
        let transformacionBase = transformacionComun ?? TransformacionLote(
            posicionX: clips.first?.transformacion.posicionX ?? 0,
            posicionY: clips.first?.transformacion.posicionY ?? 0,
            escala: clips.first?.transformacion.escala ?? 100,
            rotacion: clips.first?.transformacion.rotacion ?? 0,
            opacidad: clips.first?.transformacion.opacidad ?? 100
        )
        let colorBase = colorComun ?? ColorLote(
            exposicion: clips.first?.color.exposicion ?? 0,
            contraste: clips.first?.color.contraste ?? 0,
            saturacion: clips.first?.color.saturacion ?? 0,
            vineta: clips.first?.color.vignette ?? 0,
            desenfoque: clips.first?.color.desenfoque ?? 0
        )
        let audioCount = clips.filter { clip in
            guard let pistaID = editor.montaje.pistaDe(clip: clip.id) else { return false }
            return editor.montaje.pista(pistaID)?.tipo == .audio
        }.count
        let bloqueadas = clips.filter { clip in
            guard let pistaID = editor.montaje.pistaDe(clip: clip.id) else { return true }
            return editor.montaje.pista(pistaID)?.bloqueada == true
        }.count
        return Form {
            Section("批量编辑") {
                Label("选中了 \(clips.count) 个片段", systemImage: "square.stack.3d.up")
                    .font(.system(size: 12, weight: .semibold))
                Text("\(audioCount) 个音频 · \(bloqueadas) 个已锁定 · 一次应用全部改动")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            Section("构图") {
                if transformacionComun == nil {
                    Text("多个片段的设置不同，改动后会应用统一数值")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                deslizador("横向", (borradorLote.transformacion ?? transformacionBase).posicionX, -2000...2000, "像素") { value in
                    var draft = borradorLote.transformacion ?? transformacionBase
                    draft.posicionX = value
                    borradorLote.transformacion = draft
                }
                deslizador("纵向", (borradorLote.transformacion ?? transformacionBase).posicionY, -2000...2000, "像素") { value in
                    var draft = borradorLote.transformacion ?? transformacionBase
                    draft.posicionY = value
                    borradorLote.transformacion = draft
                }
                deslizador("缩放", (borradorLote.transformacion ?? transformacionBase).escala, 10...800, "%") { value in
                    var draft = borradorLote.transformacion ?? transformacionBase
                    draft.escala = value
                    borradorLote.transformacion = draft
                }
                deslizador("旋转", (borradorLote.transformacion ?? transformacionBase).rotacion, -3600...3600, "°") { value in
                    var draft = borradorLote.transformacion ?? transformacionBase
                    draft.rotacion = value
                    borradorLote.transformacion = draft
                }
                deslizador("不透明度", (borradorLote.transformacion ?? transformacionBase).opacidad, 0...100, "%") { value in
                    var draft = borradorLote.transformacion ?? transformacionBase
                    draft.opacidad = value
                    borradorLote.transformacion = draft
                }
            }
            Section("色彩") {
                if colorComun == nil {
                    Text("多个片段的设置不同，改动后会应用统一数值")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                deslizador("曝光", (borradorLote.color ?? colorBase).exposicion, -100...100, "") { value in
                    var draft = borradorLote.color ?? colorBase
                    draft.exposicion = value
                    borradorLote.color = draft
                }
                deslizador("对比度", (borradorLote.color ?? colorBase).contraste, -100...100, "") { value in
                    var draft = borradorLote.color ?? colorBase
                    draft.contraste = value
                    borradorLote.color = draft
                }
                deslizador("饱和度", (borradorLote.color ?? colorBase).saturacion, -100...100, "") { value in
                    var draft = borradorLote.color ?? colorBase
                    draft.saturacion = value
                    borradorLote.color = draft
                }
                deslizador("暗角", (borradorLote.color ?? colorBase).vineta, 0...100, "%") { value in
                    var draft = borradorLote.color ?? colorBase
                    draft.vineta = value / 100
                    borradorLote.color = draft
                }
                deslizador("模糊", (borradorLote.color ?? colorBase).desenfoque, 0...50, "%") { value in
                    var draft = borradorLote.color ?? colorBase
                    draft.desenfoque = value / 100
                    borradorLote.color = draft
                }
            }
            Section("音量与淡化") {
                deslizador("增益", clips.first?.ganancia ?? 0, -60...12, "分贝") { value in
                    borradorLote.ganancia = value
                }
                deslizador("起点", Double(clips.first?.entradaFundido ?? 0) / editor.timebase.fps, 0...5, "秒") { value in
                    borradorLote.entradaFundido = Int64(value * editor.timebase.fps)
                }
                deslizador("终点", Double(clips.first?.salidaFundido ?? 0) / editor.timebase.fps, 0...5, "秒") { value in
                    borradorLote.salidaFundido = Int64(value * editor.timebase.fps)
                }
                Text("音量调整作用于 \(audioCount) 个音频片段，淡入淡出随片段时长调整。")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            Section("整理") {
                Picker("颜色标记", selection: Binding(
                    get: { borradorLote.etiqueta ?? clips.first?.etiqueta ?? .ninguna },
                    set: { borradorLote.etiqueta = $0 }
                )) {
                    ForEach(EtiquetaDeColor.allCases, id: \.self) { etiqueta in
                        Text(etiqueta.nombre).tag(etiqueta)
                    }
                }
                    .accessibilityIdentifier("novacut-batch-color-tag")
                Toggle("启用片段", isOn: Binding(
                    get: { borradorLote.habilitado ?? clips.allSatisfy(\.habilitado) },
                    set: { borradorLote.habilitado = $0 }
                ))
                    .accessibilityIdentifier("novacut-batch-enabled")
            }
            HStack {
                Button("应用到选中的片段") { editor.aplicarEdicionLote(borradorLote) }
                    .buttonStyle(.borderedProminent)
                    .tint(appearance.action)
                    .disabled(!borradorLote.hayCambios)
                    .accessibilityIdentifier("novacut-batch-apply")
                Button("全部重置") {
                    editor.aplicarEdicionLote(AjustesLote(
                        transformacion: TransformacionLote(),
                        color: ColorLote.neutro,
                        ganancia: 0,
                        entradaFundido: 0,
                        salidaFundido: 0
                    ))
                }
                .buttonStyle(.bordered)
                    .accessibilityIdentifier("novacut-batch-reset")
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private func inspectorDeClip(_ clip: Clip) -> some View {
        let base = editor.timebase
        let medio = editor.mediaItem(for: clip)
        Form {
            if clip.esTitulo, let titulo = clip.titulo {
                Section("片头文字") {
                    Picker("外观", selection: Binding(
                        get: { titulo.forma },
                        set: { nueva in editor.fijarTitulo(clip.id) { $0.forma = nueva } }
                    )) {
                        ForEach(FormaDeTitulo.allCases, id: \.self) { Text($0.nombre).tag($0) }
                    }
                        .accessibilityIdentifier("novacut-title-shape")
                    if titulo.forma == .texto {
                        TextField("片头文字内容", text: Binding(
                            get: { titulo.texto },
                            set: { nuevo in editor.fijarTitulo(clip.id) { $0.texto = nuevo } }
                        ))
                        .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("novacut-title-text")
                        deslizador("大小", titulo.tamano, 16...300, "磅") { valor in
                            editor.fijarTitulo(clip.id) { $0.tamano = valor }
                        }
                    } else {
                        deslizador("宽度", titulo.ancho * 100, 1...100, "%") { valor in
                            editor.fijarTitulo(clip.id) { $0.ancho = valor / 100 }
                        }
                        if titulo.forma != .linea {
                            deslizador("高度", titulo.alto * 100, 1...100, "%") { valor in
                                editor.fijarTitulo(clip.id) { $0.alto = valor / 100 }
                            }
                        }
                    }
                    deslizador("横向位置", titulo.posicionX * 100, 0...100, "%") { valor in
                        editor.fijarTitulo(clip.id) { $0.posicionX = valor / 100 }
                    }
                    deslizador("纵向位置", titulo.posicionY * 100, 0...100, "%") { valor in
                        editor.fijarTitulo(clip.id) { $0.posicionY = valor / 100 }
                    }
                    HStack {
                        Text("色彩").font(.system(size: 11)).frame(width: 70, alignment: .leading)
                        ColorPicker("", selection: Binding(
                            get: { Color(red: titulo.rojo, green: titulo.verde, blue: titulo.azul) },
                            set: { color in
                                let ns = NSColor(color).usingColorSpace(.sRGB) ?? NSColor.white
                                editor.fijarTitulo(clip.id) {
                                    $0.rojo = Double(ns.redComponent)
                                    $0.verde = Double(ns.greenComponent)
                                    $0.azul = Double(ns.blueComponent)
                                }
                            }
                        ))
                        .labelsHidden()
                            .accessibilityLabel("片头文字颜色")
                            .accessibilityIdentifier("novacut-title-color")
                    }
                    deslizador("描边", titulo.contorno, 0...12, "磅") { valor in
                        editor.fijarTitulo(clip.id) { $0.contorno = valor }
                    }
                    deslizador("淡入淡出", Double(titulo.fundido) / base.fps, 0...2, "秒") { valor in
                        editor.fijarTitulo(clip.id) { $0.fundido = Int64(valor * base.fps) }
                    }
                }
                Section("时间轴位置") {
                    LabeledContent("起点", value: base.timecode(clip.inicio))
                    LabeledContent("终点", value: base.timecode(clip.fin))
                    LabeledContent("时长", value: base.timecode(clip.duracion))
                }
            } else {
                Section("片段") {
                Text(medio?.name ?? clip.nombre).lineLimit(2)
                LabeledContent("起点", value: base.timecode(clip.inicio))
                LabeledContent("终点", value: base.timecode(clip.fin))
                LabeledContent("时长", value: base.timecode(clip.duracion))
                LabeledContent("原素材起点", value: base.timecode(clip.entradaEnOrigen))
                if editor.estaOffline(clip) {
                    Button("重连素材…") { editor.revincular(clip.mediaID) }
                        .tint(.orange)
                        .accessibilityIdentifier("novacut-inspector-relink")
                }
            }

            Section("裁切") {
                HStack {
                    Button("将开头裁至播放位置") { editor.recortarHastaCabezal(borde: .entrada) }
                        .accessibilityIdentifier("novacut-trim-start-to-playhead")
                    Button("将结尾裁至播放位置") { editor.recortarHastaCabezal(borde: .salida) }
                        .accessibilityIdentifier("novacut-trim-end-to-playhead")
                }
                .controlSize(.small)
                Toggle("启用", isOn: Binding(
                    get: { clip.habilitado },
                    set: { _ in editor.alternarHabilitado(clip.id) }
                ))
                    .accessibilityIdentifier("novacut-clip-enabled")
            }

            Section("画面") {
                deslizador("不透明度", clip.transformacion.opacidad, 0...100, "%") { valor in
                    editor.fijarOpacidad(clip.id, valor)
                }
                deslizador("缩放", clip.transformacion.escala, 10...400, "%") { valor in
                    editor.fijarTransformacion(clip.id) { $0.escala = valor }
                }
                deslizador("旋转", clip.transformacion.rotacion, -180...180, "°") { valor in
                    editor.fijarTransformacion(clip.id) { $0.rotacion = valor }
                }
                deslizador("横向位置", clip.transformacion.posicionX, -2000...2000, "像素") { valor in
                    editor.fijarTransformacion(clip.id) { $0.posicionX = valor }
                }
                deslizador("纵向位置", clip.transformacion.posicionY, -2000...2000, "像素") { valor in
                    editor.fijarTransformacion(clip.id) { $0.posicionY = valor }
                }
            }

            Section("合成") {
                Picker("混合模式", selection: Binding(
                    get: { clip.modoDeFusion },
                    set: { editor.fijarModoDeFusion(clip.id, $0) }
                )) {
                    ForEach(ModoDeFusion.allCases, id: \.self) { modo in
                        Text(modo.nombre).tag(modo)
                    }
                }
                    .accessibilityIdentifier("novacut-clip-blend-mode")
                if let mascara = clip.mascara {
                    Toggle("蒙版", isOn: Binding(
                        get: { mascara.activa },
                        set: { activa in editor.fijarMascara(clip.id) {
                            if activa {
                                if $0 == nil { $0 = MascaraDeClip() }
                            } else {
                                $0 = nil
                            }
                        } }
                    ))
                        .accessibilityIdentifier("novacut-mask-enabled")
                    if mascara.activa {
                        Picker("外观", selection: Binding(
                            get: { mascara.forma },
                            set: { nueva in editor.fijarMascara(clip.id) { $0?.forma = nueva } }
                        )) {
                            ForEach(MascaraDeClip.Forma.allCases, id: \.self) { Text($0.nombre).tag($0) }
                        }
                            .accessibilityIdentifier("novacut-mask-shape")
                        deslizador("横向位置", mascara.posicionX * 100, 0...100, "%") { valor in
                            editor.fijarMascara(clip.id) { $0?.posicionX = valor / 100 }
                        }
                        deslizador("纵向位置", mascara.posicionY * 100, 0...100, "%") { valor in
                            editor.fijarMascara(clip.id) { $0?.posicionY = valor / 100 }
                        }
                        deslizador("横向大小", mascara.tamanoX * 100, 1...100, "%") { valor in
                            editor.fijarMascara(clip.id) { $0?.tamanoX = valor / 100 }
                        }
                        deslizador("纵向大小", mascara.tamanoY * 100, 1...100, "%") { valor in
                            editor.fijarMascara(clip.id) { $0?.tamanoY = valor / 100 }
                        }
                        deslizador("羽化", mascara.pluma * 100, 0...100, "%") { valor in
                            editor.fijarMascara(clip.id) { $0?.pluma = valor / 100 }
                        }
                        Toggle("反转", isOn: Binding(
                            get: { mascara.invertida },
                            set: { invertida in editor.fijarMascara(clip.id) { $0?.invertida = invertida } }
                        ))
                            .accessibilityIdentifier("novacut-mask-invert")
                    }
                } else {
                    Button("添加蒙版") { editor.fijarMascara(clip.id) { $0 = MascaraDeClip() } }
                        .controlSize(.small)
                        .accessibilityIdentifier("novacut-mask-add")
                }
                if let croma = clip.croma {
                    Toggle("色键抠像", isOn: Binding(
                        get: { !croma.esNeutro },
                        set: { activo in editor.fijarCroma(clip.id) {
                            if activo {
                                if $0 == nil { $0 = ChromaKeyDeClip() }
                            } else {
                                $0 = nil
                            }
                        } }
                    ))
                        .accessibilityIdentifier("novacut-chroma-enabled")
                    if !croma.esNeutro {
                        deslizador("容差", croma.tolerancia * 100, 1...99, "%") { valor in
                            editor.fijarCroma(clip.id) { $0?.tolerancia = valor / 100 }
                        }
                        deslizador("边缘柔化", croma.suavizado * 100, 0...50, "%") { valor in
                            editor.fijarCroma(clip.id) { $0?.suavizado = valor / 100 }
                        }
                        deslizador("去除溢色", croma.suprimirDerrame * 100, 0...100, "%") { valor in
                            editor.fijarCroma(clip.id) { $0?.suprimirDerrame = valor / 100 }
                        }
                        HStack {
                            Text("抠像颜色").font(.system(size: 11)).frame(width: 90, alignment: .leading)
                            ColorPicker("", selection: Binding(
                                get: { Color(red: croma.rojo, green: croma.verde, blue: croma.azul) },
                                set: { color in
                                    let ns = NSColor(color).usingColorSpace(.sRGB) ?? NSColor.green
                                    editor.fijarCroma(clip.id) {
                                        $0?.rojo = Double(ns.redComponent)
                                        $0?.verde = Double(ns.greenComponent)
                                        $0?.azul = Double(ns.blueComponent)
                                    }
                                }
                            ))
                            .labelsHidden()
                                .accessibilityLabel("抠像颜色")
                                .accessibilityIdentifier("novacut-chroma-color")
                        }
                    }
                } else {
                    Button("添加色键抠像", systemImage: "camera.metering.center.weighted") {
                        editor.fijarCroma(clip.id) { $0 = ChromaKeyDeClip() }
                    }
                    .controlSize(.small)
                    .help("把选定的背景色变为透明，适用于绿幕或蓝幕")
                        .accessibilityIdentifier("novacut-chroma-add")
                }
            }

            Section("效果") {
                deslizador("暗角", clip.color.vignette * 100, 0...100, "%") { valor in
                    editor.fijarColorDeClip(clip.id) { $0.vignette = valor / 100 }
                }
                if clip.color.vignette > 0.001 {
                    deslizador("暗角半径", clip.color.radioDeVignette * 100, 20...100, "%") { valor in
                        editor.fijarColorDeClip(clip.id) { $0.radioDeVignette = valor / 100 }
                    }
                }
                deslizador("模糊", clip.color.desenfoque * 100, 0...50, "%") { valor in
                    editor.fijarColorDeClip(clip.id) { $0.desenfoque = valor / 100 }
                }
                if clip.color.curvas == nil {
                    Button("曲线…") {
                        editor.abrirEditorDeCurvas(clip.id)
                    }
                    .controlSize(.small)
                    .help("调整亮度和红、绿、蓝通道曲线")
                        .accessibilityIdentifier("novacut-curves-open")
                } else {
                    Button("移除曲线") {
                        editor.fijarColorDeClip(clip.id) { $0.curvas = nil }
                    }
                    .controlSize(.small)
                        .accessibilityIdentifier("novacut-curves-reset")
                }

                DisclosureGroup {
                    ruedasDeColor(clip)
                } label: {
                    Label("色轮", systemImage: "circle.hexagongrid.fill")
                        .font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                }
                    .accessibilityIdentifier("novacut-color-wheels")
            }

            Section("动画") {
                HStack {
                    Button("添加关键帧", systemImage: "diamond.fill") {
                        editor.anadirKeyframe(clip.id)
                    }
                        .accessibilityIdentifier("novacut-keyframe-add")
                    if let claves = clip.keyframes, !claves.isEmpty {
                        Text("\(claves.count)").foregroundStyle(.secondary)
                        Button("移除当前关键帧") {
                            editor.eliminarKeyframeActual(clip.id)
                        }
                            .accessibilityIdentifier("novacut-keyframe-remove")
                    }
                }
                .controlSize(.small)
                Text("关键帧以当前播放位置为准")
                    .font(.system(size: 9)).foregroundStyle(.tertiary)
            }

            Section("声音") {
                deslizador("增益", clip.ganancia, -60...12, "分贝") { valor in
                    editor.fijarGanancia(clip.id, valor)
                }
            }

            if let pistaID = editor.montaje.pistaDe(clip: clip.id), let pista = editor.montaje.pista(pistaID) {
                Section("混音轨道") {
                    deslizador("音量", pista.volumenDB, -60...12, "分贝") { valor in
                        editor.fijarVolumenPista(pista.id, valor)
                    }
                    if pista.tipo == .audio, pista.duckingActivo {
                        Picker("人声信号轨", selection: Binding(
                            get: { pista.fuenteDeDucking ?? editor.montaje.pistasDeAudio.first?.id ?? pista.id },
                            set: { editor.fijarFuenteDeDucking(pista.id, $0) }
                        )) {
                            ForEach(editor.montaje.pistasDeAudio, id: \.id) { fuente in
                                Text(editor.displayTrackName(fuente)).tag(fuente.id)
                            }
                        }
                        .help("此音轨发出声音时，自动降低配乐音量")
                            .accessibilityIdentifier("novacut-ducking-source")
                    }
                    if pista.tipo == .audio {
                        puertaDeRuido(pista)
                        multibanda(pista)
                        reverbYRetardo(pista)
                    }
                    if pista.tipo == .audio {
                        MedidorEnVivoView(pistaID: pista.id)
                    }
                }
            }

            Section("淡入淡出") {
                deslizador("起点", Double(clip.entradaFundido) / base.fps, 0...5, "秒") { valor in
                    editor.fijarFundidos(clip.id, entrada: Int64(valor * base.fps))
                }
                deslizador("终点", Double(clip.salidaFundido) / base.fps, 0...5, "秒") { valor in
                    editor.fijarFundidos(clip.id, salida: Int64(valor * base.fps))
                }
                Button("首尾各淡化一秒") { editor.fundidoRapido(clip.id) }
                    .controlSize(.small)
                    .accessibilityIdentifier("novacut-quick-fade")
            }

            Section("转场") {
                Picker("类型", selection: Binding(
                    get: { clip.transicionEntrada?.tipo ?? .disolucion },
                    set: { editor.fijarTransicion(clip.id, tipo: $0) }
                )) {
                    ForEach(TipoDeTransicion.allCases, id: \.self) { Text($0.nombre).tag($0) }
                }
                    .accessibilityIdentifier("novacut-clip-transition-type")
                deslizador("时长", Double(clip.transicionEntrada?.duracion ?? 0) / base.fps, 0...3, "秒") { valor in
                    editor.fijarTransicion(clip.id, tipo: clip.transicionEntrada?.tipo ?? .disolucion, duracion: Int64(valor * base.fps))
                }
                HStack {
                    Button("应用到拼接处") {
                        editor.fijarTransicion(clip.id, tipo: clip.transicionEntrada?.tipo ?? .disolucion)
                    }
                        .accessibilityIdentifier("novacut-clip-transition-apply")
                    if clip.transicionEntrada != nil || clip.transicionSalida != nil {
                        Button("移除") { editor.quitarTransiciones(clip.id) }
                            .accessibilityIdentifier("novacut-clip-transition-remove")
                    }
                }
                .controlSize(.small)
            }

            clipFilters(clip)
            Section("整理") {
                Picker("颜色标记", selection: Binding(
                    get: { clip.etiqueta },
                    set: { editor.etiquetar(clip.id, $0) }
                )) {
                    ForEach(EtiquetaDeColor.allCases, id: \.self) { Text($0.nombre).tag($0) }
                }
                    .accessibilityIdentifier("novacut-clip-color-tag")
                Button("删除并保留空隙") { editor.removeSelectedClip() }
                    .accessibilityIdentifier("novacut-clip-remove-with-gap")
                Button("删除并拼合", role: .destructive) { editor.borrarConArrastre() }
                    .accessibilityIdentifier("novacut-clip-remove-ripple")
            }
            }
        }
        .formStyle(.grouped)
    }

    private func puertaDeRuido(_ pista: Pista) -> some View {
        DisclosureGroup("噪声门") {
            Toggle("启用", isOn: Binding(
                get: { pista.puertaDeRuido != nil },
                set: { on in editor.fijarPuertaDeRuido(
                    on ? (pista.puertaDeRuido ?? PuertaDeRuidoDePista()) : nil,
                    enPista: pista.id
                ) }
            ))
                .accessibilityIdentifier("novacut-noise-gate-enabled")
            if let puerta = pista.puertaDeRuido {
                deslizador("阈值", puerta.umbralDB, -70...(-10), "分贝") { valor in
                    var nueva = puerta; nueva.umbralDB = valor
                    editor.fijarPuertaDeRuido(nueva, enPista: pista.id)
                }
                deslizador("降噪幅度", puerta.profundidad * 100, 0.1...10, "%") { valor in
                    var nueva = puerta; nueva.profundidad = valor / 100
                    editor.fijarPuertaDeRuido(nueva, enPista: pista.id)
                }
            }
        }
        .controlSize(.small)
            .accessibilityIdentifier("novacut-noise-gate")
    }

    private func multibanda(_ pista: Pista) -> some View {
        DisclosureGroup("多频段压缩") {
            Toggle("启用", isOn: Binding(
                get: { pista.multibanda != nil },
                set: { on in editor.fijarMultibanda(
                    on ? (pista.multibanda ?? CompresorMultibandaDePista()) : nil,
                    enPista: pista.id
                ) }
            ))
                .accessibilityIdentifier("novacut-multiband-enabled")
            if let banda = pista.multibanda {
                ForEach([("低频", banda.graves, { (b: BandaDeMultibanda) in
                    var nueva = banda; nueva.graves = b; editor.fijarMultibanda(nueva, enPista: pista.id)
                }), ("中频", banda.medios, { (b: BandaDeMultibanda) in
                    var nueva = banda; nueva.medios = b; editor.fijarMultibanda(nueva, enPista: pista.id)
                }), ("高频", banda.agudos, { (b: BandaDeMultibanda) in
                    var nueva = banda; nueva.agudos = b; editor.fijarMultibanda(nueva, enPista: pista.id)
                })], id: \.0) { nombre, banda, aplicar in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(nombre).font(.system(size: 10, weight: .medium))
                        deslizador("阈值", banda.umbralDB, -60...0, "分贝") { valor in
                            var nueva = banda; nueva.umbralDB = valor; aplicar(nueva)
                        }
                        deslizador("比例", banda.ratio, 1...20, ":1") { valor in
                            var nueva = banda; nueva.ratio = valor; aplicar(nueva)
                        }
                    }
                }
            }
        }
        .controlSize(.small)
            .accessibilityIdentifier("novacut-multiband-compressor")
    }

    private func reverbYRetardo(_ pista: Pista) -> some View {
        Group {
            DisclosureGroup("混响") {
                Toggle("启用", isOn: Binding(
                    get: { pista.reverb != nil },
                    set: { on in editor.fijarReverb(
                        on ? (pista.reverb ?? ReverbDePista()) : nil, enPista: pista.id
                    ) }
                ))
                    .accessibilityIdentifier("novacut-audio-reverb-enabled")
                if let reverb = pista.reverb {
                    deslizador("大小", reverb.tamano * 100, 5...100, "%") { valor in
                        var nueva = reverb; nueva.tamano = valor / 100
                        editor.fijarReverb(nueva, enPista: pista.id)
                    }
                    deslizador("混合比例", reverb.mezcla * 100, 0...100, "%") { valor in
                        var nueva = reverb; nueva.mezcla = valor / 100
                        editor.fijarReverb(nueva, enPista: pista.id)
                    }
                }
            }
            .controlSize(.small)
                .accessibilityIdentifier("novacut-audio-reverb")
            DisclosureGroup("延迟") {
                Toggle("启用", isOn: Binding(
                    get: { pista.retardo != nil },
                    set: { on in editor.fijarRetardo(
                        on ? (pista.retardo ?? RetardoDePista()) : nil, enPista: pista.id
                    ) }
                ))
                    .accessibilityIdentifier("novacut-audio-delay-enabled")
                if let retardo = pista.retardo {
                    deslizador("时间", retardo.tiempoEnSegundos * 1000, 10...2000, "毫秒") { valor in
                        var nueva = retardo; nueva.tiempoEnSegundos = valor / 1000
                        editor.fijarRetardo(nueva, enPista: pista.id)
                    }
                    deslizador("回授", retardo.realimentacion * 100, 0...90, "%") { valor in
                        var nueva = retardo; nueva.realimentacion = valor / 100
                        editor.fijarRetardo(nueva, enPista: pista.id)
                    }
                    deslizador("混合比例", retardo.mezcla * 100, 0...100, "%") { valor in
                        var nueva = retardo; nueva.mezcla = valor / 100
                        editor.fijarRetardo(nueva, enPista: pista.id)
                    }
                }
            }
            .controlSize(.small)
                .accessibilityIdentifier("novacut-audio-delay")
        }
    }

    private func ruedasDeColor(_ clip: Clip) -> some View {        let ruedas = clip.color.ruedas ?? .neutras
        return VStack(alignment: .leading, spacing: 6) {
            ForEach([("阴影", ruedas.sombrasRojo, ruedas.sombrasVerde, ruedas.sombrasAzul,
                      { (r: Double, v: Double, a: Double) in editor.fijarRueda(clip.id) { $0.sombrasRojo = r; $0.sombrasVerde = v; $0.sombrasAzul = a } }),
                     ("中频", ruedas.mediosRojo, ruedas.mediosVerde, ruedas.mediosAzul,
                      { (r: Double, v: Double, a: Double) in editor.fijarRueda(clip.id) { $0.mediosRojo = r; $0.mediosVerde = v; $0.mediosAzul = a } }),
                     ("高光", ruedas.altasRojo, ruedas.altasVerde, ruedas.altasAzul,
                      { (r: Double, v: Double, a: Double) in editor.fijarRueda(clip.id) { $0.altasRojo = r; $0.altasVerde = v; $0.altasAzul = a } })],
                   id: \.0) { titulo, rojo, verde, azul, aplicar in
                VStack(alignment: .leading, spacing: 1) {
                    Text(titulo).font(.system(size: 10, weight: .medium))
                    canalDeRueda("红", rojo, .red) { aplicar($0, verde, azul) }
                    canalDeRueda("绿", verde, .green) { aplicar(rojo, $0, azul) }
                    canalDeRueda("蓝", azul, .blue) { aplicar(rojo, verde, $0) }
                }
            }
            Button("重置色轮") { editor.fijarRueda(clip.id) { $0 = .neutras } }
                .controlSize(.small)
                .accessibilityIdentifier("novacut-color-wheels-reset")
        }
        .padding(.vertical, 2)
    }

    private func canalDeRueda(_ inicial: String, _ valor: Double, _ color: Color, _ cambio: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 6) {
            Text(inicial).font(.system(size: 9, design: .monospaced)).foregroundStyle(color).frame(width: 12)
            Slider(value: Binding(get: { valor * 100 }, set: { cambio($0 / 100) }), in: -100...100)
                .tint(color.opacity(0.7))
                .accessibilityLabel("色轮\(inicial)")
                .accessibilityIdentifier("novacut-color-wheel-\(inicial)")
            Text(String(format: "%+.0f", valor * 100))
                .font(.system(size: 9, design: .monospaced)).foregroundStyle(.secondary).frame(width: 30, alignment: .trailing)
        }
    }

    private func deslizador(
        _ etiqueta: String,
        _ valor: Double,
        _ rango: ClosedRange<Double>,
        _ unidad: String,
        _ cambio: @escaping (Double) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack {
                Text(etiqueta).font(.system(size: 11))
                Spacer()
                Text(String(format: "%.0f %@", valor, unidad))
                    .font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
            }
            Slider(
                value: Binding(get: { min(max(valor, rango.lowerBound), rango.upperBound) }, set: cambio),
                in: rango
            ) { empezando in
                if empezando { editor.beginTrim() } else { editor.endTrim() }
            }
                .accessibilityLabel("\(etiqueta)")
                .accessibilityIdentifier("novacut-parameter-\(etiqueta)")
        }
    }

    private var timeline: some View { VistaMontaje(editor: editor, appearance: appearance) }

    private var historiaDeEdicion: some View {
        DisclosureGroup(isExpanded: $historiaExpandida) {
            if editor.historiaDeEdicion.isEmpty {
                Text("还没有编辑记录").font(.system(size: 9)).foregroundStyle(.tertiary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(Array(editor.historiaDeEdicion.enumerated()), id: \.offset) { posicion, descripcion in
                            Button {
                                editor.deshacerHasta(posicion + 1)
                            } label: {
                                HStack(spacing: 6) {
                                    Text("\(editor.historiaDeEdicion.count - posicion)").font(.system(size: 9, design: .monospaced))
                                        .foregroundStyle(.secondary).frame(width: 18, alignment: .trailing)
                                    Text(descripcion).font(.system(size: 10)).lineLimit(1)
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help("撤销至此")
                                .accessibilityIdentifier("novacut-history-entry-\(posicion)")
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxHeight: 130)
            }
        } label: {
            Label("编辑记录（\(editor.historiaDeEdicion.count)）", systemImage: "clock.arrow.circlepath")
                .font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
        }
        .padding(10)
            .accessibilityIdentifier("novacut-history")
    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            if editor.isExporting {
                ProgressView(value: editor.exportProgress)
                    .controlSize(.mini).frame(width: 90)
                Button("取消导出") { editor.cancelarExportacion() }
                    .accessibilityIdentifier("novacut-cancel-export")
                    .buttonStyle(.borderless)
                    .font(.system(size: 10, weight: .semibold))
                    .help("取消本次导出并保留先前文件")
                    .accessibilityLabel("取消导出")
            }
            Text(editor.status)
                .accessibilityIdentifier("novacut-status")
                .lineLimit(1)
                .truncationMode(.tail)
                .help(editor.status)
                .foregroundStyle(editor.status.contains("失败") || editor.status.contains("错误") ? .orange : .primary)
            Spacer()
            Text(editor.timebase.nombre)
                .font(.system(size: 9, design: .monospaced)).foregroundStyle(.tertiary)
            if let file = editor.exportReceipt {
                Button("在访达中显示") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityIdentifier("novacut-show-export")
                Button("分享") { shareRequest += 1 }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityIdentifier("novacut-share-export")
                    .background(
                        ExportShareAnchor(request: shareRequest, file: file)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    )
            }
        }
        .font(.system(size: 10)).padding(.horizontal, 12).frame(height: 28)
        .background(appearance.panel)
    }

    private func panelTitle(_ title: String, count: Int?) -> some View {
        HStack(spacing: 6) {
            Capsule()
                .fill(appearance.accent)
                .frame(width: 3, height: 11)
                .accessibilityHidden(true)
            Text(title).font(.system(size: 10.5, weight: .bold)).tracking(0.6).lineLimit(1).truncationMode(.tail)
            if let count {
                Text("\(count)")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(appearance.accent)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(appearance.accent.opacity(0.14), in: Capsule())
            }
            Spacer()
        }
        .padding(.horizontal, 12).frame(height: 34)
        .background(appearance.panel)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.75)
        }
    }
}

extension Double {
    var timecode: String {
        guard isFinite && self >= 0 else { return "00:00:00" }
        let total = Int(self.rounded(.down))
        return String(format: "%02d:%02d:%02d", total / 3600, (total / 60) % 60, total % 60)
    }
}
private struct CurvasSheet: Identifiable {
    let id: UUID
}

@MainActor
private struct ExportShareAnchor: NSViewRepresentable {
    let request: Int
    let file: URL

    @MainActor
    final class Coordinator {
        var lastRequest: Int
        var activePicker: NSSharingServicePicker?
        init(lastRequest: Int) { self.lastRequest = lastRequest }
    }

    func makeCoordinator() -> Coordinator { Coordinator(lastRequest: request) }

    func makeNSView(context: Context) -> NSView { NSView(frame: .zero) }

    func updateNSView(_ view: NSView, context: Context) {
        guard request != context.coordinator.lastRequest else { return }
        context.coordinator.lastRequest = request
        let target = file
        let coordinator = context.coordinator
        Task { @MainActor [weak view] in
            await Task.yield()
            guard let view, view.window != nil, FileManager.default.fileExists(atPath: target.path) else { return }
            let picker = NSSharingServicePicker(items: [target])
            coordinator.activePicker = picker
            picker.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        }
    }
}

private struct MedidorEnVivoView: View {
    let pistaID: UUID
    @State private var nivel: Double? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("电平").font(.system(size: 9)).foregroundStyle(.secondary)
                Spacer()
                Text(nivel.map { String(format: "%.1f 分贝", $0) } ?? "—")
                    .font(.system(size: 9, design: .monospaced)).foregroundStyle(.secondary)
            }
            GeometryReader { geometria in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(.secondary.opacity(0.15))
                    if let nivel {
                        let fraccion = min(max((nivel + 60) / 60, 0), 1)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(nivel > -6 ? Color.red : (nivel > -18 ? Color.yellow : Color.green))
                            .frame(width: geometria.size.width * fraccion)
                    }
                }
            }
            .frame(height: 6)
        }
        .onReceive(Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()) { _ in
            nivel = MedidorEnVivo.compartido.picoDe(pistaID.uuidString).map { 20 * log10($0) }
        }
    }
}

private struct CurvasEditorView: View {
    @ObservedObject var editor: EditorState
    let clipID: UUID
    @State private var canal: CanalDeCurva = .luma

    var body: some View {
        VStack(spacing: 10) {
            Text("红绿蓝曲线").font(.headline)
            Text(editor.media.first { $0.id == clipID }?.name ?? "片段")
                .font(.caption).foregroundStyle(.secondary)
            Picker("通道", selection: $canal) {
                ForEach(CanalDeCurva.allCases) { Text($0.nombre).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(width: 320)
                .accessibilityIdentifier("novacut-curves-channel")

            CurvaCanvas(
                puntos: Binding(
                    get: { editor.curvaEnEdicion(canal) },
                    set: { editor.fijarPuntoDeCurva(canal, puntos: $0) }
                ),
                color: canal.color
            )
            .frame(width: 320, height: 220)

            HStack {
                Button("删除最后一个控制点") {
                    let puntos = editor.curvaEnEdicion(canal)
                    if let ultimo = puntos.indices.last, puntos.count > 2 {
                        editor.eliminarPuntoDeCurva(canal, en: ultimo)
                    }
                }
                .disabled(editor.curvaEnEdicion(canal).count <= 2)
                    .accessibilityIdentifier("novacut-curve-remove-point")
                Spacer()
                Button("完成") { editor.cerrarEditorDeCurvas() }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("novacut-curves-done")
            }
            .frame(width: 320)
        }
        .padding(16)
    }
}

private struct CurvaCanvas: View {
    @Binding var puntos: [PuntoDeCurva]
    let color: Color

    var body: some View {
        GeometryReader { geometria in
            let ancho = geometria.size.width
            let alto = geometria.size.height
            ZStack {
                Path { p in
                    for i in 1...3 {
                        p.move(to: CGPoint(x: ancho * CGFloat(i) / 4, y: 0))
                        p.addLine(to: CGPoint(x: ancho * CGFloat(i) / 4, y: alto))
                        p.move(to: CGPoint(x: 0, y: alto * CGFloat(i) / 4))
                        p.addLine(to: CGPoint(x: ancho, y: alto * CGFloat(i) / 4))
                    }
                }
                .stroke(.white.opacity(0.15), lineWidth: 0.5)

                let ordenados = puntos.sorted { $0.x < $1.x }
                Path { p in
                    guard !ordenados.isEmpty else { return }
                    p.move(to: CGPoint(x: CGFloat(ordenados[0].x) * ancho, y: alto - CGFloat(ordenados[0].y) * alto))
                    for punto in ordenados.dropFirst() {
                        p.addLine(to: CGPoint(x: CGFloat(punto.x) * ancho, y: alto - CGFloat(punto.y) * alto))
                    }
                }
                .stroke(color, lineWidth: 2)

                ForEach(Array(puntos.enumerated()), id: \.offset) { indice, punto in
                    Circle()
                        .fill(color)
                        .frame(width: 10, height: 10)
                        .position(x: CGFloat(punto.x) * ancho, y: alto - CGFloat(punto.y) * alto)
                        .gesture(DragGesture(minimumDistance: 0).onChanged { valor in
                            var nuevos = puntos
                            var movido = punto
                            movido.x = min(max(Double(valor.location.x / ancho), 0), 1)
                            movido.y = min(max(Double(1 - valor.location.y / alto), 0), 1)
                            nuevos[indice] = movido
                            puntos = nuevos
                        })
                }
            }
            .background(Color.black.opacity(0.9))
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .gesture(TapGesture(count: 2).onEnded {
                let posicion = mouseLocation(geometria: geometria)
                var nuevos = puntos
                nuevos.append(PuntoDeCurva(x: posicion.x, y: posicion.y))
                puntos = nuevos.sorted { $0.x < $1.x }
            })
        }
    }

    private func mouseLocation(geometria: GeometryProxy) -> (x: Double, y: Double) {
        let evento = NSApp.currentEvent
        let punto = evento?.locationInWindow ?? .zero
        let local = geometria.frame(in: .global).origin
        return (
            min(max(Double((punto.x - local.x) / geometria.size.width), 0), 1),
            min(max(Double(1 - (punto.y - local.y) / geometria.size.height), 0), 1)
        )
    }
}
