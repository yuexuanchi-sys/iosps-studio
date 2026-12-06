import DesignSystem
import SwiftUI

/// Gentle inline guidance banner shown when the user tries to paint/retouch on a non-paintable
/// layer (such as a text, shape, sticker, folder, adjustment, or hidden layer). Replaces abrupt
/// modal error alerts with one-click recovery actions.
struct WrongLayerBanner: View {
    @Bindable var session: EditorSession
    let guidance: WrongLayerGuidance

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.yellow)
                .font(.system(size: 13))
            Text(guidance.message)
                .font(.system(size: 12))
                .foregroundStyle(.primary)
                .lineLimit(2)
            Spacer(minLength: 4)
            if guidance.canCreateDoodleLayer {
                Button("在上方新建涂鸦层") {
                    session.createDoodleLayerAboveActive()
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("wrong-layer-new-doodle")
            }
            if guidance.basePhotoLayerID != nil {
                Button(guidance.basePhotoLayerName.map { "切到底图「\($0)」" } ?? "切到底图照片层") {
                    session.switchToBasePhotoLayer()
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
                .accessibilityIdentifier("wrong-layer-switch-photo")
            }
            if guidance.canRevealHiddenLayer {
                Button("显示该图层") {
                    session.toggleSelectedLayersVisibility()
                    session.wrongLayerBannerActive = false
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("wrong-layer-reveal")
            }
            if guidance.canDeselectEmpty {
                Button("取消选择") {
                    session.deselect()
                    session.wrongLayerBannerActive = false
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("wrong-layer-deselect")
            }
            Button {
                session.wrongLayerBannerDismissed = true
                session.wrongLayerBannerActive = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("关闭提示")
            .accessibilityLabel("关闭提示")
            .accessibilityIdentifier("wrong-layer-dismiss")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color(red: 0.24, green: 0.20, blue: 0.14))
        .overlay(alignment: .bottom) {
            Rectangle().fill(StudioPalette.gold.opacity(0.35)).frame(height: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wrong-layer-banner")
    }
}
