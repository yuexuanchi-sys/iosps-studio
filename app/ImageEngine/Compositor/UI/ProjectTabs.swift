import DesignSystem
import SwiftUI
import UniformTypeIdentifiers
import AppKit
import Combine

struct ProjectWorkspaceView: View {
    @Environment(\.eyeCareTone) private var eyeCareTone
    let workspace: ProjectWorkspace
    let recovery: CompositorWorkspaceRecovery?
    var onOpenAssetLibrary: (() -> Void)? = nil
    var onSaveAsTemplate: (() -> Void)? = nil
    @State private var choosingImages = false

    var body: some View {
        let tab = workspace.current
        VStack(spacing: 0) {
            if !tab.session.canvasOnly {
                Group {
                    documentBar.disabled(workspace.isManaging)
                    Divider()
                    if tab.controller.conflictingDraftSource != nil {
                        Text("当前编辑与磁盘工程不一致。保存时请选择新位置，磁盘工程会保留。")
                            .font(.callout)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                    }
                    if let message = recovery?.recoveryMessage {
                        Text(message)
                            .font(.callout)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                    }
                    if let recovery, let message = recovery.errorMessage {
                        HStack {
                            Text(message)
                            Spacer()
                            Button("重试草稿保存") { Task { await recovery.flush() } }
                                .disabled(workspace.isManaging)
                        }
                        .font(.callout)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                    }
                }
                .environment(\.colorScheme, .dark)
            }
            ContentView(
                session: tab.session,
                workspace: workspace,
                onOpenAssetLibrary: onOpenAssetLibrary,
                onSaveAsTemplate: onSaveAsTemplate
            )
                .id(tab.id)
                .disabled(workspace.isManaging)
                .psdConversionSheet(tab.session)
                .rawDevelopSheet(tab.session)
        }
        .background(StudioPalette.surface(for: eyeCareTone))
        .tint(StudioPalette.action)
        .focusedSceneValue(\.compositorWorkspace, workspace)
    }

    private var documentBar: some View {
        let tab = workspace.current
        return HStack(spacing: 8) {
            Button {
                workspace.newCanvas()
            } label: {
                Label("新建画布", systemImage: "plus").labelStyle(.iconOnly)
            }
            .help("新建画布")
            .disabled(!workspace.canSwitch)
            .modifier(NewProjectDropTarget(workspace: workspace))
            ProjectTabStrip(workspace: workspace)
            if tab.wasRestored {
                Text("已恢复草稿")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("compositor-draft-restored")
            }
            Button("选取照片…") { Task { await chooseImages() } }
                .disabled(!workspace.canSwitch || choosingImages)
                .accessibilityIdentifier("compositor-workspace-import")
            Button("打开工程…") { Task { await workspace.open() } }
                .disabled(!workspace.canSwitch)
                .accessibilityIdentifier("compositor-workspace-open")
            Button("保存工程") { Task { await tab.controller.save() } }
                .disabled(!workspace.canSwitch || tab.session.document == nil || tab.session.cropRect != nil)
            Menu("导出") {
                Button("导出 PNG…") { Task { await tab.controller.exportPNG() } }
                Button("导出为…") { Task { await tab.controller.exportAs() } }
            }
            .disabled(!workspace.canSwitch || tab.session.document == nil || tab.session.cropRect != nil)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 3)
        .background(StudioPalette.panel(for: eyeCareTone))
        .tint(StudioPalette.accent)
    }

    private func chooseImages() async {
        guard workspace.canSwitch, !choosingImages else { return }
        choosingImages = true
        defer { choosingImages = false }
        let panel = NSOpenPanel()
        panel.title = String(localized: "选取照片或文件夹")
        panel.prompt = String(localized: "打开")
        panel.allowedContentTypes = UTType.importableImages + [.folder]
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        let response = if let window = workspace.window {
            await panel.beginSheetModal(for: window)
        } else {
            await panel.begin()
        }
        guard response == .OK else { return }
        let selections = panel.urls
        let scopedSelections = selections.filter { $0.startAccessingSecurityScopedResource() }
        defer { for url in scopedSelections { url.stopAccessingSecurityScopedResource() } }
        let files = selections.flatMap { url -> [URL] in
            guard ImageFolder.matches(url) else { return [url] }
            let images = ImageFolder.images(in: url)
            return images.isEmpty ? [url] : images
        }
        await workspace.receive(files)
    }
}

/// A tab mid-drag: `id` is being reordered, `translation` is how far the pointer has moved from where the
/// press started, and `others`/`compactedX` are the rest of the visible tabs laid out as if `id` weren't
/// there — the row they slide into as the drop target changes. Captured once at drag start; `order` in
/// `projectTabOverflow` doesn't change again until the drag commits.
private struct TabReorderState {
    let id: UUID
    let others: [UUID]
    let widths: [UUID: CGFloat]
    let compactedX: [UUID: CGFloat]
    let startX: CGFloat
    let originX: CGFloat
    var translation: CGFloat = 0
    var targetIndex: Int = 0

    /// The gap the dragged tab is closest to: where it would land if let go now. Slot `k` opens where the k-th of
    /// the other tabs sits, or after the last one.
    func nearestSlot() -> Int {
        let x = originX + translation
        let end = others.last.map { (compactedX[$0] ?? startX) + (widths[$0] ?? 0) + projectTabSpacing } ?? startX
        let slots = others.map { compactedX[$0] ?? startX } + [end]
        return slots.indices.min { abs(slots[$0] - x) < abs(slots[$1] - x) } ?? 0
    }
}

private enum TabDragPhase {
    case changed(CGFloat)
    case ended(CGFloat)
}

struct ProjectTabStrip: View {
    let workspace: ProjectWorkspace
    /// An external pasteboard drag (a file, or a layer from the panel) is in the air over the app.
    @State private var dragging = false
    @State private var dragChangeCount = NSPasteboard(name: .drag).changeCount
    private let dragTimer = Timer.publish(every: 0.25, on: .main, in: .default).autoconnect()
    /// The "New" drop slot's own natural width, measured once it appears.
    @State private var dropSlotWidth: CGFloat = 0
    /// A drag over the bar is headed for a new project: over the "New" slot or anywhere on the bar that isn't a tab.
    @State private var newTargeted = false
    /// A tab being reordered by drag, if any.
    @State private var reorder: TabReorderState?
    /// Mirrors the width `GeometryReader` offers `body`, for gesture handlers — they run outside a body
    /// evaluation and can't read its proxy directly. Never read *inside* the reader itself: the tabs it lays
    /// out have their own exact width, and sizing the reader's own budget from a value that a wider child
    /// could inflate would let it feed back into itself and get stuck believing it has unlimited room.
    @State private var slotWidth: CGFloat = 0

    private func widths() -> [UUID: CGFloat] {
        Dictionary(uniqueKeysWithValues: workspace.tabs.map {
            ($0.id, projectTabPillWidth($0, active: workspace.selectedID == $0.id, closable: workspace.canClose($0)))
        })
    }
    private func overflow(availableWidth: CGFloat) -> ProjectTabOverflow {
        projectTabOverflow(order: workspace.tabs.map(\.id), widths: widths(), selectedID: workspace.selectedID,
                           availableWidth: availableWidth, pillWidth: projectTabOverflowPillWidth)
    }
    private func contentWidth(_ layout: ProjectTabOverflow) -> CGFloat {
        layout.contentWidth + (dragging ? dropSlotWidth + projectTabSpacing : 0)
    }
    /// Gesture handlers run between body evaluations, so they work off the last width `GeometryReader` reported.
    private var currentLayout: ProjectTabOverflow { overflow(availableWidth: slotWidth) }

    var body: some View {
        GeometryReader { proxy in
            let layout = overflow(availableWidth: proxy.size.width)
            let width = contentWidth(layout)
            HStack(spacing: 0) {
                tabs(layout: layout, contentWidth: width)
                    .frame(maxWidth: width, alignment: .leading)
                    .layoutPriority(1)
                Spacer(minLength: 0)
            }
            .frame(height: 34, alignment: .leading)
            // The whole bar opens a drop in a new project, not just the small "New" slot; a tab, under the pointer,
            // takes the drop itself.
            .onDrop(of: [UTType.fileURL.identifier, UTType.image.identifier, ProjectWorkspace.layerType], delegate:
                ProjectTabDropDelegate(workspace: workspace, destination: nil, targeted: $newTargeted))
            .onAppear { slotWidth = proxy.size.width }
            .onChange(of: proxy.size.width) { _, new in slotWidth = new }
        }
        .frame(height: 34)
    }

    private func tabs(layout: ProjectTabOverflow, contentWidth: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if let pill = layout.pill {
                OverflowTabsPill(workspace: workspace, hiddenIDs: layout.hiddenIDs)
                    .frame(width: pill.width, height: 28)
                    .offset(x: pill.x, y: 3)
            }
            ForEach(layout.visible) { slot in tabView(for: slot, contentWidth: contentWidth) }
            if dragging {
                NewTabDropSlot(workspace: workspace, targeted: $newTargeted)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { dropSlotWidth = $0 }
                    .offset(x: layout.contentWidth + projectTabSpacing, y: 3)
            }
        }
        .frame(width: contentWidth, height: 34, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("工程标签")
        .onReceive(dragTimer) { _ in
            // External drags don't deliver mouse-down to our window. Only inspect the drag
            // pasteboard while a mouse button is pressed so idle windows never poll pboard or dirty @State.
            if NSEvent.pressedMouseButtons == 0 {
                if reorder != nil { reorder = nil }
                if dragging {
                    dragging = false
                    dragChangeCount = NSPasteboard(name: .drag).changeCount
                }
            } else {
                let pasteboard = NSPasteboard(name: .drag)
                let current = pasteboard.changeCount
                if current != dragChangeCount {
                    dragChangeCount = current
                    let canDrop = pasteboard.availableType(from: [.fileURL, .png, .tiff, NSPasteboard.PasteboardType(ProjectWorkspace.layerType)]) != nil
                    if dragging != canDrop { dragging = canDrop }
                }
            }
        }
    }

    @ViewBuilder private func tabView(for slot: ProjectTabSlot, contentWidth: CGFloat) -> some View {
        if let tab = workspace.tabs.first(where: { $0.id == slot.id }) {
            let isDragged = reorder?.id == slot.id
            ProjectTabButton(workspace: workspace, tab: tab) { handleReorder(tab.id, $0) }
                .frame(width: slot.width, height: 28)
                .offset(x: renderX(for: slot, contentWidth: contentWidth), y: 3)
                .zIndex(isDragged ? 1 : 0)
                // The dragged tab tracks the pointer with no lag; the tabs it's crossing ease into their new
                // slot. Scoping the animation to this one value keeps it off the dragged tab's own offset.
                .animation(isDragged ? nil : .easeOut(duration: 0.15), value: reorder?.targetIndex)
        }
    }

    /// Where a slot actually renders: its static layout position, or — mid-drag — the dragged tab following
    /// the pointer (clamped to the row) and the rest opening a gap at the current drop target.
    private func renderX(for slot: ProjectTabSlot, contentWidth: CGFloat) -> CGFloat {
        guard let reorder else { return slot.x }
        if slot.id == reorder.id {
            return min(max(reorder.originX + reorder.translation, reorder.startX), max(reorder.startX, contentWidth - slot.width))
        }
        guard let x = reorder.compactedX[slot.id], let index = reorder.others.firstIndex(of: slot.id) else { return slot.x }
        let draggedWidth = reorder.widths[reorder.id] ?? 0
        return index >= reorder.targetIndex ? x + draggedWidth + projectTabSpacing : x
    }

    private func handleReorder(_ id: UUID, _ phase: TabDragPhase) {
        switch phase {
        case .changed(let translation):
            if reorder == nil {
                guard workspace.canSwitch, abs(translation) >= 3 else { return }
                workspace.select(id) // dragging a tab selects it, as it does in Safari and Chrome
                reorder = makeReorderState(for: id)
            }
            guard reorder?.id == id else { return }
            reorder?.translation = translation
            if let state = reorder { reorder?.targetIndex = state.nearestSlot() }
        case .ended:
            // Busy by the time the drag ends (a reload from disk, say): the tabs just go back where they were.
            if let state = reorder, state.id == id, workspace.canSwitch { commitReorder(state) }
            reorder = nil
        }
    }

    private func makeReorderState(for id: UUID) -> TabReorderState {
        let layout = currentLayout
        let tabWidths = widths()
        let others = layout.visible.map(\.id).filter { $0 != id }
        let startX = layout.visible.first?.x ?? 0
        var x = startX
        var compactedX: [UUID: CGFloat] = [:]
        for otherID in others {
            compactedX[otherID] = x
            x += (tabWidths[otherID] ?? 0) + projectTabSpacing
        }
        let originX = layout.visible.first { $0.id == id }?.x ?? startX
        return TabReorderState(id: id, others: others, widths: tabWidths, compactedX: compactedX, startX: startX, originX: originX)
    }

    /// Applies the drag's final drop target to the workspace's real order. Only the tabs that were visible
    /// when the drag started ever move; everything else stays exactly where it was.
    private func commitReorder(_ state: TabReorderState) {
        let order = workspace.tabs.map(\.id)
        guard let from = order.firstIndex(of: state.id) else { return }
        var target: Int
        if state.targetIndex < state.others.count, let neighbor = order.firstIndex(of: state.others[state.targetIndex]) {
            target = neighbor
        } else if let last = state.others.last, let lastIndex = order.firstIndex(of: last) {
            target = lastIndex + 1
        } else {
            target = from
        }
        if from < target { target -= 1 }
        workspace.moveTab(state.id, to: target)
    }
}

private func projectTabLabelWidth(_ tab: ProjectTab, active: Bool) -> CGFloat {
    let font = NSFont.systemFont(ofSize: 12, weight: active ? .semibold : .medium)
    let titleWidth = (tab.title as NSString).size(withAttributes: [.font: font]).width
    let dotWidth: CGFloat = tab.session.isModified ? 10 : 0 // 5 px dot and 5 px gap
    return min(155, max(35, ceil(titleWidth) + dotWidth))
}

private func projectTabPillWidth(_ tab: ProjectTab, active: Bool, closable: Bool) -> CGFloat {
    // 11 px leading, 8 px trailing, 16 px close button, 5 px after close; with no close button, 11 px each side.
    projectTabLabelWidth(tab, active: active) + (closable ? 40 : 22)
}

/// Sized the same way the tab pills are: text measured at the same weight, plus the chevron and padding.
private func projectTabOverflowPillWidth(hiddenCount: Int) -> CGFloat {
    let font = NSFont.systemFont(ofSize: 12, weight: .medium)
    let text = projectTabOverflowLabel(for: hiddenCount)
    let textWidth = (text as NSString).size(withAttributes: [.font: font]).width
    return ceil(textWidth) + 11 + 4 + 10 + 11 // leading, gap before chevron, chevron, trailing
}

private struct NewTabDropSlot: View {
    let workspace: ProjectWorkspace
    /// Shared with the bar around it, which takes the same drop, so the slot lights up wherever on the bar it's headed.
    @Binding var targeted: Bool
    var body: some View {
        Label("新建", systemImage: "plus")
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 14).frame(height: 28)
            .background(targeted ? Color.accentColor.opacity(0.3) : Color.white.opacity(0.04), in: Capsule())
            .overlay(Capsule().strokeBorder(targeted ? Color.accentColor : Color.secondary,
                style: StrokeStyle(lineWidth: targeted ? 2 : 1, dash: targeted ? [] : [4, 3])))
            .contentShape(Capsule())
            .fixedSize()
            .help("拖到此处以新建画布打开")
            .accessibilityLabel("拖入新建画布")
            .onDrop(of: [UTType.fileURL.identifier, UTType.image.identifier, ProjectWorkspace.layerType], delegate:
                ProjectTabDropDelegate(workspace: workspace, destination: nil, targeted: $targeted))
    }
}

/// The far-left pill standing in for the tabs that don't fit. Styled like an inactive tab pill; clicking it
/// drops a native menu below it listing the hidden tabs in their real order.
private struct OverflowTabsPill: View {
    let workspace: ProjectWorkspace
    let hiddenIDs: [UUID]
    private var label: String { projectTabOverflowLabel(for: hiddenIDs.count) }
    var body: some View {
        HStack(spacing: 4) {
            Text(label).font(.system(size: 12, weight: .medium))
            Image(systemName: "chevron.down").font(.system(size: 9, weight: .medium))
        }
        .padding(.horizontal, 11)
        .frame(height: 28)
        .opacity(workspace.canSwitch ? 1 : 0.5)
        .background(Color.white.opacity(0.035), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        // A SwiftUI Menu draws its own label, chevron first; this keeps the pill reading "3 more tabs ⌄".
        .overlay(OverflowMenuAnchor(label: label) {
            guard workspace.canSwitch else { return [] }
            return hiddenIDs.compactMap { id in
                workspace.tabs.first { $0.id == id }.map { tab in
                    ((tab.session.isModified ? "• " : "") + tab.title, { workspace.select(tab.id) })
                }
            }
        })
        .help(label)
        .accessibilityIdentifier("projectTabsOverflow")
    }
}

/// Clicking the overflow pill opens its menu just below it, as a pop-up button does.
private struct OverflowMenuAnchor: NSViewRepresentable {
    let label: String
    let items: () -> [(title: String, action: () -> Void)]
    func makeNSView(context: Context) -> AnchorView { AnchorView() }
    func updateNSView(_ view: AnchorView, context: Context) {
        view.items = items
        view.setAccessibilityLabel(label)
    }
    final class AnchorView: NSView {
        var items: () -> [(title: String, action: () -> Void)] = { [] }
        private var actions: [() -> Void] = []
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func isAccessibilityElement() -> Bool { true }
        override func accessibilityRole() -> NSAccessibility.Role? { .popUpButton }
        override func accessibilityPerformPress() -> Bool { showMenu(); return true }
        override func mouseDown(with event: NSEvent) { showMenu() }
        private func showMenu() {
            let entries = items()
            guard !entries.isEmpty else { return }
            actions = entries.map(\.action)
            let menu = NSMenu()
            for (index, entry) in entries.enumerated() {
                let item = NSMenuItem(title: entry.title, action: #selector(choose(_:)), keyEquivalent: "")
                item.target = self
                item.tag = index
                menu.addItem(item)
            }
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: isFlipped ? bounds.maxY + 4 : -4), in: self)
        }
        @objc private func choose(_ item: NSMenuItem) {
            if actions.indices.contains(item.tag) { actions[item.tag]() }
        }
    }
}

private struct ProjectTabButton: View {
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    let workspace: ProjectWorkspace
    let tab: ProjectTab
    let onReorder: (TabDragPhase) -> Void
    @State private var targeted = false
    @State private var pulseBreath = false
    private var active: Bool { workspace.selectedID == tab.id }
    var body: some View {
        HStack(spacing: 0) {
            Button { workspace.select(tab.id) } label: {
                HStack(spacing: 5) {
                    if tab.session.isModified {
                        Circle()
                            .fill(StudioPalette.gold)
                            .frame(width: 5, height: 5)
                            .opacity(motionLevel == .staticEyeCare ? 1.0 : (pulseBreath ? 1.0 : 0.45))
                            .onAppear {
                                guard motionLevel != .staticEyeCare else { return }
                                withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                                    pulseBreath = true
                                }
                            }
                            .accessibilityLabel("未保存的更改")
                    }
                    Text(tab.title).font(.system(size: 12, weight: active ? .semibold : .medium)).lineLimit(1)
                }
                .frame(width: projectTabLabelWidth(tab, active: active), alignment: .leading)
                .padding(.leading, 11).padding(.trailing, workspace.canClose(tab) ? 8 : 11)
                .frame(height: 28)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).disabled(!workspace.canSwitch && !active)
            .accessibilityLabel(tab.title)
            .accessibilityValue(tab.session.isModified ? "modified" : "clean")
            .accessibilityIdentifier("compositor-project-tab")
            .accessibilityAddTraits(active ? .isSelected : [])
            // A press that moves more than a few points reorders the tab instead of selecting it; either way
            // it selects, same as dragging a tab in Safari or Chrome.
            // Measured in the window, not the tab: the tab moves with the pointer, and measuring from a space that
            // moves along with it made the tab outrun the pointer.
            .simultaneousGesture(DragGesture(minimumDistance: 3, coordinateSpace: .global)
                .onChanged { onReorder(.changed($0.translation.width)) }
                .onEnded { onReorder(.ended($0.translation.width)) })
            // The only tab, still blank, has nothing to close: no button, and the pill closes up around its name.
            if workspace.canClose(tab) {
                Button { Task { await workspace.close(tab.id) } } label: {
                    Image(systemName: "xmark").font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
                        .frame(width: 16, height: 28)
                        .padding(.trailing, 5)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).help("关闭 \(tab.title)").disabled(!workspace.canSwitch)
                    .accessibilityLabel("关闭 \(tab.title)")
                    .accessibilityIdentifier("close-tab-\(tab.title)")
            }
        }
        .frame(height: 28)
        .background(StudioPalette.accent.opacity(targeted ? 0.28 : active ? 0.18 : 0.04), in: Capsule())
        .overlay(alignment: .top) {
            if active {
                Capsule()
                    .fill(LinearGradient(colors: [StudioPalette.accent, StudioPalette.gold], startPoint: .leading, endPoint: .trailing))
                    .frame(height: 2)
                    .padding(.horizontal, 12)
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            Capsule()
                .strokeBorder(StudioPalette.accent.opacity(targeted ? 1 : active ? 0.58 : 0.16), lineWidth: targeted ? 2 : 1)
                .allowsHitTesting(false)
        }
        .help(targeted ? "添加到 \(tab.title)" : tab.title)
        .onDrop(of: [UTType.fileURL.identifier, UTType.image.identifier, ProjectWorkspace.layerType], delegate:
            ProjectTabDropDelegate(workspace: workspace, destination: tab.id, targeted: $targeted))
    }
}

struct NewProjectDropTarget: ViewModifier {
    let workspace: ProjectWorkspace?
    @State private var targeted = false
    func body(content: Content) -> some View {
        content
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(targeted ? Color.accentColor : .clear, lineWidth: 2))
            .help(targeted ? "在新工程标签中打开" : "新建画布（⌘N）· 拖入照片可新建标签")
            .onDrop(of: [UTType.fileURL.identifier, UTType.image.identifier, ProjectWorkspace.layerType], delegate:
                ProjectTabDropDelegate(workspace: workspace, destination: nil, targeted: $targeted))
    }
}

extension ProjectWorkspace {
    /// The tab a layer drag started from: drops carry only the layer's id, and the drag pasteboard can be read
    /// while the drag is still in the air, before any drop.
    var draggedLayerSource: UUID? {
        guard let value = NSPasteboard(name: .drag).string(forType: NSPasteboard.PasteboardType(Self.layerType)),
              let id = UUID(uuidString: value.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        return tabs.first { $0.session.document?.layers.contains { $0.id == id } == true }?.id
    }
    /// Dragging a layer onto the canvas or tab it already lives in would do nothing, so that isn't a drop target.
    /// Other tabs, a new tab, and every file drag still are.
    func canReceiveDrag(into destination: UUID?) -> Bool {
        guard let destination, let source = draggedLayerSource else { return true }
        return source != destination
    }
}

private struct ProjectTabDropDelegate: DropDelegate {
    let workspace: ProjectWorkspace?
    let destination: UUID?
    @Binding var targeted: Bool
    func validateDrop(info: DropInfo) -> Bool {
        // Option-dragging a layer duplicates it within the Layers panel, so it is not a drag to another project.
        if NSEvent.modifierFlags.contains(.option), info.hasItemsConforming(to: [ProjectWorkspace.layerType]) { return false }
        return workspace?.canSwitch == true && workspace?.canReceiveDrag(into: destination) == true
            && info.hasItemsConforming(to: [ProjectWorkspace.layerType, UTType.fileURL.identifier, UTType.image.identifier])
    }
    func dropEntered(info: DropInfo) { targeted = validateDrop(info: info) }
    func dropExited(info: DropInfo) { targeted = false }
    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: validateDrop(info: info) ? .copy : .forbidden)
    }
    func performDrop(info: DropInfo) -> Bool {
        targeted = false
        guard let workspace, validateDrop(info: info) else { return false }
        let providers = info.itemProviders(for: [ProjectWorkspace.layerType, UTType.fileURL.identifier, UTType.image.identifier])
        Task { await workspace.receiveProviders(providers, into: destination) }
        return true
    }
}
