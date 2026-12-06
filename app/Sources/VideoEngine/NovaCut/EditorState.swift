// Derived from NovaCut src/ui/App.swift at 722178133bc8d82592ddc093382511e3e8e591b2.
// Copyright (c) 2026 Jesus Monje Gonzalez. Distributed under the MIT license.
import AppKit
import AudioToolbox
import AVFoundation
import AVKit
import BirthdayCore
import Combine
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
import ImageIO
import MediaIO
import TemplateKit
import SwiftUI
import UniformTypeIdentifiers

struct MediaItem: Identifiable, Equatable {
    let id: UUID
    let url: URL
    let duration: Double
    let size: CGSize
    let fileSize: Int64
    let frameRate: Double
    var variableFrameRate: Bool = false
    var bin: String = "全部"
    var subclipDe: SubclipOrigen? = nil
    let displayName: String?
    let sourceURL: URL
    let isPhoto: Bool
    let fileName: String

    init(id: UUID = UUID(), url: URL, duration: Double, size: CGSize, fileSize: Int64 = 0, frameRate: Double = 0, variableFrameRate: Bool = false, bin: String = "全部", subclipDe: SubclipOrigen? = nil, displayName: String? = nil, sourceURL: URL? = nil, isPhoto: Bool = false, fileName: String? = nil) {
        self.id = id
        self.url = url
        self.duration = duration
        self.size = size
        self.fileSize = fileSize
        self.frameRate = frameRate
        self.variableFrameRate = variableFrameRate
        self.bin = bin
        self.subclipDe = subclipDe
        self.displayName = displayName
        self.sourceURL = sourceURL ?? url
        self.isPhoto = isPhoto
        self.fileName = fileName ?? self.sourceURL.lastPathComponent
    }

    var name: String { displayName ?? url.deletingPathExtension().lastPathComponent }
    var dimensionsAndDuration: String {
        let resolution = size == .zero ? "音频" : "\(Int(size.width))×\(Int(size.height))"
        return "\(resolution) · \(duration.timecode)"
    }

    var formatDetails: String {
        var details: [String] = []
        if frameRate > 0 { details.append(String(format: "%.3g 帧/秒", frameRate)) }
        if variableFrameRate { details.append("可变帧率") }
        if fileSize > 0 { details.append(Self.formattedFileSize(fileSize)) }
        return details.joined(separator: " · ")
    }

    static func formattedFileSize(_ bytes: Int64) -> String {
        switch bytes {
        case 1_000_000_000...:
            String(format: "%.1f 吉字节", Double(bytes) / 1_000_000_000)
        case 1_000_000...:
            String(format: "%.1f 兆字节", Double(bytes) / 1_000_000)
        case 1_000...:
            String(format: "%.1f 千字节", Double(bytes) / 1_000)
        default:
            "\(bytes) 字节"
        }
    }
}

enum FiltroDeMedio: String, CaseIterable, Identifiable {
    case todos
    case video
    case audio

    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .todos: "全部"
        case .video: "视频"
        case .audio: "音频"
        }
    }
}

enum FiltroDeProxy: String, CaseIterable, Identifiable {
    case todos
    case disponible
    case ausente

    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .todos: "全部素材"
        case .disponible: "已有代理"
        case .ausente: "无代理"
        }
    }
}

enum OrdenDeMedios: String, CaseIterable, Identifiable {
    case nombre
    case duracion
    case uso

    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .nombre: "名称"
        case .duracion: "时长"
        case .uso: "使用次数"
        }
    }
}

enum CampoDePista { case silencio, solo, bloqueo, visible, ducking }

enum InstrumentoDeMonitor: String, CaseIterable, Identifiable, Sendable {
    case ninguno
    case formaDeOnda
    case vectorscopio
    case paradeRGB
    case histograma

    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .ninguno: "无"
        case .formaDeOnda: "波形图"
        case .vectorscopio: "矢量示波器"
        case .paradeRGB: "RGB 分量波形"
        case .histograma: "直方图"
        }
    }
}

enum CanalDeCurva: String, CaseIterable, Identifiable {
    case luma, rojo, verde, azul

    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .luma: "亮度"
        case .rojo: "红色"
        case .verde: "绿色"
        case .azul: "蓝色"
        }
    }

    var color: Color {
        switch self {
        case .luma: .white
        case .rojo: .red
        case .verde: .green
        case .azul: .blue
        }
    }
}

enum ModoDeMonitor: String, CaseIterable, Identifiable {
    case programa
    case origen

    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .programa: "成片"
        case .origen: "源素材"
        }
    }
}

@MainActor
public final class EditorState: ObservableObject {
    @AppStorage("iosps.video.proxyCacheLimitGB") var limiteDeProxiesGB = 20.0
    @Published private(set) var media: [MediaItem] = []
    @Published var montaje = LineaDeTiempo.nueva(timebase: .p30)
    private var medios: [UUID: MedioResuelto] = [:]
    private var mediosOriginales: [UUID: MedioResuelto] = [:]
    private var proxyURLs: [UUID: URL] = [:]
    @Published private(set) var miniaturas: [UUID: CGImage] = [:]
    @Published private(set) var formasDeOnda: [UUID: [Float]] = [:]
    @Published var selectedMediaID: UUID?
    @Published var selectedMediaIDs: Set<UUID> = []
    @Published var selectedClipID: UUID?
    @Published var timelineHasFocus = false
    @Published var selectedClipIDs: Set<UUID> = []
    @Published var ordenDeSeleccionClips: [UUID] = []
    @Published var mostrarCentroDeComandos = false
    @Published var filtroDeMedio: FiltroDeMedio = .todos
    @Published var filtroDeProxy: FiltroDeProxy = .todos
    @Published var ordenarMedios: OrdenDeMedios = .nombre
    @Published var ordenDeMediosDescendente = false
    @Published var soloMediosOffline = false
    @Published var pistaActiva: UUID?
    @Published var herramienta: Herramienta = .seleccion
    @Published var imanActivo = true
    @Published var playhead = 0.0
    @Published var cabezalDeOrigen: Int64 = 0
    @Published private(set) var entradaDeOrigen: [UUID: Int64] = [:]
    @Published private(set) var salidaDeOrigen: [UUID: Int64] = [:]
    @Published var isPlaying = false
    /// Read-only playback status exposed to the host shell so optional UI micro-sounds never overlap video playback.
    public var isPlaybackActive: Bool { isPlaying || isPlayingOrigen }
    @Published private(set) var playbackRate: Float = 0
    @Published var scrubbing = false
    @Published var zoomDeMonitor: Double = 1
    @Published var frameDeSuelta: Int64? = nil
    @Published var isPlayingOrigen = false
    @Published var monitorActual: ModoDeMonitor = .programa
    @Published var instrumentoDeMonitor: InstrumentoDeMonitor = .ninguno
    @Published private(set) var formaDeOnda: [[Float]]?
    @Published private(set) var vectorscopio: [[Float]]?
    @Published private(set) var paradeRGB: [[[Float]]]?
    @Published private(set) var histograma: [Float]?
    private var ultimoFrameDeOnda: Int64 = -1
    @Published var mediaSearch = ""
    @Published var selectedBin = "全部"
    @Published var isExporting = false
    @Published var exportProgress = 0.0
    @Published private(set) var exportReceipt: URL?
    @Published private(set) var isRecording = false
    @Published private(set) var isRequestingMicrophone = false
    private var voiceCapture: (url: URL, frame: Int64, stop: @MainActor () -> Void)?
    private var microphoneRequest: Task<Void, Never>?
    private var exportTask: Task<Void, Never>?
    @Published private(set) var exportQueueCount = 0
    @Published var normalizacionDeExportacion: ObjetivoDeSonoridad = .ninguno
    @Published public internal(set) var status = "导入视频或音频，开始剪辑。"
    private var tareaDeConformado: Task<Void, Never>?
    private var tareaDeProxies: Task<Void, Never>?
    private var generacionDeProxies = 0
    private var firmaDeConformadoEnCurso: String?
    private var firmaDeConformadoFallida: String?
    @Published var mostrarSubtitulos = false
    @Published private(set) var midiendoSilencios = false
    @Published var projectName = "未命名剪辑"
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false
    @Published private(set) var isDirty = false
    @Published var timelineScale = 24.0
    @Published private(set) var isImporting = false
    @Published private(set) var isOpening = false
    @Published private(set) var importProgress = 0.0
    @Published var proxiesActivos = false
    @Published var generandoProxies = false
    @Published var proxyProgress = 0.0

    let player = AVPlayer()
    let sourcePlayer = AVPlayer()
    private var reproductoresDeAngulos: [UUID: AVPlayer] = [:]
    private var generacionDelVisor = 0
    private var temporizadorDeAngulos: Timer?
    private var grupoDelVisor: UUID?
    private var composition: AVMutableComposition?
    private var timeObserver: Any?
    private var sourceTimeObserver: Any?
    private var playerEndObserver: NSObjectProtocol?
    private var sourceEndObserver: NSObjectProtocol?
    private var playerStateObservers: Set<AnyCancellable> = []
    private var keyMonitor: Any?
    private var sourceMediaID: UUID?
    private var exportQueue: [TrabajoDeExportacion] = []
    private var undoStack: [EditSnapshot] = []
    private var redoStack: [EditSnapshot] = []
    private var trimSnapshot: EditSnapshot?
    private var autosaveTask: Task<Void, Never>?
    private var previewGeneration = 0
    private var ultimoRender: MontajeRenderizable?
    private var documentRevision = 0
    private var restoredDraft = false
    private var pendingDraftWrite = false

    public var hasPendingDraft: Bool { pendingDraftWrite }
    private var carpetaDelProyecto: URL?
    private let library: MediaLibrary
    private let draftDirectory: URL

    public init(library: MediaLibrary, draftDirectory: URL) {
        self.library = library
        self.draftDirectory = draftDirectory
        montaje.encuadre = .horizontal
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 1.0 / 20.0, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.playhead = time.seconds.isFinite ? time.seconds : 0
                self.syncProgramPlaybackState()
            }
        }
        sourceTimeObserver = sourcePlayer.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 1.0 / 20.0, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let frame = self.timebase.frames(segundos: time.seconds)
                self.cabezalDeOrigen = max(0, min(frame, self.duracionDeOrigenEnFrames))
                self.syncSourcePlaybackState()
            }
        }
        player.publisher(for: \.timeControlStatus)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.syncProgramPlaybackState()
                }
            }
            .store(in: &playerStateObservers)
        player.publisher(for: \.rate)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.syncProgramPlaybackState()
                }
            }
            .store(in: &playerStateObservers)
        sourcePlayer.publisher(for: \.timeControlStatus)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.syncSourcePlaybackState()
                }
            }
            .store(in: &playerStateObservers)
        sourcePlayer.publisher(for: \.rate)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.syncSourcePlaybackState()
                }
            }
            .store(in: &playerStateObservers)
    }

    isolated deinit {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        if let sourceTimeObserver { sourcePlayer.removeTimeObserver(sourceTimeObserver) }
        if let playerEndObserver { NotificationCenter.default.removeObserver(playerEndObserver) }
        if let sourceEndObserver { NotificationCenter.default.removeObserver(sourceEndObserver) }
        playerStateObservers.removeAll()
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        autosaveTask?.cancel()
        tareaDeConformado?.cancel()
        tareaDeProxies?.cancel()
    }

    private func observeProgramItemEnd(_ item: AVPlayerItem?) {
        if let playerEndObserver {
            NotificationCenter.default.removeObserver(playerEndObserver)
            self.playerEndObserver = nil
        }
        guard let item else { return }
        playerEndObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleProgramPlaybackEnded()
            }
        }
    }

    private func observeSourceItemEnd(_ item: AVPlayerItem?) {
        if let sourceEndObserver {
            NotificationCenter.default.removeObserver(sourceEndObserver)
            self.sourceEndObserver = nil
        }
        guard let item else { return }
        sourceEndObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleSourcePlaybackEnded()
            }
        }
    }

    private func handleProgramPlaybackEnded() {
        player.pause()
        playhead = timelineDuration
        playbackRate = 0
        isPlaying = false
        reproducirAngulosDelVisor(rate: 0)
    }

    private func handleSourcePlaybackEnded() {
        sourcePlayer.pause()
        isPlayingOrigen = false
    }

    private func syncProgramPlaybackState() {
        let active = player.timeControlStatus != .paused || player.rate != 0
        isPlaying = active
        playbackRate = active ? (player.rate != 0 ? player.rate : playbackRate) : 0
        if !active {
            reproducirAngulosDelVisor(rate: 0)
        }
    }

    private func syncSourcePlaybackState() {
        isPlayingOrigen = sourcePlayer.timeControlStatus != .paused || sourcePlayer.rate != 0
    }

    func activateKeyboard() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.procesarTeclaDeEditor(event) else { return event }
            return nil
        }
    }

    public func pause() {
        microphoneRequest?.cancel()
        stopVoiceRecording()
        player.pause()
        sourcePlayer.pause()
        playbackRate = 0
        isPlaying = false
        isPlayingOrigen = false
        liberarVisorMultiAngulo()
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    var timebase: Timebase { montaje.timebase }

    var selectedClip: Clip? { selectedClipID.flatMap { montaje.clip($0) } }

    var selectedMedia: MediaItem? { media.first { $0.id == selectedMediaID } }

    var nombresDeBins: [String] {
        let definidos = montaje.bins?.map(\.nombre) ?? []
        let usados = media.map(\.bin)
        return ["全部"] + Array(Set(definidos + usados).subtracting(["全部"])).sorted()
    }

    func displayBinName(_ name: String) -> String {
        montaje.bins?.first { $0.nombre == name }?.displayName ?? name
    }

    var mediosVisibles: [MediaItem] {
        let termino = mediaSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let palabras = termino.split(whereSeparator: { $0 == " " }).map(String.init)
        let binInteligente = montaje.bins?.first { $0.nombre == selectedBin && $0.esInteligente }
        let filtrados = media.filter { item in
            let coincideBin: Bool
            if let inteligente = binInteligente {
                coincideBin = inteligente.contiene((item.name, item.variableFrameRate, item.size == .zero, item.isPhoto, item.size))
            } else {
                coincideBin = selectedBin == "全部" || item.bin == selectedBin
            }
            let coincideTipo: Bool
            switch filtroDeMedio {
            case .todos: coincideTipo = true
            case .video: coincideTipo = medios[item.id]?.tieneVideo == true || item.size != .zero
            case .audio: coincideTipo = medios[item.id]?.tieneVideo != true && item.size == .zero
            }
            let coincideTexto = palabras.allSatisfy {
                item.name.lowercased().contains($0) || item.url.path.lowercased().contains($0)
            }
            let coincideOffline = !soloMediosOffline || isOffline(item)
            let coincideProxy: Bool
            switch filtroDeProxy {
            case .todos: coincideProxy = true
            case .disponible: coincideProxy = proxyURLs[item.id].map { FileManager.default.fileExists(atPath: $0.path) } == true
            case .ausente: coincideProxy = proxyURLs[item.id].map { FileManager.default.fileExists(atPath: $0.path) } != true
            }
            return coincideBin && coincideTipo && coincideTexto && coincideOffline && coincideProxy
        }
        return filtrados.sorted { izquierda, derecha in
            let comparacion: ComparisonResult
            switch ordenarMedios {
            case .nombre: comparacion = izquierda.name.localizedCaseInsensitiveCompare(derecha.name)
            case .duracion: comparacion = izquierda.duration == derecha.duration ? .orderedSame : (izquierda.duration < derecha.duration ? .orderedAscending : .orderedDescending)
            case .uso: comparacion = usosDelMedio(izquierda.id) == usosDelMedio(derecha.id) ? .orderedSame : (usosDelMedio(izquierda.id) < usosDelMedio(derecha.id) ? .orderedAscending : .orderedDescending)
            }
            if comparacion != .orderedSame { return ordenDeMediosDescendente ? comparacion == .orderedDescending : comparacion == .orderedAscending }
            return izquierda.id.uuidString < derecha.id.uuidString
        }
    }

    func usosDelMedio(_ id: UUID) -> Int {
        montaje.todosLosClips.reduce(into: 0) { total, entrada in
            if entrada.clip.mediaID == id { total += 1 }
        }
    }

    func seleccionarTodosLosClips() {
        let ids = montaje.todosLosClips.map { $0.clip.id }
        selectedClipIDs = Set(ids)
        ordenDeSeleccionClips = ids
        selectedClipID = ids.first
    }

    func invertirSeleccion() {
        let actuales = Set(selectedClipIDs)
        let ids = montaje.todosLosClips.map { $0.clip.id }.filter { !actuales.contains($0) }
        selectedClipIDs = Set(ids)
        ordenDeSeleccionClips = ids
        selectedClipID = ids.first
    }

    func seleccionarClipsDesactivados() {
        let ids = montaje.todosLosClips.filter { !$0.clip.habilitado }.map { $0.clip.id }
        selectedClipIDs = Set(ids)
        ordenDeSeleccionClips = ids
        selectedClipID = ids.first
        status = ids.isEmpty ? "没有已停用的片段。" : "已选中 \(ids.count) 个已停用片段。"
    }

    func seleccionarUsosDelMedio(_ id: UUID) {
        let ids = montaje.todosLosClips.filter { $0.clip.mediaID == id }.map { $0.clip.id }
        selectedClipIDs = Set(ids)
        ordenDeSeleccionClips = ids
        selectedClipID = ids.first
        selectedMediaID = id
        status = "已选中该素材的 \(ids.count) 处使用。"
    }

    func moverAlUso(_ mediaID: UUID, haciaDelante: Bool) {
        let usos = montaje.todosLosClips.filter { $0.clip.mediaID == mediaID }.sorted {
            if $0.clip.inicio == $1.clip.inicio { return $0.clip.id.uuidString < $1.clip.id.uuidString }
            return $0.clip.inicio < $1.clip.inicio
        }
        guard !usos.isEmpty else { return }
        let actual = selectedClipID.flatMap { id in usos.firstIndex(where: { $0.clip.id == id }) }
        let siguiente: Int
        if let actual {
            siguiente = haciaDelante ? (actual + 1) % usos.count : (actual - 1 + usos.count) % usos.count
        } else {
            siguiente = haciaDelante ? 0 : usos.count - 1
        }
        let destino = usos[siguiente].clip
        seleccionarClip(destino.id)
        seek(toFrame: destino.inicio)
    }

    func ajustarVistaASeleccion() {
        let ids = seleccionados()
        let clips = ids.compactMap { montaje.clip($0) }
        guard let primero = clips.map(\.inicio).min(), let ultimo = clips.map(\.fin).max() else { return }
        let duracion = max(1, ultimo - primero)
        let visible = max(180, anchoVisibleDelMontaje - 24)
        timelineScale = min(max(Double(visible) / (Double(duracion) / max(timebase.fps, 1)) * 0.82, 8), 240)
        status = "已将选中片段显示在时间轴内。"
    }

    func aplicarEdicionLote(_ ajustes: AjustesLote, ids: [UUID]? = nil) {
        let objetivos = ids ?? seleccionados()
        let before = snapshot()
        let informe = aplicarLote(objetivos, ajustes: ajustes, en: &montaje)
        guard informe.changed > 0 else {
            status = "没有修改。\(informe.unchanged) 个片段保持原样，\(informe.locked) 个片段已锁定。"
            return
        }
        commit(before: before)
        rebuildPreview(keepPosition: true)
        status = "批量编辑完成。已修改 \(informe.changed) 个，保持原样 \(informe.unchanged) 个，跳过已锁定的 \(informe.locked) 个。"
    }

    var cabezal: Int64 { timebase.frames(segundos: playhead) }

    var duracionEnFrames: Int64 { montaje.duracion }
    var timelineDuration: Double { timebase.segundos(montaje.duracion) }

    var duracionDeOrigenEnFrames: Int64 {
        guard let selectedMedia else { return 0 }
        return max(0, timebase.frames(segundos: selectedMedia.duration))
    }

    var timecodeDelCabezal: String { timebase.timecode(cabezal) }
    var timecodeDeOrigen: String { timebase.timecode(cabezalDeOrigen) }
    var subtituloActivo: Subtitulo? {
        montaje.subtitulos?.first { $0.inicio <= cabezal && cabezal < $0.fin }
    }

    var pistaDeTrabajo: UUID {
        if let pistaActiva, montaje.pista(pistaActiva) != nil { return pistaActiva }
        return montaje.pistas.first { $0.tipo == .video }?.id ?? montaje.pistas[0].id
    }

    func mediaItem(for clip: Clip) -> MediaItem? { media.first { $0.id == clip.mediaID } }

    func medioResuelto(_ id: UUID) -> MedioResuelto? { medios[id] }

    private func firmaDeConformado(_ medios: [UUID: MedioResuelto], timebase: Timebase) -> String {
        let partes = medios.values
            .filter(\.esVFR)
            .sorted { $0.id.uuidString < $1.id.uuidString }
            .map { medio in
                let valores = try? medio.url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                return [
                    medio.id.uuidString,
                    medio.url.standardizedFileURL.path,
                    String(describing: valores?.fileSize),
                    String(describing: valores?.contentModificationDate),
                    String(format: "%.9f", medio.duracion.seconds),
                    String(format: "%.9f", medio.fps)
                ].joined(separator: "|")
            }
        guard !partes.isEmpty else { return "" }
        return partes.joined(separator: ";")
            + "@\(timebase.numerador)/\(timebase.denominador)/\(timebase.dropFrame ? 1 : 0)"
    }

    private func prepararConformadoSiHaceFalta() {
        let timebase = montaje.timebase
        let snapshot = medios
        let pendiente = snapshot.values.contains {
            $0.esVFR && $0.timebaseDeMontaje != timebase
        }
        guard pendiente else {
            tareaDeConformado?.cancel()
            tareaDeConformado = nil
            firmaDeConformadoEnCurso = nil
            return
        }

        let firma = firmaDeConformado(snapshot, timebase: timebase)
        if firmaDeConformadoEnCurso != nil, firmaDeConformadoEnCurso != firma {
            tareaDeConformado?.cancel()
            tareaDeConformado = nil
            firmaDeConformadoEnCurso = nil
        }
        guard tareaDeConformado == nil, firmaDeConformadoFallida != firma else { return }

        firmaDeConformadoEnCurso = firma
        status = "正在将可变帧率素材转换为 \(timebase.nombre)…"
        tareaDeConformado = Task { [weak self] in
            let resultado = await ConformadorVFR.preparar(medios: snapshot, para: timebase)
            guard let self, !Task.isCancelled,
                  self.firmaDeConformadoEnCurso == firma else { return }

            self.firmaDeConformadoEnCurso = nil
            self.tareaDeConformado = nil
            self.firmaDeConformadoFallida = resultado.fallos.isEmpty ? nil : firma
            let wasPlaying = self.isPlaying
            let resumedRate = self.playbackRate != 0 ? self.playbackRate : 1
            self.medios = resultado.medios
            self.ultimoRender = nil
            self.rebuildPreview(keepPosition: true)
            if wasPlaying {
                self.reproducir(a: resumedRate)
            }
            if resultado.fallos.isEmpty {
                self.status = "已准备 \(resultado.conformados) 份定帧率剪辑副本。"
            } else {
                self.status = "部分可变帧率素材未能转换。\(resultado.fallos.joined(separator: "、"))"
            }
        }
    }

    func fijarProxies(_ activar: Bool) {
        guard !generandoProxies else { return }
        proxiesActivos = activar
        if !activar {
            medios = mediosOriginales
            ultimoRender = nil
            cargarMedioEnOrigen(selectedMediaID)
            rebuildPreview(keepPosition: true)
            status = "预览已切换到原始素材。"
            return
        }
        if proxyURLs.count < mediosOriginales.values.filter(\.tieneVideo).count {
            generarProxies()
        } else {
            cargarProxiesEnPreview()
        }
    }

    func generarProxies() {
        guard !generandoProxies else { return }
        let candidatos = mediosOriginales.values.filter(\.tieneVideo)
        guard !candidatos.isEmpty else { status = "没有可生成代理的视频。"; return }
        generandoProxies = true
        proxyProgress = 0
        proxiesActivos = true
        generacionDeProxies += 1
        let generacion = generacionDeProxies
        tareaDeProxies = Task { @MainActor [weak self] in
            guard let self else { return }
            var creados = 0
            var cancelado = false
            for medio in candidatos {
                do {
                    try Task.checkCancellation()
                    let url = try await ProxyService.crear(id: medio.id, origen: medio.url, asset: medio.asset)
                    let proxy = try await MedioResuelto.cargar(id: medio.id, url: url)
                    try Task.checkCancellation()
                    self.proxyURLs[medio.id] = url
                    self.medios[medio.id] = proxy
                    creados += 1
                } catch is CancellationError {
                    cancelado = true
                    break
                } catch {
                    if Task.isCancelled {
                        cancelado = true
                        break
                    }
                    self.status = "无法为「\(medio.url.lastPathComponent)」生成代理。"
                }
                self.proxyProgress = Double(creados) / Double(candidatos.count)
            }
            guard self.generacionDeProxies == generacion else { return }
            self.generandoProxies = false
            self.tareaDeProxies = nil
            let recorte = self.ajustarCacheDeProxiesAlLimite()
            self.ultimoRender = nil
            self.cargarMedioEnOrigen(self.selectedMediaID)
            self.rebuildPreview(keepPosition: true)
            if cancelado || Task.isCancelled {
                self.status = creados == 0
                    ? "已取消生成代理。"
                    : "已取消生成代理，保留已完成的 \(creados) 份。"
            } else {
                self.status = "已生成 \(creados) 份代理。"
            }
            if let recorte { self.status += " · \(recorte)" }
        }
    }

    func cancelarGeneracionDeProxies() {
        guard generandoProxies else { return }
        tareaDeProxies?.cancel()
        status = "正在取消代理生成…"
    }

    private func invalidarGeneracionDeProxies() {
        generacionDeProxies += 1
        tareaDeProxies?.cancel()
        tareaDeProxies = nil
        generandoProxies = false
    }

    func limpiarProxies() {
        guard !generandoProxies else { return }
        let idsEnUso = Set(media.map(\.id))
        let resultado = ProxyService.limpiar(conservando: idsEnUso)
        proxyURLs = proxyURLs.filter { FileManager.default.fileExists(atPath: $0.value.path) }
        guard resultado.archivosEliminados > 0 else {
            status = "没有可清理的代理缓存。"
            return
        }
        status = "已清理 \(resultado.archivosEliminados) 份代理，释放 \(MediaItem.formattedFileSize(resultado.bytesLiberados))。"
    }

    @discardableResult
    func ajustarCacheDeProxiesAlLimite() -> String? {
        let bytes = Int64((max(0, limiteDeProxiesGB) * 1_000_000_000).rounded())
        guard bytes > 0 else { return nil }
        let resultado = ProxyService.aplicarLimite(bytes: bytes, conservando: Set(media.map(\.id)))
        proxyURLs = proxyURLs.filter { FileManager.default.fileExists(atPath: $0.value.path) }
        if resultado.excedeElLimite {
            return "工程代理占用 \(ProxyService.enGigabytes(resultado.bytesRestantes))，缓存上限为 \(ProxyService.enGigabytes(bytes))。正在使用的代理已保留。"
        }
        guard resultado.archivosEliminados > 0 else { return nil }
        return "已清理 \(resultado.archivosEliminados) 份较早的代理，释放 \(ProxyService.enGigabytes(resultado.bytesLiberados))"
    }

    func resumenDeCacheDeProxies() -> String {
        let uso = ProxyService.uso(conservando: Set(media.map(\.id)))
        guard uso.archivos > 0 else { return "缓存为空" }
        return "\(uso.archivos) 份代理 · 共 \(ProxyService.enGigabytes(uso.bytesTotales)) · 可清理 \(ProxyService.enGigabytes(uso.bytesDesalojables))"
    }

    private func cargarProxiesEnPreview() {
        Task {
            medios = mediosOriginales
            for id in mediosOriginales.keys {
                guard let url = proxyURLs[id], let proxy = try? await MedioResuelto.cargar(id: id, url: url) else { continue }
                medios[id] = proxy
            }
            ultimoRender = nil
            cargarMedioEnOrigen(selectedMediaID)
            rebuildPreview(keepPosition: true)
        }
    }

    func anadirBin() {
        let existentes = Set(nombresDeBins)
        var indice = 1
        while existentes.contains("素材箱 \(indice)") { indice += 1 }
        let nombre = "素材箱 \(indice)"
        performEdit(keepPosition: true) {
            if montaje.bins == nil { montaje.bins = [] }
            montaje.bins?.append(MediaBin(nombre: nombre))
        }
        selectedBin = nombre
    }

    func anadirBinInteligente(filtro: String) {
        let limpio = filtro.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpio.isEmpty else { return }
        performEdit(keepPosition: true) {
            if montaje.bins == nil { montaje.bins = [] }
            montaje.bins?.append(MediaBin(nombre: "智能素材箱：\(limpio)", filtro: limpio))
        }
        selectedBin = "智能素材箱：\(limpio)"
        status = "智能素材箱「\(MediaBin.displayFilter(limpio))」会自动收录匹配的素材。"
    }

    func moverMedio(_ id: UUID, aBin bin: String) {
        guard let indice = media.firstIndex(where: { $0.id == id }) else { return }
        performEdit(keepPosition: true) { media[indice].bin = bin }
    }

    func crearGrupoMulticamConMediosVisibles() {
        let fuentes = mediosVisibles.filter { selectedMediaIDs.contains($0.id) && medios[$0.id]?.tieneVideo == true }
        guard fuentes.count >= 2 else {
            status = "请在素材箱选中至少两个视频，再创建多机位组。"
            return
        }
        let grupoID = UUID()
        let inicios = fuentes.map { inicioDeAudio($0) }
        let referencia = inicios.max() ?? 0
        var desfases: [UUID: Int64] = [:]
        for fuente in fuentes {
            let indice = fuentes.firstIndex { $0.id == fuente.id } ?? 0
            desfases[fuente.id] = max(0, timebase.frames(segundos: referencia - inicios[indice]))
        }
        let grupo = GrupoMulticam(
            id: grupoID,
            nombre: "多机位 \((montaje.gruposMulticam?.count ?? 0) + 1)",
            mediaIDs: fuentes.map(\.id),
            sincronizadoPorAudio: inicios.contains { $0 > 0 },
            desfases: desfases
        )
        performEdit(keepPosition: true) {
            if montaje.gruposMulticam == nil { montaje.gruposMulticam = [] }
            montaje.gruposMulticam?.append(grupo)
            for (indice, fuente) in fuentes.enumerated() {
                let pista = Pista(tipo: .video, nombre: "机位 \(indice + 1)")
                montaje.pistas.insert(pista, at: 0)
                var clip = clipDe(fuente, enlace: grupoID)
                let desfase = desfases[fuente.id] ?? 0
                clip.inicio = desfase
                montaje.sobrescribir(clip, enPista: pista.id, en: desfase)
                if indice == 0 { selectedClipID = clip.id }
            }
        }
        status = "已创建多机位组，共 \(fuentes.count) 个机位。"
    }

    func insertarClipMulticam(grupoID: UUID) {
        guard let grupo = montaje.gruposMulticam?.first(where: { $0.id == grupoID }),
              let inicial = grupo.mediaIDs.first else {
            status = "找不到此多机位组。"
            return
        }
        var duracion = Int64.max
        for id in grupo.mediaIDs {
            guard let item = media.first(where: { $0.id == id }) else { continue }
            let desfaseSegundos = timebase.segundos(grupo.desfases[id] ?? 0)
            let disponible = max(0, item.duration - desfaseSegundos)
            duracion = min(duracion, timebase.frames(segundos: disponible))
        }
        guard duracion > 0 else { status = "组内素材不足。"; return }

        let destino = max(0, cabezal)
        let enlace = UUID()
        let multicam = MulticamDeClip(grupoID: grupoID, inicial: inicial)
        performEdit(keepPosition: true) {
            var video = Clip(mediaID: inicial, nombre: grupo.nombre, inicio: destino, duracion: duracion, entradaEnOrigen: 0, enlace: enlace)
            video.multicam = multicam
            montaje.insertar(video, enPista: pistaDeTrabajo, en: destino)
            if let audio = pistaDeAudioParaEnlace() {
                var audioClip = Clip(mediaID: inicial, nombre: grupo.nombre, inicio: destino, duracion: duracion, entradaEnOrigen: 0, enlace: enlace)
                audioClip.multicam = multicam
                montaje.pistas[montaje.indiceDePista(audio)!].clips.append(audioClip)
                montaje.pistas[montaje.indiceDePista(audio)!].ordenar()
            }
            selectedClipID = video.id
        }
        status = "已插入「\(grupo.nombre)」，可在监视器切换机位。"
    }

    func cambiarAnguloMulticam(clipID: UUID, a mediaID: UUID, en frame: Int64) {
        guard let clip = montaje.clip(clipID), let pistaID = montaje.pistaDe(clip: clipID),
              let indice = montaje.indiceDePista(pistaID),
              let indiceClip = montaje.pistas[indice].clips.firstIndex(where: { $0.id == clipID }) else { return }
        performEdit(keepPosition: true) {
            montaje.pistas[indice].clips[indiceClip].multicam?.cambiar(
                en: frame - clip.inicio, a: mediaID
            )
        }
        let nombre = media.first { $0.id == mediaID }?.name ?? "机位"
        status = "\(timebase.timecode(frame)) 起切换至「\(nombre)」。"
    }

    func visorMulticam() -> (clip: Clip, grupo: GrupoMulticam)? {
        guard let clip = selectedClip, let multicam = clip.multicam,
              let grupo = montaje.gruposMulticam?.first(where: { $0.id == multicam.grupoID }) else {
            return nil
        }
        return (clip, grupo)
    }

    func anguloActivoDelVisor(_ visor: (clip: Clip, grupo: GrupoMulticam)) -> UUID? {
        guard let multicam = visor.clip.multicam else { return nil }
        return multicam.medioActivo(en: max(0, cabezal - visor.clip.inicio))
    }

    func aplanarMulticam(clipID: UUID) {
        guard let clip = montaje.clip(clipID), clip.multicam != nil else {
            status = "请先选中多机位片段。"
            return
        }
        var creados: [Clip] = []
        performEdit(keepPosition: true) {
            creados = montaje.aplanarMulticam(clipID: clipID)
        }
        guard !creados.isEmpty else {
            status = "多机位片段中没有可展开的素材。"
            return
        }
        selectedClipID = creados.first?.id
        status = "已将多机位片段展开为 \(creados.count) 个普通片段。"
    }

    func ajustarDesfase(grupoID: UUID, medioID: UUID, delta: Int64) {
        var nuevo: Int64 = 0
        performEdit(keepPosition: true) {
            nuevo = montaje.ajustarDesfase(grupoID: grupoID, medioID: medioID, delta: delta)
        }
        let nombre = media.first { $0.id == medioID }?.name ?? "机位"
        status = "「\(nombre)」偏移 \(timebase.timecode(nuevo))。"
        sincronizarAngulosDelVisor()
    }

    func resincronizarGrupo(grupoID: UUID) {
        guard let indice = montaje.gruposMulticam?.firstIndex(where: { $0.id == grupoID }) else { return }
        let grupo = montaje.gruposMulticam?[indice] ?? GrupoMulticam(nombre: "", mediaIDs: [])
        var iniciosPorMedio: [UUID: Double] = [:]
        for id in grupo.mediaIDs {
            if let item = media.first(where: { $0.id == id }) {
                iniciosPorMedio[id] = inicioDeAudio(item)
            }
        }
        let referencia = iniciosPorMedio.values.max() ?? 0
        var nuevosDesfases: [UUID: Int64] = [:]
        for (id, inicio) in iniciosPorMedio {
            nuevosDesfases[id] = max(0, timebase.frames(segundos: referencia - inicio))
        }
        performEdit(keepPosition: true) {
            montaje.gruposMulticam?[indice].desfases = nuevosDesfases
        }
        status = "已按音频重新同步「\(grupo.nombre)」。"
        sincronizarAngulosDelVisor()
    }

    private(set) var anidando = false

    func crearNido() {
        guard !anidando else { status = "正在渲染嵌套片段，请稍候。"; return }
        let objetivos = seleccionados().compactMap { id -> (pista: UUID, clip: Clip)? in
            guard let clip = montaje.clip(id), !clip.esAjuste, !clip.esTitulo,
                  clip.multicam == nil else { return nil }
            guard let pista = montaje.pistaDe(clip: id) else { return nil }
            return (pista, clip)
        }
        guard objetivos.count >= 2 else {
            status = "请在时间轴上选择至少两个片段进行嵌套。"
            return
        }
        let ordenados = objetivos.map(\.clip).sorted { $0.inicio < $1.inicio }
        let huecos = zip(ordenados, ordenados.dropFirst()).contains { $0.fin != $1.inicio }
        guard !huecos else {
            status = "请选择彼此相邻、中间没有空隙的片段。"
            return
        }
        guard let pista = objetivos.first?.pista, objetivos.allSatisfy({ $0.pista == pista }) else {
            status = "请选择同一条轨道上的片段。"
            return
        }

        let arranque = ordenados.first?.inicio ?? 0
        var interior = LineaDeTiempo.nueva(timebase: timebase)
        interior.pistas = montaje.pistas.map { original in
            var copia = original
            copia.clips = original.clips.compactMap { clip in
                guard objetivos.contains(where: { $0.clip.id == clip.id }) else { return nil }
                var rebasado = clip
                rebasado.inicio -= arranque
                return rebasado
            }
            copia.ordenar()
            return copia
        }
        let duracionDelNido = ordenados.last?.fin ?? arranque
        let duracion = duracionDelNido - arranque
        guard duracion > 0 else { return }

        let nidoID = UUID()
        let nombre = "嵌套片段 \(media.count + 1)"
        anidando = true
        status = "正在渲染嵌套片段…"

        Task {
            do {
                let url = try await ServicioDeNidos.renderizar(interior, medios: medios, id: nidoID)
                let medio = try await MedioResuelto.cargar(id: nidoID, url: url)
                let item = MediaItem(id: nidoID, url: url, duration: medio.duracion.seconds,
                                     size: medio.tamanoVisible, fileSize: 0, frameRate: medio.fps)
                let ids = Set(objetivos.map(\.clip.id))
                await MainActor.run {
                    media.append(item)
                    mediosOriginales[nidoID] = medio
                    medios[nidoID] = medio
                    prepararMiniatura(medio)
                    performEdit(keepPosition: true) {
                        for i in montaje.pistas.indices {
                            montaje.pistas[i].clips.removeAll { ids.contains($0.id) }
                        }
                        var nido = Clip(
                            mediaID: nidoID, nombre: nombre,
                            inicio: arranque, duracion: duracion, entradaEnOrigen: 0
                        )
                        nido.nido = interior
                        if let indice = montaje.indiceDePista(pista) {
                            montaje.pistas[indice].clips.append(nido)
                            montaje.pistas[indice].ordenar()
                        }
                        selectedClipID = nido.id
                        selectedClipIDs = [nido.id]
                    }
                    anidando = false
                    status = "已创建「\(nombre)」，共 \(duracion) 帧。双击可展开原片段。"
                }
            } catch {
                await MainActor.run {
                    anidando = false
                    status = "无法渲染嵌套片段。请检查素材是否在线以及磁盘空间是否充足。"
                }
            }
        }
    }

    func desanidar(clipID: UUID) {
        guard let nido = montaje.clip(clipID), let interior = nido.nido,
              let pista = montaje.pistaDe(clip: clipID),
              let indice = montaje.indiceDePista(pista) else { return }
        performEdit(keepPosition: true) {
            montaje.pistas[indice].clips.removeAll { $0.id == clipID }
            for original in interior.pistas {
                let destino = montaje.pistas[indice].tipo == original.tipo ? indice : indice
                var clipsRebasados: [Clip] = []
                for clip in original.clips {
                    var rebasado = clip
                    rebasado.inicio += nido.inicio
                    clipsRebasados.append(rebasado)
                }
                montaje.pistas[destino].clips.append(contentsOf: clipsRebasados)
                montaje.pistas[destino].ordenar()
            }
        }
        status = "已展开嵌套片段，恢复了原片段的位置。"
    }

    func esNido(_ clip: Clip) -> Bool { clip.nido != nil }

    func reRenderizarNido(clipID: UUID) async {
        guard let nido = montaje.clip(clipID), let interior = nido.nido else { return }
        anidando = true
        status = "正在重新渲染嵌套片段…"
        do {
            let url = try await ServicioDeNidos.renderizar(interior, medios: medios, id: nido.mediaID)
            let medio = try await MedioResuelto.cargar(id: nido.mediaID, url: url)
            await MainActor.run {
                mediosOriginales[nido.mediaID] = medio
                medios[nido.mediaID] = medio
                anidando = false
                rebuildPreview(keepPosition: true)
                status = "嵌套片段已重新渲染。"
            }
        } catch {
            await MainActor.run {
                anidando = false
                status = "无法重新渲染嵌套片段。请检查素材是否在线以及磁盘空间是否充足。"
            }
        }
    }

    func anadirTitulo() {
        let pista = pistaDeTrabajo
        let inicio = max(0, cabezal)
        let duracion = timebase.frames(segundos: 5)
        performEdit(keepPosition: true) {
            var titulo = Clip(mediaID: UUID(), nombre: "标题", inicio: inicio, duracion: duracion, entradaEnOrigen: 0)
            titulo.esTitulo = true
            titulo.titulo = TituloDeClip(texto: "标题", posicionY: 0.5)
            montaje.sobrescribir(titulo, enPista: pista, en: inicio)
            selectedClipID = titulo.id
            selectedClipIDs = [titulo.id]
        }
        status = "已添加标题，可在属性面板编辑。"
    }

    func anadirImagen() {
        let panel = NSOpenPanel()
        panel.title = "添加图片"
        panel.prompt = "添加"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let pista = pistaDeTrabajo
        let inicio = max(0, cabezal)
        let duracion = timebase.frames(segundos: 5)
        performEdit(keepPosition: true) {
            var titulo = Clip(mediaID: UUID(), nombre: url.lastPathComponent, inicio: inicio, duracion: duracion, entradaEnOrigen: 0)
            titulo.esTitulo = true
            titulo.titulo = TituloDeClip(
                texto: "", posicionX: 0.5, posicionY: 0.5,
                forma: .imagen, ancho: 0.2, alto: 0.3,
                rutaDeImagen: url.path
            )
            montaje.sobrescribir(titulo, enPista: pista, en: inicio)
            selectedClipID = titulo.id
            selectedClipIDs = [titulo.id]
        }
        status = "已添加图片，可在属性面板调整大小和位置。"
    }

    func fijarTitulo(_ id: UUID, _ mutacion: (inout TituloDeClip) -> Void) {
        guard let indice = montaje.indiceDeClip(id) else { return }
        performEdit(keepPosition: true) {
            guard var titulo = montaje.pistas[indice.0].clips[indice.1].titulo else { return }
            mutacion(&titulo)
            montaje.pistas[indice.0].clips[indice.1].titulo = titulo
        }
    }

    func reproductorDelAngulo(_ medioID: UUID) -> AVPlayer? {
        if let existente = reproductoresDeAngulos[medioID] { return existente }
        guard let source = (proxiesActivos ? medios : mediosOriginales)[medioID] else { return nil }
        let reproductor = AVPlayer(playerItem: AVPlayerItem(asset: source.asset))
        reproductor.isMuted = true
        reproductoresDeAngulos[medioID] = reproductor
        return reproductor
    }

    func prepararVisorMultiAngulo(_ visor: (clip: Clip, grupo: GrupoMulticam)) {
        let clipInicio = visor.clip.inicio
        for id in visor.grupo.mediaIDs {
            guard let reproductor = reproductorDelAngulo(id) else { continue }
            let tiempoDeGrupo = max(clipInicio, cabezal)
            let posicion = visor.grupo.posicionDeAngulo(id, enTiempoDeGrupo: tiempoDeGrupo)
            reproductor.seek(
                to: CMTime(seconds: timebase.segundos(posicion), preferredTimescale: 600),
                toleranceBefore: .zero, toleranceAfter: .zero
            )
            if isPlaying { reproductor.play(); reproductor.rate = playbackRate }
        }
        arrancarTemporizadorDeAngulos()
    }

    func sincronizarAngulosDelVisor() {
        guard let visor = visorMulticam() else { return }
        let tiempoDeGrupo = max(visor.clip.inicio, cabezal)
        for (id, reproductor) in reproductoresDeAngulos {
            let posicion = visor.grupo.posicionDeAngulo(id, enTiempoDeGrupo: tiempoDeGrupo)
            reproductor.seek(
                to: CMTime(seconds: timebase.segundos(posicion), preferredTimescale: 600),
                toleranceBefore: .zero, toleranceAfter: .zero
            )
        }
    }

    private func arrancarTemporizadorDeAngulos() {
        temporizadorDeAngulos?.invalidate()
        let objetivo = generacionDelVisor
        temporizadorDeAngulos = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard self.generacionDelVisor == objetivo, self.isPlaying else { return }
                self.recorregirAngulosDelVisor()
            }
        }
    }

    private func recorregirAngulosDelVisor() {
        guard let visor = visorMulticam() else { return }
        let cabezalActual = self.cabezal
        let tiempoDeGrupo = max(visor.clip.inicio, cabezalActual)
        let tolerancia = timebase.tiempo(2) // dos frames: la re-corrección no debe ser visible
        for (id, reproductor) in reproductoresDeAngulos {
            let posicion = visor.grupo.posicionDeAngulo(id, enTiempoDeGrupo: tiempoDeGrupo)
            let esperada = CMTime(seconds: timebase.segundos(posicion), preferredTimescale: 600)
            let actual = reproductor.currentTime()
            let deriva = CMTime(seconds: max(0, abs(CMTimeGetSeconds(actual) - CMTimeGetSeconds(esperada))), preferredTimescale: 600)
            if CMTimeCompare(deriva, tolerancia) > 0 {
                reproductor.seek(to: esperada, toleranceBefore: .zero, toleranceAfter: .zero)
            }
        }
    }

    func reproducirAngulosDelVisor(rate: Float) {
        for reproductor in reproductoresDeAngulos.values {
            if rate == 0 { reproductor.pause() } else { reproductor.play(); reproductor.rate = rate }
        }
    }

    func liberarVisorMultiAngulo() {
        temporizadorDeAngulos?.invalidate()
        temporizadorDeAngulos = nil
        generacionDelVisor += 1
        for reproductor in reproductoresDeAngulos.values { reproductor.pause() }
        reproductoresDeAngulos.removeAll()
    }

    private func inicioDeAudio(_ item: MediaItem) -> Double {
        guard let muestras = formasDeOnda[item.id], let indice = muestras.firstIndex(where: { $0 > 0.08 }), !muestras.isEmpty else {
            return 0
        }
        return Double(indice) / Double(muestras.count) * item.duration
    }

    func miniatura(for item: MediaItem) -> CGImage? { miniaturas[item.id] }

    func miniatura(for clip: Clip) -> CGImage? {
        guard let item = mediaItem(for: clip) else { return nil }
        return miniaturas[item.id]
    }

    func formaDeOnda(for clip: Clip) -> [Float]? { formasDeOnda[clip.mediaID] }

    private func prepararMiniatura(_ medio: MedioResuelto) {
        Task { [weak self] in
            guard let imagen = await MedioResuelto.miniatura(medio) else { return }
            guard let self else { return }
            self.miniaturas[medio.id] = imagen
        }
    }

    private func prepararFormaDeOnda(_ medio: MedioResuelto) {
        let url = medio.url
        let id = medio.id
        Task { [weak self] in
            guard let forma = await MedioResuelto.formaDeOnda(url: url), let self else { return }
            self.formasDeOnda[id] = forma
            if self.montaje.pistasDeAudio.contains(where: \.duckingActivo), let current = self.player.currentItem {
                let render = ConstructorDeMontaje.construir(
                    self.montaje, medios: self.medios, reutilizando: self.ultimoRender,
                    formasDeOnda: self.formasDeOnda
                )
                current.audioMix = render.mezclaDeAudio
            }
        }
    }

    func duracionDelMedio(_ id: UUID) -> Int64 {
        guard let item = media.first(where: { $0.id == id }) else { return 0 }
        return timebase.frames(segundos: item.duration)
    }

    func duracionDelMedio(deClip clip: Clip) -> Int64 {
        if clip.esTitulo || mediaItem(for: clip)?.isPhoto == true { return timebase.frames(segundos: 600) }
        return duracionDelMedio(clip.mediaID)
    }

    func cargarMedioEnOrigen(_ id: UUID?) {
        guard let id, let medio = medios[id], media.contains(where: { $0.id == id }) else {
            sourceMediaID = nil
            sourcePlayer.pause()
            observeSourceItemEnd(nil)
            sourcePlayer.replaceCurrentItem(with: nil)
            cabezalDeOrigen = 0
            isPlayingOrigen = false
            return
        }

        let limite = duracionDeOrigenEnFrames
        let posicion = min(max(entradaDeOrigen[id] ?? 0, 0), limite)
        sourcePlayer.pause()
        sourceMediaID = id
        let sourceItem = AVPlayerItem(asset: medio.asset)
        observeSourceItemEnd(sourceItem)
        sourcePlayer.replaceCurrentItem(with: sourceItem)
        cabezalDeOrigen = posicion
        sourcePlayer.seek(
            to: timebase.tiempo(posicion),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
        isPlayingOrigen = false
    }

    func seekOrigen(toFrame frame: Int64) {
        let destino = max(0, min(frame, duracionDeOrigenEnFrames))
        cabezalDeOrigen = destino
        sourcePlayer.seek(
            to: timebase.tiempo(destino),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
    }

    func stepFrameOrigen(_ direction: Int) {
        seekOrigen(toFrame: cabezalDeOrigen + Int64(direction))
    }

    func togglePlaybackOrigen() {
        guard sourcePlayer.currentItem != nil else { return }
        if sourcePlayer.rate == 0 && sourcePlayer.timeControlStatus == .paused {
            if cabezalDeOrigen >= duracionDeOrigenEnFrames { seekOrigen(toFrame: 0) }
            sourcePlayer.play()
            isPlayingOrigen = true
        } else {
            sourcePlayer.pause()
            isPlayingOrigen = false
        }
    }

    private func hostWindowForSheet() -> NSWindow? {
        let candidate = NSApp.keyWindow ?? NSApp.mainWindow ?? NSApp.windows.first { $0.isVisible && !$0.isSheet }
        return candidate?.sheetParent ?? candidate
    }

    private func presentFilePanel(_ panel: NSSavePanel, onAccept: @escaping @MainActor () -> Void) {
        guard let window = hostWindowForSheet() else {
            if panel.runModal() == .OK { onAccept() }
            return
        }
        if window.attachedSheet != nil {
            Task { @MainActor in
                for _ in 0..<40 where window.attachedSheet != nil {
                    try? await Task.sleep(for: .milliseconds(25))
                }
                let target = window.attachedSheet ?? window
                panel.beginSheetModal(for: target) { response in
                    if response == .OK { onAccept() }
                }
            }
            return
        }
        panel.beginSheetModal(for: window) { response in
            if response == .OK { onAccept() }
        }
    }

    func importMedia() {
        let panel = NSOpenPanel()
        panel.title = "导入素材"
        panel.prompt = "导入"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.movie, .audio, .image]
        presentFilePanel(panel) { self.importURLs(panel.urls) }
    }

    func importarSubtitulos() {
        let panel = NSOpenPanel()
        panel.title = "导入字幕"
        panel.prompt = "导入"
        panel.allowedContentTypes = [UTType(filenameExtension: "srt") ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try importarSubtitulos(Data(contentsOf: url))
        } catch {
            if let subtitleError = error as? SubtitulosError {
                status = subtitleError.localizedDescription
            } else {
                status = "无法读取字幕文件。请确认文件可访问后重试。"
            }
        }
    }

    func importarSubtitulos(_ datos: Data) throws {
        let cues = try SubtitulosService.leerSRT(datos, timebase: timebase)
        performEdit(keepPosition: true) { montaje.subtitulos = cues }
        status = "已导入 \(cues.count) 条字幕。"
    }

    func exportarSubtitulos() {
        guard let subtitulos = montaje.subtitulos, !subtitulos.isEmpty else {
            status = "没有可导出的字幕。"
            return
        }
        let panel = NSSavePanel()
        panel.title = "导出字幕"
        panel.prompt = "导出"
        panel.nameFieldStringValue = "\(projectName).srt"
        panel.allowedContentTypes = [UTType(filenameExtension: "srt") ?? .text]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SubtitulosService.escribirSRTValidado(subtitulos, timebase: timebase).write(to: url, atomically: true, encoding: .utf8)
            status = "字幕已导出。"
        } catch {
            status = "无法导出字幕。"
        }
    }

    func quitarSilencios() {
        guard !midiendoSilencios else { return }
        guard montaje.duracion > 0 else { status = "没有可裁切的片段。"; return }

        midiendoSilencios = true
        status = "正在检测音频中的静音段…"
        let timeline = montaje
        let revision = documentRevision
        let waveforms = formasDeOnda
        Task {
            do {
                let sources = (mediosOriginales.isEmpty ? medios : mediosOriginales).mapValues(\.url)
                let salida = try await SonoridadMedia.measureTimeline(timeline, sourceURLs: sources, waveforms: waveforms)
                let tramos = DetectorDeSilencios.silencios(
                    curva: salida.curva,
                    pasoEnSegundos: MedidorDeSonoridad.pasoDeLaCurva,
                    integrada: salida.medida.integrada
                )
                if revision == documentRevision {
                    aplicarSilencios(tramos)
                } else {
                    status = "剪辑已更改，请重新检测静音段。"
                }
            } catch {
                status = "无法分析音频。请检查素材是否在线，并确认片段包含可播放的声音。"
            }
            midiendoSilencios = false
        }
    }

    private func aplicarSilencios(_ tramos: [TramoDeSilencio]) {
        guard !tramos.isEmpty else { status = "没有可移除的静音段。"; return }

        let rangos = tramos.map { tramo in
            (desde: timebase.frames(segundos: tramo.desde), hasta: timebase.frames(segundos: tramo.hasta))
        }.filter { $0.hasta > $0.desde }
        guard !rangos.isEmpty else { status = "静音段不足一帧。"; return }

        let quitado = rangos.reduce(Int64(0)) { $0 + ($1.hasta - $1.desde) }

        performEdit(keepPosition: true) {
            montaje.extraerRangos(rangos)
            var acumulado: Int64 = 0
            var nuevos: [Marcador] = []
            for rango in rangos.sorted(by: { $0.desde < $1.desde }) {
                nuevos.append(Marcador(
                    frame: rango.desde - acumulado,
                    nombre: "已移除静音",
                    etiqueta: .amarillo
                ))
                acumulado += rango.hasta - rango.desde
            }
            montaje.marcadores.append(contentsOf: nuevos)
        }
        status = "已移除 \(rangos.count) 段静音，缩短 \(timebase.timecode(quitado))。按 ⌘Z 可撤销。"
    }
    func editarSubtitulo(_ id: UUID, texto: String) {
        guard let indice = montaje.subtitulos?.firstIndex(where: { $0.id == id }),
              montaje.subtitulos?[indice].texto != texto else { return }
        performEdit(keepPosition: true) { montaje.subtitulos?[indice].texto = texto }
    }

    func eliminarSubtitulo(_ id: UUID) {
        guard montaje.subtitulos?.contains(where: { $0.id == id }) == true else { return }
        performEdit(keepPosition: true) { montaje.subtitulos?.removeAll { $0.id == id } }
    }

    func agregarSubtitulo() {
        guard duracionEnFrames > 0 else {
            status = "先添加一段素材，再在播放位置添加字幕。"
            return
        }
        let inicio = min(cabezal, duracionEnFrames - 1)
        let fin = min(duracionEnFrames, inicio + timebase.frames(segundos: 3))
        performEdit(keepPosition: true) {
            if montaje.subtitulos == nil { montaje.subtitulos = [] }
            montaje.subtitulos?.append(Subtitulo(inicio: inicio, fin: fin, texto: "新字幕"))
        }
    }

    @discardableResult
    func desplazarSubtitulos(frames: Int64) -> Bool {
        guard let actuales = montaje.subtitulos, !actuales.isEmpty, frames != 0 else { return false }
        do {
            let nuevos = try SubtitulosService.desplazar(actuales, frames: frames)
            performEdit(keepPosition: true) { montaje.subtitulos = nuevos }
            status = "已将 \(nuevos.count) 条字幕偏移 \(frames) 帧。"
            return true
        } catch {
            status = error.localizedDescription
            return false
        }
    }

    func setSubtitleTiming(_ id: UUID, start: Int64, end: Int64) {
        guard duracionEnFrames > 0,
              let index = montaje.subtitulos?.firstIndex(where: { $0.id == id }) else { return }
        let first = min(max(0, start), duracionEnFrames - 1)
        let last = min(max(first + 1, end), duracionEnFrames)
        if trimSnapshot == nil {
            performEdit(keepPosition: true) {
                montaje.subtitulos?[index].inicio = first
                montaje.subtitulos?[index].fin = last
            }
        } else {
            montaje.subtitulos?[index].inicio = first
            montaje.subtitulos?[index].fin = last
        }
    }

    func aplicarEstiloDeSubtitulo(_ id: UUID, estilo: EstiloDeSubtitulo) {
        guard let index = montaje.subtitulos?.firstIndex(where: { $0.id == id }) else { return }
        performEdit(keepPosition: true) {
            if let existing = montaje.estilosDeSubtitulo.firstIndex(where: { $0.nombre == estilo.nombre }) {
                montaje.estilosDeSubtitulo[existing] = estilo
            } else {
                montaje.estilosDeSubtitulo.append(estilo)
            }
            montaje.subtitulos?[index].estilo = estilo.nombre
        }
    }

    @discardableResult
    public func importURLs(_ urls: [URL], appendToTimeline: Bool = true, audioTrack: UUID? = nil) -> Task<Void, Never>? {
        guard !isImporting, !isOpening, !urls.isEmpty else { return nil }
        var seen = Set(media.map { $0.sourceURL.standardizedFileURL })
        let unique = urls.filter { $0.isFileURL && seen.insert($0.standardizedFileURL).inserted }
        guard !unique.isEmpty else {
            status = "这些素材已在素材箱中。"
            return nil
        }
        isImporting = true
        importProgress = 0
        return Task {
            defer { isImporting = false }
            var loaded: [(MediaItem, MedioResuelto?)] = []
            var failures: [String] = []
            for (index, url) in unique.enumerated() {
                status = "正在读取「\(url.lastPathComponent)」…"
                defer { importProgress = Double(index + 1) / Double(unique.count) }
                do {
                    loaded.append(try await prepareSource(url))
                } catch {
                    failures.append(url.lastPathComponent)
                }
            }
            guard !loaded.isEmpty else {
                status = "未能导入「\(failures.joined(separator: "、"))」。请检查文件格式和读取权限。"
                return
            }
            publishSources(loaded, appendToTimeline: appendToTimeline, audioTrack: audioTrack)
            let skipped = failures.isEmpty ? "" : "。无法读取「\(failures.joined(separator: "、"))」。"
            status = "已导入 \(loaded.count) 份素材\(skipped)"
        }
    }

    public func appendPhotos(_ photos: [(MediaID, URL, String)]) async {
        guard !isImporting, !isOpening else {
            status = "请等当前素材处理完成，再添加照片。"
            return
        }
        let revision = documentRevision
        isImporting = true
        defer { isImporting = false }
        var prepared: [(MediaItem, MedioResuelto?)] = []
        for (id, url, name) in photos {
            if let item = media.first(where: { $0.id == id.rawValue }), let source = medios[id.rawValue] {
                prepared.append((item, source))
            } else if let photo = try? await preparePhoto(id: id.rawValue, localURL: url, originalURL: url, name: name) {
                prepared.append(photo)
            }
        }
        guard revision == documentRevision, !prepared.isEmpty else {
            status = "无法将照片加入剪辑。请检查作品是否可读。"
            return
        }
        publishSources(prepared, appendToTimeline: true, audioTrack: nil)
        if prepared.count < photos.count {
            status = "已添加 \(prepared.count) 张照片，其余照片暂时无法读取。"
        }
    }

    public func appendPhoto(_ photo: ImportedMedia, name: String) async {
        guard photo.kind == .photo else { return }
        await appendPhotos([(photo.id, photo.sourceURL, name)])
    }

    private func preparePhoto(id: UUID, localURL: URL, originalURL: URL, name: String) async throws -> (MediaItem, MedioResuelto) {
        let cache = draftDirectory.deletingLastPathComponent().appendingPathComponent("NovaCutStillFrames", isDirectory: true)
        let file = try await StillPhotoVideo.prepare(from: localURL, in: cache)
        let frame = try await MedioResuelto.cargar(id: id, url: file)
        let item = try imageItem(id: id, localURL: localURL, originalURL: originalURL, name: name)
        return (item, frame)
    }

    private func prepareSource(_ original: URL) async throws -> (MediaItem, MedioResuelto?) {
        let scoped = original.startAccessingSecurityScopedResource()
        defer { if scoped { original.stopAccessingSecurityScopedResource() } }

        let name = original.deletingPathExtension().lastPathComponent
        let format = original.pathExtension.lowercased()
        if ["jpg", "jpeg", "png", "heic", "mov", "mp4", "m4v"].contains(format) {
            if format != "m4v" {
                guard let imported = await library.importFiles([original]).first else {
                    throw MediaImportError.notPlayable
                }
                let local = try imported.get()
                if local.kind == .photo {
                    let photo = try await preparePhoto(id: local.id.rawValue, localURL: local.sourceURL, originalURL: original, name: name)
                    return (photo.0, photo.1)
                }
                return try await prepareAVSource(id: local.id.rawValue, url: local.sourceURL, original: original, name: name)
            }
        }

        // Audio and the additional native video container live in the editor's local media store.
        let id = UUID()
        let store = draftDirectory.deletingLastPathComponent().appendingPathComponent("NovaCutMedia", isDirectory: true)
        try FileManager.default.createDirectory(at: store, withIntermediateDirectories: true)
        let copy = store.appendingPathComponent(id.uuidString).appendingPathExtension(format)
        try FileManager.default.copyItem(at: original, to: copy)
        do {
            return try await prepareAVSource(id: id, url: copy, original: original, name: name)
        } catch {
            try? FileManager.default.removeItem(at: copy)
            throw error
        }
    }

    private func prepareAVSource(id: UUID, url: URL, original: URL, name: String) async throws -> (MediaItem, MedioResuelto?) {
        let resolved = try await MedioResuelto.cargar(id: id, url: url)
        let seconds = resolved.duracion.seconds
        guard seconds.isFinite, seconds > 0, seconds <= 600,
              resolved.tieneVideo || resolved.tieneAudio else { throw MediaImportError.invalidDuration }
        let oriented = resolved.tamanoNatural.applying(resolved.transformacionPreferida)
        let size = CGSize(width: abs(oriented.width), height: abs(oriented.height))
        let bytes = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        return (MediaItem(id: id, url: url, duration: seconds, size: size, fileSize: Int64(bytes),
                          frameRate: resolved.fps, variableFrameRate: resolved.esVFR,
                          displayName: name, sourceURL: original), resolved)
    }

    var originalSoundTrack: Pista? { montaje.pistasDeAudio.first }
    var musicTrack: Pista? { montaje.pistasDeAudio.dropFirst().first }

    func displayTrackName(_ track: Pista) -> String {
        let name = track.nombre
        if let number = Int(name.dropFirst()) {
            return (track.tipo == .video ? "视频 " : "音频 ") + "\(number)"
        }
        return name
    }

    func addPracticeExample() {
        guard montaje.duracion == 0, !isImporting else { return }
        let directory = draftDirectory.deletingLastPathComponent().appendingPathComponent("NovaCutExample", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
            let examples: [(String, CGFloat, CGFloat, CGFloat)] = [
                ("向日葵", 0.87, 0.53, 0.18),
                ("晚霞", 0.58, 0.29, 0.44),
                ("山谷", 0.25, 0.48, 0.46),
            ]
            let urls = try examples.map { label, red, green, blue -> URL in
                let url = directory.appendingPathComponent(label).appendingPathExtension("png")
                guard let context = CGContext(data: nil, width: 640, height: 360, bitsPerComponent: 8,
                                              bytesPerRow: 0, space: space,
                                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
                      let gradient = CGGradient(colorsSpace: space, colors: [
                        CGColor(red: red, green: green, blue: blue, alpha: 1),
                        CGColor(red: red * 0.45, green: green * 0.45, blue: blue * 0.45, alpha: 1),
                      ] as CFArray, locations: [0, 1]) else {
                    throw MediaImportError.notPlayable
                }
                context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 640, y: 360), options: [])
                context.setFillColor(CGColor(red: 1, green: 0.86, blue: 0.62, alpha: 0.95))
                context.fillEllipse(in: CGRect(x: 390, y: 184, width: 86, height: 86))
                context.setFillColor(CGColor(red: red * 0.32, green: green * 0.40, blue: blue * 0.37, alpha: 1))
                context.move(to: .zero)
                context.addLines(between: [.zero, CGPoint(x: 0,y: 40), CGPoint(x: 187,y: 166),
                                           CGPoint(x: 322,y: 85), CGPoint(x: 535,y: 148), CGPoint(x: 640,y: 90),
                                           CGPoint(x: 640,y: 0)])
                context.closePath()
                context.fillPath()
                guard let image = context.makeImage(),
                      let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
                    throw MediaImportError.notPlayable
                }
                CGImageDestinationAddImage(destination, image, nil)
                guard CGImageDestinationFinalize(destination) else { throw MediaImportError.notPlayable }
                return url
            }
            importURLs(urls)
        } catch {
            status = "无法打开快速体验示例。请检查可用空间。"
        }
    }

    func addMusic(_ assetID: String) {
        guard let url = Bundle.main.url(forResource: assetID, withExtension: "m4a", subdirectory: "Music") else {
            status = "无法读取这首内置配乐。"
            return
        }
        Task {
            await placeAudio(at: url, label: BuiltInMemoryTemplateCatalog.musicDisplayTitle(for: assetID), voice: false)
        }
    }

    func addLocalMusic() {
        let panel = NSOpenPanel()
        panel.title = "添加本地配乐"
        panel.prompt = "添加"
        panel.allowedContentTypes = [.audio]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task { await placeAudio(at: url, label: url.deletingPathExtension().lastPathComponent, voice: false) }
    }

    func setVoiceClarity(_ enabled: Bool) {
        guard let music = musicTrack, let source = originalSoundTrack,
              let index = montaje.indiceDePista(music.id) else { return }
        let narration = montaje.pistasDeAudio.dropFirst(2).first
        let sidechain = (narration?.clips.isEmpty == false ? narration?.id : nil) ?? source.id
        performEdit(keepPosition: true) {
            montaje.pistas[index].ducking = enabled
            montaje.pistas[index].fuenteDeDucking = sidechain
        }
    }

    func toggleVoiceRecording() {
        if isRecording {
            stopVoiceRecording()
            return
        }
        startVoiceRecording {
            switch AVCaptureDevice.authorizationStatus(for: .audio) {
            case .authorized: return true
            case .notDetermined: return await AVCaptureDevice.requestAccess(for: .audio)
            default: return false
            }
        }
    }

    @discardableResult
    func startVoiceRecording(authorize: @escaping @MainActor () async -> Bool) -> Task<Void, Never>? {
        startVoiceRecording(authorize: authorize, beginCapture: Self.beginLocalVoiceCapture)
    }

    @discardableResult
    func stopVoiceRecording() -> Task<Void, Never>? {
        guard let capture = voiceCapture else { return nil }
        capture.stop()
        voiceCapture = nil
        isRecording = false
        return Task {
            defer { try? FileManager.default.removeItem(at: capture.url) }
            await placeAudio(at: capture.url, label: "旁白录音", voice: true, atFrame: capture.frame)
        }
    }

    @discardableResult
    func startVoiceRecording(
        authorize: @escaping @MainActor () async -> Bool,
        beginCapture: @escaping @MainActor (URL) throws -> (@MainActor () -> Void)?
    ) -> Task<Void, Never>? {
        guard !isRequestingMicrophone, !isRecording else { return nil }
        guard montaje.duracion > 0 else {
            status = "先添加视频或照片，再录制旁白。"
            return nil
        }
        let revision = documentRevision
        isRequestingMicrophone = true
        let request = Task {
            defer {
                microphoneRequest = nil
                isRequestingMicrophone = false
            }
            let authorized = await authorize()
            guard !Task.isCancelled, revision == documentRevision else { return }
            guard authorized else {
                status = "麦克风未获授权。可在系统设置中允许访问后重试。"
                return
            }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString).appendingPathExtension("m4a")
            do {
                guard let stop = try beginCapture(url) else {
                    status = "未找到麦克风。连接麦克风后可重新录制，也可导入本地录音。"
                    return
                }
                voiceCapture = (url, cabezal, stop)
                isRecording = true
                status = "正在录制旁白。点按「结束录音」即可放入时间轴。"
            } catch {
                try? FileManager.default.removeItem(at: url)
                status = "无法开始录音。请检查麦克风连接后重试。"
            }
        }
        microphoneRequest = request
        return request
    }

    private static func beginLocalVoiceCapture(at url: URL) throws -> (@MainActor () -> Void)? {
        guard AVCaptureDevice.default(for: .audio) != nil else { return nil }
        let capture = try AVAudioRecorder(url: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 48_000,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ])
        guard capture.prepareToRecord(), capture.record() else { throw MediaImportError.notPlayable }
        return { capture.stop() }
    }

    func placeAudio(at url: URL, label: String, voice: Bool, atFrame: Int64? = nil) async {
        let target = voice ? montaje.pistasDeAudio.dropFirst(2).first : musicTrack
        guard let target, !target.bloqueada else {
            status = "请先解锁要添加录音或配乐的音轨。"
            return
        }
        guard montaje.duracion > 0 else {
            status = "先添加视频或照片，再添加声音。"
            return
        }
        let revision = documentRevision
        let insertion = voice ? min(atFrame ?? cabezal, max(0, montaje.duracion - 1)) : 0
        do {
            let (file, resolved) = try await prepareSource(url)
            guard let resolved, resolved.tieneAudio, !resolved.tieneVideo else { throw MediaImportError.noTracks }
            let item = MediaItem(id: file.id, url: file.url, duration: file.duration, size: .zero,
                                 fileSize: file.fileSize, displayName: label, sourceURL: file.sourceURL)
            let space = max(0, montaje.duracion - insertion)
            guard revision == documentRevision, space > 0,
                  let index = montaje.indiceDePista(target.id) else {
                try? FileManager.default.removeItem(at: file.url)
                status = "剪辑已发生变化，请重新添加音频。"
                return
            }
            medios[resolved.id] = resolved
            mediosOriginales[resolved.id] = resolved
            prepararFormaDeOnda(resolved)
            performEdit(keepPosition: true) {
                media.append(item)
                var clip = clipDe(item)
                clip.duracion = min(clip.duracion, space)
                montaje.sobrescribir(clip, enPista: target.id, en: insertion)
                if voice, let music = musicTrack, music.duckingActivo, let musicIndex = montaje.indiceDePista(music.id) {
                    montaje.pistas[musicIndex].fuenteDeDucking = target.id
                }
                pistaActiva = montaje.pistas[index].id
                selectedClipID = clip.id
            }
            status = voice ? "旁白已放入时间轴。" : "配乐已放入时间轴，可拖动边缘调整。"
        } catch {
            status = "无法读取音频。现有时间轴仍保留。"
        }
    }

    private func imageItem(id: UUID, localURL: URL, originalURL: URL, name: String) throws -> MediaItem {
        guard let source = CGImageSourceCreateWithURL(localURL as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 192
              ] as CFDictionary) else { throw MediaImportError.notPlayable }
        let orientation = properties[kCGImagePropertyOrientation] as? Int ?? 1
        let isTransposed = (5...8).contains(orientation)
        let size = CGSize(width: isTransposed ? height : width, height: isTransposed ? width : height)
        let bytes = try localURL.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        miniaturas[id] = image
        return MediaItem(id: id, url: localURL, duration: 3, size: size, fileSize: Int64(bytes),
                         displayName: name, sourceURL: originalURL, isPhoto: true)
    }

    private func publishSources(_ items: [(MediaItem, MedioResuelto?)], appendToTimeline: Bool, audioTrack: UUID?) {
        for (_, source) in items {
            guard let source else { continue }
            mediosOriginales[source.id] = source
            medios[source.id] = source
            if miniaturas[source.id] == nil { prepararMiniatura(source) }
            if source.tieneAudio { prepararFormaDeOnda(source) }
        }
        performEdit(keepPosition: true) {
            let incoming = items.map { $0.0 }
            media.append(contentsOf: incoming.filter { item in !media.contains { $0.id == item.id } })
            selectedMediaID = incoming.last?.id
            selectedMediaIDs = Set(incoming.suffix(1).map(\.id))
            if montaje.duracion == 0, let first = incoming.first(where: { $0.frameRate > 0 }) {
                montaje.timebase = Self.timebaseMasCercana(a: first.frameRate)
            }
            if appendToTimeline {
                for item in incoming { appendClip(item, requestedAudioTrack: audioTrack) }
            }
        }
        cargarMedioEnOrigen(items.last?.0.id)
    }

    func saveProject() {
        let panel = NSSavePanel()
        panel.title = "保存剪辑工程"
        panel.prompt = "保存"
        panel.nameFieldStringValue = projectName + ".editorcito"
        panel.allowedContentTypes = [ProyectoEditorcito.contentType, .json]
        presentFilePanel(panel) {
            guard let url = panel.url else { return }
            do {
                try self.saveProject(at: url)
            } catch {
                self.status = "无法保存工程。请检查文件夹权限，先前的工程仍保留。"
            }
        }
    }

    func saveProject(at url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let folder = url.deletingLastPathComponent()
        let snapshot = projectFile(carpeta: folder)
        let data = try encoder.encode(snapshot)
        if FileManager.default.fileExists(atPath: url.path) {
            try Data(contentsOf: url).write(to: url.appendingPathExtension("bak"), options: .atomic)
        }
        try data.write(to: url, options: .atomic)
        projectName = url.deletingPathExtension().lastPathComponent
        carpetaDelProyecto = folder
        isDirty = false
        flushDraft()
        status = "工程已保存。"
    }

    func guardarVersion() {
        guard let carpeta = carpetaDelProyecto else {
            status = "请先保存工程，再创建版本。"
            return
        }
        let fecha = DateFormatter()
        fecha.dateFormat = "yyyy-MM-dd_HHmmss"
        let base = carpeta.appendingPathComponent("工程版本", isDirectory: true)
        let raiz = "\(projectName)_\(fecha.string(from: Date()))"
        do {
            try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            var nombre = "\(raiz).editorcito"
            var indice = 2
            while FileManager.default.fileExists(atPath: base.appendingPathComponent(nombre).path) {
                nombre = "\(raiz)_\(indice).editorcito"
                indice += 1
            }
            try encoder.encode(projectFile(carpeta: carpeta))
                .write(to: base.appendingPathComponent(nombre), options: .atomic)
            status = "已保存工程版本「\(nombre)」。"
        } catch {
            status = "无法保存工程版本。请检查工程目录的写入权限与可用空间。"
        }
    }

    func openProject() {
        let panel = NSOpenPanel()
        panel.title = "打开剪辑工程"
        panel.prompt = "打开"
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [ProyectoEditorcito.contentType, .json]
        presentFilePanel(panel) {
            guard let url = panel.url else { return }
            Task { await self.cargarProyecto(desde: url) }
        }
    }

    func exportarEDL() {
        guard montaje.duracion > 0 else { status = "时间轴上没有可导出的片段。"; return }
        let panel = NSSavePanel()
        panel.title = "导出 EDL"
        panel.prompt = "导出"
        panel.nameFieldStringValue = "\(projectName).edl"
        panel.allowedContentTypes = [UTType(filenameExtension: "edl") ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let edl = EDLDeEditorcito.exportar(montaje: montaje, medios: mediosParaExportar(), titulo: projectName)
        do {
            try edl.write(to: url, atomically: true, encoding: .utf8)
            status = "已导出「\(url.lastPathComponent)」，可在 Premiere 或 Resolve 中打开。"
        } catch {
            status = "无法导出 EDL。请检查目标文件夹的写入权限与可用空间。"
        }
    }

    func exportarFCPXML() {
        guard montaje.duracion > 0 else { status = "时间轴上没有可导出的片段。"; return }
        let panel = NSSavePanel()
        panel.title = "导出 FCPXML"
        panel.prompt = "导出"
        panel.nameFieldStringValue = "\(projectName).fcpxml"
        panel.allowedContentTypes = [UTType(filenameExtension: "fcpxml") ?? .xml]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let datos = FCPXMLDeEditorcito.exportar(montaje: montaje, medios: mediosParaExportar(), titulo: projectName)
        do {
            try datos.write(to: url)
            status = "已导出「\(url.lastPathComponent)」，可在 Final Cut 或 Premiere 中打开。"
        } catch {
            status = "无法导出 FCPXML。请检查目标文件夹的写入权限与可用空间。"
        }
    }

    private func mediosParaExportar() -> [UUID: MedioParaExportar] {
        let ids = Set(montaje.todosLosClips.map(\.clip.mediaID))
        var resultado: [UUID: MedioParaExportar] = [:]
        for item in media where ids.contains(item.id) {
            resultado[item.id] = MedioParaExportar(
                nombre: item.name,
                url: item.url,
                duracionSegundos: item.duration,
                tamano: item.size,
                fps: item.frameRate
            )
        }
        return resultado
    }

    func importarEDL() {
        let panel = NSOpenPanel()
        panel.title = "导入 EDL（CMX 3600）"
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "edl") ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let datos = try? Data(contentsOf: url),
              let texto = String(data: datos, encoding: .utf8) ?? String(data: datos, encoding: .isoLatin1) else {
            status = "无法读取「\(url.lastPathComponent)」。"
            return
        }
        let leido = EDLDeEditorcito.importar(texto, timebase: timebase)
        guard leido.montaje.duracion > 0 else {
            status = "「\(url.lastPathComponent)」没有可导入的剪辑记录。"
            return
        }
        var nuevos: [MediaItem] = []
        for (reel, id) in leido.mediosPorReel {
            let nombre = leido.nombresPorReel[reel] ?? reel
            nuevos.append(
                MediaItem(
                    id: id,
                    url: URL(fileURLWithPath: nombre),
                    duration: 0, size: .zero, fileSize: 0, frameRate: 0,
                    variableFrameRate: false, bin: "EDL: \(leido.titulo ?? url.deletingPathExtension().lastPathComponent)",
                    subclipDe: nil
                )
            )
        }
        invalidarGeneracionDeProxies()
        performEdit(keepPosition: false) {
            montaje = leido.montaje
            media.append(contentsOf: nuevos.sorted { $0.name < $1.name })
        }
        selectedMediaID = nuevos.first?.id
        selectedClipID = montaje.todosLosClips.first?.clip.id
        pistaActiva = pistaDeVideoParaEnlace()
        let cortes = montaje.todosLosClips.count
        var texto2 = "已导入 EDL，包含 \(cortes) 个剪辑记录和 \(nuevos.count) 份离线素材"
        texto2 += "。请从「文件」菜单选择「从文件夹重连离线素材」。"
        if !leido.avisos.isEmpty {
            texto2 += " 另有 \(leido.avisos.count) 条提示。\(leido.avisos.prefix(2).joined(separator: "、"))"
        }
        status = texto2
    }

    func importarOtroProyecto() {
        let panel = NSOpenPanel()
        panel.title = "导入剪辑工程"
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [ProyectoEditorcito.contentType, .json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let proyecto = try? ProyectoEditorcito.leer(Data(contentsOf: url)) else {
            status = "无法读取「\(url.lastPathComponent)」。"
            return
        }
        Task {
            let carpeta = url.deletingLastPathComponent()
            var cargados: [MediaItem] = []
            var resueltos: [UUID: MedioResuelto] = [:]
            var reasignados: [UUID: UUID] = [:]
            var perdidos: [String] = []

            for guardado in proyecto.medios {
                if let existente = media.first(where: { $0.url.standardizedFileURL == {
                    (proyecto.localizar(guardado, carpetaDelProyecto: carpeta) ?? URL(fileURLWithPath: guardado.ruta)).standardizedFileURL
                }() }) {
                    reasignados[guardado.id] = existente.id
                    continue
                }
                guard let archivo = proyecto.localizar(guardado, carpetaDelProyecto: carpeta) else {
                    cargados.append(
                        MediaItem(
                            id: guardado.id,
                            url: URL(fileURLWithPath: guardado.ruta),
                            duration: guardado.duracion,
                            size: CGSize(width: guardado.ancho, height: guardado.alto),
                            fileSize: guardado.bytes ?? 0,
                            frameRate: guardado.fps ?? 0,
                            variableFrameRate: guardado.vfr ?? false,
                            bin: guardado.bin ?? "全部",
                            subclipDe: guardado.subclip
                        )
                    )
                    perdidos.append(guardado.nombre)
                    continue
                }
                let item = MediaItem(
                    id: guardado.id, url: archivo, duration: guardado.duracion,
                    size: CGSize(width: guardado.ancho, height: guardado.alto),
                    fileSize: guardado.bytes ?? 0, frameRate: guardado.fps ?? 0,
                    variableFrameRate: guardado.vfr ?? false,
                    bin: guardado.bin == "Todos" ? "全部" : guardado.bin ?? "全部",
                    subclipDe: guardado.subclip,
                    displayName: guardado.nombre,
                    isPhoto: ["jpg", "jpeg", "png", "heic"].contains(url.pathExtension.lowercased()),
                    fileName: guardado.nombreDeArchivo
                )
                cargados.append(item)
                if let item = cargados.last, item.isPhoto {
                if let photo = try? await preparePhoto(id: item.id, localURL: archivo, originalURL: archivo, name: item.name) {
                    resueltos[item.id] = photo.1
                } else {
                    perdidos.append(guardado.nombre)
                }
                continue
            }
            if let medio = try? await MedioResuelto.cargar(id: guardado.id, url: archivo) {
                    resueltos[guardado.id] = medio
                    prepararMiniatura(medio)
                    prepararFormaDeOnda(medio)
                }
            }

            let offset = montaje.duracion
            await MainActor.run {
                media.append(contentsOf: cargados)
                mediosOriginales.merge(resueltos) { _, nuevo in nuevo }
                medios.merge(resueltos) { _, nuevo in nuevo }
                ultimoRender = nil
                performEdit(keepPosition: true) {
                    for pistaImportada in proyecto.montaje.pistas {
                        guard let destino = montaje.pistas.first(where: {
                            $0.tipo == pistaImportada.tipo && !$0.bloqueada
                        })?.id, let indice = montaje.indiceDePista(destino) else { continue }
                        for clip in pistaImportada.clips {
                            var copia = clip
                            copia.id = UUID()
                            copia.inicio += offset
                            copia.mediaID = reasignados[clip.mediaID] ?? clip.mediaID
                            montaje.pistas[indice].clips.append(copia)
                        }
                        montaje.pistas[indice].ordenar()
                    }
                }
                let importados = cargados.count + reasignados.count
                let perdidosTexto = perdidos.isEmpty ? "" : "。缺少 \(perdidos.count) 份素材"
                status = "已导入 \(importados) 份素材，\(offset > 0 ? "剪辑已追加到时间轴末尾" : "剪辑已复制")\(perdidosTexto)。"
            }
        }
    }

    func cargarProyecto(desde url: URL) async {
        guard !isOpening, !isImporting else {
            status = "请等当前素材处理完成。"
            return
        }
        isOpening = true
        defer { isOpening = false }
        do {
            let data = try Data(contentsOf: url)
            let document: ProyectoEditorcito
            if let native = try? ProyectoEditorcito.leer(data) {
                document = native
            } else {
                document = try await migrateLegacy(JSONDecoder().decode(Project.self, from: data), name: url.deletingPathExtension().lastPathComponent)
            }
            await instalarProyecto(document, carpeta: url.deletingLastPathComponent(),
                                   nombre: document.nombre ?? url.deletingPathExtension().lastPathComponent,
                                   recuperado: false)
            flushDraft()
        } catch {
            status = "无法打开工程。当前剪辑仍保留。"
        }
    }

    private func migrateLegacy(_ project: Project, name: String) async throws -> ProyectoEditorcito {
        guard case .video(let video) = project.content,
              video.frameRanges.map({ $0.count == video.sources.count }) ?? true else {
            throw EditorError.invalidProject
        }
        var line = LineaDeTiempo.nueva(timebase: .p30)
        guard let videoTrack = line.pistas.last(where: { $0.tipo == .video })?.id,
              let audioTrack = line.pistas.first(where: { $0.tipo == .audio })?.id else {
            throw EditorError.invalidProject
        }
        var saved: [UUID: ProyectoEditorcito.MedioGuardado] = [:]
        var resolved: [UUID: MedioResuelto] = [:]
        var cursor: Int64 = 0
        for (index, id) in video.sources.enumerated() {
            let source: MedioResuelto
            let info: ProyectoEditorcito.MedioGuardado
            if let existing = resolved[id.rawValue], let previous = saved[id.rawValue] {
                source = existing
                info = previous
            } else {
                guard let local = try await library.load(id: id), local.kind == .video else {
                    throw EditorError.invalidProject
                }
                source = try await MedioResuelto.cargar(id: id.rawValue, url: local.sourceURL)
                let oriented = source.tamanoNatural.applying(source.transformacionPreferida)
                let label = video.sourceNames?[safe: index] ?? local.sourceURL.deletingPathExtension().lastPathComponent
                info = .init(id: id.rawValue, ruta: local.sourceURL.path, rutaRelativa: nil,
                             duracion: source.duracion.seconds, ancho: abs(oriented.width), alto: abs(oriented.height),
                             bytes: nil, fps: source.fps, vfr: source.esVFR, nombre: label, bin: nil, subclip: nil)
                saved[id.rawValue] = info
                resolved[id.rawValue] = source
            }
            let available = line.timebase.frames(segundos: source.duracion.seconds)
            let start = Int64(video.frameRanges?[index].start ?? 0)
            let duration = video.frameRanges.map { Int64($0[index].count) } ?? available
            guard start >= 0, duration > 0, start <= available - duration,
                  cursor <= line.timebase.frames(segundos: 600) - duration else {
                throw EditorError.invalidProject
            }
            let link = UUID()
            var clip = Clip(mediaID: id.rawValue, nombre: info.nombre, inicio: cursor,
                            duracion: duration, entradaEnOrigen: start, enlace: link)
            line.sobrescribir(clip, enPista: videoTrack, en: cursor)
            if source.tieneAudio {
                clip.id = UUID()
                line.sobrescribir(clip, enPista: audioTrack, en: cursor)
            }
            cursor += duration
        }
        return ProyectoEditorcito(version: 2, nombre: name,
                                  medios: saved.values.sorted { $0.id.uuidString < $1.id.uuidString }, montaje: line)
    }

    private func instalarProyecto(
        _ proyecto: ProyectoEditorcito,
        carpeta: URL?,
        nombre: String,
        recuperado: Bool
    ) async {
        invalidarGeneracionDeProxies()
        var cargados: [MediaItem] = []
        var resueltos: [UUID: MedioResuelto] = [:]
        var perdidos: [String] = []

        for guardado in proyecto.medios {
            let archivo = proyecto.localizar(guardado, carpetaDelProyecto: carpeta)
            let url = archivo ?? URL(fileURLWithPath: guardado.ruta)
            let esFoto = guardado.esFoto ?? (UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true)
            let photo: (MediaItem, MedioResuelto)?
            if esFoto, let archivo {
                photo = try? await preparePhoto(id: guardado.id, localURL: archivo, originalURL: archivo, name: guardado.nombre)
            } else {
                photo = nil
            }
            let item = MediaItem(
                id: guardado.id, url: url, duration: guardado.duracion,
                size: photo?.0.size ?? CGSize(width: guardado.ancho, height: guardado.alto),
                fileSize: photo?.0.fileSize ?? guardado.bytes ?? 0, frameRate: guardado.fps ?? 0,
                variableFrameRate: guardado.vfr ?? false,
                bin: guardado.bin == "Todos" ? "全部" : guardado.bin ?? "全部",
                subclipDe: guardado.subclip, displayName: guardado.nombre,
                isPhoto: esFoto, fileName: guardado.nombreDeArchivo
            )
            cargados.append(item)
            if esFoto {
                if let (_, frame) = photo {
                    resueltos[item.id] = frame
                } else {
                    perdidos.append(item.name)
                }
                continue
            }
            guard let archivo else {
                perdidos.append(guardado.nombre)
                continue
            }
            if let medio = try? await MedioResuelto.cargar(id: guardado.id, url: archivo) {
                resueltos[guardado.id] = medio
                prepararMiniatura(medio)
                prepararFormaDeOnda(medio)
            } else {
                perdidos.append(guardado.nombre)
            }
        }

        undoStack.removeAll()
        redoStack.removeAll()
        media = cargados
        mediosOriginales = resueltos
        medios = resueltos
        proxyURLs.removeAll()
        proxiesActivos = false
        montaje = proyecto.montaje
        selectedBin = "全部"
        let photos = Dictionary(uniqueKeysWithValues: cargados.filter(\.isPhoto).map { ($0.id, $0.url.path) })
        for p in montaje.pistas.indices {
            for c in montaje.pistas[p].clips.indices {
                let id = montaje.pistas[p].clips[c].mediaID
                if let path = photos[id] {
                    montaje.pistas[p].clips[c].titulo?.rutaDeImagen = path
                }
            }
        }
        projectName = nombre
        carpetaDelProyecto = carpeta
        selectedMediaID = media.first?.id
        selectedMediaIDs = media.first.map { Set<UUID>([$0.id]) } ?? Set<UUID>()
        selectedClipID = montaje.todosLosClips.first?.clip.id
        pistaActiva = pistaDeVideoParaEnlace()
        cargarMedioEnOrigen(selectedMediaID)
        documentRevision += 1
        updateHistoryState()
        isDirty = recuperado
        ultimoRender = nil
        rebuildPreview(keepPosition: false)
        let avisoMedios = perdidos.isEmpty
            ? ""
            : "。\(perdidos.count) 份素材离线（\(perdidos.prefix(3).joined(separator: "、"))）"
                + "。请从「更多」选择「从文件夹重连素材」。"
        status = recuperado
            ? "已恢复剪辑，请保存工程\(avisoMedios)。"
            : "已打开工程\(avisoMedios)。"
    }

    func revincular(_ id: UUID) {
        let panel = NSOpenPanel()
        panel.title = "查找素材文件"
        panel.prompt = "重连"
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.audio, .movie, .image]
        presentFilePanel(panel) {
            guard let url = panel.url else { return }
            self.invalidarGeneracionDeProxies()
            Task {
                self.status = await self.aplicarRevinculacion(id, a: url) ? "素材已重连。" : "无法使用所选文件。"
            }
        }
    }

    func revincularDesdeCarpeta() {
        guard hayMediosOffline else {
            status = "没有需要重连的素材。"
            return
        }
        let panel = NSOpenPanel()
        panel.title = "选择要查找素材的文件夹"
        panel.prompt = "查找"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        presentFilePanel(panel) {
            guard let directory = panel.url else { return }
            Task { await self.relinkMissingMedia(in: directory) }
        }
    }

    @discardableResult
    func relinkMissingMedia(in directory: URL) async -> Int {
        let pending = media.filter(isOffline).map {
            MedioPendiente(id: $0.id, nombre: $0.fileName, bytes: $0.fileSize)
        }
        guard !pending.isEmpty else { return 0 }
        invalidarGeneracionDeProxies()
        status = "正在「\(directory.lastPathComponent)」中查找 \(pending.count) 份素材…"
        let scoped = directory.startAccessingSecurityScopedResource()
        defer { if scoped { directory.stopAccessingSecurityScopedResource() } }
        let result = await Task.detached(priority: .userInitiated) {
            Revinculacion.buscar(pending, en: directory)
        }.value
        var relinked = 0
        for item in pending {
            if let url = result.encontrados[item.id], await aplicarRevinculacion(item.id, a: url) {
                relinked += 1
            }
        }
        let remaining = pending.count - relinked
        status = "已重连 \(relinked) 份素材。"
            + (remaining > 0 ? "另有 \(remaining) 份素材缺失或无法打开。" : "")
            + (result.truncado ? "文件夹中的文件过多，请缩小搜索范围。" : "")
        return relinked
    }

    private func aplicarRevinculacion(_ id: UUID, a url: URL) async -> Bool {
        guard let before = media.first(where: { $0.id == id }) else { return false }
        let revision = documentRevision
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        if before.isPhoto {
            guard let photo = try? await preparePhoto(id: id, localURL: url, originalURL: url, name: before.name),
                  revision == documentRevision,
                  let index = media.firstIndex(where: { $0.id == id }) else { return false }
            media[index] = photo.0
            medios[id] = photo.1
            mediosOriginales[id] = photo.1
            for p in montaje.pistas.indices {
                for c in montaje.pistas[p].clips.indices where montaje.pistas[p].clips[c].mediaID == id {
                    montaje.pistas[p].clips[c].titulo?.rutaDeImagen = url.path
                }
            }
        } else {
            guard let medium = try? await MedioResuelto.cargar(id: id, url: url),
                  revision == documentRevision,
                  let index = media.firstIndex(where: { $0.id == id }),
                  (before.size != .zero) == medium.tieneVideo else { return false }
            let bytes = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
            media[index] = MediaItem(
                id: id, url: url,
                duration: before.subclipDe.map { timebase.segundos($0.duracion) } ?? medium.duracion.seconds,
                size: medium.tamanoVisible, fileSize: Int64(bytes ?? Int(before.fileSize)),
                frameRate: medium.fps, variableFrameRate: medium.esVFR,
                bin: before.bin, subclipDe: before.subclipDe, displayName: before.name, fileName: url.lastPathComponent
            )
            medios[id] = medium
            mediosOriginales[id] = medium
            proxyURLs[id] = nil
            prepararMiniatura(medium)
            prepararFormaDeOnda(medium)
        }
        proxiesActivos = false
        if sourceMediaID == id { cargarMedioEnOrigen(id) }
        ultimoRender = nil
        isDirty = true
        rebuildPreview(keepPosition: true)
        scheduleAutosave()
        return true
    }

    private func isOffline(_ item: MediaItem) -> Bool {
        medios[item.id] == nil
    }

    func estaOffline(_ clip: Clip) -> Bool {
        if let image = clip.titulo?.rutaDeImagen { return !FileManager.default.fileExists(atPath: image) }
        return !clip.esTitulo && medios[clip.mediaID] == nil
    }

    var hayMediosOffline: Bool { media.contains(where: isOffline) }

    static func timebaseMasCercana(a fps: Double) -> Timebase {
        ProyectoEditorcito.timebaseMasCercana(a: fps)
    }

    @Published var clipConCurvasAbiertas: UUID?
    private var borradorDeCurvas: CurvasDeClip?

    func abrirEditorDeCurvas(_ id: UUID) {
        guard let clip = montaje.clip(id) else { return }
        borradorDeCurvas = clip.color.curvas ?? .identidad
        clipConCurvasAbiertas = id
    }

    func curvaEnEdicion(_ canal: CanalDeCurva) -> [PuntoDeCurva] {
        guard let borrador = borradorDeCurvas else { return [.init(x: 0, y: 0), .init(x: 1, y: 1)] }
        switch canal {
        case .luma: return borrador.luma
        case .rojo: return borrador.rojo
        case .verde: return borrador.verde
        case .azul: return borrador.azul
        }
    }

    func fijarPuntoDeCurva(_ canal: CanalDeCurva, puntos: [PuntoDeCurva]) {
        guard borradorDeCurvas != nil else { return }
        switch canal {
        case .luma: borradorDeCurvas?.luma = puntos
        case .rojo: borradorDeCurvas?.rojo = puntos
        case .verde: borradorDeCurvas?.verde = puntos
        case .azul: borradorDeCurvas?.azul = puntos
        }
        if let id = clipConCurvasAbiertas, let borrador = borradorDeCurvas {
            modificarClip(id, recompilar: false) { $0.color.curvas = borrador }
            rebuildPreview(keepPosition: true)
        }
    }

    func cerrarEditorDeCurvas() {
        clipConCurvasAbiertas = nil
        borradorDeCurvas = nil
        scheduleAutosave()
    }

    func eliminarPuntoDeCurva(_ canal: CanalDeCurva, en indice: Int) {
        guard var borrador = borradorDeCurvas else { return }
        switch canal {
        case .luma: borrador.luma = puntosSin(borrador.luma, indice)
        case .rojo: borrador.rojo = puntosSin(borrador.rojo, indice)
        case .verde: borrador.verde = puntosSin(borrador.verde, indice)
        case .azul: borrador.azul = puntosSin(borrador.azul, indice)
        }
        borradorDeCurvas = borrador
        if let id = clipConCurvasAbiertas {
            modificarClip(id, recompilar: false) { $0.color.curvas = borrador }
            rebuildPreview(keepPosition: true)
        }
    }

    private func puntosSin(_ puntos: [PuntoDeCurva], _ indice: Int) -> [PuntoDeCurva] {
        guard puntos.count > 2, puntos.indices.contains(indice) else { return puntos }
        return puntos.enumerated().compactMap { $0.offset == indice ? nil : $0.element }
    }

    private func clipDe(_ item: MediaItem, enlace: UUID? = nil) -> Clip {
        let entrada = entradaDeOrigen[item.id] ?? 0
        let salida = salidaDeOrigen[item.id] ?? timebase.frames(segundos: item.duration)
        var clip = Clip(
            mediaID: item.id,
            nombre: item.name,
            inicio: 0,
            duracion: max(1, salida - entrada),
            entradaEnOrigen: (item.subclipDe?.entrada ?? 0) + entrada,
            enlace: enlace
        )
        if item.isPhoto {
            clip.velocidad = 0
            clip.entradaEnOrigen = 0
        }
        return clip
    }

    private func pistaDeAudioParaEnlace() -> UUID? {
        montaje.pistas.first { $0.tipo == .audio && !$0.bloqueada }?.id
    }

    private func pistaDeVideoParaEnlace() -> UUID? {
        montaje.pistas.last { $0.tipo == .video && !$0.bloqueada }?.id
    }

    private func anadirAudioEnHueco(_ clip: Clip, pista: UUID) {
        guard let indice = montaje.indiceDePista(pista) else { return }
        montaje.pistas[indice].clips.append(clip)
        montaje.pistas[indice].ordenar()
    }

    func cortar(en frame: Int64, pista: UUID) {
        var creados: [UUID] = []
        performEdit(keepPosition: true) {
            creados = montaje.partir(en: frame, pistas: [pista])
            if let primero = creados.first { selectedClipID = primero }
        }
        if !creados.isEmpty { status = "已在 \(timebase.timecode(frame)) 分割。" }
    }

    func cambiarTimebase(_ nueva: Timebase) {
        guard nueva != timebase else { return }
        let anterior = timebase
        performEdit(keepPosition: true) {
            func convertir(_ frames: Int64) -> Int64 {
                nueva.frames(segundos: anterior.segundos(frames))
            }
            for p in montaje.pistas.indices {
                for c in montaje.pistas[p].clips.indices {
                    var clip = montaje.pistas[p].clips[c]
                    clip.inicio = convertir(clip.inicio)
                    clip.duracion = max(1, convertir(clip.duracion))
                    clip.entradaEnOrigen = convertir(clip.entradaEnOrigen)
                    clip.entradaFundido = convertir(clip.entradaFundido)
                    clip.salidaFundido = convertir(clip.salidaFundido)
                    clip.keyframes = clip.keyframes?.map {
                        var keyframe = $0
                        keyframe.frame = convertir($0.frame)
                        return keyframe
                    }
                    clip.rampasDeVelocidad = clip.rampasDeVelocidad?.map {
                        var rampa = $0
                        rampa.frame = convertir($0.frame)
                        return rampa
                    }
                    if var titulo = clip.titulo {
                        titulo.fundido = convertir(titulo.fundido)
                        clip.titulo = titulo
                    }
                    if var transicion = clip.transicionEntrada {
                        transicion.duracion = convertir(transicion.duracion)
                        clip.transicionEntrada = transicion
                    }
                    if var transicion = clip.transicionSalida {
                        transicion.duracion = convertir(transicion.duracion)
                        clip.transicionSalida = transicion
                    }
                    montaje.pistas[p].clips[c] = clip
                }
            }
            for m in montaje.marcadores.indices {
                montaje.marcadores[m].frame = convertir(montaje.marcadores[m].frame)
                montaje.marcadores[m].duracion = convertir(montaje.marcadores[m].duracion)
            }
            if let entrada = montaje.entradaDeTrabajo { montaje.entradaDeTrabajo = convertir(entrada) }
            if let salida = montaje.salidaDeTrabajo { montaje.salidaDeTrabajo = convertir(salida) }
            montaje.subtitulos = montaje.subtitulos?.map {
                var subtitulo = $0
                subtitulo.inicio = convertir($0.inicio)
                subtitulo.fin = convertir($0.fin)
                return subtitulo
            }
            if let grupos = montaje.gruposMulticam {
                for indice in grupos.indices {
                    montaje.gruposMulticam?[indice].desfases = GrupoMulticam.convertirDesfases(
                        grupos[indice].desfases, de: anterior, a: nueva
                    )
                }
            }
            for i in media.indices {
                if let subclip = media[i].subclipDe {
                    let convertido = SubclipOrigen(
                        medioBase: subclip.medioBase,
                        entrada: nueva.frames(segundos: anterior.segundos(subclip.entrada)),
                        salida: nueva.frames(segundos: anterior.segundos(subclip.salida))
                    )
                    media[i].subclipDe = convertido
                }
            }
            montaje.timebase = nueva
        }
        status = "工程帧率已设为 \(nueva.nombre)。"
    }

    func addSelectedMedia() {
        guard let selectedMedia else { return }
        addToTimeline(selectedMedia)
    }

    func seleccionarClip(_ id: UUID, extender: Bool = false, alternar: Bool = false) {
        timelineHasFocus = true
        if extender {
            if selectedClipIDs.contains(id) {
                selectedClipIDs.remove(id)
                ordenDeSeleccionClips.removeAll { $0 == id }
            } else {
                selectedClipIDs.insert(id)
                ordenDeSeleccionClips.removeAll { $0 == id }
                ordenDeSeleccionClips.append(id)
            }
            selectedClipID = ordenDeSeleccionClips.last ?? id
        } else if alternar {
            if selectedClipIDs.contains(id) {
                selectedClipIDs.remove(id)
                ordenDeSeleccionClips.removeAll { $0 == id }
                selectedClipID = ordenDeSeleccionClips.last
            } else {
                selectedClipIDs.insert(id)
                ordenDeSeleccionClips.removeAll { $0 == id }
                ordenDeSeleccionClips.append(id)
                selectedClipID = id
            }
        } else {
            selectedClipIDs = [id]
            ordenDeSeleccionClips = [id]
            selectedClipID = id
        }
    }

    func addToTimeline(_ item: MediaItem) {
        guard item.isPhoto || medios[item.id] != nil else {
            status = "请先重连「\(item.name)」，再添加到时间轴。"
            return
        }
        performEdit(keepPosition: true) { appendClip(item) }
    }

    private func appendClip(_ item: MediaItem, requestedAudioTrack: UUID? = nil) {
        let video = item.isPhoto || medios[item.id]?.tieneVideo == true
        let track = video ? pistaDeVideoParaEnlace()
            : requestedAudioTrack ?? pistaDeAudioParaEnlace()
        guard let track, montaje.pista(track)?.bloqueada == false else {
            status = "请先解锁要编辑的轨道。"
            return
        }
        let start = montaje.pista(track)?.fin ?? 0
        let link = UUID()
        var clip = clipDe(item, enlace: link)
        guard start <= timebase.frames(segundos: 600) - clip.duracion else {
            status = "时间轴最长为 10 分钟。"
            return
        }
        montaje.sobrescribir(clip, enPista: track, en: start)
        if video, medios[item.id]?.tieneAudio == true, let audio = pistaDeAudioParaEnlace(), audio != track {
            clip.id = UUID()
            montaje.sobrescribir(clip, enPista: audio, en: start)
        }
        selectedClipID = montaje.pista(track)?.clip(en: start)?.id
        pistaActiva = track
    }

    func finishDraggingClip(
        _ id: UUID,
        from originTrack: UUID,
        frameDelta: Int64,
        verticalOffset: Double,
        overwrite: Bool,
        snapThreshold: Int64
    ) {
        guard let track = montaje.pista(originTrack),
              let clip = track.clips.first(where: { $0.id == id }) else { return }
        let rawStart = clip.inicio + frameDelta
        let frame = max(0, rawStart)
        let destination = pistaDestino(de: originTrack, desplazamientoVertical: verticalOffset)
        if !overwrite, destination == originTrack {
            // Compute the dragged midpoint before clamping to zero so a longer clip dropped over a shorter clip at frame 0 still reorders cleanly.
            let dropCenter = max(0, rawStart + clip.duracion / 2)
            if let target = track.clips.first(where: { $0.id != clip.id && $0.contiene(dropCenter) }) {
                _ = reorderClipByDragging(clip.id, over: target.id, before: clip.inicio > target.inicio)
                return
            }
            // A partial overlap during an ordinary move should never cut a neighboring clip.
            let overlaps = track.clips.contains {
                $0.id != clip.id && $0.solapaCon(inicio: frame, fin: frame + clip.duracion)
            }
            if overlaps { return }
        }
        moverClip(clip.id, aPista: destination, aFrame: frame, umbralDeIman: snapThreshold)
    }

    func reorderClipByDragging(_ id: UUID, over targetID: UUID, before: Bool) -> Bool {
        guard id != targetID, let position = montaje.indiceDeClip(id),
              let target = montaje.indiceDeClip(targetID), position.0 == target.0,
              !montaje.pistas[position.0].bloqueada else { return false }
        let track = montaje.pistas[position.0]
        var reordered = track.clips.sorted { $0.inicio < $1.inicio }
        guard let sourceIndex = reordered.firstIndex(where: { $0.id == id }) else { return false }
        let moved = reordered.remove(at: sourceIndex)
        guard let targetIndex = reordered.firstIndex(where: { $0.id == targetID }) else { return false }
        reordered.insert(moved, at: targetIndex + (before ? 0 : 1))
        let groups = Dictionary(uniqueKeysWithValues: track.clips.map { ($0.id, montaje.grupoEnlazado(de: $0.id)) })
        performEdit(keepPosition: true) {
            var cursor = track.clips.map(\.inicio).min() ?? 0
            for index in reordered.indices {
                let change = cursor - reordered[index].inicio
                for linked in groups[reordered[index].id] ?? [] where linked != reordered[index].id {
                    guard let linkedPosition = montaje.indiceDeClip(linked),
                          linkedPosition.0 != position.0 else { continue }
                    montaje.pistas[linkedPosition.0].clips[linkedPosition.1].inicio += change
                }
                reordered[index].inicio = cursor
                cursor += reordered[index].duracion
            }
            montaje.pistas[position.0].clips = reordered
            for index in montaje.pistas.indices { montaje.pistas[index].ordenar() }
        }
        return true
    }

    func soltarEnTimeline(mediaID: UUID, enFrame frame: Int64, superponer: Bool, enPista pistaSolicitada: UUID? = nil) {
        guard let item = media.first(where: { $0.id == mediaID }) else { return }
        guard item.isPhoto || medios[item.id] != nil else {
            status = "请先重连「\(item.name)」，再添加到时间轴。"
            return
        }
        let tipo = item.isPhoto || medios[item.id]?.tieneVideo == true ? TipoDePista.video : .audio
        let pista = pistaSolicitada.flatMap { solicitada in
            guard let destino = montaje.pista(solicitada), !destino.bloqueada, destino.tipo == tipo else { return nil }
            return destino.id
        } ?? (tipo == .video
            ? (pistaDeVideoParaEnlace() ?? pistaDeTrabajo)
            : (montaje.pistas.first { $0.tipo == .audio && !$0.bloqueada }?.id ?? pistaDeTrabajo))
        let destino = imanActivo
            ? montaje.imantar(max(0, frame), umbral: max(1, Int64(8 / max(timelineScale / timebase.fps, 0.0001))))
            : max(0, frame)
        performEdit(keepPosition: true) {
            let enlace = UUID()
            let clip = clipDe(item, enlace: enlace)
            if superponer {
                montaje.sobrescribir(clip, enPista: pista, en: destino)
            } else {
                montaje.insertar(clip, enPista: pista, en: destino)
            }
            if item.isPhoto || medios[item.id]?.tieneVideo == true, medios[item.id]?.tieneAudio == true,
               let audio = pistaDeAudioParaEnlace(), audio != pista,
               let indice = montaje.indiceDePista(audio) {
                var audioClip = clipDe(item, enlace: enlace)
                audioClip.id = UUID()
                if superponer {
                    montaje.sobrescribir(audioClip, enPista: audio, en: destino)
                } else {
                    montaje.pistas[indice].clips.append(audioClip)
                    montaje.pistas[indice].ordenar()
                }
            }
            selectedClipID = clip.id
        }
        status = superponer
            ? "已在 \(timebase.timecode(destino)) 叠放「\(item.name)」。"
            : "已在 \(timebase.timecode(destino)) 插入「\(item.name)」。"
        seek(toFrame: destino)
    }

    func insertarEnCabezal() {
        guard let item = selectedMedia else { status = "请先在素材箱选中一份素材。"; return }
        guard medios[item.id] != nil else {
            status = "请先重连「\(item.name)」，再添加到时间轴。"
            return
        }
        let pista = item.isPhoto || medios[item.id]?.tieneVideo == true
            ? (pistaDeVideoParaEnlace() ?? pistaDeTrabajo)
            : (montaje.pistas.first { $0.tipo == .audio && !$0.bloqueada }?.id ?? pistaDeTrabajo)
        let destino = cabezal
        performEdit(keepPosition: true) {
            let enlace = UUID()
            let clip = clipDe(item, enlace: enlace)
            montaje.insertar(clip, enPista: pista, en: destino)
            if item.isPhoto || medios[item.id]?.tieneVideo == true, medios[item.id]?.tieneAudio == true,
               let audio = pistaDeAudioParaEnlace(), audio != pista,
               let indice = montaje.indiceDePista(audio) {
                var audioClip = clipDe(item, enlace: enlace)
                audioClip.id = UUID()
                montaje.pistas[indice].clips.append(audioClip)
                montaje.pistas[indice].ordenar()
            }
            selectedClipID = clip.id
        }
        status = "已在 \(timebase.timecode(destino)) 插入。"
    }

    func sobrescribirEnCabezal() {
        guard let item = selectedMedia else { status = "请先在素材箱选中一份素材。"; return }
        guard medios[item.id] != nil else {
            status = "请先重连「\(item.name)」，再添加到时间轴。"
            return
        }
        let pista = item.isPhoto || medios[item.id]?.tieneVideo == true
            ? (pistaDeVideoParaEnlace() ?? pistaDeTrabajo)
            : (montaje.pistas.first { $0.tipo == .audio && !$0.bloqueada }?.id ?? pistaDeTrabajo)
        let destino = cabezal
        performEdit(keepPosition: true) {
            let enlace = UUID()
            let clip = clipDe(item, enlace: enlace)
            montaje.sobrescribir(clip, enPista: pista, en: destino)
            if item.isPhoto || medios[item.id]?.tieneVideo == true, medios[item.id]?.tieneAudio == true,
               let audio = pistaDeAudioParaEnlace(), audio != pista {
                var audioClip = clipDe(item, enlace: enlace)
                audioClip.id = UUID()
                montaje.sobrescribir(audioClip, enPista: audio, en: destino)
            }
            selectedClipID = clip.id
        }
        status = "已在 \(timebase.timecode(destino)) 叠放。"
    }

    func splitAtPlayhead() {
        let destino = cabezal
        let objetivo: Set<UUID>? = selectedClipID.flatMap { montaje.pistaDe(clip: $0) }.map { [$0] }
        var creados: [UUID] = []
        performEdit(keepPosition: true) {
            creados = montaje.partir(en: destino, pistas: objetivo)
            if let primero = creados.first { selectedClipID = primero }
        }
        status = creados.isEmpty
            ? "请将播放头移到需要分割的片段上。"
            : "已在 \(timebase.timecode(destino)) 分割 \(creados.count) 个片段。"
    }

    func removeSelectedClip() {
        let ids = selectedClipIDs.isEmpty ? selectedClipID.map { [$0] } ?? [] : Array(selectedClipIDs)
        guard !ids.isEmpty else { return }
        if ids.count > 1 {
            performEdit(keepPosition: true) {
                for id in ids { montaje.levantar(id) }
                selectedClipIDs.removeAll()
                selectedClipID = nil
            }
            status = "已移除 \(ids.count) 个片段并保留空隙。"
            return
        }
        let id = ids[0]
        let siguiente = clipVecino(de: id, haciaDelante: true)
        performEdit(keepPosition: true) {
            montaje.levantar(id)
            selectedClipID = siguiente
            selectedClipIDs = siguiente.map { [$0] } ?? []
        }
        status = "已移除片段并保留空隙。"
    }

    func borrarConArrastre() {
        guard let id = selectedClipID else { return }
        let siguiente = clipVecino(de: id, haciaDelante: true)
        performEdit(keepPosition: true) {
            montaje.borrarConArrastre(id)
            selectedClipID = siguiente
        }
        status = "已删除片段并闭合空隙。"
    }

    func cerrarHuecoEnCabezal() {
        let pista = pistaDeTrabajo
        guard let hueco = montaje.hueco(enPista: pista, en: cabezal) else {
            status = "请先将播放头移到空隙上。"
            return
        }
        let ancho = hueco.fin - hueco.inicio
        performEdit(keepPosition: true) {
            guard let indice = montaje.indiceDePista(pista) else { return }
            for i in montaje.pistas[indice].clips.indices
            where montaje.pistas[indice].clips[i].inicio >= hueco.fin {
                montaje.pistas[indice].clips[i].inicio -= ancho
            }
        }
        status = "已闭合 \(ancho) 帧空隙。"
    }

    func cerrarTodosLosHuecos() {
        let pista = pistaDeTrabajo
        performEdit(keepPosition: true) { montaje.cerrarHuecos(enPista: pista) }
        status = "轨道上的空隙已闭合。"
    }

    func beginTrim() { if trimSnapshot == nil { trimSnapshot = snapshot() } }

    func endTrim() {
        guard let before = trimSnapshot else { return }
        trimSnapshot = nil
        commit(before: before)
        rebuildPreview(keepPosition: true)
    }

    @discardableResult
    func recortar(_ id: UUID, borde: BordeDeClip, delta: Int64, modo: ModoDeRecorte? = nil) -> Int64 {
        guard montaje.clip(id) != nil else { return 0 }
        let modoReal = modo ?? herramienta.modoDeRecorte
        let objetivos = montaje.grupoEnlazado(de: id)
        var permitido = delta
        for objetivo in objetivos {
            guard let miembro = montaje.clip(objetivo) else { continue }
            var prueba = montaje
            let aplicado = prueba.recortar(
                objetivo,
                borde: borde,
                delta: delta,
                modo: modoReal,
                duracionDelMedio: duracionDelMedio(deClip: miembro)
            )
            permitido = delta >= 0 ? min(permitido, aplicado) : max(permitido, aplicado)
        }
        var aplicado: Int64 = 0
        let mutar = {
            for objetivo in objetivos {
                guard let miembro = self.montaje.clip(objetivo) else { continue }
                _ = self.montaje.recortar(
                    objetivo,
                    borde: borde,
                    delta: permitido,
                    modo: modoReal,
                    duracionDelMedio: self.duracionDelMedio(deClip: miembro)
                )
            }
            aplicado = permitido
        }
        if trimSnapshot == nil { performEdit(keepPosition: true, mutar) } else { mutar() }
        return aplicado
    }

    func recortarHastaCabezal(borde: BordeDeClip) {
        guard let id = selectedClipID, let clip = montaje.clip(id) else { return }
        let delta = borde == .entrada ? cabezal - clip.inicio : cabezal - clip.fin
        guard delta != 0 else { return }
        recortar(id, borde: borde, delta: delta)
        status = borde == .entrada ? "已将片段起点裁到播放头。" : "已将片段终点裁到播放头。"
    }

    struct AtributosCopiados {
        var transformacion: TransformacionDeClip
        var color: ColorDeClip
        var ganancia: Double
        var entradaFundido: Int64
        var salidaFundido: Int64
    }

    @Published private(set) var atributosCopiados: AtributosCopiados?

    func copiarAtributos() {
        guard let id = selectedClipID, let clip = montaje.clip(id) else { return }
        atributosCopiados = AtributosCopiados(
            transformacion: clip.transformacion,
            color: clip.color,
            ganancia: clip.ganancia,
            entradaFundido: clip.entradaFundido,
            salidaFundido: clip.salidaFundido
        )
        status = "已复制「\(clip.nombre)」的属性。"
    }

    func pegarAtributos() {
        guard let copiados = atributosCopiados else { return }
        let objetivos = seleccionados()
        let aplicables = objetivos.filter { id in
            guard let clip = montaje.clip(id), let pistaID = montaje.pistaDe(clip: id),
                  let pista = montaje.pista(pistaID) else { return false }
            return !pista.bloqueada && clip.nido == nil
        }
        guard !aplicables.isEmpty else {
            status = "请选中未锁定轨道上的普通片段。"
            return
        }
        performEdit(keepPosition: true) {
            for id in aplicables {
                guard let (p, c) = self.montaje.indiceDeClip(id) else { continue }
                self.montaje.pistas[p].clips[c].transformacion = copiados.transformacion
                self.montaje.pistas[p].clips[c].color = copiados.color
                self.montaje.pistas[p].clips[c].ganancia = copiados.ganancia
                self.montaje.pistas[p].clips[c].entradaFundido = min(copiados.entradaFundido, self.montaje.pistas[p].clips[c].duracion / 2)
                self.montaje.pistas[p].clips[c].salidaFundido = min(copiados.salidaFundido, self.montaje.pistas[p].clips[c].duracion / 2)
            }
        }
        status = "已将属性粘贴到 \(aplicables.count) 个片段。"
    }

    func refrescarFormaDeOnda() {
        guard instrumentoDeMonitor != .ninguno else {
            ultimoFrameDeOnda = -1
            return
        }
        let frame = cabezal
        guard frame != ultimoFrameDeOnda, let render = ultimoRender else { return }
        ultimoFrameDeOnda = frame
        let seconds = max(0, min(playhead, render.composicion.duration.seconds - 0.001))
        guard seconds.isFinite else { return }
        let instrument = instrumentoDeMonitor
        Task { [weak self] in
            guard let image = await CapturadorDeFrames.capturarFrame(
                de: render.composicion, videoComposition: render.composicionDeVideo,
                en: seconds, maximo: CGSize(width: 960, height: 540)
            ) else { return }
            let readings = await Task.detached(priority: .utility) {
                Self.sampleMonitor(image, instrument: instrument)
            }.value
            guard let self, self.ultimoFrameDeOnda == frame,
                  self.instrumentoDeMonitor == instrument, let readings else { return }
            switch readings {
            case .waveform(let values): self.formaDeOnda = values
            case .vectorscope(let values): self.vectorscopio = values
            case .parade(let values): self.paradeRGB = values
            case .histogram(let values): self.histograma = values
            }
        }
    }

    private enum MonitorReadings: Sendable {
        case waveform([[Float]])
        case vectorscope([[Float]])
        case parade([[[Float]]])
        case histogram([Float])
    }

    nonisolated private static func sampleMonitor(_ image: CGImage, instrument: InstrumentoDeMonitor) -> MonitorReadings? {
        var storage: CVPixelBuffer?
        let width = image.width
        let height = image.height
        guard CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, nil, &storage) == kCVReturnSuccess,
              let buffer = storage, CVPixelBufferLockBaseAddress(buffer, []) == kCVReturnSuccess else { return nil }
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        )
        context?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        CVPixelBufferUnlockBaseAddress(buffer, [])
        guard context != nil else { return nil }

        switch instrument {
        case .vectorscopio: return Vectorscopio.calcular(del: buffer).map(MonitorReadings.vectorscope)
        case .paradeRGB: return ParadeRGB.calcular(del: buffer).map(MonitorReadings.parade)
        case .histograma: return HistogramaDeLuminancia.calcular(del: buffer).map(MonitorReadings.histogram)
        case .formaDeOnda: return FormaDeOnda.calcular(del: buffer).map(MonitorReadings.waveform)
        case .ninguno: return nil
        }
    }

    func matchFrame() {
        guard let clip = clipBajoElCabezal else { return }
        guard let medio = media.first(where: { $0.id == clip.mediaID }) else {
            status = "素材箱中没有「\(clip.nombre)」的原素材。"
            return
        }
        monitorActual = .origen
        cargarMedioEnOrigen(clip.mediaID)
        let relativo = max(0, cabezal - clip.inicio)
        cabezalDeOrigen = clip.entradaEnOrigen + Int64((Double(relativo) * abs(clip.velocidad)).rounded())
        status = "已定位「\(medio.url.deletingPathExtension().lastPathComponent)」中对应的原始画面。"
    }

    func extendEdit() {
        guard let id = selectedClipID, let clip = montaje.clip(id) else { return }
        let cercaDeLaEntrada = abs(cabezal - clip.inicio) < abs(cabezal - clip.fin)
        recortar(id, borde: cercaDeLaEntrada ? .entrada : .salida, delta: cabezal - (cercaDeLaEntrada ? clip.inicio : clip.fin))
        status = "已将剪辑点延伸至播放头。"
    }

    func seleccionados() -> [UUID] {
        if !selectedClipIDs.isEmpty {
            let orden = ordenDeSeleccionClips.filter { selectedClipIDs.contains($0) }
            let faltan = montaje.todosLosClips.map { $0.clip.id }.filter { selectedClipIDs.contains($0) && !orden.contains($0) }
            return orden + faltan
        }
        if let id = selectedClipID { return [id] }
        return []
    }

    private var clipBajoElCabezal: Clip? {
        for pista in montaje.pistas {
            if let clip = pista.clips.first(where: { $0.contiene(cabezal) }) { return clip }
        }
        return nil
    }

    @discardableResult
    func deslizarContenido(_ id: UUID, delta: Int64) -> Int64 {
        guard montaje.clip(id) != nil else { return 0 }
        let objetivos = montaje.grupoEnlazado(de: id)
        var permitido = delta
        for objetivo in objetivos {
            guard let miembro = montaje.clip(objetivo) else { continue }
            var prueba = montaje
            let aplicado = prueba.deslizarContenido(
                objetivo, delta: delta, duracionDelMedio: duracionDelMedio(deClip: miembro)
            )
            permitido = delta >= 0 ? min(permitido, aplicado) : max(permitido, aplicado)
        }
        var aplicado: Int64 = 0
        let mutar = {
            for objetivo in objetivos {
                guard let miembro = self.montaje.clip(objetivo) else { continue }
                _ = self.montaje.deslizarContenido(
                    objetivo, delta: permitido, duracionDelMedio: self.duracionDelMedio(deClip: miembro)
                )
            }
            aplicado = permitido
        }
        if trimSnapshot == nil { performEdit(keepPosition: true, mutar) } else { mutar() }
        return aplicado
    }

    @discardableResult
    func deslizarPosicion(_ id: UUID, delta: Int64) -> Int64 {
        guard montaje.clip(id) != nil else { return 0 }
        let objetivos = montaje.grupoEnlazado(de: id)
        var permitido = delta
        for objetivo in objetivos {
            guard let miembro = montaje.clip(objetivo) else { continue }
            var prueba = montaje
            let aplicado = prueba.deslizarPosicion(
                objetivo, delta: delta, duracionDelMedio: duracionDelMedio(deClip: miembro)
            )
            permitido = delta >= 0 ? min(permitido, aplicado) : max(permitido, aplicado)
        }
        var aplicado: Int64 = 0
        let mutar = {
            for objetivo in objetivos {
                guard let miembro = self.montaje.clip(objetivo) else { continue }
                _ = self.montaje.deslizarPosicion(
                    objetivo, delta: permitido, duracionDelMedio: self.duracionDelMedio(deClip: miembro)
                )
            }
            aplicado = permitido
        }
        if trimSnapshot == nil { performEdit(keepPosition: true, mutar) } else { mutar() }
        return aplicado
    }

    func moverClip(_ id: UUID, aPista destino: UUID, aFrame frame: Int64, umbralDeIman: Int64 = 0) {
        guard let clip = montaje.clip(id) else { return }
        var objetivo = max(0, frame)
        if imanActivo && umbralDeIman > 0 {
            let porLaEntrada = montaje.imantar(objetivo, umbral: umbralDeIman, excluyendo: [id], cabezal: cabezal)
            let porLaSalida = montaje.imantar(objetivo + clip.duracion, umbral: umbralDeIman, excluyendo: [id], cabezal: cabezal) - clip.duracion
            objetivo = abs(porLaEntrada - objetivo) <= abs(porLaSalida - objetivo) ? porLaEntrada : porLaSalida
        }
        let destinoFinal = max(0, objetivo)
        let mutar = { self.montaje.mover(id, aPista: destino, en: destinoFinal) }
        if trimSnapshot == nil { performEdit(keepPosition: true, mutar) } else { mutar() }
    }

    func pistaDestino(de origen: UUID, desplazamientoVertical: Double) -> UUID {
        guard let indiceOrigen = montaje.indiceDePista(origen) else { return origen }
        let tipo = montaje.pistas[indiceOrigen].tipo
        var centros: [UUID: Double] = [:]
        var y = 0.0
        for pista in montaje.pistas {
            centros[pista.id] = y + pista.altura / 2
            y += pista.altura + 1
        }
        guard let centroOrigen = centros[origen] else { return origen }
        let destinoVisual = centroOrigen + desplazamientoVertical
        return montaje.pistas
            .filter { $0.tipo == tipo }
            .min { abs((centros[$0.id] ?? centroOrigen) - destinoVisual) < abs((centros[$1.id] ?? centroOrigen) - destinoVisual) }?.id ?? origen
    }

    func modificarClip(_ id: UUID, recompilar: Bool = true, _ cambio: @escaping (inout Clip) -> Void) {
        guard let pistaID = montaje.pistaDe(clip: id),
              let p = montaje.indiceDePista(pistaID),
              let c = montaje.pistas[p].clips.firstIndex(where: { $0.id == id }) else { return }
        let mutar = { cambio(&self.montaje.pistas[p].clips[c]) }
        if trimSnapshot == nil {
            if recompilar { performEdit(keepPosition: true, mutar) } else { mutar() }
        } else {
            mutar()
        }
    }

    func fijarGanancia(_ id: UUID, _ dB: Double) {
        let valor = min(max(-60, dB), 12)
        guard let clip = montaje.clip(id) else { return }
        let relativo = cabezal - clip.inicio
        modificarClip(id) { clip in
            if let indice = clip.keyframes?.firstIndex(where: { $0.frame == relativo }) {
                clip.keyframes?[indice].ganancia = valor
            } else {
                clip.ganancia = valor
            }
        }
    }

    func anadirKeyframe(_ id: UUID) {
        guard let clip = montaje.clip(id) else { return }
        let relativo = max(0, min(clip.duracion - 1, cabezal - clip.inicio))
        let nuevo = ClipKeyframe(frame: relativo, transformacion: clip.transformacion, ganancia: clip.ganancia)
        modificarClip(id) { clip in
            var claves = clip.keyframes ?? []
            if let indice = claves.firstIndex(where: { $0.frame == relativo }) {
                claves[indice] = nuevo
            } else {
                claves.append(nuevo)
            }
            clip.keyframes = claves.sorted { $0.frame < $1.frame }
        }
        status = "已在 \(timebase.timecode(cabezal)) 添加关键帧。"
    }

    func eliminarKeyframeActual(_ id: UUID) {
        guard let clip = montaje.clip(id) else { return }
        let relativo = cabezal - clip.inicio
        modificarClip(id) { $0.keyframes?.removeAll { $0.frame == relativo } }
        status = "关键帧已移除。"
    }

    func anadirRampaDeVelocidad(_ id: UUID, en frameAbsoluto: Int64, velocidad: Double) {
        guard let clip = montaje.clip(id) else { return }
        let relativo = max(0, min(clip.duracion - 1, frameAbsoluto - clip.inicio))
        modificarClip(id) { clip in
            var rampas = clip.rampasDeVelocidad ?? []
            rampas.removeAll { $0.frame == relativo }
            rampas.append(RampaDeVelocidad(frame: relativo, velocidad: velocidad))
            clip.rampasDeVelocidad = rampas.sorted { $0.frame < $1.frame }
        }
        let nombre = velocidad == 0 ? "定格" : String(format: "%.0f %%", velocidad * 100)
        status = "已在 \(timebase.timecode(frameAbsoluto)) 设置变速节点（\(nombre)）。"
    }

    func quitarRampaDeVelocidad(_ id: UUID, en frame: Int64) {
        modificarClip(id) { $0.rampasDeVelocidad?.removeAll { $0.frame == frame } }
        status = "变速节点已移除。"
    }

    func quitarRampasDeVelocidad(_ id: UUID) {
        modificarClip(id) { $0.rampasDeVelocidad = nil }
        status = "已恢复恒定速度。"
    }

    func reframearVertical(_ id: UUID) {
        guard let clip = montaje.clip(id), let resuelto = medios[clip.mediaID] else { return }
        guard resuelto.tieneVideo else {
            status = "「\(clip.nombre)」没有可重构画面的视频。"
            return
        }
        status = "正在跟踪「\(clip.nombre)」中的主体…"
        let base = clip.transformacion
        let clipID = clip.id
        let baseDeTiempo = timebase
        let sourceURL = resuelto.url
        Task.detached(priority: .userInitiated) {
            guard let source = try? await MedioResuelto.cargar(id: clip.mediaID, url: sourceURL) else { return }
            let muestras = await DetectorDeSujeto.rastrear(
                medio: source,
                duracionDelClip: clip.duracion,
                entradaEnOrigen: clip.entradaEnOrigen,
                timebase: baseDeTiempo
            )
            let suavizadas = DetectorDeSujeto.suavizar(muestras)
            let claves = ReframeVertical.keyframes(de: suavizadas)
            await MainActor.run {
                guard !claves.isEmpty else {
                    self.status = "在「\(clip.nombre)」中找不到可跟踪的主体。"
                    return
                }
                self.modificarClip(clipID) { clip in
                    var c = clip
                    c.keyframes = claves.map { clave in
                        var k = clave
                        k.transformacion.rotacion = base.rotacion
                        k.transformacion.opacidad = base.opacidad
                        k.transformacion.recorteIzquierda = base.recorteIzquierda
                        k.transformacion.recorteDerecha = base.recorteDerecha
                        k.transformacion.recorteArriba = base.recorteArriba
                        k.transformacion.recorteAbajo = base.recorteAbajo
                        return k
                    }
                    clip = c
                }
                self.scheduleAutosave()
                self.status = "已重构「\(clip.nombre)」的画面，生成 \(claves.count) 个可编辑关键帧。"
            }
        }
    }

    func fijarOpacidad(_ id: UUID, _ porcentaje: Double) {
        fijarTransformacion(id) { $0.opacidad = min(max(0, porcentaje), 100) }
    }

    func fijarVelocidad(_ id: UUID, _ rate: Double) {
        guard rate.isFinite, let clip = montaje.clip(id), clip.velocidad > 0 else { return }
        let speed = min(max(0.25, rate), 4)
        let frameCount = max(1, Int64((Double(clip.duracion) * clip.velocidad / speed).rounded()))
        guard montageCanExtend(clip, to: frameCount) else {
            status = "这段变速后将超过 10 分钟。请缩短片段或调高倍速。"
            return
        }
        let linked = montaje.grupoEnlazado(de: id)
        performEdit(keepPosition: true) {
            for memberID in linked {
                guard let position = montaje.indiceDeClip(memberID) else { continue }
                let original = montaje.pistas[position.0].clips[position.1]
                let delta = frameCount - original.duracion
                montaje.pistas[position.0].clips[position.1].velocidad = speed
                montaje.pistas[position.0].clips[position.1].duracion = frameCount
                for index in montaje.pistas[position.0].clips.indices where index != position.1 {
                    if montaje.pistas[position.0].clips[index].inicio >= original.fin {
                        montaje.pistas[position.0].clips[index].inicio += delta
                    }
                }
            }
        }
        status = "已调整片段倍速。"
    }

    private func montageCanExtend(_ clip: Clip, to duration: Int64) -> Bool {
        montageRemaining(after: clip.duracion) >= duration
    }

    private func montageRemaining(after duration: Int64) -> Int64 {
        timebase.frames(segundos: 600) - montaje.duracion + duration
    }

    func freezeAtPlayhead() {
        guard let clip = selectedClip, !clip.esTitulo, let track = montaje.pistaDe(clip: clip.id),
              montaje.pista(track)?.tipo == .video, montaje.pista(track)?.bloqueada == false else {
            status = "请选择一段视频，再插入定格画面。"
            return
        }
        let time = max(clip.inicio, min(cabezal, clip.fin - 1))
        let duration = min(timebase.frames(segundos: 1), montageRemaining(after: 0))
        guard duration > 0 else {
            status = "时间轴已达到 10 分钟，无法再插入定格画面。"
            return
        }
        var freeze = clip
        freeze.id = UUID()
        freeze.enlace = nil
        freeze.nombre = "定格画面"
        freeze.inicio = time
        let sourceOffset = min(max(0, clip.duracionEnOrigen - 1), clip.consumoDeOrigen(hasta: time - clip.inicio))
        freeze.entradaEnOrigen = clip.entradaEnOrigen + sourceOffset
        freeze.duracion = duration
        freeze.velocidad = 0
        freeze.rampasDeVelocidad = nil
        freeze.transicionEntrada = nil
        freeze.transicionSalida = nil
        freeze.entradaFundido = 0
        freeze.salidaFundido = 0
        performEdit(keepPosition: true) {
            montaje.insertar(freeze, enPista: track, en: time)
            selectedClipID = freeze.id
        }
        status = "已插入一秒定格画面。"
    }

    func setFraming(_ ratio: EncuadreDeProyecto) {
        performEdit(keepPosition: true) { montaje.encuadre = ratio }
    }

    func setVideoFill(_ fill: RellenoDeEncuadre) {
        performEdit(keepPosition: true) { montaje.relleno = fill }
    }

    func fijarFundidos(_ id: UUID, entrada: Int64? = nil, salida: Int64? = nil) {
        modificarClip(id) { clip in
            if let entrada { clip.entradaFundido = max(0, min(entrada, clip.duracion)) }
            if let salida { clip.salidaFundido = max(0, min(salida, clip.duracion - clip.entradaFundido)) }
        }
    }

    func fijarTransicion(_ id: UUID, tipo: TipoDeTransicion = .disolucion, duracion: Int64? = nil) {
        guard let position = montaje.indiceDeClip(id), montaje.pistas[position.0].tipo == .video else { return }
        var track = montaje.pistas[position.0]
        let outgoing = position.1 > 0 ? position.1 - 1 : position.1
        let incoming = outgoing + 1
        guard track.clips.indices.contains(incoming), track.clips[outgoing].fin == track.clips[incoming].inicio else {
            status = "请先让两段视频在时间轴上相接。"
            return
        }
        let requested = duracion ?? timebase.frames(segundos: 0.5)
        guard let transition = transitionFitting(requested, kind: tipo, outgoing: track.clips[outgoing], incoming: track.clips[incoming]) else {
            status = "相邻片段太短，无法添加转场。"
            return
        }
        track.clips[outgoing].transicionSalida = transition
        track.clips[incoming].transicionEntrada = transition
        performEdit(keepPosition: true) { montaje.pistas[position.0] = track }
        status = transition.duracion < requested ? "已按相邻片段的长度缩短转场。" : "已应用转场。"
    }

    func applyTransitionToAll(_ kind: TipoDeTransicion, seconds: Double) {
        let requested = timebase.frames(segundos: seconds)
        performEdit(keepPosition: true) {
            for trackIndex in montaje.pistas.indices where montaje.pistas[trackIndex].tipo == .video {
                for index in montaje.pistas[trackIndex].clips.indices.dropFirst() {
                    let outgoing = montaje.pistas[trackIndex].clips[index - 1]
                    let incoming = montaje.pistas[trackIndex].clips[index]
                    guard outgoing.fin == incoming.inicio,
                          let transition = transitionFitting(requested, kind: kind, outgoing: outgoing, incoming: incoming) else {
                        continue
                    }
                    montaje.pistas[trackIndex].clips[index - 1].transicionSalida = transition
                    montaje.pistas[trackIndex].clips[index].transicionEntrada = transition
                }
            }
        }
    }

    private func transitionFitting(_ requested: Int64, kind: TipoDeTransicion, outgoing: Clip, incoming: Clip) -> Transicion? {
        let frames = min(requested, outgoing.duracion / 2, incoming.duracion / 2)
        return frames > 0 ? Transicion(tipo: kind, duracion: frames) : nil
    }

    func quitarTransiciones(_ id: UUID) {
        guard let pistaID = montaje.pistaDe(clip: id),
              let indicePista = montaje.indiceDePista(pistaID),
              let indiceClip = montaje.pistas[indicePista].clips.firstIndex(where: { $0.id == id }) else { return }
        let clip = montaje.pistas[indicePista].clips[indiceClip]
        performEdit(keepPosition: true) {
            montaje.pistas[indicePista].clips[indiceClip].transicionEntrada = nil
            montaje.pistas[indicePista].clips[indiceClip].transicionSalida = nil
            if indiceClip > 0,
               montaje.pistas[indicePista].clips[indiceClip - 1].fin == clip.inicio {
                montaje.pistas[indicePista].clips[indiceClip - 1].transicionSalida = nil
            }
            if indiceClip + 1 < montaje.pistas[indicePista].clips.count,
               clip.fin == montaje.pistas[indicePista].clips[indiceClip + 1].inicio {
                montaje.pistas[indicePista].clips[indiceClip + 1].transicionEntrada = nil
            }
        }
    }

    func alternarHabilitado(_ id: UUID) {
        modificarClip(id) { $0.habilitado.toggle() }
    }

    func asegurarSeleccionContextual(_ id: UUID) {
        if !selectedClipIDs.contains(id) { seleccionarClip(id) }
        if selectedClipID == nil { selectedClipID = id }
    }

    func alternarHabilitadoSeleccion() {
        let ids = seleccionados()
        guard !ids.isEmpty else { return }
        let cambiarA = !ids.allSatisfy { montaje.clip($0)?.habilitado == true }
        performEdit(keepPosition: true) {
            for id in ids {
                guard let (p, c) = self.montaje.indiceDeClip(id),
                      !self.montaje.pistas[p].bloqueada else { continue }
                self.montaje.pistas[p].clips[c].habilitado = cambiarA
            }
        }
        status = cambiarA ? "已启用选中片段。" : "已停用选中片段。"
    }

    func etiquetar(_ id: UUID, _ etiqueta: EtiquetaDeColor) {
        modificarClip(id, recompilar: false) { $0.etiqueta = etiqueta }
        scheduleAutosave()
    }

    func etiquetarSeleccion(_ etiqueta: EtiquetaDeColor) {
        let ids = seleccionados()
        guard !ids.isEmpty else { return }
        performEdit(keepPosition: true) {
            for id in ids {
                guard let (p, c) = self.montaje.indiceDeClip(id),
                      !self.montaje.pistas[p].bloqueada else { continue }
                self.montaje.pistas[p].clips[c].etiqueta = etiqueta
            }
        }
    }

    func fundidoRapidoSeleccion() {
        let ids = seleccionados()
        guard !ids.isEmpty else { return }
        let amount = Int64(timebase.fpsNominal)
        performEdit(keepPosition: true) {
            for id in ids {
                guard let (p, c) = self.montaje.indiceDeClip(id),
                      !self.montaje.pistas[p].bloqueada else { continue }
                self.montaje.pistas[p].clips[c].entradaFundido = min(amount, self.montaje.pistas[p].clips[c].duracion / 2)
                self.montaje.pistas[p].clips[c].salidaFundido = min(amount, self.montaje.pistas[p].clips[c].duracion / 2)
            }
        }
        status = "已为所选片段添加 1 秒淡入淡出。"
    }

    func fijarColorDeClip(_ id: UUID, _ cambio: @escaping (inout ColorDeClip) -> Void) {
        modificarClip(id, recompilar: false) { clip in
            cambio(&clip.color)
        }
        scheduleAutosave()
        rebuildPreview(keepPosition: true)
    }

    func fijarModoDeFusion(_ id: UUID, _ modo: ModoDeFusion) {
        modificarClip(id) { $0.modoDeFusion = modo }
        status = "混合模式已设为「\(modo.nombre)」。"
    }

    func fijarMascara(_ id: UUID, _ cambio: @escaping (inout MascaraDeClip?) -> Void) {
        modificarClip(id) { clip in
            cambio(&clip.mascara)
        }
        rebuildPreview(keepPosition: true)
    }

    func fijarCroma(_ id: UUID, _ cambio: @escaping (inout ChromaKeyDeClip?) -> Void) {
        modificarClip(id) { clip in
            cambio(&clip.croma)
        }
        rebuildPreview(keepPosition: true)
    }

    func fijarRueda(_ id: UUID, _ cambio: @escaping (inout RuedasDeColor) -> Void) {
        modificarClip(id) { clip in
            var ruedas = clip.color.ruedas ?? .neutras
            cambio(&ruedas)
            clip.color.ruedas = ruedas
        }
        rebuildPreview(keepPosition: true)
    }

    func fijarTransformacion(_ id: UUID, _ cambio: @escaping (inout TransformacionDeClip) -> Void) {
        guard let clip = montaje.clip(id) else { return }
        let relativo = cabezal - clip.inicio
        modificarClip(id) { clip in
            if let indice = clip.keyframes?.firstIndex(where: { $0.frame == relativo }) {
                cambio(&clip.keyframes![indice].transformacion)
            } else {
                cambio(&clip.transformacion)
            }
        }
    }

    func fundidoRapido(_ id: UUID) {
        let unSegundo = Int64(timebase.fpsNominal)
        fijarFundidos(id, entrada: unSegundo, salida: unSegundo)
        status = "已添加 1 秒淡入和淡出。"
    }

    var alturaDePistas: Double { montaje.pistas.first?.altura ?? 58 }

    func fijarAlturaDePistas(_ alto: Double) {
        let acotada = min(max(alto, 28), 200)
        guard abs(acotada - alturaDePistas) > 0.5 else { return }
        performEdit(keepPosition: true) {
            for i in montaje.pistas.indices { montaje.pistas[i].altura = acotada }
        }
    }

    var anchoVisibleDelMontaje: Double = 900

    func ajustarMontajeALaVentana() {
        let segundos = max(timebase.segundos(montaje.duracion), 1)
        let objetivo = (anchoVisibleDelMontaje * 0.96) / segundos
        timelineScale = min(max(objetivo, 0.5), 400)
    }

    func acercarMontaje(_ factor: Double) {
        timelineScale = min(max(timelineScale * factor, 0.5), 400)
    }

    func anadirPista(_ tipo: TipoDePista) {
        let cuantas = montaje.pistas.filter { $0.tipo == tipo }.count + 1
        let nombre = (tipo == .video ? "V" : "A") + String(cuantas)
        performEdit(keepPosition: true) {
            let nueva = Pista(tipo: tipo, nombre: nombre)
            if tipo == .video {
                montaje.pistas.insert(nueva, at: 0)
            } else {
                montaje.pistas.append(nueva)
            }
            pistaActiva = nueva.id
        }
    }

    func anadirPistaDeAjuste() {
        let duracion = max(montaje.duracion, Int64(timebase.fps * 2))
        performEdit(keepPosition: true) {
            var nueva = Pista(tipo: .video, nombre: "调整")
            var clip = Clip(
                mediaID: UUID(), nombre: "调整", inicio: 0,
                duracion: duracion, entradaEnOrigen: 0
            )
            clip.esAjuste = true
            nueva.clips.append(clip)
            montaje.pistas.insert(nueva, at: 0)
            pistaActiva = nueva.id
            selectedClipID = clip.id
        }
        status = "已添加调整轨，其颜色设置会应用到下方的轨道。"
    }

    func eliminarPista(_ id: UUID) {
        guard montaje.pistas.count > 1 else { return }
        performEdit(keepPosition: true) {
            montaje.pistas.removeAll { $0.id == id }
            if pistaActiva == id { pistaActiva = montaje.pistas.first?.id }
        }
    }

    func alternarPista(_ id: UUID, _ campo: CampoDePista) {
        guard let i = montaje.indiceDePista(id) else { return }
        performEdit(keepPosition: true) {
            switch campo {
            case .silencio: montaje.pistas[i].silenciada.toggle()
            case .solo: montaje.pistas[i].solo.toggle()
            case .bloqueo: montaje.pistas[i].bloqueada.toggle()
            case .visible: montaje.pistas[i].visible.toggle()
            case .ducking: montaje.pistas[i].ducking = !montaje.pistas[i].duckingActivo
            }
        }
    }

    func fijarVolumenPista(_ id: UUID, _ dB: Double) {
        let mutar = {
            guard let indice = self.montaje.indiceDePista(id) else { return }
            self.montaje.pistas[indice].volumen = min(max(-60, dB), 12)
        }
        if trimSnapshot == nil { performEdit(keepPosition: true, mutar) } else { mutar() }
    }

    func fijarPaneoPista(_ id: UUID, _ paneo: Double) {
        let mutar = {
            guard let indice = self.montaje.indiceDePista(id) else { return }
            self.montaje.pistas[indice].paneo = min(max(-1, paneo), 1)
        }
        if trimSnapshot == nil { performEdit(keepPosition: true, mutar) } else { mutar() }
    }

    func fijarFuenteDeDucking(_ id: UUID, _ fuenteID: UUID) {
        performEdit(keepPosition: true) {
            guard let indice = montaje.indiceDePista(id) else { return }
            montaje.pistas[indice].fuenteDeDucking = fuenteID
        }
        let nombre = montaje.pistasDeAudio.first { $0.id == fuenteID }?.nombre ?? "首条轨道"
        status = "「\(nombre)」有声时会压低当前轨道的音量。"
    }

    func nivelEnVivoDe(_ pistaID: UUID) -> Double? {
        guard let pico = MedidorEnVivo.compartido.picoDe(pistaID.uuidString), pico > 0 else { return nil }
        return 20 * log10(pico)
    }

    func alternarAlturaDePista(_ id: UUID) {
        guard let indice = montaje.indiceDePista(id) else { return }
        let actual = montaje.pistas[indice].altura
        let nueva = actual > 58 ? 58.0 : 96.0
        montaje.pistas[indice].altura = nueva
        objectWillChange.send()
    }

    func fijarLimiter(_ limitador: LimitadorDePista?, enPista id: UUID) {
        guard let indice = montaje.indiceDePista(id) else { return }
        performEdit(keepPosition: true) {
            montaje.pistas[indice].limitador = limitador
        }
    }

    func fijarCompresor(_ compresor: CompresorDePista?, enPista id: UUID) {
        guard let indice = montaje.indiceDePista(id) else { return }
        performEdit(keepPosition: true) {
            montaje.pistas[indice].compresor = compresor
        }
    }

    func fijarEcualizacion(_ bandas: [BandaDeEQ]?, enPista id: UUID) {
        guard let indice = montaje.indiceDePista(id) else { return }
        performEdit(keepPosition: true) {
            montaje.pistas[indice].ecualizacion = bandas
        }
    }

    func fijarPuertaDeRuido(_ puerta: PuertaDeRuidoDePista?, enPista id: UUID) {
        guard let indice = montaje.indiceDePista(id) else { return }
        performEdit(keepPosition: true) {
            montaje.pistas[indice].puertaDeRuido = puerta
        }
    }

    func fijarMultibanda(_ multibanda: CompresorMultibandaDePista?, enPista id: UUID) {
        guard let indice = montaje.indiceDePista(id) else { return }
        performEdit(keepPosition: true) {
            montaje.pistas[indice].multibanda = multibanda
        }
    }

    func fijarReverb(_ reverb: ReverbDePista?, enPista id: UUID) {
        guard let indice = montaje.indiceDePista(id) else { return }
        performEdit(keepPosition: true) {
            montaje.pistas[indice].reverb = reverb
        }
    }

    func fijarRetardo(_ retardo: RetardoDePista?, enPista id: UUID) {
        guard let indice = montaje.indiceDePista(id) else { return }
        performEdit(keepPosition: true) {
            montaje.pistas[indice].retardo = retardo
        }
    }

    func anadirMarcador(etiqueta: EtiquetaDeColor = .azul) {
        let frame = cabezal
        guard !montaje.marcadores.contains(where: { $0.frame == frame }) else { return }
        performEdit(keepPosition: true) {
            montaje.marcadores.append(
                Marcador(frame: frame, nombre: timebase.timecode(frame), etiqueta: etiqueta)
            )
        }
        status = "已在 \(timebase.timecode(frame)) 添加标记。"
    }

    func eliminarMarcador(_ id: UUID) {
        performEdit(keepPosition: true) { montaje.marcadores.removeAll { $0.id == id } }
    }

    func renombrarMarcador(_ id: UUID, _ nombre: String) {
        guard let i = montaje.marcadores.firstIndex(where: { $0.id == id }) else { return }
        montaje.marcadores[i].nombre = nombre
        objectWillChange.send()
        scheduleAutosave()
    }

    func irAlMarcador(haciaDelante: Bool) {
        guard let marcador = montaje.marcador(desde: cabezal, haciaDelante: haciaDelante) else { return }
        seek(toFrame: marcador.frame)
    }

    func marcarEntradaTrabajo() {
        performEdit(keepPosition: true) {
            montaje.entradaDeTrabajo = cabezal
            if let salida = montaje.salidaDeTrabajo, salida <= cabezal { montaje.salidaDeTrabajo = nil }
        }
        status = "已将工作区起点设为 \(timecodeDelCabezal)。"
    }

    func marcarSalidaTrabajo() {
        guard let entrada = montaje.entradaDeTrabajo, cabezal > entrada else {
            status = "请先标记工作区起点。"
            return
        }
        performEdit(keepPosition: true) { montaje.salidaDeTrabajo = cabezal }
        status = "已将工作区终点设为 \(timecodeDelCabezal)。"
    }

    func limpiarRangoTrabajo() {
        performEdit(keepPosition: true) {
            montaje.entradaDeTrabajo = nil
            montaje.salidaDeTrabajo = nil
        }
        status = "已清除工作区范围。"
    }

    func stepFrame(_ direction: Int) {
        seek(toFrame: cabezal + Int64(direction))
    }

    func irAlCorte(haciaDelante: Bool) {
        guard let corte = montaje.corte(desde: cabezal, haciaDelante: haciaDelante) else {
            seek(toFrame: haciaDelante ? montaje.duracion : 0)
            return
        }
        seek(toFrame: corte)
    }

    func seek(toFrame frame: Int64) {
        seek(to: timebase.segundos(max(0, min(frame, montaje.duracion))))
    }

    func scrubProgram(toFrame frame: Int64) {
        if isPlaying || player.rate != 0 { reproducir(a: 0) }
        seek(toFrame: frame)
    }

    func seleccionarVecino(haciaDelante: Bool) {
        guard let id = selectedClipID else {
            selectedClipID = montaje.pista(pistaDeTrabajo)?.clips.first?.id
            return
        }
        if let vecino = clipVecino(de: id, haciaDelante: haciaDelante) {
            selectedClipID = vecino
            if let clip = montaje.clip(vecino) { seek(toFrame: clip.inicio) }
        }
    }

    private func clipVecino(de id: UUID, haciaDelante: Bool) -> UUID? {
        guard let pistaID = montaje.pistaDe(clip: id),
              let pista = montaje.pista(pistaID),
              let indice = pista.clips.firstIndex(where: { $0.id == id }) else { return nil }
        let destino = haciaDelante ? indice + 1 : indice - 1
        return pista.clips.indices.contains(destino) ? pista.clips[destino].id : nil
    }

    func marcarEntradaDeOrigen() {
        guard let id = selectedMediaID else { return }
        entradaDeOrigen[id] = max(0, min(cabezalDeOrigen, duracionDeOrigenEnFrames))
        objectWillChange.send()
        status = "已将源素材入点设为 \(timecodeDeOrigen)。"
    }

    func marcarSalidaDeOrigen() {
        guard let id = selectedMediaID else { return }
        let salida = min(duracionDeOrigenEnFrames, max(cabezalDeOrigen, (entradaDeOrigen[id] ?? 0) + 1))
        salidaDeOrigen[id] = salida
        objectWillChange.send()
        status = "已将源素材出点设为 \(timebase.timecode(salida))。"
    }

    func limpiarEntradaYSalida() {
        guard let id = selectedMediaID else { return }
        entradaDeOrigen[id] = nil
        salidaDeOrigen[id] = nil
        seekOrigen(toFrame: 0)
        objectWillChange.send()
    }

    func rangoDeOrigen(_ id: UUID) -> (entrada: Int64, salida: Int64)? {
        guard entradaDeOrigen[id] != nil || salidaDeOrigen[id] != nil else { return nil }
        let item = media.first { $0.id == id }
        let limite = max(0, timebase.frames(segundos: item?.duration ?? 0))
        let entrada = min(max(entradaDeOrigen[id] ?? 0, 0), limite)
        let salida = min(max(salidaDeOrigen[id] ?? limite, entrada), limite)
        return (entrada, salida)
    }

    func crearSubclip() {
        guard let baseID = selectedMediaID,
              let base = media.first(where: { $0.id == baseID }) else {
            status = "请先在源素材监视器选中素材，再创建子片段。"
            return
        }
        let limite = max(1, timebase.frames(segundos: base.duration))
        let entrada = min(max(entradaDeOrigen[baseID] ?? 0, 0), max(0, limite - 1))
        let salida = min(max(salidaDeOrigen[baseID] ?? limite, entrada + 1), limite)
        let origen = SubclipOrigen(medioBase: baseID, entrada: entrada, salida: salida)
        let nombreBase = base.name
        let nuevo = MediaItem(
            id: UUID(),
            url: base.url,
            duration: timebase.segundos(origen.duracion),
            size: base.size,
            fileSize: base.fileSize,
            frameRate: base.frameRate,
            variableFrameRate: base.variableFrameRate,
            bin: base.bin,
            subclipDe: origen
        )
        media.append(nuevo)
        if let medio = medios[baseID] {
            medios[nuevo.id] = medio
            mediosOriginales[nuevo.id] = medio
        }
        selectedMediaIDs = [nuevo.id]
        selectedMediaID = nuevo.id
        selectedBin = base.bin
        status = "已创建子片段「\(nombreBase)」（\(timebase.timecode(origen.entrada)) – \(timebase.timecode(origen.salida))）。"
        scheduleAutosave()
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(snapshot())
        restore(previous)
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(snapshot())
        restore(next)
    }

    func togglePlayback() {
        if player.rate == 0 && player.timeControlStatus == .paused {
            if playhead >= max(0, timelineDuration - 0.05) { seek(to: 0) }
            reproducir(a: 1)
        } else {
            reproducir(a: 0)
        }
    }

    func reproducir(a velocidad: Float) {
        guard player.currentItem != nil else { return }
        if velocidad == 0 {
            player.pause()
            playbackRate = 0
            isPlaying = false
        } else {
            player.play()
            player.rate = velocidad
            playbackRate = player.rate != 0 ? player.rate : velocidad
            isPlaying = true
        }
        reproducirAngulosDelVisor(rate: playbackRate)
    }

    func teclaJ() { reproducir(a: playbackRate <= -1 ? -2 : -1) }
    func teclaK() { reproducir(a: 0) }
    func teclaL() { reproducir(a: playbackRate >= 1 ? 2 : 1) }

    @discardableResult
    private func procesarTeclaDeEditor(_ evento: NSEvent) -> Bool {
        guard let ventana = NSApp.keyWindow,
              !(ventana.firstResponder is NSTextField),
              !(ventana.firstResponder is NSTextView) else { return false }
        let modifiers = evento.modifierFlags.intersection([.command, .option, .control, .shift, .function])
        if modifiers == .command || modifiers == [.command, .shift] {
            switch (evento.charactersIgnoringModifiers?.lowercased(), modifiers.contains(.shift)) {
            case ("z", false): undo()
            case ("z", true): redo()
            case ("b", false): splitAtPlayhead()
            case ("s", false): saveProject()
            case ("p", true): mostrarCentroDeComandos = true
            default: return false
            }
            return true
        }
        let modificadores = evento.modifierFlags.intersection([.command, .option, .control, .function])
        guard timelineHasFocus, modificadores.isEmpty, !evento.modifierFlags.contains(.shift) else { return false }

        if evento.keyCode == 49 {
            togglePlayback()
            return true
        }
        guard let tecla = evento.charactersIgnoringModifiers?.lowercased() else { return false }
        switch tecla {
        case "j": teclaJ()
        case "k": teclaK()
        case "l": teclaL()
        case "i": monitorActual == .origen ? marcarEntradaDeOrigen() : marcarEntradaTrabajo()
        case "o": monitorActual == .origen ? marcarSalidaDeOrigen() : marcarSalidaTrabajo()
        case "m": anadirMarcador()
        case "s": imanActivo.toggle()
        case "v": herramienta = .seleccion
        case "c": herramienta = .cuchilla
        case "b": herramienta = .ripple
        case "n": herramienta = .roll
        case "y": herramienta = .slip
        case "u": herramienta = .slide
        case "h": herramienta = .mano
        case ",": insertarEnCabezal()
        case ".": sobrescribirEnCabezal()
        default: return false
        }
        return true
    }

    func seek(to seconds: Double) {
        let target = min(max(0, seconds), timelineDuration)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        playhead = target
        refrescarFormaDeOnda()
        sincronizarAngulosDelVisor()
    }

    func rebuildPreview(keepPosition: Bool) {
        let previous = keepPosition ? min(playhead, timelineDuration) : 0
        previewGeneration += 1
        prepararConformadoSiHaceFalta()
        player.pause()
        playbackRate = 0
        isPlaying = false
        if let visor = visorMulticam() {
            if grupoDelVisor != visor.grupo.id {
                liberarVisorMultiAngulo()
                grupoDelVisor = visor.grupo.id
            } else {
                sincronizarAngulosDelVisor()
            }
        } else {
            liberarVisorMultiAngulo()
            grupoDelVisor = nil
        }

        let render = ConstructorDeMontaje.construir(
            montaje, medios: medios, reutilizando: ultimoRender, formasDeOnda: formasDeOnda
        )
        guard !render.estaVacio else {
            observeProgramItemEnd(nil)
            player.replaceCurrentItem(with: nil)
            ultimoRender = nil
            status = "时间轴为空。"
            return
        }
        let item = AVPlayerItem(asset: render.composicion)
        item.videoComposition = render.composicionDeVideo
        item.audioMix = render.mezclaDeAudio
        observeProgramItemEnd(item)
        player.replaceCurrentItem(with: item)
        ultimoRender = render
        seek(to: previous)

        let resolucion = "\(Int(render.tamano.width))×\(Int(render.tamano.height))"
        if let aviso = render.avisos.first {
            status = "提示：\(aviso.mensaje)"
        } else {
            status = "\(timebase.timecode(montaje.duracion)) · \(resolucion) · \(timebase.nombre)"
        }
    }

    func exportMovie() {
        guard montaje.duracion > 0 else { status = "请先向时间轴添加至少一个片段。"; return }
        let alerta = NSAlert()
        alerta.messageText = "导出格式"
        alerta.informativeText = "选择导出格式。导出队列处理时可以继续剪辑。"
        alerta.alertStyle = .informational
        alerta.addButton(withTitle: PresetExportacion.mp4.nombre)
        alerta.addButton(withTitle: PresetExportacion.hevc.nombre)
        alerta.addButton(withTitle: PresetExportacion.vertical.nombre)
        alerta.addButton(withTitle: PresetExportacion.prores.nombre)
        alerta.addButton(withTitle: PresetExportacion.audio.nombre)
        alerta.addButton(withTitle: PresetExportacion.master.nombre)
        alerta.addButton(withTitle: PresetExportacion.chat.nombre)
        alerta.addButton(withTitle: "取消")

        let etiqueta = NSTextField(labelWithString: "响度标准化")
        let selector = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 240, height: 26), pullsDown: false)
        selector.addItems(withTitles: ObjetivoDeSonoridad.allCases.map(\.nombre))
        selector.selectItem(at: max(0, ObjetivoDeSonoridad.allCases.firstIndex(of: normalizacionDeExportacion) ?? 0))
        let fila = NSStackView(views: [etiqueta, selector])
        fila.orientation = .horizontal
        fila.spacing = 8
        let envoltorio = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 30))
        fila.frame = envoltorio.bounds
        envoltorio.addSubview(fila)
        alerta.accessoryView = envoltorio

        let respuesta = alerta.runModal()
        let cancelacion = NSApplication.ModalResponse(rawValue: NSApplication.ModalResponse.alertFirstButtonReturn.rawValue + PresetExportacion.allCases.count)
        guard respuesta != cancelacion else { return }
        let presets = PresetExportacion.allCases
        let indice = max(0, min(presets.count - 1, respuesta.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue))
        normalizacionDeExportacion = ObjetivoDeSonoridad.allCases[selector.indexOfSelectedItem]
        exportMovie(preset: presets[indice])
    }

    func dismissExportReceipt() {
        exportReceipt = nil
    }

    func exportMovie(preset: PresetExportacion) {
        guard montaje.duracion > 0 else { status = "请先向时间轴添加至少一个片段。"; return }
        let panel = NSSavePanel()
        panel.title = "导出影片"
        panel.prompt = "导出"
        panel.nameFieldStringValue = "剪辑成片.\(preset.extensionDeArchivo)"
        panel.allowedContentTypes = [preset.esSoloAudio ? (UTType(filenameExtension: "m4a") ?? .audio) : (preset.tipoDeArchivo == .mov ? .quickTimeMovie : .mpeg4Movie)]
        presentFilePanel(panel) {
            guard let outputURL = panel.url else { return }
            self.exportMovie(preset: preset, to: outputURL)
        }
    }

    func exportMovie(preset: PresetExportacion, to outputURL: URL) {
        guard montaje.duracion > 0 else { return }
        let objetivo = normalizacionDeExportacion
        let montajeDeTrabajo = montaje
        let mediosDeTrabajo = mediosOriginales.isEmpty ? medios : mediosOriginales
        guard objetivo != .ninguno else {
            encolar(preset: preset, url: outputURL, montaje: montajeDeTrabajo, medios: mediosDeTrabajo, ganancia: nil)
            return
        }

        status = "正在测量响度…"
        Task {
            do {
                let rango: CMTimeRange?
                if let entrada = montajeDeTrabajo.entradaDeTrabajo, let salida = montajeDeTrabajo.salidaDeTrabajo, salida > entrada {
                    rango = CMTimeRange(start: montajeDeTrabajo.timebase.tiempo(entrada), duration: montajeDeTrabajo.timebase.tiempo(salida - entrada))
                } else {
                    rango = nil
                }
                let analysis = try await SonoridadMedia.measureTimeline(
                    montajeDeTrabajo, sourceURLs: mediosDeTrabajo.mapValues(\.url),
                    waveforms: formasDeOnda, canvas: preset.tamano, timeRange: rango
                )
                presentarPlan(
                    objetivo.plan(para: analysis.medida), preset: preset, url: outputURL,
                    montaje: montajeDeTrabajo, medios: mediosDeTrabajo
                )
            } catch {
                status = "音频响度测量失败，将按原响度导出。"
                encolar(preset: preset, url: outputURL, montaje: montajeDeTrabajo, medios: mediosDeTrabajo, ganancia: nil)
            }
        }
    }

    private func presentarPlan(_ plan: PlanDeNormalizacion?, preset: PresetExportacion, url: URL, montaje: LineaDeTiempo, medios: [UUID: MedioResuelto]) {
        guard let plan else {
            status = "没有可测量的音频，将按当前设置导出。"
            encolar(preset: preset, url: url, montaje: montaje, medios: medios, ganancia: nil)
            return
        }
        let alerta = NSAlert()
        alerta.messageText = "响度测量结果"
        alerta.informativeText = plan.resumen
        alerta.alertStyle = .informational
        if plan.ganancia != 0 {
            alerta.addButton(withTitle: "标准化后导出")
            alerta.addButton(withTitle: "按原响度导出")
            let respuesta = alerta.runModal()
            let normalizar = respuesta == .alertFirstButtonReturn
            status = normalizar
                ? "导出时将响度调整 \(String(format: "%+.1f 分贝", plan.ganancia))。"
                : "正在按原响度导出…"
            encolar(preset: preset, url: url, montaje: montaje, medios: medios, ganancia: normalizar ? plan.ganancia : nil)
        } else {
            alerta.addButton(withTitle: "导出")
            _ = alerta.runModal()
            encolar(preset: preset, url: url, montaje: montaje, medios: medios, ganancia: nil)
        }
    }

    private func encolar(preset: PresetExportacion, url: URL, montaje: LineaDeTiempo, medios: [UUID: MedioResuelto], ganancia: Double?) {
        exportQueue.append(TrabajoDeExportacion(preset: preset, url: url, montaje: montaje, medios: medios, ganancia: ganancia))
        exportQueueCount = exportQueue.count
        if ganancia == nil { status = "已加入导出队列（\(preset.nombre)）。" }
        procesarSiguienteExportacion()
    }

    private func procesarSiguienteExportacion() {
        guard !isExporting, let trabajo = exportQueue.first else {
            exportQueueCount = exportQueue.count
            return
        }
        exportQueue.removeFirst()
        exportQueueCount = exportQueue.count
        isExporting = true
        exportProgress = 0
        status = "正在准备导出…"

        exportTask = Task { [self] in
            let temporal = EscrituraAtomica.temporal(para: trabajo.url)
            defer {
                exportTask = nil
                try? FileManager.default.removeItem(at: temporal)
                isExporting = false
                procesarSiguienteExportacion()
            }
            do {
                try Task.checkCancellation()
                var paraExportar = trabajo.montaje
                if let ganancia = trabajo.ganancia, ganancia != 0 {
                    for i in paraExportar.pistas.indices where paraExportar.pistas[i].tipo == .audio {
                        paraExportar.pistas[i].volumen = (paraExportar.pistas[i].volumen ?? 0) + ganancia
                    }
                }
                let preparados = await ConformadorVFR.preparar(
                    medios: trabajo.medios,
                    para: paraExportar.timebase
                )
                guard preparados.fallos.isEmpty else {
                    status = ErrorDeConformadoVFR.incompleto(preparados.fallos).localizedDescription
                    return
                }
                let render = ConstructorDeMontaje.construir(
                    paraExportar,
                    medios: preparados.medios,
                    tamanoDeSalida: trabajo.preset.tamano, formasDeOnda: formasDeOnda
                )
                let criticos = render.avisos.filter(\.critico)
                if !criticos.isEmpty {
                    let detalles = criticos.map(\.mensaje).joined(separator: "\n")
                    guard await confirmarExportacion(detalles: detalles) else {
                        exportProgress = 0
                        return
                    }
                }
                try Task.checkCancellation()
                guard let session = AVAssetExportSession(asset: render.composicion, presetName: trabajo.preset.presetAV) else {
                    throw EditorError.exportUnavailable
                }
                if let entrada = trabajo.montaje.entradaDeTrabajo, let salida = trabajo.montaje.salidaDeTrabajo, salida > entrada {
                    session.timeRange = CMTimeRange(
                        start: trabajo.montaje.timebase.tiempo(entrada),
                        duration: trabajo.montaje.timebase.tiempo(salida - entrada)
                    )
                } else {
                    session.timeRange = CMTimeRange(start: .zero, duration: trabajo.montaje.timebase.tiempo(trabajo.montaje.duracion))
                }
                session.videoComposition = trabajo.preset.esSoloAudio ? nil : render.composicionDeVideo
                session.audioMix = render.mezclaDeAudio
                session.shouldOptimizeForNetworkUse = true
                let progressStates = session.states(updateInterval: 0.1)
                let progressMonitor = Task { [weak self] in
                    for await state in progressStates {
                        if let self, case .exporting(let progress) = state {
                            self.exportProgress = progress.fractionCompleted
                        }
                    }
                }
                defer { progressMonitor.cancel() }

                try await session.export(to: temporal, as: trabajo.preset.tipoDeArchivo)
                try Task.checkCancellation()
                try EscrituraAtomica.instalar(temporal, en: trabajo.url)
                exportProgress = 1
                let adjustments = render.avisos.filter { !$0.critico }
                status = adjustments.isEmpty
                    ? "已导出「\(trabajo.url.lastPathComponent)」。"
                    : "已导出「\(trabajo.url.lastPathComponent)」。有 \(adjustments.count) 处素材因时间范围而缩短。"
                exportReceipt = trabajo.url
            } catch {
                status = Task.isCancelled ? "已取消导出。先前的文件仍保留。" : "无法导出。请检查素材与保存位置。"
                exportProgress = 0
            }
        }
    }

    private func confirmarExportacion(detalles: String) async -> Bool {
        guard let window = NSApp.keyWindow ?? NSApp.mainWindow,
              window.attachedSheet == nil else {
            status = "导出已暂停。\(detalles)"
            return false
        }
        let alerta = NSAlert()
        alerta.messageText = "导出结果可能不完整"
        alerta.informativeText = "剪辑中有以下问题会影响导出结果。\n\n\(detalles)\n\n仍要导出吗？"
        alerta.addButton(withTitle: "仍然导出")
        alerta.addButton(withTitle: "取消本次导出")
        status = "等待确认导出。\(detalles)"
        let aceptada = await withTaskCancellationHandler {
            guard !Task.isCancelled else { return false }
            return await withCheckedContinuation { continuation in
                alerta.beginSheetModal(for: window) { response in
                    continuation.resume(returning: response == .alertFirstButtonReturn)
                }
            }
        } onCancel: {
            Task { @MainActor in
                if alerta.window.sheetParent === window {
                    window.endSheet(alerta.window, returnCode: .abort)
                }
            }
        }
        if !aceptada { status = "已取消导出。\(detalles)" }
        return aceptada
    }

    func cancelarExportacion() {
        guard isExporting else { return }
        exportTask?.cancel()
        status = "正在取消导出…"
    }

    private func snapshot() -> EditSnapshot {
        EditSnapshot(media: media, montaje: montaje, selectedMediaID: selectedMediaID,
                     selectedClipID: selectedClipID, selectedClipIDs: selectedClipIDs,
                     ordenDeSeleccionClips: ordenDeSeleccionClips)
    }

    func performEdit(keepPosition: Bool = false, _ mutation: () -> Void) {
        let before = snapshot()
        mutation()
        guard before.media != media || before.montaje != montaje else { return }
        if trimSnapshot == nil { commit(before: before) }
        rebuildPreview(keepPosition: keepPosition)
    }

    private func commit(before: EditSnapshot) {
        guard before.media != media || before.montaje != montaje else { return }
        selectedClipIDs = Set(selectedClipIDs.filter { montaje.clip($0) != nil })
        ordenDeSeleccionClips.removeAll { !selectedClipIDs.contains($0) }
        if let primary = selectedClipID, montaje.clip(primary) != nil, !selectedClipIDs.contains(primary) {
            selectedClipIDs = [primary]
            ordenDeSeleccionClips = [primary]
        }
        isDirty = true
        var entrada = before
        entrada.descripcion = LineaDeTiempo.describirCambio(antes: before.montaje, despues: montaje)
        undoStack.append(entrada)
        if undoStack.count > 100 { undoStack.removeFirst(undoStack.count - 100) }
        redoStack.removeAll()
        documentRevision += 1
        updateHistoryState()
        scheduleAutosave()
    }

    private func restore(_ value: EditSnapshot) {
        media = value.media
        montaje = value.montaje
        selectedMediaID = value.selectedMediaID
        selectedMediaIDs = value.selectedMediaID.map { Set<UUID>([$0]) } ?? Set<UUID>()
        selectedClipID = value.selectedClipID
        selectedClipIDs = value.selectedClipIDs
        ordenDeSeleccionClips = value.ordenDeSeleccionClips
        documentRevision += 1
        updateHistoryState()
        scheduleAutosave()
        rebuildPreview(keepPosition: false)
    }

    var historiaDeEdicion: [String] {
        undoStack.reversed().map(\.descripcion)
    }

    func deshacerHasta(_ posicion: Int) {
        let pasos = max(0, min(posicion, undoStack.count))
        guard pasos > 0 else { return }
        for _ in 0..<pasos { undo() }
    }

    private func updateHistoryState() {
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
    }

    private var primaryDraft: URL { draftDirectory.appendingPathComponent("current.editorcito") }
    private var fallbackDraft: URL { draftDirectory.appendingPathComponent("previous.editorcito") }

    public func restoreDraft() async {
        guard !restoredDraft else { return }
        restoredDraft = true
        guard !isImporting, !isOpening, media.isEmpty, montaje.duracion == 0 else { return }
        for url in [primaryDraft, fallbackDraft] {
            guard let data = try? Data(contentsOf: url),
                  let document = try? ProyectoEditorcito.leer(data) else { continue }
            await instalarProyecto(document, carpeta: nil, nombre: document.nombre ?? "未命名剪辑", recuperado: true)
            return
        }
    }

    private func scheduleAutosave() {
        pendingDraftWrite = true
        autosaveTask?.cancel()
        autosaveTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(350))
            } catch {
                return
            }
            self?.flushDraft()
        }
    }

    @discardableResult
    public func flushDraft() -> Bool {
        autosaveTask?.cancel()
        autosaveTask = nil
        do {
            try FileManager.default.createDirectory(at: draftDirectory, withIntermediateDirectories: true)
            if let old = try? Data(contentsOf: primaryDraft), (try? ProyectoEditorcito.leer(old)) != nil {
                try old.write(to: fallbackDraft, options: .atomic)
            }
            try JSONEncoder().encode(projectFile()).write(to: primaryDraft, options: .atomic)
            pendingDraftWrite = false
            return true
        } catch {
            status = "未能保存自动草稿。请检查可用空间和文件夹权限。"
            return false
        }
    }

    private func projectFile(carpeta: URL? = nil) -> ProyectoEditorcito {
        let base = carpeta ?? carpetaDelProyecto
        return ProyectoEditorcito(
            version: 2,
            nombre: projectName,
            medios: media.map {
                .init(
                    id: $0.id, ruta: $0.url.path,
                    rutaRelativa: ProyectoEditorcito.rutaRelativa(de: $0.url, respectoA: base),
                    duracion: $0.duration, ancho: $0.size.width, alto: $0.size.height,
                    bytes: $0.fileSize, fps: $0.frameRate, vfr: $0.variableFrameRate,
                    nombre: $0.name,
                    bin: $0.bin,
                    subclip: $0.subclipDe,
                    nombreDeArchivo: $0.fileName,
                    esFoto: $0.isPhoto
                )
            },
            montaje: montaje
        )
    }
}

private struct EditSnapshot {
    let media: [MediaItem]
    let montaje: LineaDeTiempo
    let selectedMediaID: UUID?
    let selectedClipID: UUID?
    let selectedClipIDs: Set<UUID>
    let ordenDeSeleccionClips: [UUID]
    var descripcion: String = ""
}

enum EditorError: LocalizedError {
    case exportUnavailable
    case exportFailed
    case invalidProject
    case missingMedia(Int)

    var errorDescription: String? {
        switch self {
        case .exportUnavailable: "系统没有兼容的导出方式。"
        case .exportFailed: "无法完成导出。"
        case .invalidProject: "工程文件已损坏或版本不兼容，当前剪辑仍保留。"
        case .missingMedia(let count): "缺少 \(count) 份原始素材，当前剪辑仍保留。"
        }
    }
}

enum MediaImportError: LocalizedError {
    case notPlayable, invalidDuration, noTracks, videoNotDecodable
    var errorDescription: String? {
        switch self {
        case .notPlayable: "macOS 无法播放此编码格式，或该文件受到保护。"
        case .invalidDuration: "文件没有有效的时长。"
        case .noTracks: "文件内没有可读取的视频或音频轨道。"
        case .videoNotDecodable: "macOS 已识别视频轨道，无法解码它的编码格式。"
        }
    }
}
private extension Collection {
    subscript(safe index: Index) -> Element? { indices.contains(index) ? self[index] : nil }
}
