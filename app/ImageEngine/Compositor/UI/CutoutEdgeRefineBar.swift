import SwiftUI

/// Inline edge-refinement bar shown above the canvas immediately after one-click cutout so the
/// user can paint back missed subject details ("涂白保留"), erase leftover background ("涂黑擦除"),
/// soften harsh edges ("边缘柔化"), or swap backgrounds without touching any keyboard shortcuts.
struct CutoutEdgeRefineBar: View {
    @Bindable var session: EditorSession

    private var foregroundLuma: CGFloat {
        let c = session.foregroundColor
        return 0.299 * c.red + 0.587 * c.green + 0.114 * c.blue
    }

    private var isKeeping: Bool {
        session.tool == .brush && session.isMaskSelected && foregroundLuma > 0.5
    }

    private var isErasing: Bool {
        session.tool == .brush && session.isMaskSelected && foregroundLuma <= 0.5
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "wand.and.stars")
                .foregroundStyle(Color.accentColor)
                .font(.system(size: 12))
            Text("抠图修边")
                .font(.system(size: 12, weight: .semibold))

            Button {
                selectBaseMask(white: true)
            } label: {
                Label("涂白保留", systemImage: "plus.circle.fill")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .buttonStyle(.bordered)
            .tint(isKeeping ? .accentColor : nil)
            .controlSize(.small)
            .help("在画布涂抹以找回被误抠掉的主体细节")
            .accessibilityIdentifier("cutout-refine-keep")

            Button {
                selectBaseMask(white: false)
            } label: {
                Label("涂黑擦除", systemImage: "minus.circle.fill")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .buttonStyle(.bordered)
            .tint(isErasing ? .accentColor : nil)
            .controlSize(.small)
            .help("在画布涂抹以擦除边缘残留的背景杂边")
            .accessibilityIdentifier("cutout-refine-erase")

            Button {
                session.softenCutoutMaskEdge(radius: 2.0)
            } label: {
                Label("边缘柔化", systemImage: "drop.halffull")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("轻度柔化抠图蒙版边缘，让人物更自然融入新背景")
            .accessibilityIdentifier("cutout-refine-soften")

            Button("更换背景…") {
                session.showsCutoutBackground = true
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityIdentifier("cutout-refine-bg")

            Spacer(minLength: 4)

            Button("完成修边") {
                session.showsCutoutEdgeRefineBar = false
                if let baseID = session.cutoutBaseLayer?.id {
                    session.selectLayerTarget(baseID, mask: false)
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .accessibilityIdentifier("cutout-refine-done")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Color(red: 0.15, green: 0.21, blue: 0.27))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cutout-edge-refine-bar")
    }

    private func selectBaseMask(white: Bool) {
        if let base = session.cutoutBaseLayer, base.mask != nil {
            session.selectLayerTarget(base.id, mask: true)
        }
        session.selectTool(.brush)
        session.brushMode = .paint
        session.foregroundColor = white ? .white : .black
    }
}
