import DesignSystem
import SwiftUI

struct LayersPanel: View {
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Bindable var session: EditorSession
    /// Dragging the panel's left edge sets it, within `widths`.
    var width: CGFloat = 261
    /// No narrower than the footer: its icons can't shrink, and a footer wider than the panel pushed everything in
    /// it out past both edges, over the edge that resizes it.
    static let widths: ClosedRange<Double> = 261...372

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LayersHeader(session: session)
            Divider()
            LayerAppearanceControls(session: session, layerID: session.activeLayerID).id(session.activeLayerID)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { session.layerControlsFrame = $0 }
                // A layer drag that left the list and comes back over the controls is the list's again.
                // It reaches a few points down, over the divider and the list's top edge: in the gap between the two, the
                // window's own drop briefly took the drag, showing it small with a "+". It's put in place as the row is
                // picked up, rather than as the drag leaves the list, which came a frame late for a drag turned straight back.
                .overlay { if session.layerDragIsOutside { LayerDropForwarder(session: session).padding(.bottom, -6) } }
            if session.activeLayer?.smartSource != nil || session.canCreateSmartSource {
                SmartSourceButton(session: session)
                    .padding(.horizontal, 12).padding(.bottom, 8)
            }
            Divider()
            if let layers = session.document?.layers, !layers.isEmpty {
                if session.isFilteringLayers, session.filteredLayerRows.isEmpty {
                    LayersUnavailableView("没有符合筛选条件的图层", systemImage: "line.3.horizontal.decrease.circle.fill") {
                        Button("清除筛选") {
                            session.clearLayerSearch()
                            session.clearLayerTypeFilter()
                        }
                        .controlSize(.large)
                        .accessibilityIdentifier("clearLayerFilters")
                    }
                } else {
                    NativeLayerList(session: session)
                }
            } else {
                LayersUnavailableView("还没有图层", systemImage: "square.3.layers.3d") {
                    Text(session.document == nil ? "新建画布或导入照片。" : "导入照片或新建空白图层。")
                }
            }
            Divider()
            LayersFooter(session: session)

        }
        .frame(width: width)
        .background(StudioPalette.panel(for: eyeCareTone))
        .task(id: session.adjustmentEditingID) {
            if let id = session.adjustmentEditingID { await session.beginAdjustmentEditing(id) }
        }
    }
}

/// The panel's empty states: a light icon over a title, with a line or two of detail beneath.
private struct LayersUnavailableView<Content: View>: View {
    let title: LocalizedStringKey
    let systemImage: String
    @ViewBuilder let content: () -> Content

    init(_ title: LocalizedStringKey, systemImage: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content
    }

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage).font(.system(size: 25, weight: .light))
            Text(title).font(.callout.weight(.medium))
            content()
                .font(.caption).multilineTextAlignment(.center)
        }
        .foregroundStyle(.secondary).padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The buttons under the layers: new layer, folder, mask, adjustment and filter layers, effects, and delete.
struct LayersFooter: View {
    let session: EditorSession

    var body: some View {
        HStack(spacing: 2) {
            Button { session.addBlankLayer() } label: { FooterIcon(systemName: "plus.square", caption: "新建") }
                .help("新建空白图层（⇧⌘N）").accessibilityLabel("新建空白图层")
                .accessibilityIdentifier("addBlankLayer").disabled(!session.layersLookEditable)
            Button { session.groupSelectedLayers() } label: { FooterIcon(systemName: "folder.badge.plus", caption: "编组") }
                .help("将选中图层编组（⌘G）").accessibilityLabel("编组图层")
                .accessibilityIdentifier("groupSelectedLayers").disabled(!session.layersLookEditable)
            LayerMaskMenu(session: session)
            // Two menus, as the menu bar has: the Image menu's adjustments, then the Filter menu's filters.
            FooterMenu(systemName: "circle.lefthalf.filled", caption: "调色", items: AdjustmentKind.imageAdjustments.map { kind in
                (kind.displayName, "footer-adjustment-" + kind.controlID,
                 (kind != .basicAdjustments || session.canBeginBasicAdjustmentLayer)
                 && (kind != .lutFilter || session.canBeginLUTFilterLayer),
                 { session.addAdjustment(kind) })
            })
                .help("新建调色／调整层").accessibilityLabel("新建调整层")
                .accessibilityIdentifier("addAdjustmentLayer")
                .disabled(!session.layersLookEditable)
            FooterMenu(caption: "滤镜", items: AdjustmentKind.filters.map { kind in
                (kind.displayName, "footer-filter-" + kind.controlID, true, { session.addAdjustment(kind) })
            }) { CheckerCircleIcon() }
                .help("新建滤镜层").accessibilityLabel("新建滤镜层")
                .accessibilityIdentifier("addFilterLayer")
                .disabled(!session.layersLookEditable)
            FooterMenu(systemName: "sparkles", caption: "样式", items: LayerEffectKind.allCases.map { kind in
                (kind.displayName + "…", "footer-effect-" + kind.controlID, true, { session.addEffect(kind) })
            })
                .help("添加描边／投影等图层样式").accessibilityLabel("图层样式")
                .accessibilityIdentifier("layerEffects").disabled(!session.layersLookEditable || session.activeLayer?.isGroup != false || session.activeLayer?.asset == nil)
            Spacer(minLength: 2)
            Button { session.deleteLayerOrMask() } label: { FooterIcon(systemName: "trash", caption: "删除") }
                .help(session.selectedEffect != nil ? "删除所选样式" : session.isMaskSelected ? "删除图层蒙版" : session.selectedLayerIDs.count > 1 ? "删除所选图层" : "删除当前图层")
                .accessibilityLabel(session.selectedEffect != nil ? "删除所选样式" : session.isMaskSelected ? "删除图层蒙版" : session.selectedLayerIDs.count > 1 ? "删除所选图层" : "删除当前图层")
                .accessibilityIdentifier("deleteLayer")
                .disabled(!session.layersLookEditable || session.activeLayer == nil)
        }
        .buttonStyle(.plain).foregroundStyle(.secondary)
        .padding(.horizontal, 6).padding(.vertical, 4)
    }
}

/// A footer button that opens a menu, with the plain buttons' whole hit area: a SwiftUI Menu's pop-up button is only as
/// tall as its icon, however much room its label is given. Its arrow is the pop-up's.
struct FooterMenu<Icon: View>: View {
    let caption: String
    let items: [(title: String, id: String, enabled: Bool, action: @MainActor () -> Void)]
    @ViewBuilder let icon: () -> Icon
    @State private var anchor = FooterMenuAnchor()
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button { anchor.show(items) } label: {
            VStack(spacing: 2) {
                HStack(spacing: 2) {
                    icon().font(.system(size: 12))
                    Image(systemName: "chevron.down").font(.system(size: 6, weight: .bold))
                }
                Text(caption).font(.system(size: 9)).lineLimit(1)
            }
            .foregroundStyle(isEnabled ? AnyShapeStyle(.primary) : AnyShapeStyle(Color.white.opacity(0.45)))
            .background(FooterMenuAnchorView(anchor: anchor))
            .frame(minWidth: 32)
            .padding(.horizontal, 2).padding(.vertical, 5)
            .contentShape(Rectangle())
        }
    }
}

extension FooterMenu where Icon == Image {
    init(systemName: String, caption: String, items: [(title: String, id: String, enabled: Bool, action: @MainActor () -> Void)]) {
        self.init(caption: caption, items: items) { Image(systemName: systemName) }
    }
}

/// The filter layers' button: a ring with a checkered disc inside, beside the adjustments' half-filled circle. The
/// ring is the system's own circle, so it matches that icon's size and weight.
struct CheckerCircleIcon: View {
    var body: some View {
        Image(systemName: "circle").overlay {
            Canvas { context, size in
                // The disc a little inside the ring, four squares across it.
                let side = min(size.width, size.height) * 0.62
                let disc = CGRect(x: (size.width - side) / 2, y: (size.height - side) / 2, width: side, height: side)
                context.clip(to: Path(ellipseIn: disc))
                let square = side / 4
                for row in 0..<4 {
                    for column in 0..<4 where (row + column) % 2 == 0 {
                        context.fill(Path(CGRect(x: disc.minX + CGFloat(column) * square, y: disc.minY + CGFloat(row) * square,
                                                 width: square, height: square)), with: .foreground)
                    }
                }
            }
        }
    }
}

/// Where a `FooterMenu`'s menu opens: just above its icon, which sits at the bottom of the window.
@MainActor final class FooterMenuAnchor {
    weak var view: NSView?

    func show(_ items: [(title: String, id: String, enabled: Bool, action: @MainActor () -> Void)]) {
        guard let view else { return }
        let menu = NSMenu()
        menu.autoenablesItems = false
        for item in items {
            let command = FooterMenuItem(title: item.title, action: item.action)
            command.setCompositorAccessibilityIdentifier(item.id)
            command.isEnabled = item.enabled
            menu.addItem(command)
        }
        // The menu's top-left corner goes at the point given, so its own height plus a gap above the icon's top.
        let top = menu.size.height + 6
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.isFlipped ? -top : view.bounds.maxY + top), in: view)
    }
}

private nonisolated final class FooterMenuItem: NSMenuItem {
    private let run: (@MainActor () -> Void)?

    @MainActor init(title: String, action: @escaping @MainActor () -> Void) {
        run = action
        super.init(title: title, action: #selector(choose), keyEquivalent: "")
        target = self
    }

    nonisolated required init(coder: NSCoder) {
        run = nil
        super.init(coder: coder)
    }

    @MainActor @objc private func choose() { run?() }
}

private struct FooterMenuAnchorView: NSViewRepresentable {
    let anchor: FooterMenuAnchor
    func makeNSView(context: Context) -> NSView {
        let view = Passthrough()
        anchor.view = view
        return view
    }
    func updateNSView(_ view: NSView, context: Context) { anchor.view = view }

    /// Only a place to open from: clicks go on to the button.
    private final class Passthrough: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

/// A footer button's icon: full strength when the button can be used, and as dim as the footer's menus (Effects,
/// Adjustments) when it can't. A plain button with its own color doesn't dim when disabled, so the footer looked
/// uneven, some disabled icons barely fading and others nearly gone.
struct FooterIcon: View {
    let systemName: String
    var caption: String? = nil
    @Environment(\.isEnabled) private var isEnabled
    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: systemName).font(.system(size: 12))
            if let caption {
                Text(caption).font(.system(size: 9)).lineLimit(1)
            }
        }
        .foregroundStyle(isEnabled ? AnyShapeStyle(.primary) : AnyShapeStyle(Color.white.opacity(0.45)))
        .frame(minWidth: 32)
        .padding(.horizontal, 2).padding(.vertical, 5)
        .contentShape(Rectangle())
    }
}

extension View {
    /// Makes a small footer icon easier to click. The padding is the clickable area, so the
    /// footer's own spacing is reduced to match and every icon keeps its old position.
    /// (Negative padding to hand the space back does not work: the button then only answers
    /// clicks inside its shrunken frame.)
    func footerHitArea() -> some View {
        padding(.horizontal, 8).padding(.vertical, 12)
            .contentShape(Rectangle())
    }
}
