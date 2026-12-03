import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SmartSourceButton: View {
    let session: EditorSession
    @State private var showsControls = false

    var body: some View {
        Button(session.activeLayer?.smartSource == nil ? "转为非破坏源图层" : "智能滤镜…") {
            showsControls = session.activeLayer?.smartSource != nil || session.useEmbeddedSmartSource()
            if !showsControls { session.brushError = "无法保存源素材。请先缩小文件或减少图层。" }
        }
        .accessibilityIdentifier("smart-source-open")
        .disabled(!session.canEditLayers || (session.activeLayer?.smartSource == nil && !session.canCreateSmartSource))
        .sheet(isPresented: $showsControls) {
            if let source = session.activeLayer?.smartSource {
                SmartSourcePane(session: session, initial: source) { showsControls = false }
            }
        }
    }
}

private struct SmartSourcePane: View {
    let session: EditorSession
    let finish: () -> Void
    @State private var draft: SmartSource
    @State private var selectedStage: UUID?
    @State private var linkMissing = false
    @State private var preview: CGImage?
    @State private var processing = false
    @State private var message: String?
    @State private var operation: Task<Void, Never>?

    init(session: EditorSession, initial: SmartSource, finish: @escaping () -> Void) {
        self.session = session
        self.finish = finish
        _draft = State(initialValue: initial)
        _selectedStage = State(initialValue: initial.record.stages.first?.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("智能滤镜").font(.title2.bold())
            sourceControls
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    stageList
                    addStageMenu
                    if let index = indexOfSelection {
                        stageSettings(index)
                        Toggle("使用共用蒙版", isOn: $draft.record.stages[index].usesSharedMask)
                            .accessibilityIdentifier("smart-stage-shared-mask")
                        Button("移除此滤镜") { removeStage(at: index) }
                            .accessibilityIdentifier("smart-stage-remove")
                    }
                }
                .frame(width: 235)
                VStack(alignment: .leading, spacing: 8) {
                    Text("滤镜预览").font(.headline)
                    Image(decorative: preview ?? draft.source.thumbnail, scale: 1).resizable().scaledToFit()
                        .frame(width: 232, height: 123)
                        .accessibilityIdentifier("smart-filter-preview")
                    if let index = indexOfSelection {
                        SmartFilterMaskPane(thumbnail: draft.source.thumbnail, mask: maskBinding(for: index))
                    }
                }
            }
            .disabled(processing)
            if let message { Text(message).foregroundStyle(.orange).accessibilityIdentifier("smart-source-message") }
            HStack {
                if !processing {
                    Button("栅格化源图层") {
                        session.rasterizeSmartSource()
                        finish()
                    }
                    .accessibilityIdentifier("smart-source-rasterize")
                    .help("保留滤镜效果为普通像素，可通过撤销恢复智能滤镜。")
                }
                Spacer()
                Button("取消") { operation?.cancel(); finish() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("smart-source-cancel")
                Button(processing ? "正在处理…" : "应用") { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(processing)
                    .accessibilityIdentifier("smart-source-apply")
            }
        }
        .padding(22)
        .frame(width: 540)
        .task(id: draft) { await renderPreview() }
        .task(id: draft.record.link) {
            if let link = draft.record.link { linkMissing = !(await SmartSourceRenderer.shared.linkExists(link)) }
            else { linkMissing = false }
        }
        .onDisappear { operation?.cancel() }
    }

    private var indexOfSelection: Int? {
        draft.record.stages.firstIndex(where: { $0.id == selectedStage })
    }

    private var sourceControls: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let link = draft.record.link {
                Text("链接文件　\(link.name)").lineLimit(1).truncationMode(.middle)
                if linkMissing {
                    Text("源文件无法读取，画面仍使用上次保存的素材。")
                        .foregroundStyle(.orange).accessibilityIdentifier("smart-source-missing")
                }
            } else {
                Text("原图片已嵌入工程。").foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                Button("替换图片内容…") { chooseSource(linked: false) }.accessibilityIdentifier("smart-source-replace")
                Button(draft.record.link == nil ? "链接源文件…" : "重新定位源文件…") { chooseSource(linked: true) }
                    .accessibilityIdentifier("smart-source-relink")
            }
            .disabled(processing)
        }
    }

    private var stageList: some View {
        ScrollView {
            VStack(spacing: 4) {
                ForEach($draft.record.stages) { $stage in
                    HStack {
                        Toggle(isOn: $stage.isEnabled) { Text("启用") }.labelsHidden()
                            .accessibilityLabel("启用\(stage.parameters.kind.displayName)")
                            .accessibilityIdentifier("smart-stage-enable-\(stage.id.uuidString)")
                        Button(stage.parameters.kind.displayName) { selectedStage = stage.id }
                            .buttonStyle(.plain).frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("smart-stage-\(stage.id.uuidString)")
                        Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    .padding(6)
                    .background(selectedStage == stage.id ? Color.accentColor.opacity(0.18) : .clear,
                                in: RoundedRectangle(cornerRadius: 5))
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { selectedStage = stage.id }
                    .draggable(stage.id.uuidString)
                    .dropDestination(for: String.self) { items, _ in
                        guard let first = items.first, let id = UUID(uuidString: first),
                              let from = draft.record.stages.firstIndex(where: { $0.id == id }),
                              let to = draft.record.stages.firstIndex(where: { $0.id == stage.id }),
                              from != to else { return false }
                        draft.record.stages.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
                        selectedStage = id
                        return true
                    }
                }
                if draft.record.stages.isEmpty {
                    Text("添加滤镜后可双击编辑，拖动可调整顺序。")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(height: 116)
        .accessibilityIdentifier("smart-stage-list")
    }

    private var addStageMenu: some View {
        Menu("添加滤镜") {
            Button("高斯模糊") { addStage(.blur(radius: 5, keepsTransparency: true)) }
                .accessibilityIdentifier("smart-stage-add-blur")
            Button("锐化") { addStage(.sharpen(amount: 100, radius: 1)) }
                .accessibilityIdentifier("smart-stage-add-sharpen")
            Button("基础调色") { addStage(.tone(PhotoBasicAdjustments())) }
                .accessibilityIdentifier("smart-stage-add-tone")
            Button("RAW 显影滤镜") { addStage(.cameraRaw(CameraRawSettings())) }
                .accessibilityIdentifier("smart-stage-add-camera-raw")
            Button("体积光") { addStage(.volumetric(VolumetricLightSettings())) }
                .accessibilityIdentifier("smart-stage-add-volume")
        }
        .disabled(draft.record.stages.count >= SmartSourceRecord.maximumStages)
        .accessibilityIdentifier("smart-stage-add")
    }

    @ViewBuilder private func stageSettings(_ index: Int) -> some View {
        switch draft.record.stages[index].parameters {
        case .blur(let radius, let keepsTransparency):
            parameter("模糊半径", id: "blur-radius", value: radius, in: 0.1...250) {
                draft.record.stages[index].parameters = .blur(radius: $0, keepsTransparency: keepsTransparency)
            }
        case .sharpen(let amount, let radius):
            parameter("锐化强度", id: "sharpen-amount", value: amount, in: 0...300) {
                draft.record.stages[index].parameters = .sharpen(amount: $0, radius: radius)
            }
            parameter("锐化半径", id: "sharpen-radius", value: radius, in: 0.1...20) {
                draft.record.stages[index].parameters = .sharpen(amount: amount, radius: $0)
            }
        case .tone(let value):
            parameter("亮度", id: "brightness", value: value.brightness, in: -100...100) {
                var grade = value; grade.brightness = $0
                draft.record.stages[index].parameters = .tone(grade)
            }
            parameter("对比度", id: "contrast", value: value.contrast, in: -100...100) {
                var grade = value; grade.contrast = $0
                draft.record.stages[index].parameters = .tone(grade)
            }
        case .cameraRaw(let value):
            parameter("曝光", id: "raw-exposure", value: Double(value.exposure), in: -5...5) {
                var grade = value; grade.exposure = Float($0)
                draft.record.stages[index].parameters = .cameraRaw(grade.normalized)
            }
        case .volumetric(let value):
            parameter("亮度", id: "volumetric-intensity", value: value.intensity, in: 0...100) {
                var light = value; light.intensity = $0
                draft.record.stages[index].parameters = .volumetric(light)
            }
        }
    }

    private func parameter(_ title: String, id: String, value: Double, in bounds: ClosedRange<Double>,
                           update: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 8) {
            Text(title).frame(width: 62, alignment: .leading)
            Slider(value: Binding(get: { value }, set: update), in: bounds)
                .accessibilityLabel(title).accessibilityIdentifier("smart-stage-" + id)
            Text(value, format: .number.precision(.fractionLength(0...1)))
                .monospacedDigit().foregroundStyle(.secondary)
                .frame(width: 36, alignment: .trailing)
        }
    }

    private func maskBinding(for index: Int) -> Binding<SmartFilterMask> {
        draft.record.stages[index].usesSharedMask ? $draft.record.sharedMask : $draft.record.stages[index].mask
    }

    private func addStage(_ parameters: SmartFilterStage.Parameters) {
        guard draft.record.stages.count < SmartSourceRecord.maximumStages else { return }
        let stage = SmartFilterStage(parameters: parameters)
        draft.record.stages.append(stage)
        selectedStage = stage.id
    }

    private func removeStage(at index: Int) {
        draft.record.stages.remove(at: index)
        selectedStage = draft.record.stages.first?.id
    }

    private func renderPreview() async {
        let current = draft
        do {
            try await Task.sleep(for: .milliseconds(85))
            let result = try await SmartSourceRenderer.shared.render(current)
            try Task.checkCancellation()
            preview = result.thumbnail
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled { message = "无法预览。请检查滤镜参数或更换图片。" }
        }
    }

    private func chooseSource(linked: Bool) {
        processing = true
        operation = Task {
            defer { processing = false }
            let picker = NSOpenPanel()
            picker.title = linked ? "定位源图片" : "替换图片内容"
            picker.prompt = "选取"
            picker.allowedContentTypes = [.jpeg, .png, .heic, .heif, .tiff, .webP, .openEXR, .radianceHDR]
            guard await picker.begin() == .OK, let url = picker.url else { return }
            do {
                let replaced = try await SmartSourceRenderer.shared.replace(draft, with: url, linked: linked)
                try Task.checkCancellation()
                draft = replaced
                message = nil
            } catch is CancellationError {
                return
            } catch {
                message = "无法读取源文件。请选取完整且可读取的照片。"
            }
        }
    }

    private func save() {
        processing = true
        let value = draft
        operation = Task {
            defer { processing = false }
            if await session.updateSmartSource(value) {
                finish()
            } else if !Task.isCancelled {
                message = "源文件或滤镜无法应用。请检查文件尺寸、蒙版与参数。"
            }
        }
    }
}

private struct SmartFilterMaskPane: View {
    let thumbnail: CGImage
    @Binding var mask: SmartFilterMask
    @State private var reveals = false
    @State private var radius = 0.08
    @State private var points: [CGPoint] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("滤镜蒙版").font(.headline)
            Picker("画笔作用", selection: $reveals) {
                Text("遮住效果").tag(false)
                Text("恢复效果").tag(true)
            }
            .pickerStyle(.segmented).labelsHidden()
            .accessibilityIdentifier("smart-mask-brush-mode")
            HStack {
                Text("画笔大小")
                Slider(value: $radius, in: 0.02...0.35)
                    .accessibilityLabel("画笔大小").accessibilityIdentifier("smart-mask-radius")
                Button("清空") { mask = SmartFilterMask() }
                    .disabled(mask.strokes.isEmpty).accessibilityIdentifier("smart-mask-reset")
            }
            GeometryReader { proxy in
                let bounds = fittedBounds(proxy.size)
                ZStack {
                    Image(decorative: thumbnail, scale: 1).resizable()
                        .frame(width: bounds.width, height: bounds.height)
                        .position(x: bounds.midX, y: bounds.midY)
                    Canvas { context, _ in
                        for stroke in mask.strokes {
                            strokePath(stroke, bounds: bounds, context: context)
                        }
                        if !points.isEmpty {
                            strokePath(SmartMaskStroke(points: points, radius: radius, reveals: reveals),
                                       bounds: bounds, context: context)
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard bounds.contains(value.location), points.count < 512 else { return }
                        let point = CGPoint(x: (value.location.x - bounds.minX) / bounds.width,
                                            y: (value.location.y - bounds.minY) / bounds.height)
                        points.append(point)
                    }
                    .onEnded { _ in
                        var updated = mask
                        updated.strokes.append(SmartMaskStroke(points: points, radius: radius, reveals: reveals))
                        if updated.isValid { mask = updated }
                        points = []
                    })
                .accessibilityLabel("滤镜蒙版绘制区")
                .accessibilityIdentifier("smart-mask-canvas")
            }
            .frame(width: 232, height: 96)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
    }

    private func fittedBounds(_ space: CGSize) -> CGRect {
        let factor = min(space.width / CGFloat(thumbnail.width), space.height / CGFloat(thumbnail.height))
        let width = CGFloat(thumbnail.width) * factor
        let height = CGFloat(thumbnail.height) * factor
        return CGRect(x: (space.width - width) / 2, y: (space.height - height) / 2, width: width, height: height)
    }

    private func strokePath(_ stroke: SmartMaskStroke, bounds: CGRect, context: GraphicsContext) {
        let points = stroke.points.map { CGPoint(x: bounds.minX + $0.x * bounds.width, y: bounds.minY + $0.y * bounds.height) }
        guard let start = points.first else { return }
        let radius = stroke.radius * min(bounds.width, bounds.height)
        let color: GraphicsContext.Shading = .color((stroke.reveals ? Color.green : Color.red).opacity(0.43))
        if points.count == 1 {
            context.fill(Path(ellipseIn: CGRect(x: start.x - radius, y: start.y - radius, width: radius * 2, height: radius * 2)),
                         with: color)
        } else {
            let path = Path { $0.addLines(points) }
            context.stroke(path, with: color, style: StrokeStyle(lineWidth: radius * 2, lineCap: .round, lineJoin: .round))
        }
    }
}
