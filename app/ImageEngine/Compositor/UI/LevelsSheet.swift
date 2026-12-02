import SwiftUI

struct LevelsSheet: View {
    @Bindable var session: EditorSession
    private var edit: LevelsEdit? { session.levels }
    private var settings: LevelsSettings { edit?.settings ?? LevelsSettings() }
    private var current: LevelRange { settings.current }
    private func update(_ change: (inout LevelsSettings) -> Void) {
        var value = settings; change(&value)
        session.updateLevels(value, preview: edit?.preview ?? true)
    }
    private func value(_ key: WritableKeyPath<LevelRange, Double>) -> Binding<Double> {
        Binding(get: { current[keyPath: key] }, set: { newValue in
            update { var range = $0.current; range[keyPath: key] = newValue; $0.current = range }
        })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ColorPresetPicker(id: "levels-preset", current: settings, values: \.levels) {
                edit?.sampleMode = nil
                session.updateLevels($0, preview: true)
            }
            // The channel at the histogram's left edge, Reset across from it.
            HStack {
                Picker("通道", selection: Binding(get: { settings.channel }, set: { channel in update { $0.channel = channel } })) {
                    ForEach(LevelsChannel.allCases, id: \.self) { channel in
                        Text(channel.displayName).tag(channel)
                            .accessibilityIdentifier("levels-channel-\(channel.index)")
                    }
                }.fixedSize()
                    .accessibilityIdentifier("levels-channel")
                Spacer()
                Button("重置") { edit?.sampleMode = nil; update { $0 = LevelsSettings() } }
                    .accessibilityIdentifier("levels-reset")
            }
            VStack(spacing: 0) {
                histogram.frame(height: 150).background(.black.opacity(0.25))
                    .overlay(alignment: .topLeading) {
                        if edit?.histogramReady != true { Text("正在读取直方图…").font(.caption).padding(8) }
                    }
                handles(output: false).frame(height: 20)
            }
            HStack {
                field("输入黑场", id: "input-black", value(\.black), decimals: 0)
                Spacer()
                field("伽马", id: "gamma", value(\.gamma), decimals: 2)
                Spacer()
                field("输入白场", id: "input-white", value(\.white), decimals: 0)
            }
            VStack(spacing: 0) {
                LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing).frame(height: 14)
                handles(output: true).frame(height: 20)
            }
            HStack {
                field("输出黑场", id: "output-black", value(\.outputBlack), decimals: 0)
                Spacer()
                field("输出白场", id: "output-white", value(\.outputWhite), decimals: 0)
            }
            HStack {
                Text("取样").font(.caption).foregroundStyle(.secondary)
                ForEach(LevelsSample.allCases, id: \.self) { mode in
                    Button {
                        edit?.sampleMode = edit?.sampleMode == mode ? nil : mode
                        session.brushRevision += 1
                    } label: {
                        Label(mode.displayName, systemImage: "eyedropper")
                    }.tint(edit?.sampleMode == mode ? .accentColor : .secondary)
                        .accessibilityIdentifier("levels-sample-" + mode.rawValue.lowercased())
                }
            }
            if let mode = edit?.sampleMode {
                Text("在原图上点击设置\(mode.displayName)。再次点击吸管可退出取样。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("自动调整").font(.caption).foregroundStyle(.secondary)
                HStack {
                    ForEach(LevelsAuto.allCases, id: \.self) { mode in
                        Button(mode.displayName) { session.autoLevels(mode) }
                            .accessibilityIdentifier("levels-auto-" + mode.controlID)
                    }
                }.disabled(edit?.histogramReady != true)
            }
            Toggle("预览效果", isOn: Binding(get: { edit?.preview ?? true }, set: {
                session.updateLevels(settings, preview: $0)
            })).configuredNativeShortcut("p", modifiers: .option)
                .accessibilityIdentifier("levels-preview")
            Text(session.adjustmentOriginal != nil ? "下方图层 · 按不透明度统计" : session.selection == nil ? "原图 · 按不透明度统计" : "选区内原图 · 按不透明度统计")
                .font(.caption).foregroundStyle(.secondary)
            Divider()
            HStack {
                Button("取消") { session.cancelLevels() }.configuredNativeShortcut(.escape)
                    .accessibilityIdentifier("levels-cancel")
                Spacer()
                if edit?.committing == true { ProgressView().controlSize(.small) }
                Button("应用") { Task { await session.commitLevels() } }
                    .configuredNativeShortcut(.return).buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("levels-apply")
            }
        }
        .padding(24).frame(width: 440).fixedSize()
        .disabled(edit?.committing == true)
    }
    private func field(_ name: String, id: String, _ binding: Binding<Double>, decimals: Int) -> some View {
        let range: ClosedRange<Double> = decimals == 2 ? 0.1...9.99 : 0...255
        return VStack(alignment: .leading, spacing: 5) {
            Text(name).font(.caption).foregroundStyle(.secondary)
                .scrubbable(sensitivity: decimals == 0 ? 1 : 0.01, value: binding, range: range)
            TextField(name, value: binding, format: .number.precision(.fractionLength(decimals)))
                .textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).frame(width: 80)
                .accessibilityIdentifier("levels-" + id)
        }
    }
    private var histogram: some View {
        Canvas { context, size in
            let bins = edit?.histogram[settings.channel.index] ?? Array(repeating: 0, count: 256)
            let peak = LevelsHistogramDisplay.scale(for: bins)
            guard peak > 0 else { return }
            var path = Path()
            for index in 0..<256 {
                let height = size.height * min(1, max(0, bins[index] / peak))
                path.addRect(CGRect(x: CGFloat(index) * size.width / 256, y: size.height - height,
                                    width: size.width / 256 + 0.1, height: height))
            }
            let color: Color = switch settings.channel { case .rgb: .gray; case .red: .red; case .green: .green; case .blue: .blue }
            context.fill(path, with: .color(color))
        }.accessibilityLabel("\(settings.channel.displayName)通道直方图")
        .accessibilityIdentifier("levels-histogram")
        .help("纵轴自动缩放，过高的峰可能超出图表。统计包含 0 到 255 的全部色阶。")
    }
    private func handles(output: Bool) -> some View {
        GeometryReader { geometry in
            let gammaPosition = current.black + (current.white - current.black) * pow(0.5, current.gamma)
            let positions = output ? [current.outputBlack, current.outputWhite] : [current.black, gammaPosition, current.white]
            ForEach(positions.indices, id: \.self) { index in
                let names = output ? ["输出黑场", "输出白场"] : ["输入黑场", "伽马", "输入白场"]
                Image(systemName: "triangle.fill").font(.system(size: 12))
                    .foregroundStyle(index == 0 ? Color.black : index == positions.count - 1 ? .white : .gray)
                    .shadow(color: .gray, radius: 0.5)
                    .frame(width: 22, height: 20).contentShape(Rectangle())
                    .position(x: positions[index] / 255 * geometry.size.width, y: 9)
                    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named(output ? "levelsOutput" : "levelsInput"))
                        .onChanged { drag in
                            let x = min(255, max(0, drag.location.x / geometry.size.width * 255))
                            update {
                                var range = $0.current
                                if output {
                                    if index == 0 { range.outputBlack = x.rounded() } else { range.outputWhite = x.rounded() }
                                } else if index == 0 { range.black = min(range.white - 1, x.rounded()) }
                                else if index == 2 { range.white = max(range.black + 1, x.rounded()) }
                                else {
                                    let fraction = min(0.999, max(0.001, (x - range.black) / (range.white - range.black)))
                                    range.gamma = log(fraction) / log(0.5)
                                }
                                $0.current = range
                            }
                        })
                    .accessibilityLabel(names[index])
                    .accessibilityIdentifier("levels-\(output ? "output" : "input")-handle-\(index)")
            }
        }.coordinateSpace(name: output ? "levelsOutput" : "levelsInput")
    }
}
