import SwiftUI

struct PenToolControls: View {
    @Bindable var session: EditorSession

    var body: some View {
        HStack(spacing: 6) {
            Text("钢笔路径").font(ToolHeaderStyle.titleFont).fixedSize()
            Menu(session.activePenPath?.name ?? "路径") {
                Button("新建路径") { session.beginPenPath() }
                    .accessibilityIdentifier("pen-path-new")
                    .disabled(session.penPaths.count >= PrecisionSelections.maximumPaths)
                Divider()
                ForEach(session.penPaths) { path in
                    Button(path.name) { session.choosePenPath(path.id) }
                        .accessibilityIdentifier("pen-path-\(path.id.uuidString)")
                }
                if let path = session.activePenPath {
                    Divider()
                    Button("删除当前路径") { session.removePenPath(path.id) }
                        .accessibilityIdentifier("pen-path-delete")
                }
            }
            .accessibilityIdentifier("pen-path-menu").fixedSize()
            Picker("节点类型", selection: $session.penAddsCurves) {
                Text("直线节点").tag(false)
                Text("平滑曲线节点").tag(true)
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
            .accessibilityIdentifier("pen-node-kind")

            Button("删除节点") { session.deletePenNode() }
                .fixedSize()
                .accessibilityIdentifier("pen-node-delete")
                .disabled(session.selectedPenNode == nil)
            Button("闭合路径") { session.closePenPath() }
                .fixedSize()
                .accessibilityIdentifier("pen-path-close")
                .disabled(session.activePenPath.map { $0.isClosed || $0.nodes.count < 3 } ?? true)
            Button("转为选区") {
                if let path = session.activePenPath { session.selectPenPath(path.id) }
            }
            .fixedSize()
            .accessibilityIdentifier("pen-path-to-selection")
            .disabled(session.activePenPath?.isClosed != true)
            Button("生成蒙版") {
                if let path = session.activePenPath { session.applyPenMask(path.id) }
            }
            .fixedSize()
            .accessibilityIdentifier("pen-path-to-mask")
            .disabled(session.activePenPath?.isClosed != true || !session.canEditMask || session.activeLayer?.mask != nil)
            PrecisionSelectionButtons(session: session)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .toolHeaderBar()
        .disabled(!session.canEditSelection)
    }
}

struct PrecisionSelectionButtons: View {
    @Bindable var session: EditorSession
    @State private var showsAlpha = false
    @State private var showsRefinement = false

    var body: some View {
        Button("修边…") { showsRefinement = true }
            .fixedSize()
            .disabled(session.selectionRefinementJob() == nil)
            .accessibilityIdentifier("selection-refinement-open")
            .sheet(isPresented: $showsRefinement) {
                RefineSelectionSheet(session: session) { showsRefinement = false }
            }
        Button("透明通道") { showsAlpha.toggle() }
            .fixedSize()
            .disabled(!session.canEditSelection)
            .accessibilityIdentifier("alpha-channels-open")
            .popover(isPresented: $showsAlpha, arrowEdge: .bottom) {
                AlphaChannelsPane(session: session)
            }
    }
}

private struct AlphaChannelsPane: View {
    @Bindable var session: EditorSession
    @State private var selected: UUID?
    @State private var enteredName = ""
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("透明通道").font(.headline)
            Text("保存选区，可在同一工程中再次载入。").foregroundStyle(.secondary)
            Picker("通道", selection: $selected) {
                Text("请选择通道").tag(UUID?.none)
                ForEach(session.namedAlphaChannels) { channel in
                    Text(channel.name).tag(Optional(channel.id))
                }
            }
            .accessibilityIdentifier("alpha-channel-picker")
            .onChange(of: selected) {
                enteredName = session.namedAlphaChannels.first(where: { $0.id == selected })?.name ?? ""
                message = nil
            }
            HStack {
                Button("载入") { load(.replace) }.accessibilityIdentifier("alpha-channel-load")
                Button("加到选区") { load(.add) }.accessibilityIdentifier("alpha-channel-add")
                Button("从选区减去") { load(.subtract) }.accessibilityIdentifier("alpha-channel-subtract")
            }
            .disabled(selected == nil)
            TextField("通道名称", text: $enteredName)
                .accessibilityIdentifier("alpha-channel-name")
                .onChange(of: enteredName) { message = nil }
            HStack {
                Button("保存当前选区") {
                    if let channel = session.storeAlphaChannel(named: enteredName) {
                        selected = channel.id
                    } else {
                        message = "无法保存。请使用不重复的名称，并检查选区和通道数量。"
                    }
                }
                .disabled(session.selection?.isEmpty != false)
                .accessibilityIdentifier("alpha-channel-save")
                Button("改名") {
                    if let selected, !session.renameAlphaChannel(selected, name: enteredName) {
                        message = "请为此通道输入有效且不重复的名称。"
                    }
                }
                .disabled(selected == nil)
                .accessibilityIdentifier("alpha-channel-rename")
                Button("删除", role: .destructive) {
                    if let selected { session.removeAlphaChannel(selected) }
                    selected = nil
                }
                .disabled(selected == nil)
                .accessibilityIdentifier("alpha-channel-delete")
            }
            if let message { Text(message).foregroundStyle(.orange).accessibilityIdentifier("alpha-channel-message") }
        }
        .padding(16).frame(width: 330)
    }

    private func load(_ mode: SelectionMode) {
        if let selected { session.loadAlphaChannel(selected, mode: mode) }
    }
}

struct PenCanvasOverlay: View {
    let session: EditorSession
    let documentSize: CGSize
    @State private var draft: DragEdit?

    private enum Target {
        case anchor(Int), incoming(Int), outgoing(Int), newNode
    }
    private struct DragEdit {
        let original: PenPath
        let target: Target
        var path: PenPath
    }

    var body: some View {
        Canvas { context, _ in
            guard let path = draft?.path ?? session.activePenPath else { return }
            let scale = session.viewport.zoom
            let origin = pointOnScreen(.zero)
            let placement = CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: origin.x, ty: origin.y)
            let stroke = Path(path.geometry).applying(placement)
            context.stroke(stroke, with: .color(.black.opacity(0.62)), lineWidth: 4)
            context.stroke(stroke, with: .color(.white), lineWidth: 1.5)
            for (index, node) in path.nodes.enumerated() {
                let point = pointOnScreen(node.point)
                for handle in [node.incoming, node.outgoing].compactMap({ $0 }) {
                    let endpoint = pointOnScreen(handle)
                    let stem = Path { $0.move(to: point); $0.addLine(to: endpoint) }
                    context.stroke(stem, with: .color(.white.opacity(0.85)), lineWidth: 1)
                    context.fill(Path(ellipseIn: CGRect(x: endpoint.x - 3, y: endpoint.y - 3, width: 6, height: 6)),
                                 with: .color(.white))
                }
                let marker = Path(CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8))
                context.fill(marker, with: .color(session.selectedPenNode == index ? .accentColor : .white))
                context.stroke(marker, with: .color(.black.opacity(0.7)), lineWidth: 1)
            }
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { update(from: $0.startLocation, to: $0.location) }
            .onEnded {
                update(from: $0.startLocation, to: $0.location)
                if let draft {
                    session.setPenPath(draft.path)
                    session.penPathID = draft.path.id
                }
                draft = nil
            })
        .allowsHitTesting(session.canEditSelection)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("钢笔路径画布")
        .accessibilityIdentifier("pen-path-canvas")
    }

    private func pointOnScreen(_ point: CGPoint) -> CGPoint {
        session.viewport.viewPoint(from: point, documentSize: documentSize)
    }

    private func target(at screenPoint: CGPoint, in path: PenPath) -> Target? {
        for (i, node) in path.nodes.enumerated().reversed() {
            if distance(pointOnScreen(node.point), screenPoint) <= 8 { return .anchor(i) }
            if let incoming = node.incoming, distance(pointOnScreen(incoming), screenPoint) <= 7 { return .incoming(i) }
            if let outgoing = node.outgoing, distance(pointOnScreen(outgoing), screenPoint) <= 7 { return .outgoing(i) }
        }
        return !path.isClosed && path.nodes.count < PenPath.maximumNodes ? .newNode : nil
    }

    private func update(from start: CGPoint, to end: CGPoint) {
        if draft == nil {
            guard session.canEditSelection else { return }
            guard session.activePenPath != nil || session.penPaths.count < PrecisionSelections.maximumPaths else { return }
            let path = session.activePenPath ?? session.makePenPath()
            guard let target = target(at: start, in: path) else { return }
            draft = DragEdit(original: path, target: target, path: path)
        }
        guard var edit = draft else { return }
        let anchor = session.viewport.documentPoint(from: start, documentSize: documentSize)
        let location = session.viewport.documentPoint(from: end, documentSize: documentSize)
        let offset = CGAffineTransform(translationX: location.x - anchor.x, y: location.y - anchor.y)
        edit.path = edit.original
        switch edit.target {
        case .anchor(let index):
            session.selectedPenNode = index
            edit.path.nodes[index] = edit.original.nodes[index].transformed(offset)
        case .incoming(let index):
            session.selectedPenNode = index
            edit.path.nodes[index].incoming = location
        case .outgoing(let index):
            session.selectedPenNode = index
            edit.path.nodes[index].outgoing = location
        case .newNode:
            guard CGRect(origin: .zero, size: documentSize).contains(anchor) else { draft = nil; return }
            var node = PenNode(point: anchor)
            if session.penAddsCurves {
                let dragLength = distance(start, end)
                let outgoing = dragLength >= 3 ? location : CGPoint(x: anchor.x + 13 / session.viewport.zoom, y: anchor.y)
                node.outgoing = outgoing
                node.incoming = CGPoint(x: 2 * anchor.x - outgoing.x, y: 2 * anchor.y - outgoing.y)
            }
            session.selectedPenNode = edit.path.nodes.count
            edit.path.nodes.append(node)
        }
        draft = edit
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}
