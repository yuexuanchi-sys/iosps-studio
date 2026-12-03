import SwiftUI
import UniformTypeIdentifiers

/// File › Export As…: the flattened canvas, or frame timelines driving it, sized and previewed as written.
struct ExportAsSheet: View {
    let raster: ExportRaster
    /// The same flattened at 16 bits a channel, when the document has a 16-bit layer to keep.
    let deepRaster: ExportRaster?
    /// The same flattened in half floats, when the document has an HDR layer: what an EXR is written from, the only
    /// format offered that keeps light brighter than white. Without one, EXR isn't offered.
    let hdrRaster: ExportRaster?
    /// The document's layers, which Channel Pack and GIF read; without it, neither is offered.
    let snapshot: ProjectSnapshot?
    private var formats: [ExportFormat] {
        ExportFormat.allCases.filter { ($0 != .exr || hdrRaster != nil) && (($0 != .channelPack && $0 != .gif && $0 != .psd) || snapshot != nil) }
    }
    let session: EditorSession
    let finish: ((data: Data, format: ExportFormat)?) -> Void
    @State private var format: ExportFormat
    @State private var options: JPEGOptions
    @State private var gifOptions: GIFExportOptions
    @State private var width: Int
    @State private var height: Int
    /// Channel Pack's red, green, blue and alpha, in that order.
    @State private var channels: [ChannelPack.Source]
    /// Each document's last Channel Pack choices, while the app is open.
    @MainActor private static var channelChoices: [UUID: [ChannelPack.Source]] = [:]
    /// JPEG's quality from the last export, which the next one starts from.
    private static let qualityKey = "jpegExportQuality"

    init(raster: ExportRaster, deepRaster: ExportRaster? = nil, hdrRaster: ExportRaster? = nil, snapshot: ProjectSnapshot? = nil,
         session: EditorSession, format: ExportFormat, finish: @escaping ((data: Data, format: ExportFormat)?) -> Void) {
        self.raster = raster
        self.snapshot = snapshot
        self.deepRaster = deepRaster
        self.hdrRaster = hdrRaster
        let layers = snapshot?.manifest.layers ?? []
        let remembered = snapshot.flatMap { Self.channelChoices[$0.manifest.documentID] }?
            .filter { if case .layer(let id) = $0 { layers.contains { $0.id == id } } else { true } }
        _channels = State(initialValue: remembered?.count == 4 ? remembered!
                          : ChannelPack.Channel.allCases.map { ChannelPack.defaultSource(for: $0, in: layers) })
        self.session = session
        self.finish = finish
        var start = JPEGOptions()
        if let saved = UserDefaults.standard.object(forKey: Self.qualityKey) as? Double, saved.isFinite {
            start.quality = min(1, max(0, saved))
        }
        _options = State(initialValue: start)
        _outputColor = State(initialValue: snapshot?.manifest.outputColor ?? .sRGB)
        _gifOptions = State(initialValue: GIFExportOptions())
        _format = State(initialValue: (format == .exr && hdrRaster == nil) || ((format == .channelPack || format == .psd) && snapshot == nil) ? .png : format)
        _width = State(initialValue: raster.image.width)
        _height = State(initialValue: raster.image.height)
    }

    /// What's written depends on these; a change makes a new preview.
    struct Settings: Equatable {
        var format: ExportFormat
        var options: JPEGOptions
        var gifOptions: GIFExportOptions
        var width: Int
        var height: Int
        var sixteenBit: Bool
        /// In this CMYK profile's inks, for print (JPEG, TIFF and PDF); nil for RGB.
        var cmyk: CMYKProfile?
        var outputColor: PhotoOutputColor
        /// Channel Pack's sources; empty for the other formats.
        var channels: [ChannelPack.Source] = []
    }
    struct Encoded {
        let id = UUID()
        let settings: Settings
        let data: Data
        let preview: CGImage
        var durations: [TimeInterval] = []
    }
    private var settings: Settings {
        Settings(format: format, options: options, gifOptions: gifOptions, width: width, height: height, sixteenBit: sixteenBit && canChooseDepth,
                 cmyk: cmyk && takesCMYK ? profile : nil, outputColor: effectiveOutputColor, channels: format == .channelPack ? channels : [])
    }
    /// The formats that can be written in a printer's inks.
    private var takesCMYK: Bool { format == .jpeg || format == .tiff || format == .pdf }
    /// CMYK for print: off each time, as most exports are for screens.
    @State private var cmyk = false
    @State private var outputColor: PhotoOutputColor
    private var takesProfile: Bool { format == .png || takesCMYK }
    private var takesGray: Bool { format == .png || format == .tiff || format == .pdf }
    private var canChooseDepth: Bool { deepRaster != nil && (format == .png || (format == .tiff && !cmyk)) }
    private var effectiveOutputColor: PhotoOutputColor {
        guard takesProfile else { return .sRGB }
        return outputColor == .grayscale && !takesGray ? .sRGB : outputColor
    }
    /// The CMYK profile, as View › CMYK › Profile sets it.
    private var profile: CMYKProfile? { session.proofProfile ?? CMYK.chosen }
    /// A PNG at 16 bits a channel: off by default, it's about twice the size.
    @State private var sixteenBit = false
    @State private var result: Encoded?
    @State private var error: String?
    @State private var gifProgress: (completed: Int, total: Int)?
    @State private var gifPreviewImage: CGImage?
    @State private var gifPreviewIndex = 0
    @State private var isGIFPreviewPlaying = true
    private var isReady: Bool { result?.settings == settings && error == nil }
    /// The preview's zoom, 1 being 100%; nil fits the whole image.
    @State private var zoom: Double?
    @Environment(\.displayScale) private var displayScale
    private var previewFrame: CGSize {
        CGSize(width: JPEGPreview.frame.width, height: 188)
    }
    private var shownZoom: Double {
        zoom ?? JPEGPreview.fitZoom(width: width, height: height, in: previewFrame, displayScale: displayScale)
    }

    var body: some View { sheet.roundedControls() }
    @ViewBuilder private var sheet: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("导出为").font(.title2.bold())
                Spacer()
                if format == .gif, let result, result.durations.count > 1 {
                    Button {
                        if !isGIFPreviewPlaying, gifPreviewIndex == result.durations.count - 1, !gifOptions.loopsForever {
                            gifPreviewIndex = 0
                            gifPreviewImage = result.preview
                        }
                        isGIFPreviewPlaying.toggle()
                    } label: { Image(systemName: isGIFPreviewPlaying ? "pause.fill" : "play.fill").foregroundStyle(.white) }
                        .disabled(!isReady)
                        .help(isGIFPreviewPlaying ? "暂停动图预览。" : "播放动图预览。")
                        .accessibilityLabel(isGIFPreviewPlaying ? "暂停动图预览" : "播放动图预览")
                }
                Button("适合窗口") { zoom = nil }.disabled(zoom == nil)
                    .help("显示完整画面（⌘0）")
                Button { zoomBy(1) } label: { Image(systemName: "plus.magnifyingglass") }
                    .disabled(JPEGPreview.step(from: shownZoom, in: 1) == nil)
                    .help("放大（⌘+），当前 \(percent)。100% 时按实际像素预览。")
                Button { zoomBy(-1) } label: { Image(systemName: "minus.magnifyingglass") }
                    .disabled(JPEGPreview.step(from: shownZoom, in: -1) == nil)
                    .help("缩小（⌘−），当前 \(percent)。")
            }
            .padding(.bottom, format == .channelPack ? -4 : -8)
            HStack(spacing: 8) {
                Text("导出用途")
                Button("高清原图保存") { applyPreset(.png, quality: 1, maxSide: nil, keepsDepth: true) }
                    .accessibilityIdentifier("export-preset-full-size")
                Button("适合聊天发送") { applyPreset(.jpeg, quality: 0.72, maxSide: 1600) }
                    .accessibilityIdentifier("export-preset-chat")
                Button("透明底贴纸图") { applyPreset(.png, quality: 1, maxSide: nil) }
                    .accessibilityIdentifier("export-preset-sticker")
                if snapshot != nil {
                    Button("动图表情") { applyPreset(.gif, quality: 1, maxSide: 640) }
                        .accessibilityIdentifier("export-preset-gif")
                }
            }
            ZStack {
                Color(white: 0.12)
                if let result {
                    JPEGPreview(image: result.settings.format == .gif ? gifPreviewImage ?? result.preview : result.preview,
                                pixelWidth: result.settings.width, pixelHeight: result.settings.height, zoom: $zoom)
                }
                if !isReady && error == nil {
                    ProgressView().padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                }
            }.frame(width: previewFrame.width, height: previewFrame.height).clipped()
                .help("预览会应用已启用的蒙版。拖动或滚动可平移，双击切换适合窗口和实际像素。")
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: format == .channelPack ? 8 : 12) {
                GridRow {
                    Text("格式")
                    // The everyday formats side by side, JPEG first; the rest (PDF, and EXR with an HDR layer) in a menu beside them,
                    // which takes the chosen one's name.
                    HStack(spacing: 12) {
                        Picker("格式", selection: $format) {
                            ForEach([ExportFormat.jpeg, .png], id: \.self) { Text($0.displayName).tag($0) }
                        }
                        .pickerStyle(.segmented).labelsHidden().fixedSize()
                        moreFormats
                    }
                }
                // A Photoshop file keeps every layer as it is, at the document's size.
                if format != .psd {
                GridRow {
                    Text("像素尺寸")
                    HStack(spacing: 6) {
                        sizeField(width, set: setWidth).accessibilityIdentifier("export-width").help("按比例调整导出宽度。")
                        Text("×").foregroundStyle(.secondary)
                        sizeField(height, set: setHeight).accessibilityIdentifier("export-height").help("按比例调整导出高度。")
                        Text("px").foregroundStyle(.secondary)
                        Menu("\(scalePercent)%") {
                            ForEach([25, 50, 75, 100, 200], id: \.self) { percent in
                                Button("\(percent)%") { setScale(Double(percent) / 100) }
                            }
                        }
                        .fixedSize().help("调整导出尺寸，工程尺寸保持不变。")
                    }
                }
                }
                if format == .psd, let notes = snapshot.flatMap({ PSDWriter.summary(PSDWriter.notes(for: $0)) }) {
                    GridRow {
                        Text("转换说明")
                        Text(notes).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("psd-export-conversion-notes")
                            .frame(maxWidth: 420, alignment: .leading)
                    }
                }
                if format == .jpeg {
                    GridRow {
                        Text("画质")
                        HStack {
                            AppSlider(value: $options.quality, in: 0...1, step: 0.01).frame(width: 295)
                                .accessibilityLabel("画质")
                                .accessibilityIdentifier("export-jpeg-quality")
                            Text("\(Int((options.quality * 100).rounded()))%").monospacedDigit().frame(width: 45, alignment: .trailing)
                        }
                    }
                }
                if canChooseDepth {
                    GridRow {
                        Text("位深")
                        Toggle("每通道 16 位", isOn: $sixteenBit)
                            .accessibilityIdentifier("export-sixteen-bit")
                            .help("保留 16 位图层的精度，文件约为 8 位版本的两倍大小。")
                    }
                }
                if takesProfile {
                    GridRow {
                        Text("色彩")
                        HStack(spacing: 10) {
                            colorMenu
                            // CMYK goes through View › CMYK › Profile's profile, named under the settings; a printer's own
                            // can be loaded here too.
                            if cmyk {
                                Button("选取色彩配置…") { loadProfile() }
                                    .help("选用印刷方提供的 CMYK ICC 配置。")
                            }
                        }
                    }
                }
                if format == .channelPack {
                    GridRow {
                        Text("源通道")
                        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 8) {
                            GridRow {
                                Text("红色").fixedSize().accessibilityIdentifier("channelPackLabelRed")
                                channelPicker(0, channel: .red)
                                Text("绿色").fixedSize().padding(.leading, 8).accessibilityIdentifier("channelPackLabelGreen")
                                channelPicker(1, channel: .green)
                            }
                            GridRow {
                                Text("蓝色").fixedSize().accessibilityIdentifier("channelPackLabelBlue")
                                channelPicker(2, channel: .blue)
                                Text("透明").fixedSize().padding(.leading, 8).accessibilityIdentifier("channelPackLabelAlpha")
                                channelPicker(3, channel: .alpha)
                            }
                        }
                    }
                    GridRow {
                        Text("通道映射")
                        VStack(alignment: .leading, spacing: 4) {
                            Text(channelPackSummary)
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: 420, alignment: .leading)
                                .accessibilityIdentifier("channelPackMappingSummary")
                            if let notice = channelPackNotice {
                                Text(notice)
                                    .font(.callout)
                                    .foregroundStyle(.orange)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: 420, alignment: .leading)
                                    .accessibilityIdentifier("channelPackNotice")
                            }
                        }
                    }
                }
                if format == .pdf {
                    GridRow {
                        Text("印刷尺寸")
                        Text(pageSize).foregroundStyle(.secondary)
                    }
                }
                if format == .gif {
                    GridRow {
                        Text("循环")
                        Picker("循环", selection: $gifOptions.loopsForever) {
                            Text("持续循环").tag(true)
                            Text("播放一次").tag(false)
                        }.pickerStyle(.segmented).labelsHidden().fixedSize()
                            .disabled(!gifHasAnimation)
                    }
                    GridRow {
                        Text("透明度")
                        Toggle("保留透明区域", isOn: $gifOptions.keepsTransparency)
                            .help("GIF 像素只能完全透明或不透明，柔和边缘以 50% 为界。")
                    }
                    GridRow {
                        Text("帧信息")
                        Text(gifSummary).foregroundStyle(.secondary)
                    }
                }
                // JPEG has no transparency, and a PDF's page shows through it, so both fill it with a color.
                if format == .jpeg || format == .pdf || (format == .tiff && cmyk) || (format == .gif && !gifOptions.keepsTransparency) {
                    GridRow {
                        Text("背景")
                        DialogColorSwatch(title: "导出背景", color: format == .gif ? gifMatte : matte, session: session)
                            .help("用此颜色填充透明区域。")
                    }
                }
            }
            if let notice = colorNotice {
                Text(notice).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: JPEGPreview.frame.width, alignment: .leading)
                    .accessibilityIdentifier("export-color-notice")
            }
            HStack(spacing: 10) {
                Text(format == .psd ? "保留可兼容的图层、编组和蒙版 · sRGB"
                     : format == .channelPack ? "图层亮度打包为通道 · PNG"
                     : format == .gif ? "最多 256 色 · sRGB" : format == .exr ? "保留超出标准白的亮度与透明度"
                     : takesCMYK && cmyk ? "CMYK · \(profile?.displayName ?? "无色彩配置")"
                     : effectiveOutputColor == .grayscale ? "灰度 · 透明区域填白"
                     : format == .png || format == .tiff ? "保留透明度 · \(effectiveOutputColor.title)" : effectiveOutputColor.title)
                    .font(format == .channelPack ? .callout : .body)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
                Spacer()
                if isReady, let result {
                    Text(ByteCountFormatter.string(fromByteCount: Int64(result.data.count), countStyle: .file)).monospacedDigit()
                } else if error == nil {
                    Text(format == .gif ? gifProgress.map { "正在处理第 \(min($0.completed + 1, $0.total)) 帧，共 \($0.total) 帧…" } ?? "正在生成预览…" : "正在生成预览…")
                        .foregroundStyle(.secondary).monospacedDigit()
                }
                Button("取消") { DialogColorSwatch.closePicker(session); finish(nil) }
                    .accessibilityIdentifier("exportAsCancel")
                    .configuredNativeShortcut(.escape)
                Button("导出…") {
                    DialogColorSwatch.closePicker(session)
                    if format == .jpeg { UserDefaults.standard.set(options.quality, forKey: Self.qualityKey) }
                    if format == .channelPack, let snapshot { Self.channelChoices[snapshot.manifest.documentID] = channels }
                    if let result { finish((result.data, result.settings.format)) }
                }
                    .accessibilityIdentifier("exportAsConfirm")
                    .configuredNativeShortcut(.return)
                    .disabled(!isReady)
            }
            if let error { Text(error).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true).frame(maxWidth: JPEGPreview.frame.width, alignment: .leading) }
        }
        .padding(format == .channelPack ? 18 : 24)
        .onAppear {
            setScale(Double(width) / Double(raster.image.width))
            session.previewZoom = { command in
                switch command {
                case .zoomIn: zoomBy(1)
                case .zoomOut: zoomBy(-1)
                case .fit: zoom = nil
                case .actual: zoom = 1
                }
            }
        }
        .onDisappear { session.previewZoom = nil }
        .onChange(of: format) { setScale(Double(width) / Double(raster.image.width)) }
        .task(id: settings) {
            let requested = settings
            error = nil
            gifProgress = nil
            do {
                try await Task.sleep(for: .milliseconds(200))
                if requested.format == .gif, let snapshot {
                    let encoded = try await GIFExporter.shared.encode(snapshot, width: requested.width, height: requested.height,
                        options: requested.gifOptions) { completed, total in
                            await MainActor.run {
                                if settings == requested { gifProgress = (completed, total) }
                            }
                        }
                    try Task.checkCancellation()
                    gifPreviewIndex = 0
                    gifPreviewImage = encoded.preview
                    isGIFPreviewPlaying = true
                    result = Encoded(settings: requested, data: encoded.data, preview: encoded.preview, durations: encoded.durations)
                    return
                }
                if requested.format == .psd, let snapshot {
                    let written = try await ImageExporter.shared.psdData(snapshot)
                    try Task.checkCancellation()
                    result = Encoded(settings: requested, data: written.data, preview: written.preview)
                    return
                }
                if requested.format == .channelPack, let snapshot {
                    let packed = try await ImageExporter.shared.channelPack(snapshot, sources: requested.channels,
                                                                            width: requested.width, height: requested.height)
                    try Task.checkCancellation()
                    result = Encoded(settings: requested, data: packed.data, preview: packed.preview)
                    return
                }
                var source = requested.format == .exr ? hdrRaster ?? raster : requested.sixteenBit ? deepRaster ?? raster : raster
                if requested.format != .exr, let snapshot, source.image.colorSpace != requested.outputColor.rgbSpace {
                    source = try await ImageExporter.shared.render(snapshot, sixteenBit: requested.sixteenBit,
                                                                   rgbSpace: requested.outputColor.rgbSpace)
                }
                var sized = try await ImageExporter.shared.resized(source, width: requested.width, height: requested.height)
                if requested.outputColor == .grayscale, requested.cmyk == nil {
                    sized = try ExportRaster(image: PhotoColor.grayscale(sized.image, over: CGColor(gray: 1, alpha: 1)),
                                             resolution: sized.resolution)
                }
                let data: Data, preview: CGImage
                switch requested.format {
                case .jpeg:
                    let encoded = try await ImageExporter.shared.jpeg(sized, options: requested.options, cmyk: requested.cmyk)
                    (data, preview) = (encoded.data, encoded.preview)
                case .tiff:
                    let matte = CGColor(srgbRed: requested.options.red, green: requested.options.green, blue: requested.options.blue, alpha: 1)
                    (data, preview) = try await ImageExporter.shared.tiffData(sized, cmyk: requested.cmyk, matte: matte)
                case .png, .channelPack: (data, preview) = (try await ImageExporter.shared.pngData(sized), sized.image)
                // Shown as everything is, brighter than white as white.
                case .exr: (data, preview) = (try await ImageExporter.shared.exrData(sized), try DeepLayer.dithered(sized.image))
                case .pdf:
                    let background = CGColor(srgbRed: requested.options.red, green: requested.options.green,
                                             blue: requested.options.blue, alpha: 1)
                    data = try await ImageExporter.shared.pdfData(sized, background: background, cmyk: requested.cmyk)
                    if let cmyk = requested.cmyk {
                        preview = try CMYK.convert(sized.image, to: cmyk, over: background)
                    } else {
                        preview = requested.outputColor == .grayscale
                            ? sized.image : try await ImageExporter.shared.flattened(sized, over: background)
                    }
                case .gif, .psd: return
                }
                try Task.checkCancellation()
                result = Encoded(settings: requested, data: data, preview: preview)
            } catch is CancellationError {
                // A newer setting superseded this preview.
            } catch {
                guard !Task.isCancelled else { return }
                self.error = error.localizedDescription
            }
        }
        .task(id: GIFPreviewRequest(resultID: result?.id, isPlaying: isGIFPreviewPlaying, isReady: isReady)) {
            guard isReady, isGIFPreviewPlaying, let result, result.settings.format == .gif,
                  result.durations.count > 1 else { return }
            do {
                try await GIFPreviewPlayback.play(durations: result.durations, startingAt: gifPreviewIndex,
                                                   loops: result.settings.gifOptions.loopsForever) { index in
                    let image = try await GIFExporter.shared.preview(result.data, index: index)
                    try Task.checkCancellation()
                    gifPreviewIndex = index
                    gifPreviewImage = image
                }
                isGIFPreviewPlaying = false
            } catch is CancellationError {
                // A setting changed, playback paused, or the dialog closed.
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private struct GIFPreviewRequest: Equatable {
        let resultID: UUID?
        let isPlaying: Bool
        let isReady: Bool
    }
    private var gifSchedule: GIFExportSchedule? { snapshot.flatMap { try? GIFExportSchedule($0, options: gifOptions) } }
    private var gifHasAnimation: Bool {
        guard let snapshot else { return false }
        return snapshot.gifExportLayers.contains { (snapshot.animations[$0.id]?.frames.count ?? 0) > 1 }
    }
    private var gifSummary: String {
        guard !(snapshot?.gifExportLayers ?? []).isEmpty else { return "1 帧 · 当前画布" }
        guard let schedule = gifSchedule else { return "—" }
        let count = "\(schedule.frames.count) 帧"
        let durations = schedule.durations
        return "\(count) · \(durations.reduce(0, +).formatted(.number.precision(.fractionLength(0...2)))) 秒"
    }

    /// RGB or CMYK: one small menu, as few need CMYK. The profile CMYK goes through is View › CMYK › Profile's, named in
    /// the line under the settings.
    private var colorMenu: some View {
        Menu(takesCMYK && cmyk ? "印刷 CMYK" : effectiveOutputColor.title) {
            ForEach(PhotoOutputColor.allCases.filter { takesGray || $0 != .grayscale }, id: \.self) { color in
                Button(color.scenario) {
                    outputColor = color
                    cmyk = false
                }
                .accessibilityIdentifier("export-profile-" + color.rawValue)
            }
            if takesCMYK {
                Button("印刷输出 · CMYK") { cmyk = true }
                    .disabled(profile == nil)
                    .accessibilityIdentifier("export-profile-cmyk")
            }
        }
        .menuStyle(.button).buttonStyle(.bordered).fixedSize()
        .help("为屏幕、灰度照片或印刷选择合适的色彩配置。")
        .accessibilityIdentifier("export-color-profile")
    }

    private var colorNotice: String? {
        if hdrRaster != nil, format != .exr && format != .channelPack {
            return "此格式将超出标准白的部分转换为普通亮度。保留高光细节可选 OpenEXR。"
        }
        if deepRaster != nil, !settings.sixteenBit && !canChooseDepth, format != .psd && format != .exr {
            return "当前选项输出每通道 8 位。保留更高精度可选 16 位 PNG 或 RGB TIFF。"
        }
        if takesProfile, !takesGray, outputColor == .grayscale && !cmyk {
            return "灰度输出可选 PNG、TIFF 或 PDF。这次 JPEG 使用 sRGB。"
        }
        return nil
    }

    private func loadProfile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "icc") ?? .data, UTType(filenameExtension: "icm") ?? .data]
        panel.message = "选择 CMYK ICC 色彩配置。"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { session.proofProfile = try CMYK.load(url) }
        catch { self.error = error.localizedDescription }
    }

    /// Animation formats, TIFF, PDF, and EXR with an HDR layer: a menu beside PNG and JPEG, blue with the chosen one's name while it's chosen,
    /// as the selected segment beside it would be.
    @ViewBuilder private var moreFormats: some View {
        let others = formats.filter { $0 != .png && $0 != .jpeg }
        let chosen = others.contains(format)
        let menu = Menu(chosen ? format.displayName : "更多格式") {
            Picker("更多格式", selection: $format) {
                ForEach(others, id: \.self) { kind in
                    Text(kind.displayName).tag(kind).accessibilityIdentifier("export-format-\(kind.controlID)")
                }
            }
            .pickerStyle(.inline).labelsHidden()
        }
        .menuStyle(.button).fixedSize()
        .accessibilityIdentifier("exportMoreFormats")
        .help("更多格式包括 TIFF、PDF、GIF、通道打包和 PSD。含高动态范围图层时也可用 EXR。")
        if chosen { menu.buttonStyle(.borderedProminent) } else { menu.buttonStyle(.bordered) }
    }

    private var channelPackLayerOptions: [ProjectLayerRecord] {
        (snapshot?.manifest.layers ?? []).reversed().filter { $0.adjustment == nil }
    }

    private var channelPackSummary: String {
        let layers = snapshot?.manifest.layers ?? []
        let labels = ["红", "绿", "蓝", "透明"]
        return zip(labels, channels).map { label, source in
            switch source {
            case .black: return "\(label)：纯黑"
            case .white: return "\(label)：纯白"
            case .layer(let id):
                let name = layers.first(where: { $0.id == id })?.name ?? "图层缺失"
                return "\(label)：\(name)"
            }
        }.joined(separator: " · ")
    }

    private var channelPackNotice: String? {
        if channelPackLayerOptions.isEmpty {
            return "当前工程没有可用的像素或编组源图层，各通道将使用默认黑／白值导出。"
        }
        let labels = ["红", "绿", "蓝", "透明"]
        let constants = zip(labels, channels).compactMap { label, source -> String? in
            if case .layer = source { return nil }
            return label
        }
        guard !constants.isEmpty else { return nil }
        return "未指定源图层的通道（\(constants.joined(separator: "、"))）将使用纯黑／纯白常量填充。"
    }

    /// A channel's source: one of the document's layers or groups, top first, or solid black or white.
    private func channelPicker(_ index: Int, channel: ChannelPack.Channel) -> some View {
        return Picker(channel.displayName, selection: $channels[index]) {
            Text("纯黑").tag(ChannelPack.Source.black)
            Text("纯白").tag(ChannelPack.Source.white)
            Divider()
            ForEach(channelPackLayerOptions, id: \.id) { layer in
                Text(layer.name).tag(ChannelPack.Source.layer(layer.id))
            }
        }
        .labelsHidden()
        .frame(width: 140, alignment: .leading)
        .accessibilityIdentifier("channelPack\(channel.rawValue)")
        .help("从图层或编组的亮度取值，也可以填充纯黑或纯白。")
    }

    private func sizeField(_ value: Int, set: @escaping (Int) -> Void) -> some View {
        TextField("", value: Binding(get: { value }, set: set), format: .number.grouping(.never))
            .frame(width: 64).multilineTextAlignment(.trailing)
    }
    /// Both sides follow one, keeping the canvas's proportions, within the export limits.
    private func setWidth(_ value: Int) { setScale(Double(value) / Double(raster.image.width)) }
    private func setHeight(_ value: Int) { setScale(Double(value) / Double(raster.image.height)) }
    private func setScale(_ scale: Double) {
        let maximumSide = DocumentLimits.maxSide
        let largest = min(Double(maximumSide) / Double(max(raster.image.width, raster.image.height)),
                          (Double(DocumentLimits.maxSurfacePixels) / Double(raster.image.width * raster.image.height)).squareRoot())
        let clamped = min(largest, max(0.01, scale.isFinite ? scale : 1))
        width = max(1, Int((Double(raster.image.width) * clamped).rounded()))
        height = max(1, Int((Double(raster.image.height) * clamped).rounded()))
    }
    private var scalePercent: Int { Int((Double(width) / Double(raster.image.width) * 100).rounded()) }
    /// The PDF page: the export's pixels at the document's resolution.
    private var pageSize: String {
        let dpi = raster.resolution > 0 ? raster.resolution : 72
        let inches = { (pixels: Int) in (Double(pixels) / dpi).formatted(.number.precision(.fractionLength(0...2))) }
        return "\(inches(width)) × \(inches(height)) 英寸 · \(Int(dpi.rounded())) DPI"
    }
    private func applyPreset(_ chosen: ExportFormat, quality: Double, maxSide: Int?, keepsDepth: Bool = false) {
        format = chosen
        options = JPEGOptions()
        options.quality = quality
        gifOptions = GIFExportOptions()
        cmyk = false
        outputColor = chosen == .jpeg ? .sRGB : snapshot?.manifest.outputColor ?? .sRGB
        sixteenBit = keepsDepth && deepRaster != nil
        let side = max(raster.image.width, raster.image.height)
        setScale(maxSide.map { min(1, Double($0) / Double(side)) } ?? 1)
        zoom = nil
    }

    private var percent: String { "\(Int((shownZoom * 100).rounded()))%" }
    private func zoomBy(_ direction: Int) {
        if let next = JPEGPreview.step(from: shownZoom, in: direction) { zoom = next }
    }
    private var matte: Binding<PaletteColor> {
        Binding(get: { PaletteColor(red: options.red, green: options.green, blue: options.blue) },
                set: { options.red = $0.red; options.green = $0.green; options.blue = $0.blue })
    }
    private var gifMatte: Binding<PaletteColor> {
        Binding(get: { PaletteColor(red: gifOptions.red, green: gifOptions.green, blue: gifOptions.blue) },
                set: { gifOptions.red = $0.red; gifOptions.green = $0.green; gifOptions.blue = $0.blue })
    }
}

/// The export, fitted or zoomed (1 is 100%: one image pixel per screen pixel, as the canvas counts it), where it
/// can be dragged or scrolled around. Double-click switches between Fit and 100%.
struct JPEGPreview: View {
    static let frame = CGSize(width: 560, height: 330)
    static let steps: [Double] = [0.25, 0.5, 1, 2, 4, 8]
    let image: CGImage
    /// The exported image's size, which the preview may have been decoded smaller than.
    let pixelWidth: Int
    let pixelHeight: Int
    @Binding var zoom: Double?
    @Environment(\.displayScale) private var displayScale
    @State private var position = ScrollPosition()
    @State private var offset = CGPoint.zero
    @State private var dragStart: CGPoint?

    /// The zoom at which the whole image fits `frame`.
    static func fitZoom(width: Int, height: Int, in frame: CGSize, displayScale: CGFloat) -> Double {
        let points = CGSize(width: CGFloat(width) / max(1, displayScale), height: CGFloat(height) / max(1, displayScale))
        return Double(min(frame.width / points.width, frame.height / points.height))
    }
    /// The next zoom step past `zoom` in `direction` (1 in, −1 out), or nil at the end.
    static func step(from zoom: Double, in direction: Int) -> Double? {
        direction > 0 ? steps.first { $0 > zoom * 1.001 } : steps.last { $0 < zoom * 0.999 }
    }

    var body: some View {
        GeometryReader { geometry in
            if let zoom {
                let size = shownSize(zoom)
                ScrollView([.horizontal, .vertical]) {
                    // Nearest-neighbor from 100% up, so each pixel of the JPEG and its artifacts shows as it is.
                    Image(decorative: image, scale: 1).resizable().interpolation(zoom >= 1 ? .none : .high)
                        .frame(width: size.width, height: size.height)
                        .background { Self.checkerboard }
                        .frame(minWidth: geometry.size.width, minHeight: geometry.size.height)
                }
                .scrollIndicators(.visible)
                .scrollPosition($position)
                .onScrollGeometryChange(for: CGPoint.self, of: { $0.contentOffset }) { _, new in offset = new }
                .gesture(DragGesture(minimumDistance: 1)
                    .onChanged { drag in
                        let start = dragStart ?? offset
                        dragStart = start
                        position.scrollTo(point: CGPoint(x: start.x - drag.translation.width, y: start.y - drag.translation.height))
                    }
                    .onEnded { _ in dragStart = nil })
                .onTapGesture(count: 2) { self.zoom = nil }
                .onAppear { keepCentered(from: nil, to: zoom, in: geometry.size) }
                .onChange(of: zoom) { old, new in keepCentered(from: old, to: new, in: geometry.size) }
                .pointerStyle(dragStart == nil ? .grabIdle : .grabActive)
            } else {
                Image(decorative: image, scale: 1).resizable().interpolation(.high).scaledToFit()
                    .background { Self.checkerboard }
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { self.zoom = 1 }
            }
        }
    }

    /// The canvas's checkerboard behind the image, 10-point squares of two grays, so a transparent PNG shows where its
    /// edges are and what's see-through. A small tile repeated, however far the preview is zoomed.
    private static let checkerboard: some View = Image(nsImage: {
        let tile = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { _ in
            NSColor(white: 0.30, alpha: 1).setFill()
            NSRect(x: 0, y: 0, width: 20, height: 20).fill()
            NSColor(white: 0.35, alpha: 1).setFill()
            NSRect(x: 0, y: 10, width: 10, height: 10).fill()
            NSRect(x: 10, y: 0, width: 10, height: 10).fill()
            return true
        }
        return tile
    }()).resizable(resizingMode: .tile)

    /// The image's size on screen at `zoom`, in points.
    private func shownSize(_ zoom: Double) -> CGSize {
        CGSize(width: CGFloat(pixelWidth) / max(1, displayScale) * zoom, height: CGFloat(pixelHeight) / max(1, displayScale) * zoom)
    }

    /// Zooming keeps the middle of the view on the same part of the image; coming from Fit, it starts at the center.
    private func keepCentered(from old: Double?, to new: Double?, in view: CGSize) {
        guard let new else { return }
        let size = shownSize(new)
        var middle = CGPoint(x: size.width / 2, y: size.height / 2)
        if let old {
            let before = shownSize(old)
            let fx = before.width > 0 ? (offset.x + min(view.width, before.width) / 2) / before.width : 0.5
            let fy = before.height > 0 ? (offset.y + min(view.height, before.height) / 2) / before.height : 0.5
            middle = CGPoint(x: fx * size.width, y: fy * size.height)
        }
        position.scrollTo(point: CGPoint(x: min(max(0, middle.x - view.width / 2), max(0, size.width - view.width)),
                                         y: min(max(0, middle.y - view.height / 2), max(0, size.height - view.height))))
    }
}
