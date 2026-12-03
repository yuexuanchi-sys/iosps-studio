import SwiftUI

struct BrushControls: View {
    @Bindable var session: EditorSession
    var body: some View {
        HStack(spacing: 12) {
            Text(session.tool == .spotHealing ? "污点修复" : session.tool == .cloneStamp ? "仿制图章" : session.tool == .blur ? session.blurMode.displayName : session.brushMode == .erase ? "橡皮擦" : "画笔").font(ToolHeaderStyle.titleFont)
            ScrollView(.horizontal) {
                HStack(spacing: 9) {
                    if session.tool == .brush {
                        Picker("模式", selection: $session.brushMode) {
                            ForEach(BrushToolMode.allCases, id: \.self) { Text($0.displayName).tag($0) }
                        }
                        .pickerStyle(.segmented).labelsHidden().fixedSize()
                        .accessibilityIdentifier("brushModePicker")
                        .help("使用前景色涂画（B）或擦除像素（E）")
                        BrushPresetControls(session: session)
                    }
                    if session.isMaskSelected {
                        maskToneCapsule
                    }
                    if session.tool == .blur {
                        Picker("模式", selection: $session.blurMode) {
                            ForEach(BlurToolMode.allCases, id: \.self) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        .labelsHidden().fixedSize()
                        .accessibilityIdentifier("smearMode")
                        .help("液化推移像素 · 模糊柔和边缘 · 涂抹晕染色彩 · 马赛克局部打码")
                    }
                    if session.tool == .spotHealing {
                        Picker("方式", selection: $session.spotHealingMode) {
                            ForEach(SpotHealingMode.allCases, id: \.self) { Text($0.displayName).tag($0) }
                        }
                        .pickerStyle(.segmented).labelsHidden().fixedSize()
                        .accessibilityIdentifier("spotHealingType")
                    }
                    if session.tool == .cloneStamp {
                        Button {
                            session.isSamplingCloneSource = true
                        } label: {
                            Label(
                                session.isSamplingCloneSource ? "点画布取样…" : (session.cloneSource == nil ? "点画布取样" : "重设取样点"),
                                systemImage: "scope"
                            )
                        }
                        .buttonStyle(.bordered)
                        .tint(session.isSamplingCloneSource || session.cloneSource == nil ? .accentColor : nil)
                        .accessibilityIdentifier("cloneStampSampleButton")
                        .help("点击此按钮后直接在画布点一下即可设好取样点，无需按住 Option 键")
                        Toggle("对齐", isOn: $session.cloneSettings.aligned)
                            .accessibilityIdentifier("cloneStampAligned")
                            .help("开启后取样点随每笔移动保持相对偏移；关闭后每笔都从同一取样点开始")
                        Picker("取样范围", selection: $session.cloneSettings.sampleAllLayers) {
                            Text("当前图层").tag(false)
                            Text("所有图层").tag(true)
                        }
                        .pickerStyle(.menu).labelsHidden().fixedSize()
                        .accessibilityIdentifier("cloneStampSampleScope")
                        .help("仅从当前图层取样，或从所有可见图层合成画面取样")
                    }
                    HStack(spacing: 6) {
                        Text("大小").scrubbable(sensitivity: 1.0, value: $session.brushSettings.diameter, range: 1...2000)
                        TextField("大小", value: Binding<Double>(get: { Double(session.brushSettings.diameter) },
                                                                 set: { session.brushSettings.diameter = $0.isFinite ? CGFloat(min(2000, max(1, $0))) : 40 }),
                                  format: .number.precision(.fractionLength(0)))
                        .frame(width: 48).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("brushSizeField")
                        .arrowSteps(value: { Double(session.brushSettings.diameter) },
                                    change: { session.brushSettings.diameter = CGFloat(min(2000, max(1, $0))) })
                        .onChange(of: session.brushSettings.diameter) { _, value in
                            session.brushSettings.diameter = value.isFinite ? min(2000, max(1, value)) : 40
                        }
                    }
                    if session.isMosaicBrush {
                        mosaicBlockControl
                    }
                    // A pen's pressure, as Photoshop's buttons beside Size and Opacity: only once a tablet pen has
                    // been used since the app opened.
                    if session.tool == .brush, PenInput.shared.seen {
                        Toggle(isOn: $session.brushSettings.pressureSize) { Image(systemName: "pencil.tip.crop.circle") }
                            .toggleStyle(PenPressureToggleStyle())
                            .help("按压感控制笔刷大小：轻画更细，重画更粗")
                            .accessibilityLabel("压感控制大小")
                    }
                    // A pencil is always hard, so Hardness has nothing to do with Anti-alias off.
                    Group {
                        Text("硬度").fixedSize()
                            .scrubbable(sensitivity: 0.01, value: $session.brushSettings.hardness, range: 0...1)
                        AppSlider(value: $session.brushSettings.hardness, in: 0...1).frame(width: 60)
                        TextField("硬度", value: Binding<Double>(get: { Double(session.brushSettings.hardness * 100) },
                                                                     set: { session.brushSettings.hardness = $0.isFinite ? CGFloat(min(1, max(0, $0 / 100))) : 1 }),
                                  format: .number.precision(.fractionLength(0)))
                        .frame(width: 42).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("brushHardnessField")
                        .arrowSteps(value: { Double(session.brushSettings.hardness * 100) },
                                    change: { session.brushSettings.hardness = CGFloat(min(1, max(0, $0 / 100))) })
                        .unitSuffix("%")
                    }
                    .disabled(session.tool == .brush && !session.brushSettings.antialiased)
                    Text(session.tool == .blur ? "强度" : "不透明度").fixedSize()
                        .scrubbable(sensitivity: 0.01, value: $session.brushSettings.opacity, range: 0.01...1)
                    if !session.isMosaicBrush {
                        AppSlider(value: $session.brushSettings.opacity, in: 0.01...1).frame(width: 60)
                    }
                    TextField("不透明度", value: Binding<Double>(get: { Double(session.brushSettings.opacity * 100) },
                                                                set: { session.brushSettings.opacity = $0.isFinite ? CGFloat(min(100, max(1, $0)) / 100) : 1 }),
                              format: .number.precision(.fractionLength(0)))
                    .frame(width: 42).textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("brushOpacityField")
                    .arrowSteps(value: { Double(session.brushSettings.opacity * 100) },
                                change: { session.brushSettings.opacity = CGFloat(min(100, max(1, $0)) / 100) })
                    .help("按数字键 1–9 设 10%–90%，按 0 设 100%")
                    .unitSuffix("%")
                    if session.tool == .brush, PenInput.shared.seen {
                        Toggle(isOn: $session.brushSettings.pressureOpacity) { Image(systemName: "pencil.tip.crop.circle") }
                            .toggleStyle(PenPressureToggleStyle())
                            .help("按压感控制笔刷不透明度")
                            .accessibilityLabel("压感控制不透明度")
                    }
                    // Blur softens by a radius of its own, apart from how strongly it lays the softening down.
                    if session.tool == .blur, session.blurMode == .blur {
                        Text("半径").scrubbable(sensitivity: 0.1, value: $session.brushSettings.blurRadius, range: 0.5...50)
                        // The slider covers everyday radii; typing or scrubbing reaches up to 50.
                        AppSlider(value: Binding(get: { min(20, session.brushSettings.blurRadius) },
                                              set: { session.brushSettings.blurRadius = $0 }), in: 0.5...20).frame(width: 100)
                        TextField("半径", value: Binding<Double>(get: { Double(session.brushSettings.blurRadius) },
                                                                   set: { session.brushSettings.blurRadius = $0.isFinite ? CGFloat(min(50, max(0.5, $0))) : 5 }),
                                  format: .number.precision(.fractionLength(0...1)))
                        .frame(width: 42).textFieldStyle(.roundedBorder)
                        .arrowSteps(value: { Double(session.brushSettings.blurRadius) },
                                    change: { session.brushSettings.blurRadius = CGFloat(min(50, max(0.5, $0))) })
                        .help("模糊柔化的像素半径")
                    }
                    // Paint and Erase only: healing, cloning and smearing have their own feel.
                    if session.tool == .brush {
                        Text("平滑")
                            .scrubbable(sensitivity: 1, value: $session.brushSettings.smoothing, range: 0...100)
                        AppSlider(value: $session.brushSettings.smoothing, in: 0...100).frame(width: 80)
                        TextField("平滑", value: Binding<Double>(get: { Double(session.brushSettings.smoothing) },
                                                                      set: { session.brushSettings.smoothing = $0.isFinite ? CGFloat(min(100, max(0, $0))) : 0 }),
                                  format: .number.precision(.fractionLength(0)))
                        .frame(width: 42).textFieldStyle(.roundedBorder)
                        .arrowSteps(value: { Double(session.brushSettings.smoothing) },
                                    change: { session.brushSettings.smoothing = CGFloat(min(100, max(0, $0))) })
                        .help("减少手抖，画出更顺滑的线条")
                    }
                    if session.tool == .brush {
                        Toggle("抗锯齿", isOn: $session.brushSettings.antialiased)
                            .help("平滑笔触边缘；关闭后呈硬像素边缘")
                    }
                    Spacer(minLength: 0)
                }
            }
            .scrollIndicators(.never)
            if session.isMosaicBrush, let notice = session.mosaicTargetNotice {
                Text("已选像素层").font(.caption).fixedSize()
                    .help(notice).accessibilityLabel(notice)
                    .accessibilityIdentifier("mosaicTargetNotice")
            }
            EditTargetBadge(session: session)
        }
        .padding(.horizontal, 18).toolHeaderBar().releasesFocusOnCommit(session)
        .disabled(session.showsBusy)
    }

    private var maskToneCapsule: some View {
        let current = session.maskForegroundGray >= 0.75 ? 2 : (session.maskForegroundGray >= 0.25 ? 1 : 0)
        return HStack(spacing: 2) {
            maskToneButton("涂黑隐藏", id: "mask-tone-hide", active: current == 0) {
                session.setPaletteColor(.black, background: false)
            }
            maskToneButton("50%半透", id: "mask-tone-half", active: current == 1) {
                session.setPaletteColor(PaletteColor(red: 0.5, green: 0.5, blue: 0.5), background: false)
            }
            maskToneButton("涂白恢复", id: "mask-tone-reveal", active: current == 2) {
                session.setPaletteColor(.white, background: false)
            }
        }
        .padding(2)
        .background(Color.white.opacity(0.08), in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("maskPaintTonePicker")
    }

    private func maskToneButton(_ title: String, id: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: active ? .semibold : .regular))
                .foregroundStyle(active ? .white : .secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(active ? Color.accentColor : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var mosaicBlockControl: some View {
        let blockSize = Binding<Double>(
            get: { session.brushSettings.mosaicBlockSize > 0 ? Double(session.brushSettings.mosaicBlockSize) : 16 },
            set: { session.brushSettings.mosaicBlockSize = $0.isFinite ? CGFloat(min(48, max(6, $0))) : 16 }
        )
        return HStack(spacing: 6) {
            Text("方块大小").scrubbable(sensitivity: 1, value: blockSize, range: 6...48)
            TextField("方块大小", value: blockSize, format: .number.precision(.fractionLength(0)))
                .frame(width: 48).textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("mosaicBlockSize")
                .arrowSteps(value: { blockSize.wrappedValue }, change: { blockSize.wrappedValue = $0 })
                .unitSuffix("px")
        }
        .fixedSize()
    }
}

/// A pressure button: square, the height of the field beside it, which it sits close to.
private struct PenPressureToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
            configuration.label
                .foregroundStyle(configuration.isOn ? .white : .primary)
                .frame(width: 22, height: 22)
                .background(configuration.isOn ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .padding(.leading, -6)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

/// A rubber stamp for the tool rail (SF Symbols has none): round handle, neck, body, and pad.
struct CloneStampToolIcon: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            var stamp = Path()
            stamp.addEllipse(in: CGRect(x: w * 0.33, y: h * 0.02, width: w * 0.34, height: h * 0.30))
            stamp.addRect(CGRect(x: w * 0.43, y: h * 0.28, width: w * 0.14, height: h * 0.28))
            stamp.addRoundedRect(in: CGRect(x: w * 0.12, y: h * 0.54, width: w * 0.76, height: h * 0.22),
                                 cornerSize: CGSize(width: w * 0.08, height: w * 0.08))
            stamp.addRect(CGRect(x: w * 0.06, y: h * 0.82, width: w * 0.88, height: h * 0.12))
            context.fill(stamp, with: .foreground)
        }
        .accessibilityHidden(true)
    }
}
