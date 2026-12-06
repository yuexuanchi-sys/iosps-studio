import AppKit
import CoreGraphics
import DesignSystem
import SwiftUI

/// Live 12-preset original 3D `.cube` LUT filter gallery and intensity control rendered inside `FilterSheet`.
struct LUTFilterControls: View {
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @Binding var settings: PhotoLUTFilterSettings
    @Binding var previews: Bool
    let previewSource: CGImage?

    @State private var thumbnails: [PhotoFilterPreset: CGImage] = [:]
    @State private var baseThumbnail: CGImage?

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if settings.hasExternalSelection, let externalName = settings.resolvedDisplayName {
                HStack(spacing: 6) {
                    Image(systemName: "cube.transparent")
                        .foregroundStyle(Color.accentColor)
                    Text("当前使用扩展 LUT 滤镜：\(externalName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
            }

            ScrollView {
                LazyVGrid(columns: columns, spacing: 8) {
                    presetTile(title: "原图", swatch: (0.45, 0.45, 0.48), image: baseThumbnail,
                               selected: settings.preset == nil && !settings.hasExternalSelection, id: "lut-preset-original") {
                        settings.preset = nil
                        settings.externalLUTID = nil
                        settings.externalLUTName = nil
                        settings.externalLUTPath = nil
                        previews = true
                    }
                    ForEach(PhotoFilterPreset.allCases) { preset in
                        presetTile(title: preset.displayName, swatch: preset.swatchRGB, image: thumbnails[preset],
                                   selected: settings.preset == preset, id: "lut-preset-\(preset.rawValue)") {
                            settings.preset = preset
                            settings.externalLUTID = nil
                            settings.externalLUTName = nil
                            settings.externalLUTPath = nil
                            if settings.intensity <= 0 { settings.intensity = 1.0 }
                            previews = true
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .frame(height: 270)

            Divider()

            HStack(spacing: 10) {
                Text("滤镜强度")
                    .frame(width: 58, alignment: .leading)
                AppSlider(value: Binding(get: { settings.intensity * 100 },
                                         set: { settings.intensity = min(1, max(0, $0 / 100)) }),
                          in: 0...100, step: 1)
                    .disabled(settings.preset == nil && !settings.hasExternalSelection)
                    .accessibilityLabel("滤镜强度")
                    .accessibilityIdentifier("lut-intensity-slider")
                Text("\(settings.intensityPercentage)%")
                    .font(.callout.monospacedDigit())
                    .frame(width: 42, alignment: .trailing)
                    .accessibilityIdentifier("lut-intensity-value")
            }

            HStack {
                Button(previews ? "对比原图" : "返回滤镜效果") { previews.toggle() }
                    .configuredNativeShortcut("p", modifiers: .option)
                    .disabled(settings.isIdentity)
                    .accessibilityIdentifier("lut-compare")
                    .accessibilityValue(previews ? "正在显示滤镜效果" : "正在显示原图")
                Spacer()
                Button("恢复原图") {
                    settings = PhotoLUTFilterSettings()
                    previews = true
                }
                .disabled(settings.isIdentity)
                .accessibilityIdentifier("lut-reset")
            }
        }
        .task(id: previewSource.map { ObjectIdentifier($0) }) {
            await buildThumbnails()
        }
    }

    private func presetTile(title: String, swatch: (red: Double, green: Double, blue: Double),
                            image: CGImage?, selected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    if let image {
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Color(.sRGB, red: swatch.red, green: swatch.green, blue: swatch.blue)
                    }
                }
                .frame(height: 58)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(selected ? StudioPalette.accent : Color.primary.opacity(0.15),
                                      lineWidth: selected ? 2.2 : 1)
                )

                Text(title)
                    .font(.caption)
                    .fontWeight(selected ? .semibold : .regular)
                    .foregroundStyle(selected ? StudioPalette.accent : Color.primary)
                    .lineLimit(1)
            }
            .padding(4)
            .background(selected ? StudioPalette.accent.opacity(0.14) : Color.white.opacity(0.03),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .hoverTilt3D(cornerRadius: 8, maxDegrees: 2.2, liftOffset: -1.5)
        }
        .buttonStyle(TactilePressButtonStyle(motionLevel: motionLevel))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func buildThumbnails() async {
        guard let source = previewSource else { return }
        let thumb = await Task.detached(priority: .userInitiated) { () -> (CGImage?, [PhotoFilterPreset: CGImage]) in
            let base = Self.downsample(source, maxSide: 140)
            var rendered: [PhotoFilterPreset: CGImage] = [:]
            if let base {
                for preset in PhotoFilterPreset.allCases {
                    if Task.isCancelled { break }
                    let filter = PhotoLUTFilterSettings(preset: preset, intensity: 1.0)
                    if let result = try? filter.apply(to: base) {
                        rendered[preset] = result
                    }
                }
            }
            return (base, rendered)
        }.value
        guard !Task.isCancelled else { return }
        baseThumbnail = thumb.0
        thumbnails = thumb.1
    }

    private nonisolated static func downsample(_ image: CGImage, maxSide: Int) -> CGImage? {
        let width = image.width, height = image.height
        guard width > 0, height > 0 else { return nil }
        let longest = max(width, height)
        let scale = longest > maxSide ? CGFloat(maxSide) / CGFloat(longest) : 1
        let targetW = max(1, Int((CGFloat(width) * scale).rounded()))
        let targetH = max(1, Int((CGFloat(height) * scale).rounded()))
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: targetW, height: targetH, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
        return ctx.makeImage()
    }
}
