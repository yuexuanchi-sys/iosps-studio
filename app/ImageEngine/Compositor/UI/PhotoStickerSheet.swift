import AppKit
import CoreGraphics
import SwiftUI

/// Modal sheet displaying all 12 built-in transparent RGBA birthday stickers in a clean 4×3
/// checkerboard grid so transparent silhouettes read clearly in both Light and Dark mode.
struct PhotoStickerSheet: View {
    let session: EditorSession
    let onClose: () -> Void

    @State private var images: [PhotoSticker: CGImage] = [:]

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("生日贴纸库")
                        .font(.title3.weight(.semibold))
                    Text("点击任意贴纸即可添加到画布中央，并直接拖动、缩放或旋转")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("关闭贴纸库")
                .accessibilityLabel("关闭贴纸库")
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(PhotoSticker.allCases) { sticker in
                    Button {
                        if session.insertSticker(sticker) != nil {
                            onClose()
                        }
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                StickerCheckerboard()
                                if let cgImage = images[sticker] {
                                    Image(decorative: cgImage, scale: 1)
                                        .resizable()
                                        .scaledToFit()
                                        .padding(10)
                                } else {
                                    Image(systemName: "sparkles")
                                        .font(.title2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(height: 82)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
                            )

                            Text(sticker.displayName)
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(!session.canEditLayers)
                    .accessibilityLabel("添加贴纸 \(sticker.displayName)")
                    .accessibilityIdentifier("sticker-item-\(sticker.rawValue)")
                }
            }

            HStack {
                Spacer()
                Button("关闭") { onClose() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("sticker-sheet-close")
            }
        }
        .padding(22)
        .frame(width: 520)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("photo-sticker-sheet")
        .task {
            let loaded = await Task.detached(priority: .userInitiated) { () -> [PhotoSticker: CGImage] in
                var map: [PhotoSticker: CGImage] = [:]
                for sticker in PhotoSticker.allCases {
                    if let image = try? PhotoStickerCache.image(for: sticker) {
                        map[sticker] = image
                    }
                }
                return map
            }.value
            images = loaded
        }
    }
}

private struct StickerCheckerboard: View {
    var body: some View {
        Canvas { context, size in
            let tile: CGFloat = 10
            let light = Color.gray.opacity(0.14)
            let dark = Color.gray.opacity(0.26)
            let cols = Int(ceil(size.width / tile))
            let rows = Int(ceil(size.height / tile))
            for r in 0..<rows {
                for c in 0..<cols {
                    let rect = CGRect(x: CGFloat(c) * tile, y: CGFloat(r) * tile, width: tile, height: tile)
                    context.fill(Path(rect), with: .color((r + c).isMultiple(of: 2) ? light : dark))
                }
            }
        }
    }
}
