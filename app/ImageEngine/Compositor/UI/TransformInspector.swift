import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct TransformInspector: View {
    @Environment(\.hostColorScheme) private var hostColorScheme
    @Bindable var session: EditorSession
    @State private var showsOptions = false
    private var value: LayerTransform {
        session.transformEdit?.draft ?? session.activeLayer.map { session.editedTransform(for: $0) }
            ?? LayerTransform(origin: .zero, size: CGSize(width: 1, height: 1))
    }
    var body: some View {
        HStack(spacing: 12) {
          Text(session.transformTargetsMask ? "变换蒙版" : "变换").font(ToolHeaderStyle.titleFont)
              .padding(.leading, 18)
          // Command flips Auto Select while it's held, and the box shows it flipped (see HeldModifiers).
          Toggle("自动选层", isOn: Binding(get: { session.transformAutoSelect != held.contains(.command) },
                                              set: { session.transformAutoSelect = $0 != held.contains(.command) }))
              .help("在画布上点选图层。按住 ⌘ 可临时切换自动选层。")
              .accessibilityIdentifier("transformAutoSelect")
          Toggle("显示手柄", isOn: $session.showsTransformControls)
              .help("显示变换框和手柄（⌘H）。隐藏后可直接拖动图层。")
              .accessibilityIdentifier("transformShowControls")
          ScrollView(.horizontal) {
            HStack(spacing: 8) {
            HStack(spacing: 8) {
                field("X", value: value.origin.x) { $0.origin.x = $1 }.fixedSize()
                field("Y", value: value.origin.y) { $0.origin.y = $1 }.fixedSize()
                TransformValueField(label: "宽", controlID: "W", fieldWidth: Self.longField, value: value.size.width, range: 1...30_000, finish: finish) { resize($0, width: true) }.fixedSize()
                TransformValueField(label: "高", controlID: "H", fieldWidth: Self.longField, value: value.size.height, range: 1...30_000, finish: finish) { resize($0, width: false) }.fixedSize()
                // Shift flips the lock while dragging a handle, and the button shows it flipped.
                Toggle(isOn: Binding(get: { session.locksTransformRatio != held.contains(.shift) },
                                     set: { session.locksTransformRatio = $0 != held.contains(.shift) })) { Image(systemName: "link") }
                    .toggleStyle(.button).help("锁定宽高比。拖动时按住 Shift 可临时切换。")
                    .accessibilityIdentifier("transformLockRatio")
                TransformValueField(label: "缩放", controlID: "Scale", suffix: "%", fieldWidth: Self.shortField, value: value.scalePercent(pixelSize: pixelSize), range: 0.1...30_000, finish: finish) { number in
                    change { value in
                        guard number > 0 else { return }
                        value = value.scaled(toPercent: number, pixelSize: pixelSize)
                    }
                }.fixedSize().help("以中心为基准等比缩放宽高。")
                TransformValueField(label: "°", fieldWidth: Self.shortField, value: value.rotation, range: -360...360, finish: finish) { number in
                    change { $0.rotation = number.truncatingRemainder(dividingBy: 360) }
                }.fixedSize()
                Button("更多") { showsOptions.toggle() }
                    .accessibilityIdentifier("transformOptions")
                    .popover(isPresented: $showsOptions, arrowEdge: .bottom) {
                        options.environment(\.colorScheme, hostColorScheme)
                    }

            // Numbers describe an ordinary transform; while distorted, the handles are the controls.
            }.disabled((!session.canTransform && session.transformEdit == nil) || session.transformEdit?.corners != nil)
            Toggle("斜切扭曲", isOn: Binding(
                get: { session.distortModeEnabled || session.transformEdit?.corners != nil },
                set: { enabled in
                    session.distortModeEnabled = enabled
                    if enabled {
                        if session.transformEdit == nil { session.beginTransform(persistent: true) }
                        if session.transformEdit?.corners == nil { session.beginDistort() }
                    }
                }
            ))
            .toggleStyle(.button)
            .accessibilityIdentifier("transformDistortToggle")
            .help("开启后直接用鼠标拖动四个角点即可自由斜切扭曲，无需按住 ⌘ 键")
            .disabled(!session.canTransform && session.transformEdit == nil)
            // Outside the group the numbers are disabled with, so a move in progress leaves it alone.
            AlignButton(session: session)
            }
                .padding(.horizontal, 8)
          }.scrollIndicators(.never)
            .accessibilityIdentifier("transformFieldsScroll")
          if session.canReplaceFramedPhoto {
              Button("更换槽位照片…") {
                  Task {
                      let panel = NSOpenPanel()
                      panel.title = "更换槽位照片"
                      panel.prompt = "替换"
                      panel.allowedContentTypes = UTType.importableImages
                      panel.allowsMultipleSelection = false
                      let response = await panel.begin()
                      if response == .OK, let url = panel.url {
                          _ = await session.replaceActiveFramedPhoto(with: url)
                      }
                  }
              }
              .controlSize(.small)
              .buttonStyle(.bordered)
              .help("保留当前画框裁切边界，直接替换为另一张照片")
              .accessibilityIdentifier("replace-framed-photo-button")
          }
          EditTargetBadge(session: session)
          // Only an edit that waits for them — typed values, ⌘T, a distortion — has anything to cancel or apply. A
          // handle drag applies itself on release, and ghosted buttons after it read as the pixels being resampled,
          // which they never are. Left in place unseen, so Escape and Return still reach a drag in progress.
          let pending = session.transformEdit?.persistent == true
          HStack(spacing: 12) {
              Button("取消") { session.cancelTransform() }.configuredNativeShortcut(.escape)
                  .disabled(session.transformEdit == nil).accessibilityIdentifier("cancelTransform")
              Button("应用") { session.commitTransform() }.configuredNativeShortcut(.return)
                  .disabled(session.transformEdit == nil).accessibilityIdentifier("applyTransform")
          }
          .frame(width: pending ? nil : 0)
          .clipped().opacity(pending ? 1 : 0).allowsHitTesting(pending).accessibilityHidden(!pending)
          .animation(.easeOut(duration: 0.12), value: pending)
        }.padding(.trailing, 18).toolHeaderBar().releasesFocusOnCommit(session)
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("重采样", selection: Binding(get: { value.sampling }, set: { sampling in
                change { $0.sampling = sampling }
            })) {
                ForEach(LayerSampling.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            .frame(width: 176)
            .accessibilityIdentifier("transformSampling")
            HStack(spacing: 8) {
                Button("水平翻转") { change { $0.flipX.toggle() } }
                    .accessibilityIdentifier("transformFlipHorizontal")
                Button("垂直翻转") { change { $0.flipY.toggle() } }
                    .accessibilityIdentifier("transformFlipVertical")
            }
        }
        .padding(12)
    }

    /// 100% scale: the layer's pixels (a blank layer's size before this edit, so typing doesn't compound).
    private var held: NSEvent.ModifierFlags { HeldModifiers.shared.flags }
    private var pixelSize: CGSize { session.transformPixelSize ?? session.activeLayer?.size ?? value.size }
    /// Room for four digits, for Scale and rotation, and six and a half for position and size, which run to five and a
    /// sign or a decimal: 7.6 points a digit at the bar's 12-point text, and 8 for a field border's padding.
    static let shortField: CGFloat = 38
    static let longField: CGFloat = 57

    private func field(_ label: String, value: CGFloat, range: ClosedRange<CGFloat> = -30_000...30_000,
                       set: @escaping (inout LayerTransform, CGFloat) -> Void) -> some View {
        TransformValueField(label: label, fieldWidth: Self.longField, value: value, range: range, finish: finish) { number in change { set(&$0, number) } }
    }
    /// A value typed, stepped or dragged shows on the canvas as it changes, and is applied without Cancel or Apply —
    /// a transform never resamples the layer's pixels, so there is nothing to confirm — as one undo step once the
    /// field is done with it (see `finish`), as a handle drag is when it's let go. An edit already waiting for Apply —
    /// ⌘T, a distortion, selected pixels being transformed — takes it as part of that edit.
    private func change(_ update: (inout LayerTransform) -> Void) {
        if session.transformEdit == nil {
            session.beginTransform(persistent: false)
            session.transformEdit?.fromFields = true
        }
        guard var value = session.transformEdit?.draft else { return }
        update(&value)
        session.previewTransform(value)
    }
    /// A field done with its value — a drag on its label let go, or the field left (Return, Tab, a click elsewhere):
    /// what the fields changed is applied, one undo step.
    private func finish() {
        if session.transformEdit?.fromFields == true { session.commitTransform() }
    }
    private func resize(_ number: CGFloat, width: Bool) {
        change { value in
            guard number >= 1 else { return }
            if width {
                if session.locksTransformRatio { value.size.height *= number / value.size.width }
                value.size.width = number
            } else {
                if session.locksTransformRatio { value.size.width *= number / value.size.height }
                value.size.height = number
            }
        }
    }
}

struct TransformValueField: View {
    let label: String
    var controlID: String? = nil
    var suffix: String? = nil
    /// The text box's own width, when it's narrower than the space it's given: Scale and rotation take four digits.
    var fieldWidth: CGFloat? = nil
    let value: CGFloat
    let range: ClosedRange<CGFloat>
    /// The field is done with its value: a drag on its label let go, or the field left.
    let finish: () -> Void
    let change: (CGFloat) -> Void
    @State private var text = ""
    @State private var stepper = ArrowStepper()
    @FocusState private var focused: Bool
    var body: some View {
        HStack(spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
                .scrubbable(sensitivity: 1, value: Binding(get: { value }, set: { newValue in
                    change(newValue)
                    text = Self.formatted(Double(newValue))
                }), range: range, step: 1, onEnd: finish)
            TextField(label, text: $text)
                .textFieldStyle(.roundedBorder).focused($focused)
                .frame(width: fieldWidth)
                .accessibilityIdentifier("transform\(controlID ?? label)")
                .onAppear { sync() }
                .onChange(of: value) { if !focused { sync() } }
                .onChange(of: focused) { if !focused { finish(); sync() } }
                .onChange(of: text) {
                    if focused, let number = Double(text), number.isFinite { change(CGFloat(number)) }
                }
                // The field holds off syncing while it has focus, so as not to fight what is being typed; a step
                // is not typing, so it writes the number it applied.
                .arrowSteps(editing: focused, stepper: stepper, value: { Double(value) },
                            change: { stepped in
                                change(CGFloat(stepped))
                                text = Self.formatted(stepped)
                            })
            if let suffix { Text(suffix).font(.caption).foregroundStyle(.secondary) }
        }
    }
    private func sync() { text = Self.formatted(Double(value)) }
    /// No trailing zeros on a whole number, two decimals otherwise.
    static func formatted(_ value: Double) -> String {
        abs(value - value.rounded()) < 0.005 ? String(Int(value.rounded())) : String(format: "%.2f", value)
    }
}

/// The Move bar's Align button: a small panel of icons, horizontal on one row and vertical on the next, each aligning
/// three ways and distributing two. Layers line up with
/// the selection, with the canvas when one layer is selected, or else with each other; distributing takes three or more.
private struct AlignButton: View {
    @Environment(\.hostColorScheme) private var hostColorScheme
    @Bindable var session: EditorSession
    @State private var showing = false

    var body: some View {
        Button("对齐") { showing.toggle() }
            .accessibilityIdentifier("alignLayersButton")
            .disabled(!session.canAlignLayers)
            .help("对齐多个图层，或将当前图层对齐到选区或画布。")
            .popover(isPresented: $showing, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("水平对齐与分布").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    row([(.left, "左对齐"), (.horizontalCenter, "水平居中"), (.right, "右对齐")],
                        [(.horizontalCenters, "居中分布"), (.horizontalSpacing, "等距分布")])
                    Divider()
                    Text("垂直对齐与分布").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    row([(.top, "顶对齐"), (.verticalCenter, "垂直居中"), (.bottom, "底对齐")],
                        [(.verticalCenters, "居中分布"), (.verticalSpacing, "等距分布")])
                }
                .padding(10)
                .environment(\.colorScheme, hostColorScheme)
            }
    }

    private func row(_ alignments: [(LayerAlignment, String)], _ distributions: [(LayerDistribution, String)]) -> some View {
        HStack(spacing: 4) {
            ForEach(alignments, id: \.0) { alignment, shortLabel in
                icon(alignment.symbol, shortLabel, alignment.displayName) { session.alignLayers(alignment) }
            }
            ForEach(distributions, id: \.0) { distribution, shortLabel in
                icon(distribution.symbol, shortLabel, distribution.displayName) {
                    session.distributeLayers(distribution)
                }
                .disabled(!session.canDistributeLayers)
            }
        }
    }

    private func icon(_ symbol: String, _ shortLabel: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: symbol).font(.system(size: 13))
                Text(shortLabel).font(.system(size: 10)).lineLimit(1)
            }
            .frame(minWidth: 42, minHeight: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless).help(title).accessibilityLabel(title)
        .accessibilityIdentifier("transform-" + symbol)
    }
}
