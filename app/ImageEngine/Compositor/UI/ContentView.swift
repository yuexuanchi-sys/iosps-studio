import AppKit
import DesignSystem
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(\.colorScheme) private var hostColorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    /// The Layers panel's width, remembered across launches.
    @AppStorage("layersPanelWidth") private var layersPanelWidth = 261.0
    @AppStorage("navigator.visible") private var showsNavigator = false
    @Bindable var session: EditorSession
    let workspace: ProjectWorkspace
    var onOpenAssetLibrary: (() -> Void)? = nil
    var onSaveAsTemplate: (() -> Void)? = nil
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
                    Text("吸管").font(ToolHeaderStyle.titleFont)
                    Toggle("取样色环", isOn: $session.showsSampleRing).toggleStyle(.checkbox)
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
                    Text("请选择工具").font(ToolHeaderStyle.titleFont)
                    Spacer()
                }.padding(.horizontal, 18).toolHeaderBar()
                Divider()
            }
        }
    }

    @ViewBuilder private var editorStack: some View {
        VStack(spacing: 0) {
            if !session.canvasOnly {
                QuickStudioBar(
                    session: session,
                    onOpenAssetLibrary: onOpenAssetLibrary,
                    onSaveAsTemplate: onSaveAsTemplate
                )
                Divider()
                toolHeaders
                if session.wrongLayerBannerActive, !session.wrongLayerBannerDismissed, let guidance = session.wrongLayerGuidance {
                    WrongLayerBanner(session: session, guidance: guidance)
                        .transition(motionLevel == .staticEyeCare ? .identity : .move(edge: .top).combined(with: .opacity))
                    Divider()
                }
                if session.showsCutoutEdgeRefineBar, session.cutoutBaseLayer?.mask != nil {
                    CutoutEdgeRefineBar(session: session)
                        .transition(motionLevel == .staticEyeCare ? .identity : .move(edge: .top).combined(with: .opacity))
                    Divider()
                }
                if let tip = session.sampleGuideTip {
                    HStack(spacing: 8) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundStyle(.yellow)
                            .font(.system(size: 12))
                        Text(tip)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        Spacer(minLength: 4)
                        Button {
                            session.sampleGuideTip = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("关闭引导提示")
                        .accessibilityLabel("关闭引导提示")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(StudioPalette.panel)
                    .accessibilityIdentifier("sample-guide-banner")
                    Divider()
                }
            }
            HStack(spacing: 0) {
                if !session.canvasOnly && session.showsProPanels {
                    ToolRail(session: session)
                        .background(StudioPalette.panel(for: eyeCareTone))
                        .transition(motionLevel == .staticEyeCare ? .identity : .move(edge: .leading).combined(with: .opacity))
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
                            if session.isComparingOriginal || session.maskAloneLayer != nil || ((session.proofsColors || session.showsGamutWarning) && session.document != nil) {
                                // At the foot of the canvas, clear of the transform box's rotation handle.
                                VStack(spacing: 8) {
                                    if session.isComparingOriginal {
                                        Button {
                                            session.toggleCompareOriginal()
                                        } label: {
                                            Label("正在对比原图（点击返回编辑）", systemImage: "rectangle.split.2x1")
                                                .font(.callout.weight(.medium))
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 6)
                                                .background(.ultraThinMaterial, in: Capsule())
                                                .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 1))
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("compare-original-badge")
                                    }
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
                if !session.canvasOnly && session.showsProPanels {
                    PanelResizeEdge(width: $layersPanelWidth, range: LayersPanel.widths)
                    // Clamped: a width saved when the panel could go narrower is brought into range.
                    LayersPanel(session: session, width: min(LayersPanel.widths.upperBound, max(LayersPanel.widths.lowerBound, layersPanelWidth)))
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { session.layersPanelFrame = $0 }
                        .transition(motionLevel == .staticEyeCare ? .identity : .move(edge: .trailing).combined(with: .opacity))
                }
            }
            .animation(ShiguangbuMotion.moduleGlide(for: motionLevel), value: session.showsProPanels)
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
        .background(StudioPalette.surface(for: eyeCareTone))
        .frame(minWidth: 700, minHeight: 460)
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
        case batchPhotos, photoColor, selectionRefinement, smartSource, quickGuide, stickers, cutoutBackground, templates, collage
        var id: Self { self }
    }

    private var activeSheet: Binding<WorkspaceSheet?> {
        Binding(
            get: {
                if session.showsBatchPhotos { return .batchPhotos }
                if session.showsPhotoColorPanel { return .photoColor }
                if session.showsSelectionRefinement { return .selectionRefinement }
                if session.showsSmartSource { return .smartSource }
                if session.showsQuickGuide { return .quickGuide }
                if session.showsStickers { return .stickers }
                if session.showsCutoutBackground { return .cutoutBackground }
                if session.showsTemplates { return .templates }
                if session.showsCollage { return .collage }
                return nil
            },
            set: { sheet in
                if sheet == nil {
                    session.showsBatchPhotos = false
                    session.showsPhotoColorPanel = false
                    session.showsSelectionRefinement = false
                    session.showsSmartSource = false
                    session.showsQuickGuide = false
                    session.showsStickers = false
                    session.showsCutoutBackground = false
                    session.showsTemplates = false
                    session.showsCollage = false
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
            case .quickGuide:
                QuickStartGuideSheet(workspace: workspace) { session.showsQuickGuide = false }
            case .stickers:
                PhotoStickerSheet(session: session) { session.showsStickers = false }
            case .cutoutBackground:
                CutoutBackgroundSheet(session: session) { session.showsCutoutBackground = false }
            case .templates:
                BirthdayTemplateSheet(session: session, workspace: workspace) { session.showsTemplates = false }
            case .collage:
                PhotoCollageSheet(session: session, workspace: workspace) { session.showsCollage = false }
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
                colorRangePanel.show(title: "色彩范围", content: ColorRangeSheet(session: session))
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
                selectionAmountPanel.show(title: operation.displayName + "选区",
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
        .alert("无法裁剪", isPresented: Binding(get: { session.cropError != nil },
            set: { if !$0 { session.cropError = nil } })) {
                Button("好") { session.cropError = nil }
            } message: { Text(session.cropError ?? "") }
    }
    private var welcome: some View {
        NewCanvasSheet(session: session, onOpen: { Task { await workspace.open() } },
                       onSample: { workspace.openPracticeSample($0) })
    }

    private var statusBar: some View {
        HStack(spacing: 16) {
            if let document = session.document {
                Text(session.viewport.zoom, format: .percent.precision(.fractionLength(0...1)))
                    .frame(width: 62, alignment: .leading).accessibilityIdentifier("zoomStatus")
                Text(verbatim: "\(document.width) × \(document.height) 像素").accessibilityIdentifier("canvasDimensions")
                if let draft = session.shapeDraft, let size = session.dragOutSize {
                    Text("\(draft.kind == .line ? "直线" : "形状") \(size.text)").accessibilityIdentifier("shapeDimensions")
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
            } else { Text("打开一张照片开始修图") }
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
                Text(statusHintText)
            }
        }
        .font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, 18).frame(height: 30)
        .accessibilityElement(children: .contain)
    }

    private var statusHintText: String {
        switch session.tool {
        case .marquee:
            return session.marqueeKind == .ellipse
                ? "拖动绘制椭圆选区 · 顶部可切加选/减选 · 框内拖动可移动 · 退格清除 · ⌘D 取消选择"
                : "拖动绘制矩形选区 · 顶部可切加选/减选 · 框内拖动可移动 · 退格清除 · ⌘D 取消选择"
        case .wand:
            return session.wandMode == .object
                ? "点击画面主体即可选出轮廓 · 顶部可切魔棒或加减选 · ⌘D 取消选择"
                : "点击选取相近颜色区域 · 顶部可切对象选择或调整容差 · ⌘D 取消选择"
        case .lasso:
            return session.lassoKind == .freehand
                ? "拖动自由圈选 · 顶部可切加选/减选 · 框内拖动可移动 · ⌘D 取消选择"
                : "依次点击定拐点 · 点起点或双击闭合 · 退格删上一点 · Esc 取消"
        case .brush:
            if session.isMaskSelected {
                return "在蒙版上涂抹：上方可切「涂黑隐藏 / 50%半透 / 涂白恢复」· [ ] 调大小 · 空格平移"
            }
            return (session.brushMode == .erase ? "拖动擦除" : "拖动绘画") + " · [ ] 调大小 · 1–0 调不透明度 · Esc 取消 · 按住空格平移"
        case .blur:
            return blurHintText + " · [ ] 调大小 · 1–0 调强度 · 按住空格平移"
        case .cloneStamp:
            return session.cloneSource == nil || session.isSamplingCloneSource
                ? "点按画布任意位置设定仿制取样点，随后拖动涂抹即可复制纹理"
                : "拖动涂抹以复制取样区域 · 点顶部「重设取样点」可更换位置 · [ ] 调大小"
        case .spotHealing:
            return "在瑕疵或路人杂物上直接涂抹即可自动修复 · [ ] 调大小 · 按住空格平移"
        case .type:
            return "点击顶部「花字样式」一键添加祝福，或在画布拖动文字框 · ⌘回车完成 · Esc 取消"
        case .shape:
            return "拖动绘制形状 · 按住 Shift 等比约束 · 按住 Option 从中心绘制 · Esc 取消"
        case .gradient:
            return "在画布拖动拉出渐变 · 拖动两端圆点可调整 · 回车应用 · Esc 取消"
        case .crop:
            return "拖动四角或四边调整裁剪框 · 点顶部「应用裁剪」或按回车确认 · Esc 取消"
        case .move:
            return session.distortModeEnabled
                ? "斜切扭曲已开启：拖动任意角点自由变形 · 再次点击开关退出 · 回车应用"
                : "拖动移动图层 · 拉动手柄缩放 · 拖动圆点旋转 · 顶部可开「斜切扭曲」"
        case .hand:
            return "拖动平移画布 · 双指捏合缩放"
        case .eyedropper:
            return "点击画布吸取颜色并设为前景色"
        case .zoom:
            return "点击放大 · Option+点击缩小 · 左右拖动平滑缩放 · 按住空格平移"
        case .pen:
            return "点按加点 · 拖动手柄调曲率 · 闭合转选区"
        case .idle:
            return "点顶部快捷栏一键修图，或从左侧选取工具 · 按住空格可平移画布"
        }
    }

    private var blurHintText: String {
        switch session.blurMode {
        case .blur: "拖动柔和模糊局部"
        case .smudge: "拖动涂抹混合像素"
        case .liquify: "拖动液化推拉轮廓"
        case .mosaic: "拖动涂抹打马赛克"
        }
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
                .help("拖动调整面板宽度")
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
