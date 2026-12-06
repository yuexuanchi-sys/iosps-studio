import DesignSystem
import SwiftUI

/// Always-visible single-row Chinese quick-action bar above the tool header strip.
/// Provides one-click entry into the most common everyday photo workflows while sharing
/// the exact same underlying `EditorSession` document, layers, selection, and undo stack.
struct QuickStudioBar: View {
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.iospsInterfaceScale) private var interfaceScale
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    @Bindable var session: EditorSession
    var onOpenAssetLibrary: (() -> Void)? = nil
    var onSaveAsTemplate: (() -> Void)? = nil
    @Namespace private var workspaceModeNamespace

    private var hasDocument: Bool { session.document != nil }

    var body: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    quickButton("调色", systemImage: "slider.horizontal.3", id: "quick-bar-adjust",
                                help: "打开基础调色层（曝光、对比度、饱和度等）") {
                        session.beginBasicAdjustmentLayer()
                    }
                    .disabled(!session.canBeginBasicAdjustmentLayer)

                    quickButton("滤镜", systemImage: "camera.filters", id: "quick-bar-lut",
                                help: "12 套原创调色风格滤镜，支持实时预览与强度调节") {
                        session.beginLUTFilterLayer()
                    }
                    .disabled(!session.canBeginLUTFilterLayer)

                    quickButton("裁剪", systemImage: "crop", id: "quick-bar-crop",
                                active: session.tool == .crop,
                                help: "自由裁剪或按常用比例构图") {
                        session.selectTool(.crop)
                    }
                    .disabled(!hasDocument)

                    quickButton("旋转", systemImage: "rotate.right", id: "quick-bar-rotate",
                                help: "顺时针旋转画布 90°") {
                        session.rotateCanvas(clockwise: true)
                    }
                    .disabled(!session.canEditLayers)

                    quickButton("抠图换底", systemImage: "person.crop.rectangle", id: "quick-bar-cutout",
                                active: session.showsCutoutBackground || session.showsCutoutEdgeRefineBar,
                                help: "一键离线抠图、画笔修边并更换纯色、渐变或照片背景") {
                        session.showsCutoutBackground = true
                    }
                    .disabled(!hasDocument)

                    quickButton("美颜", systemImage: "sparkles", id: "quick-bar-beauty",
                                help: "离线人像磨皮与美白，可随时回改") {
                        Task { await session.beginPortraitBeauty() }
                    }
                    .disabled(!session.canAdjustColors)

                    Button {
                        session.selectTool(.type)
                    } label: {
                        HStack(spacing: 3) {
                            TypeToolIcon()
                                .frame(width: 11, height: 11)
                            Text("花字")
                        }
                        .font(.system(size: 11.5, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(session.tool == .type ? StudioPalette.action : Color.white.opacity(0.08),
                                    in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(session.tool == .type ? StudioPalette.accent.opacity(0.8) : StudioPalette.hairline, lineWidth: 0.75)
                                .allowsHitTesting(false)
                        }
                        .foregroundStyle(session.tool == .type ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                    .disabled(!hasDocument)
                    .help("添加中文花字祝福或自由排版文字")
                    .accessibilityIdentifier("quick-bar-text")

                    quickButton("贴纸", systemImage: "face.smiling", id: "quick-bar-stickers",
                                active: session.showsStickers,
                                help: "插入 12 枚原创生日贴纸，自由缩放旋转") {
                        session.showsStickers = true
                    }
                    .disabled(!hasDocument)

                    quickButton("模板", systemImage: "rectangle.portrait.on.rectangle.portrait", id: "quick-bar-templates",
                                active: session.showsTemplates,
                                help: "使用生日纪念模板生成可编辑贺卡工程") {
                        session.showsTemplates = true
                    }

                    quickButton("拼图", systemImage: "rectangle.grid.2x2", id: "quick-bar-collage",
                                active: session.showsCollage,
                                help: "将 2 至 9 张照片拼成可无损调整的多图工程") {
                        session.showsCollage = true
                    }

                    if let onOpenAssetLibrary {
                        quickButton("素材库", systemImage: "square.grid.2x2", id: "quick-bar-asset-library",
                                    help: "浏览内置、开源与本机导入贴纸、LUT、特效预设和模板",
                                    action: onOpenAssetLibrary)
                    }

                    if let onSaveAsTemplate {
                        quickButton("存为模板", systemImage: "square.and.arrow.down.on.square", id: "quick-bar-save-template",
                                    help: "将当前修图版式与调色保存为可复用模板（使用占位保护原图）",
                                    action: onSaveAsTemplate)
                            .disabled(!hasDocument)
                    }

                    Divider().frame(height: 16).padding(.horizontal, 2)

                    quickButton("对比原图", systemImage: "rectangle.split.2x1", id: "quick-bar-compare",
                                active: session.isComparingOriginal,
                                help: "切换查看原始底图与当前修图效果") {
                        session.toggleCompareOriginal()
                    }
                    .disabled(session.compareOriginalImage == nil)

                    compactIconButton(systemImage: "arrow.uturn.backward", label: "撤销", id: "quick-bar-undo",
                                      help: "撤销上一步操作（⌘Z）") {
                        session.undo()
                    }
                    .disabled(!session.canUndo)

                    compactIconButton(systemImage: "arrow.uturn.forward", label: "重做", id: "quick-bar-redo",
                                      help: "重做已撤销的操作（⇧⌘Z）") {
                        session.redo()
                    }
                    .disabled(!session.canRedo)
                }
                .padding(.vertical, 4)
            }

            Divider().frame(height: 16)

            // Simplified vs. Pro workspace mode toggle: hides/shows left tool rail & right layers panel
            // without touching the document, layers, selection, zoom, or undo history.
            HStack(spacing: 2) {
                modePill("精简", selected: !session.showsProPanels, id: "quick-bar-mode-simple",
                         help: "隐藏左右进阶面板，专注常用快捷修图") {
                    if let anim = ShiguangbuMotion.moduleGlide(for: motionLevel) {
                        withAnimation(anim) { session.showsProPanels = false }
                    } else {
                        session.showsProPanels = false
                    }
                }
                modePill("专业", selected: session.showsProPanels, id: "quick-bar-mode-pro",
                         help: "显示完整左侧工具栏与右侧图层面板") {
                    if let anim = ShiguangbuMotion.moduleGlide(for: motionLevel) {
                        withAnimation(anim) { session.showsProPanels = true }
                    } else {
                        session.showsProPanels = true
                    }
                }
            }
            .padding(2)
            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(StudioPalette.hairline, lineWidth: 0.75)
                    .allowsHitTesting(false)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("工作区模式")
            .accessibilityIdentifier("quick-bar-mode-toggle")

            quickButton("入门", systemImage: "questionmark.circle", id: "quick-bar-guide",
                        active: session.showsQuickGuide,
                        help: "打开修图快速上手指南与互动示例工程") {
                session.showsQuickGuide = true
            }
        }
        .padding(.horizontal, 12)
        .frame(height: max(36, (36 * min(1.3, max(0.9, interfaceScale))).rounded()))
        .background(StudioPalette.panel(for: eyeCareTone))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("常用快捷修图栏")
        .accessibilityIdentifier("quick-studio-bar")
    }

    private func quickButton(_ title: String, systemImage: String, id: String, active: Bool = false,
                             help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .medium))
                Text(title)
            }
            .font(.system(size: 11.5, weight: .medium))
            .padding(.horizontal, 6.5)
            .padding(.vertical, 4)
            .background(active ? StudioPalette.action : Color.white.opacity(0.075),
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(active ? StudioPalette.accent.opacity(0.8) : StudioPalette.hairline, lineWidth: 0.75)
                    .allowsHitTesting(false)
            }
            .foregroundStyle(active ? Color.white : Color.primary)
        }
        .buttonStyle(TactilePressButtonStyle(motionLevel: motionLevel))
        .help(help)
        .accessibilityIdentifier(id)
    }

    private func compactIconButton(systemImage: String, label: String, id: String,
                                   help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11.5, weight: .medium))
                .frame(width: 24, height: 22)
                .background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(StudioPalette.hairline, lineWidth: 0.75)
                        .allowsHitTesting(false)
                }
                .foregroundStyle(Color.primary)
        }
        .buttonStyle(TactilePressButtonStyle(motionLevel: motionLevel))
        .help(help)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private func modePill(_ title: String, selected: Bool, id: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: selected ? .semibold : .regular))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(StudioPalette.action)
                            .matchedGeometryEffect(id: "compositor-workspace-mode-pill", in: workspaceModeNamespace)
                    }
                }
                .foregroundStyle(selected ? Color.white : Color.secondary)
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
