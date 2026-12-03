import SwiftUI

struct ImageSizeSheet: View {
    let document: CanvasDocument
    let finish: (ImageSizeOptions?) -> Void
    @State private var width: Double
    @State private var height: Double
    @State private var resolution: Double
    /// The last usable resolution. Print sizes scale from it, so passing through a zero or negative entry
    /// doesn't lose them.
    @State private var lastResolution: Double
    @State private var locked = true
    @State private var resample = true
    @State private var unit = "Pixels"
    @State private var sampling: LayerSampling = .high
    private let units = ["Pixels", "Percent", "Inches", "Centimeters"]

    init(document: CanvasDocument, finish: @escaping (ImageSizeOptions?) -> Void) {
        self.document = document
        self.finish = finish
        _width = State(initialValue: Double(document.width))
        _height = State(initialValue: Double(document.height))
        _resolution = State(initialValue: document.resolution)
        _lastResolution = State(initialValue: document.resolution)
    }

    private var valid: Bool {
        width.isFinite && height.isFinite && resolution.isFinite && (1...9600).contains(resolution)
            && (1...DocumentLimits.maxSideExtent).contains(width.rounded()) && (1...DocumentLimits.maxSideExtent).contains(height.rounded())
            && (!resample || width.rounded() * height.rounded() <= DocumentLimits.maxSurfaceExtent)
    }
    private func display(_ pixels: Double, original: Int) -> Double {
        switch unit {
        case "Percent": return pixels / Double(original) * 100
        case "Inches": return pixels / resolution
        case "Centimeters": return pixels / resolution * 2.54
        default: return pixels
        }
    }
    private func dimension(isWidth: Bool) -> Binding<Double> {
        Binding(get: { display(isWidth ? width : height, original: isWidth ? document.width : document.height) }, set: { value in
            guard value.isFinite, value > 0 else { return }
            if unit == "Inches" || unit == "Centimeters", !(resolution.isFinite && resolution > 0) { return }
            if !resample {
                resolution = (isWidth ? width : height) / value * (unit == "Centimeters" ? 2.54 : 1)
                return
            }
            let pixels: Double
            switch unit {
            case "Percent": pixels = value / 100 * Double(isWidth ? document.width : document.height)
            case "Inches": pixels = value * resolution
            case "Centimeters": pixels = value / 2.54 * resolution
            default: pixels = value
            }
            if isWidth {
                if locked { height = pixels * height / width }
                width = pixels
            } else {
                if locked { width = pixels * width / height }
                height = pixels
            }
        })
    }

    private var canScrubDimensions: Bool {
        (unit != "Inches" && unit != "Centimeters") || (resolution.isFinite && resolution > 0)
    }

    private func scrubRange(isWidth: Bool) -> ClosedRange<Double> {
        guard canScrubDimensions else { return 0...0 }
        let pixels = isWidth ? width : height
        let other = isWidth ? height : width
        let original = Double(isWidth ? document.width : document.height)
        if !resample {
            let multiplier = unit == "Centimeters" ? 2.54 : 1.0
            return pixels * multiplier / 9600...pixels * multiplier
        }
        let pixelRange = Self.scrubPixelRange(pixels: pixels, other: other, locked: locked)
        func displayed(_ count: Double) -> Double {
            switch unit {
            case "Percent": return count / original * 100
            case "Inches": return count / resolution
            case "Centimeters": return count / resolution * 2.54
            default: return count
            }
        }
        return displayed(pixelRange.lowerBound)...displayed(pixelRange.upperBound)
    }

    static func scrubPixelRange(pixels: Double, other: Double, locked: Bool) -> ClosedRange<Double> {
        let minimum = locked ? max(1, pixels / other) : 1.0
        let sideLimit = Double(DocumentLimits.maxSide)
        let surfaceLimit = Double(DocumentLimits.maxSurfacePixels)
        let dimensionLimit = locked ? min(sideLimit, sideLimit * pixels / other) : sideLimit
        let areaLimit = locked ? sqrt(surfaceLimit * pixels / other) : surfaceLimit / other
        return minimum...max(minimum, min(dimensionLimit, areaLimit))
    }

    private func scrubSensitivity(isWidth: Bool) -> Double {
        guard canScrubDimensions else { return 0 }
        if !resample { return unit == "Centimeters" ? 0.0254 : 0.01 }
        switch unit {
        case "Percent": return 100 / Double(isWidth ? document.width : document.height)
        case "Inches": return 1 / resolution
        case "Centimeters": return 2.54 / resolution
        default: return 1
        }
    }

    private func displayUnit(_ raw: String) -> String {
        switch raw {
        case "Pixels": "像素"
        case "Percent": "百分比"
        case "Inches": "英寸"
        case "Centimeters": "厘米"
        default: raw
        }
    }

    var body: some View { sheet.roundedControls() }
    @ViewBuilder private var sheet: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("图像大小").font(.title2.bold())
            Text("当前尺寸：\(document.width) × \(document.height) 像素").foregroundStyle(.secondary)
            Picker("单位", selection: $unit) {
                ForEach(units.filter { resample || ($0 != "Pixels" && $0 != "Percent") }, id: \.self) { unit in
                    Text(displayUnit(unit)).tag(unit)
                }
            }
            HStack {
                Text("宽度").frame(width: 75, alignment: .leading)
                    .scrubbable(sensitivity: scrubSensitivity(isWidth: true),
                                value: dimension(isWidth: true), range: scrubRange(isWidth: true), step: 1)
                    .disabled(!canScrubDimensions)
                TextField("宽度", value: dimension(isWidth: true), format: .number.precision(.fractionLength(0...3)))
            }
            HStack {
                Text("高度").frame(width: 75, alignment: .leading)
                    .scrubbable(sensitivity: scrubSensitivity(isWidth: false),
                                value: dimension(isWidth: false), range: scrubRange(isWidth: false), step: 1)
                    .disabled(!canScrubDimensions)
                TextField("高度", value: dimension(isWidth: false), format: .number.precision(.fractionLength(0...3)))
            }
            Toggle("锁定宽高比", isOn: $locked).disabled(!resample)
            HStack {
                Text("分辨率").scrubbable(sensitivity: 1, value: $resolution, range: 1...9600, step: 1)
                TextField("分辨率", value: $resolution, format: .number.precision(.fractionLength(0...3)))
                    .onChange(of: resolution) { _, new in
                        guard new.isFinite, new > 0 else { return }
                        if resample, unit == "Inches" || unit == "Centimeters" {
                            width *= new / lastResolution
                            height *= new / lastResolution
                        }
                        lastResolution = new
                    }
                Text("像素／英寸").foregroundStyle(.secondary)
            }
            Toggle("重新采样", isOn: $resample).onChange(of: resample) { _, enabled in
                if !enabled {
                    width = Double(document.width)
                    height = Double(document.height)
                    locked = true
                    if unit == "Pixels" || unit == "Percent" { unit = "Inches" }
                }
            }
            if resample {
                Picker("插值方式", selection: $sampling) {
                    ForEach(LayerSampling.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                Text("会缩放所有图层像素并应用当前变换；撤销可完整恢复原像素。")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                Text("仅修改印刷尺寸与分辨率，不改变图像像素。")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Text(valid ? "调整结果：\(Int(width.rounded())) × \(Int(height.rounded())) 像素" : "每边须在 1–\(DocumentLimits.maxSide.formatted()) 像素、总计不超过 \(DocumentLimits.maxSurfaceMegapixels) 百万像素，分辨率须在 1–9,600 PPI。")
                .foregroundStyle(valid ? Color.secondary : Color.orange).font(.callout)
            HStack {
                Button("取消") { finish(nil) }.configuredNativeShortcut(.escape)
                Spacer()
                Button("调整大小") {
                    guard valid else { return }
                    finish(ImageSizeOptions(width: Int(width.rounded()), height: Int(height.rounded()),
                        resolution: resolution, sampling: sampling))
                }.configuredNativeShortcut(.return).disabled(!valid)
            }
        }.textFieldStyle(.roundedBorder).padding(24).frame(width: 430)
    }
}
