import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(\.colorScheme) private var hostColorScheme
    /// The Layers panel's width, remembered across launches.
    @AppStorage("layersPanelWidth") private var layersPanelWidth = 261.0
    @AppStorage("navigator.visible") private var showsNavigator = false
    @Bindable var session: EditorSession
    let workspace: ProjectWorkspace
    @State private var canvasFrame: CGRect = .zero
    @State private var levelsPanel = FloatingPanelController(name: "levelsPanel", sharing: "editPanel")
    @State private var adjustmentPanel = FloatingPanelController(name: "adjustmentPanel", sharing: "editPanel")
    @State private var selectionAmountPanel = FloatingPanelController(name: "selectionAmountPanel", sharing: "editPanel")
    @State private var colorRangePanel = FloatingPanelController(name: "colorRangePanel", sharing: "editPanel")
    @State private var filterPanel = FloatingPanelController(name: "filterPanel", sharing: "editPanel")
    @State private var effectsPanel = FloatingPanelController(name: "effectsPanel", sharing: "editPanel")
    @State private var isDropTargeted = false
    private var acceptsDrop: Bool { workspace.canReceiveDrag(into: workspace.current.id) }
    // Extracted from `body`: as one expression the type checker times out (Xcode 26.1).
    @ViewBuilder private var toolHeaders: some View {
        Group {
            if session.tool == .move {
                TransformInspector(session: session).id(session.activeLayerID)
                Divider()
            }
            if session.tool.isBrushTool {
                BrushControls(session: session)
                Divider()
            }
            if session.tool.isSelectionTool {
                LassoControls(session: session)
                Divider()
            }
            if session.tool == .gradient {
                GradientControls(session: session)
                Divider()
            }
            if session.tool == .type {
                TypeControls(session: session)
                Divider()
            }
            if session.tool == .shape {
                ShapeControls(session: session)
                Divider()
            }
            if session.tool == .pen {
                PenToolControls(session: session)
                Divider()
            }
            if session.tool == .eyedropper {
                HStack(spacing: 16) {
                    Text("Eyedropper").font(ToolHeaderStyle.titleFont)
                    Toggle("Sample Ring", isOn: $session.showsSampleRing).toggleStyle(.checkbox)
                    Spacer()
                }.padding(.horizontal, 18).toolHeaderBar()
                Divider()
            }
            if session.tool == .hand || session.tool == .zoom {
                NavigationToolHeader(session: session)
                Divider()
            }
            if session.tool == .crop {
                CropControls(session: session)
                Divider()
            }
            // No tool (A) keeps the header, so the canvas doesn't jump.
            if session.tool == .idle {
                HStack(spacing: 16) {
                    Text("Select a tool").font(ToolHeaderStyle.titleFont)
                    Spacer()
                }.padding(.horizontal, 18).toolHeaderBar()
                Divider()
            }
        }
    }

    @ViewBuilder private var editorStack: some View {
        VStack(spacing: 0) {
            if !session.canvasOnly { toolHeaders }
            HStack(spacing: 0) {
                if !session.canvasOnly {
                    ToolRail(session: session)
                    Divider()
                }
                VStack(spacing: 0) {
                    if session.showsRulers, session.document != nil, !session.canvasOnly {
                        HStack(spacing: 0) {
                            CanvasRulerCorner()
                            CanvasRulerView(session: session, axis: .horizontal)
                                .frame(height: CanvasRuler.thickness)
                        }
                    }
                    HStack(spacing: 0) {
                        if session.showsRulers, session.document != nil, !session.canvasOnly {
                            CanvasRulerView(session: session, axis: .vertical)
                                .frame(width: CanvasRuler.thickness)
                        }
                        ZStack {
                            EditorCanvas(session: session)
                                .accessibilityLabel("照片画布")
                            if session.document == nil { welcome }
                            if session.tool == .pen, let document = session.document, !session.canvasOnly {
                                PenCanvasOverlay(session: session, documentSize: document.size)
                            }
                            if session.maskAloneLayer != nil || ((session.proofsColors || session.showsGamutWarning) && session.document != nil) {
                                // At the foot of the canvas, clear of the transform box's rotation handle.
                                VStack(spacing: 8) {
                                    if session.proofsColors { ProofBadge(session: session).fixedSize() }
                                    if session.showsGamutWarning { ProofBadge(session: session, gamut: true).fixedSize() }
                                    if let layer = session.maskAloneLayer { MaskAloneBadge(session: session, layer: layer).fixedSize() }
                                }
                                .padding(.bottom, 14)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                            }
                            if showsNavigator, !session.canvasOnly, session.viewport.zoom >= NavigatorMinimap.zoomShown {
                                NavigatorMinimap(session: session)
                                    .padding(12)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            }
                        }
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("editor")) } action: { canvasFrame = $0 }
                    }
                    if !session.canvasOnly,
                       let gifLayerID = session.gifTimelineLayerID,
                       session.activeLayerID == gifLayerID,
                       session.document?.layers.contains(where: { $0.id == gifLayerID }) == true,
                       !session.gifTimelineFrames.isEmpty {
                        Divider()
                        GIFTimeline(frames: session.gifTimelineFrames,
                                    selectedFrameIndex: session.gifTimelineSelectedFrameIndex,
                                    isPlaying: session.gifTimelineIsPlaying,
                                    canPlay: session.gifTimelineCanPlay,
                                    timing: session.gifTimelineTiming,
                                    canEditFrames: session.gifTimelineCanEditFrames,
                                    canEditTiming: session.gifTimelineCanEditTiming,
                                    onSelectFrame: { index in
                                        guard session.activeLayerID == gifLayerID else { return }
                                        await session.selectGIFTimelineFrame(index)
                                    },
                                    onTogglePlayback: { session.toggleGIFPlayback(for: gifLayerID) },
                                    onStopPlayback: { session.stopGIFPlayback(for: gifLayerID) },
                                    onChangeTiming: { session.setGIFFrameTiming($0, for: gifLayerID) },
                                    onDuplicateFrame: { await session.duplicateGIFFrame(at: $0, for: gifLayerID) },
                                    onDeleteFrame: { await session.deleteGIFFrames(at: [$0], for: gifLayerID) },
                                    onMoveFrame: { session.moveGIFFrame(at: $0, by: $1, for: gifLayerID) })
                            .id(gifLayerID)
                            .frame(height: 110)
                            .releasesFocusOnCommit(session)
                    }
                }
                if !session.canvasOnly {
                    PanelResizeEdge(width: $layersPanelWidth, range: LayersPanel.widths)
                    // Clamped: a width saved when the panel could go narrower is brought into range.
                    LayersPanel(session: session, width: min(LayersPanel.widths.upperBound, max(LayersPanel.widths.lowerBound, layersPanelWidth)))
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { session.layersPanelFrame = $0 }
                }
            }
            if !session.canvasOnly {
                Divider()
                // Keeps its own height however short the window gets; the tools scroll instead.
                statusBar.fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // Split again for 1.1: the chain outgrew the type checker once more.
    @ViewBuilder private var editorChrome: some View {
        editorStack
        .background(Color(white: 0.14))
        .frame(minWidth: 720, minHeight: 464)
        .coordinateSpace(name: "editor")
        .onDrop(of: [UTType.fileURL.identifier, UTType.image.identifier, ProjectWorkspace.layerType],
                delegate: EditorDropDelegate(session: session, targeted: $isDropTargeted) { providers, location in
            guard session.levels == nil, !session.isProjectBusy, !session.showsNewDocument, !session.showsImporter, session.renamingLayerID == nil else { return false }
            let point: CGPoint?
            if let document = session.document, canvasFrame.contains(location) {
                point = session.viewport.documentPoint(
                    from: CGPoint(x: location.x - canvasFrame.minX, y: location.y - canvasFrame.minY),
                    documentSize: document.size)
            } else { point = nil }
            let destination = workspace.current.id
            guard workspace.canSwitch, workspace.canReceiveDrag(into: destination) else { return false }
            Task { await workspace.receiveProviders(providers, into: destination, at: point) }
            return true
        })
        .overlay {
            if isDropTargeted, acceptsDrop {
                RoundedRectangle(cornerRadius: 8).strokeBorder(Color.accentColor, lineWidth: 3)
                    .frame(width: max(0, canvasFrame.width - 6), height: max(0, canvasFrame.height - 6))
                    .position(x: canvasFrame.midX, y: canvasFrame.midY)
                    .allowsHitTesting(false)
            }
        }
        .environment(\.colorScheme, .dark)
        .environment(\.hostColorScheme, hostColorScheme)
        .ignoresSafeArea(.container, edges: session.canvasOnly ? .top : [])
    }

    private enum WorkspaceSheet: Identifiable {
        case batchPhotos, photoColor, selectionRefinement, smartSource
        var id: Self { self }
    }

    private var activeSheet: Binding<WorkspaceSheet?> {
        Binding(
            get: {
                if session.showsBatchPhotos { return .batchPhotos }
                if session.showsPhotoColorPanel { return .photoColor }
                if session.showsSelectionRefinement { return .selectionRefinement }
                if session.showsSmartSource { return .smartSource }
                return nil
            },
            set: { sheet in
                if sheet == nil {
                    session.showsBatchPhotos = false
                    session.showsPhotoColorPanel = false
                    session.showsSelectionRefinement = false
                    session.showsSmartSource = false
                }
            }
        )
    }

    var body: some View {
        editorChrome
        .sheet(item: activeSheet) { sheet in
            switch sheet {
            case .batchPhotos:
                BatchPhotoPanel(recent: session.recordedPhotoEdit) { session.showsBatchPhotos = false }
            case .photoColor:
                PhotoColorPanel(session: session)
            case .selectionRefinement:
                RefineSelectionSheet(session: session) { session.showsSelectionRefinement = false }
            case .smartSource:
                if let source = session.activeLayer?.smartSource {
                    SmartSourcePane(session: session, initial: source) { session.showsSmartSource = false }
                }
            }
        }
        .onDisappear {
            session.finishEffectsEditing(commit: false)
            for panel in [levelsPanel, adjustmentPanel, selectionAmountPanel, colorRangePanel, filterPanel, effectsPanel] {
                panel.close()
            }
        }
        .onChange(of: session.levels == nil, initial: true) { _, closed in
            if closed { levelsPanel.close() }
            else {
                levelsPanel.onClose = { session.cancelLevels() }
                levelsPanel.show(title: AdjustmentKind.levels.displayName, content: LevelsSheet(session: session))
            }
        }
        .onChange(of: session.colorRange == nil, initial: true) { _, closed in
            if closed { colorRangePanel.close() }
            else {
                colorRangePanel.onClose = { session.cancelColorRange() }
                colorRangePanel.show(title: "Color Range", content: ColorRangeSheet(session: session))
            }
        }
        .onChange(of: session.hueSaturation == nil, initial: true) { _, closed in
            if closed { adjustmentPanel.close() }
            else {
                adjustmentPanel.onClose = { session.cancelHueSaturation() }
                adjustmentPanel.show(title: AdjustmentKind.hsv.displayName, content: HueSaturationSheet(session: session))
            }
        }
        .onChange(of: session.effectsEditing, initial: true) { _, selection in
            if let selection {
                effectsPanel.onClose = { session.finishEffectsEditing(commit: false) }
                effectsPanel.show(title: selection.kind.displayName, content: EffectsSheet(session: session, kind: selection.kind))
            } else { effectsPanel.close() }
        }
        .onChange(of: session.document?.layers) { _, layers in
            if let editing = session.effectsEditing,
               layers?.first(where: { $0.id == editing.layerID })?.effects?.contains(editing.kind) != true {
                session.finishEffectsEditing(commit: false)
            }
        }
        .onChange(of: session.selectionAmountOperation, initial: true) { _, operation in
            if let operation {
                selectionAmountPanel.onClose = { session.selectionAmountOperation = nil }
                selectionAmountPanel.show(title: operation.rawValue + " Selection",
                    content: SelectionAmountSheet(session: session, operation: operation))
            } else { selectionAmountPanel.close() }
        }
        // Last Filter applies without the panel.
        .onChange(of: session.filterEdit == nil || session.filterEdit?.repeating == true, initial: true) { _, closed in
            if closed { filterPanel.close() }
            else {
                filterPanel.onClose = { session.cancelFilter() }
                let placement: FloatingPanelPlacement = session.filterEdit?.kind == .cameraRaw ? .dockedToMainWindowRight : .automatic
                filterPanel.show(title: session.filterEdit?.kind.displayName ?? "滤镜", content: FilterSheet(session: session),
                                 placement: placement)
            }
        }
        .onChange(of: session.document == nil) { _, empty in
            if !empty { session.canvasFocusRequest += 1 }
        }
        // A folder brings in the images directly inside it.
        .fileImporter(isPresented: $session.showsImporter,
                      allowedContentTypes: UTType.importableImages + [.folder], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): Task { await session.importImages(urls) }
            case .failure(let error):
                if (error as NSError).code != NSUserCancelledError { session.importError = error.localizedDescription }
            }
        }
        .alert("无法完成导入", isPresented: Binding(
            get: { session.importError != nil }, set: { if !$0 { session.importError = nil } })) {
                // No cancel role: an alert with only a cancel button gets a second OK of its own.
                Button("好") { session.importError = nil }
                    .accessibilityIdentifier("compositor-import-error-dismiss")
            } message: { Text(session.importError ?? "") }
        .alert("无法完成操作", isPresented: Binding(get: { session.brushError != nil },
            set: { if !$0 { session.brushError = nil } })) {
                Button("好") { session.brushError = nil }
                    .accessibilityIdentifier("compositor-operation-error-dismiss")
            } message: { Text(session.brushError ?? "") }
        .alert("Couldn’t crop", isPresented: Binding(get: { session.cropError != nil },
            set: { if !$0 { session.cropError = nil } })) {
                Button("OK") { session.cropError = nil }
            } message: { Text(session.cropError ?? "") }
    }
    private var welcome: some View {
        NewCanvasSheet(session: session, onOpen: { Task { await workspace.open() } })
    }

    private var statusBar: some View {
        HStack(spacing: 16) {
            if let document = session.document {
                Text(session.viewport.zoom, format: .percent.precision(.fractionLength(0...1)))
                    .frame(width: 62, alignment: .leading).accessibilityIdentifier("zoomStatus")
                Text("\(document.width) × \(document.height) px").accessibilityIdentifier("canvasDimensions")
                if let draft = session.shapeDraft, let size = session.dragOutSize {
                    Text("\(draft.kind == .line ? "Line" : "Shape") \(size.text)").accessibilityIdentifier("shapeDimensions")
                } else if let size = session.selectionSize {
                    Text("选区 \(size.width) × \(size.height) 像素" + (session.selectionFeather.map { " · 羽化 \($0) 像素" } ?? ""))
                        .accessibilityIdentifier("selectionDimensions")
                }
                Button {
                    session.showsPhotoColorPanel = true
                } label: {
                    Text("导出色彩 · \(document.outputColor.title)")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("photo-color-status")
                .help("查看色彩配置或预览印刷效果")
            } else { Text("打开一张图片开始修图") }
            Spacer()
            if session.showsBusy {
                ProgressView().controlSize(.mini)
                Text("正在处理…")
            } else if session.isImporting {
                ProgressView().controlSize(.mini)
                Text("正在导入图片…")
            } else if session.tool == .pen {
                Text("点按加点 · 拖动手柄调曲率 · 闭合转选区")
            } else {
                Text(session.tool == .marquee ? (session.marqueeKind == .ellipse ? "Drag an ellipse · Shift add · Option subtract · Shift again mid-drag circle · Drag inside to move · Delete clears · ⌘D deselect" : "Drag a rectangle · Shift add · Option subtract · Shift again mid-drag square · Drag inside to move · ⌘-drag moves pixels · Delete clears · ⌘D deselect") : session.tool == .wand ? (session.wandMode == .object ? "Click an object to select its outline · Tab for Wand · Shift add · Option subtract · Drag inside to move · ⌘-drag moves pixels · Delete clears · ⌘D deselect" : "Click to select similar colors · Tab for Object · Shift add · Option subtract · Drag inside to move · ⌘-drag moves pixels · Delete clears · ⌘D deselect") : session.tool == .lasso ? (session.lassoKind == .freehand ? "Drag to select · Drag inside to move · Shift add · Option subtract · Delete clears · ⌥⌫/⌘⌫ fill · ⌘D deselect" : "Click corners · Click start, double-click or Enter to close · Delete removes corner · Escape cancel") : session.tool == .brush ? (session.brushMode == .erase ? "Drag to erase" : "Drag to paint") + " · [ ] size · Shift-[ ] hardness · 1–0 opacity · Escape cancel · Space to pan" : session.tool == .blur ? (session.blurMode.dragInstruction) + " · [ ] size · Shift-[ ] hardness · 1–0 strength · Space to pan" : session.tool == .cloneStamp ? "Option-click to set the source · Drag to clone · [ ] size · Shift-[ ] hardness · 1–0 opacity · Space to pan" : session.tool == .spotHealing ? "Drag over blemishes to heal · [ ] size · Shift-[ ] hardness · Escape cancel · Space to pan" : session.tool == .type ? "Drag a text box · Click text to edit · Drag box handles to resize · ⌘Return finish · Escape cancel" : session.tool == .shape ? "拖动绘图 · Shift 约束 · Option 从中心 · ⇧U 切形状 · Esc 取消" : session.tool == .gradient ? "Drag to draw · Drag ends to adjust · Shift 45° · 1–0 opacity · Enter apply · Escape cancel" : session.tool == .crop ? "Drag to crop · Enter apply · Escape cancel · Space to pan" : session.tool == .move ? "拖动移动图层 · 拉动手柄缩放 · 拖动圆点旋转 · 按住空格平移画布" : session.tool == .hand ? "Drag to pan · Pinch to zoom" : session.tool == .idle ? "从左侧选取工具 · 按住空格可平移画布" : "Click to zoom in · Option-click to zoom out · Drag right or left to zoom smoothly · Space to pan")
            }
        }
        .font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, 18).frame(height: 30)
        .accessibilityElement(children: .contain)
    }
}

/// A panel's divider that resizes the panel to its right: drag left to widen, right to narrow, within `range`.
private struct PanelResizeEdge: View {
    @Binding var width: Double
    let range: ClosedRange<Double>
    @State private var startWidth: Double?

    var body: some View {
        Divider().overlay {
            Color.clear.frame(width: 8).contentShape(Rectangle())
                .pointerStyle(.columnResize)
                .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        let start = startWidth ?? width
                        startWidth = start
                        width = min(range.upperBound, max(range.lowerBound, (start - value.translation.width).rounded()))
                    }
                    .onEnded { _ in startWidth = nil })
                .help("Drag to resize the panel")
        }
    }
}

/// Files, images and layers dropped on the editor. A layer drag over the Layers panel's list or its blend and opacity
/// controls is the list's own: those take it themselves, and in any sliver between them the editor leaves it alone,
/// rather than flashing the "+" of a copy into this document for a frame.
private struct EditorDropDelegate: DropDelegate {
    let session: EditorSession
    @Binding var targeted: Bool
    let perform: ([NSItemProvider], CGPoint) -> Bool
    private func isListDrag(_ info: DropInfo) -> Bool {
        guard info.hasItemsConforming(to: [ProjectWorkspace.layerType]), !session.layersPanelFrame.isEmpty,
              let window = NSApp.windows.first(where: { $0.isVisible && $0.frame.contains(NSEvent.mouseLocation) }),
              let content = window.contentView else { return false }
        let inWindow = window.convertPoint(fromScreen: NSEvent.mouseLocation)
        let point = CGPoint(x: inWindow.x, y: content.bounds.height - inWindow.y)
        // Within the panel, from the controls' top edge down; above them a drag is free to copy elsewhere.
        let top = session.layerControlsFrame.isEmpty ? session.layersPanelFrame.minY : session.layerControlsFrame.minY
        return session.layersPanelFrame.contains(point) && point.y >= top
    }
    func validateDrop(info: DropInfo) -> Bool { !isListDrag(info) }
    func dropEntered(info: DropInfo) { targeted = !isListDrag(info) }
    func dropExited(info: DropInfo) { targeted = false }
    func dropUpdated(info: DropInfo) -> DropProposal? {
        targeted = !isListDrag(info)
        return isListDrag(info) ? DropProposal(operation: .cancel) : nil
    }
    func performDrop(info: DropInfo) -> Bool {
        targeted = false
        guard !isListDrag(info) else { return false }
        return perform(info.itemProviders(for: [UTType.fileURL.identifier, UTType.image.identifier, ProjectWorkspace.layerType]), info.location)
    }
}

private nonisolated struct HostColorSchemeKey: EnvironmentKey {
    static let defaultValue: ColorScheme = .light
}

extension EnvironmentValues {
    nonisolated var hostColorScheme: ColorScheme {
        get { self[HostColorSchemeKey.self] }
        set { self[HostColorSchemeKey.self] = newValue }
    }
}
