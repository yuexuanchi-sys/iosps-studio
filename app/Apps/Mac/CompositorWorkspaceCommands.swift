import AppKit
import SwiftUI

struct CompositorWorkspaceCommands: Commands {
    @FocusedValue(\.compositorWorkspace) private var workspace
    @Environment(\.openWindow) private var openWindow
    @AppStorage("navigator.visible") private var showsNavigator = false
    private var session: EditorSession? { workspace?.current.session }

    private var canSave: Bool {
        workspace?.canSwitch == true && session?.document != nil && session?.cropRect == nil
    }

    /// Product menu titles keep established English queries available in the upstream palette.
    private var searchAliases: [String: String] {
        var aliases = [
            "图像 › 画布大小…": "Canvas Size",
            "图像 › 图像大小…": "Image Size",
            "图像 › 裁切透明边…": "Trim",
            "图像 › 顺时针旋转 90°": "Rotate 90° Clockwise",
            "图像 › 逆时针旋转 90°": "Rotate 90° Counterclockwise",
            "图像 › 水平翻转画布": "Flip Canvas Horizontal",
            "图像 › 垂直翻转画布": "Flip Canvas Vertical",
            "图像 › 反相": "Invert Pixels",
            "图像 › 反相蒙版": "Invert Mask",
            "图像 › 拆分 RGBA 通道为图层": "Split Channels Split to Layers RGBA",
            "图层 › 新建空白图层": "New Blank Layer",
            "图层 › 新建编组": "New Folder Group",
            "图层 › 复制图层": "Duplicate Layer via Copy",
            "图层 › 通过拷贝的图层": "Layer via Copy Duplicate",
            "图层 › 重命名图层…": "Rename Layer",
            "图层 › 显示图层": "Show Layer",
            "图层 › 隐藏图层": "Hide Layer",
            "图层 › 显示所选图层": "Show Layers",
            "图层 › 隐藏所选图层": "Hide Layers",
            "图层 › 删除图层": "Delete Layer",
            "图层 › 删除蒙版": "Delete Mask",
            "图层 › 编组图层": "Group Layers",
            "图层 › 取消编组": "Ungroup Layers",
            "图层 › 移出编组": "Move Out of Folder Group",
            "图层 › 上移一层": "Move Layer Up",
            "图层 › 下移一层": "Move Layer Down",
            "图层 › 向下合并": "Merge Down",
            "图层 › 合并图层": "Merge Layers",
            "图层 › 合并编组": "Merge Group",
            "图层 › 创建剪贴蒙版": "Create Clipping Mask",
            "图层 › 释放剪贴蒙版": "Release Clipping Mask",
            "图层 › 图层蒙版 › 显示全部（白色）": "Add Layer Mask Reveal All White",
            "图层 › 图层蒙版 › 隐藏全部（黑色）": "Add Layer Mask Hide All Black",
            "图层 › 图层蒙版 › 显示选区": "Add Layer Mask Reveal Selection",
            "图层 › 图层蒙版 › 隐藏选区": "Add Layer Mask Hide Selection",
            "图层 › 图层蒙版 › 启用蒙版": "Enable Layer Mask",
            "图层 › 图层蒙版 › 停用蒙版": "Disable Layer Mask",
            "图层 › 图层蒙版 › 链接蒙版": "Link Layer Mask",
            "图层 › 图层蒙版 › 取消链接蒙版": "Unlink Layer Mask",
            "图层 › 图层蒙版 › 单独查看蒙版": "View Mask Alone",
            "图层 › 图层蒙版 › 退出单独查看蒙版": "Stop Viewing Mask Alone",
            "图层 › 图层蒙版 › 删除蒙版": "Delete Layer Mask",
            "图层 › 自由变换": "Transform Layer Selection",
            "图层 › 水平翻转图层": "Flip Layer Horizontal",
            "图层 › 垂直翻转图层": "Flip Layer Vertical",
            "图层 › 对齐 › 左边缘": "Align Left Edges",
            "图层 › 对齐 › 水平居中": "Align Horizontal Centers",
            "图层 › 对齐 › 右边缘": "Align Right Edges",
            "图层 › 对齐 › 顶边缘": "Align Top Edges",
            "图层 › 对齐 › 垂直居中": "Align Vertical Centers",
            "图层 › 对齐 › 底边缘": "Align Bottom Edges",
            "图层 › 分布 › 水平居中分布": "Distribute Horizontal Centers",
            "图层 › 分布 › 水平等距分布": "Distribute Horizontal Spacing",
            "图层 › 分布 › 垂直居中分布": "Distribute Vertical Centers",
            "图层 › 分布 › 垂直等距分布": "Distribute Vertical Spacing",
            "选择 › 取消选择": "Deselect",
            "选择 › 反选": "Inverse Selection",
            "选择 › 选择主体": "Select Subject",
            "选择 › 色彩范围…": "Color Range",
            "选择 › 载入图层像素": "Load Layer Pixels Selection",
            "选择 › 载入蒙版黑色区域": "Load Mask Black Areas Selection",
            "选择 › 修改 › 扩展…": "Modify Expand Selection",
            "选择 › 修改 › 收缩…": "Modify Contract Selection",
            "选择 › 修改 › 羽化…": "Modify Feather Selection",
            "显示 › 图层距离": "Show Distances",
            "编辑 › 全选": "Select All",
            "编辑 › 复制合并画面": "Copy Merged",
            "编辑 › 填充前景色": "Fill with Foreground",
            "编辑 › 填充背景色": "Fill with Background",
            "编辑 › 清除选区像素": "Clear Selection Pixels",
            "编辑 › 内容感知填充…": "Content-Aware Fill",
            "编辑 › 马赛克画笔": "Mosaic Brush",
            "图层 › 添加图层蒙版": "Add Layer Mask 显示全部",
            "图层 › 添加图层蒙版（隐藏全部）": "Add Layer Mask Hide All 黑色蒙版",
            "图层 › 从选区添加蒙版": "Add Layer Mask from Selection 显示选区",
            "图层 › 添加隐藏选区蒙版": "Add Layer Mask Hiding Selection 隐藏选区",
            "工具 › 矩形选框": "Rectangular Marquee",
            "工具 › 椭圆选框": "Elliptical Marquee",
            "工具 › 自由套索": "Lasso",
            "工具 › 多边形套索": "Polygonal Lasso",
            "工具 › 魔棒": "Magic Wand",
            "工具 › 对象选择": "Object Selection",
            "工具 › 裁剪": "Crop",
            "工具 › 画笔": "Brush",
            "工具 › 橡皮擦": "Eraser",
            "工具 › 污点修复画笔": "Spot Healing Brush",
            "工具 › 仿制图章": "Clone Stamp",
            "工具 › 液化": "Liquify",
            "工具 › 模糊": "Blur",
            "工具 › 涂抹": "Smudge",
            "工具 › 渐变": "Gradient",
            "工具 › 矩形": "Rectangle",
            "工具 › 椭圆": "Ellipse",
            "工具 › 直线": "Line",
            "工具 › 文字": "Type",
            "工具 › 吸管": "Eyedropper",
            "工具 › 抓手": "Hand",
            "工具 › 缩放": "Zoom",
            "工具 › 移动 / 变换": "Move Transform",
        ]
        for kind in AdjustmentKind.imageAdjustments where kind.isEditable {
            aliases["图像 › \(kind.displayName)…"] = kind.rawValue
        }
        for kind in FilterKind.workspaceFilters {
            aliases["滤镜 › \(kind.displayName)…"] = kind.rawValue
        }
        return aliases
    }

    private static let boundMenuShortcuts: Set<String> = [
        "Undo", "Redo", "New Canvas", "Open Project", "Save", "Save As", "Export PNG", "Export As", "Close Project",
        "Fit Canvas", "Search Commands", "Actual Pixels", "Zoom In", "Zoom Out", "Show Transform Controls", "Hide Compositor",
        "Cut", "Copy", "Copy Merged", "Paste", "Fill with Foreground", "Fill with Background", "Content-Aware Fill",
        "Select All", "Deselect", "Inverse Selection", "Select Subject",
        "Invert Pixels / Mask", "Canvas Size", "Image Size", "Curves", "Levels", "Hue/Saturation", "Last Filter",
        "New Blank Layer", "Duplicate / Layer via Copy", "Toggle Clipping Mask", "Group Layers", "Ungroup Layers",
        "Move Layer Up", "Move Layer Down", "Merge Layers", "Transform Layer / Selection",
        "Show Grid", "Show Guides", "Show Rulers", "Snap", "Lock Guides",
    ]

    private var canResizeDocument: Bool {
        workspace?.canSwitch == true && session?.document != nil && session?.canStartProjectOperation == true
    }

    private var canLayerViaCopy: Bool {
        guard let session, session.canEditLayers, let layer = session.activeLayer, session.selection?.isEmpty != true else {
            return false
        }
        return session.selection == nil || !layer.isGroup
    }

    private var layerVisibilityTitle: String {
        let show = session?.activeLayer?.isVisible == false
        let multiple = (session?.selectedLayerIDs.count ?? 0) > 1
        switch (show, multiple) {
        case (true, true): return "显示所选图层"
        case (true, false): return "显示图层"
        case (false, true): return "隐藏所选图层"
        case (false, false): return "隐藏图层"
        }
    }

    private var layerDeleteTitle: String {
        if session?.isMaskSelected == true,
           let layer = session?.activeLayer,
           session?.selectedMask(for: layer) != nil,
           (session?.selectedLayerIDs.count ?? 0) <= 1 {
            return "删除蒙版"
        }
        return "删除图层"
    }

    private var layerMergeTitle: String {
        switch session?.mergeTitle {
        case "Merge Group": return "合并编组"
        case "Merge Layers": return "合并图层"
        default: return "向下合并"
        }
    }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            if let workspace {
                Button("新建画布") { workspace.newCanvas() }
                    .configuredKeyboardShortcut("n")
                    .disabled(!workspace.canSwitch)
            }
            Button("新建窗口") { openWindow(id: "iosps-main") }
                .keyboardShortcut(workspace == nil ? KeyboardShortcut("n") : nil)
            Button("打开工程…") { Task { await workspace?.open() } }
                .configuredKeyboardShortcut("o")
                .disabled(workspace?.canSwitch != true)
            Menu("最近打开的工程") {
                ForEach(RecentProjects.shared.urls, id: \.self) { url in
                    Button(url.deletingPathExtension().lastPathComponent) { Task { await workspace?.open(url) } }
                }
                Divider()
                Button("清除菜单") { RecentProjects.shared.clear() }
                    .disabled(RecentProjects.shared.urls.isEmpty)
            }
            .disabled(workspace?.canSwitch != true)
        }
        CommandGroup(replacing: .saveItem) {
            Button("保存工程") { Task { [controller = workspace?.current.controller] in await controller?.save() } }
                .configuredKeyboardShortcut("s")
                .disabled(!canSave)
            Button("另存工程…") { Task { [controller = workspace?.current.controller] in await controller?.save(asNew: true) } }
                .configuredKeyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(!canSave)
            Divider()
            Button("导出 PNG…") { Task { [controller = workspace?.current.controller] in await controller?.exportPNG() } }
                .configuredKeyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(!canSave)
            Button("导出为…") { Task { [controller = workspace?.current.controller] in await controller?.exportAs() } }
                .configuredKeyboardShortcut("s", modifiers: [.command, .option, .shift])
                .disabled(!canSave)
            Button("批量处理照片…") { session?.showsBatchPhotos = true }
                .accessibilityIdentifier("compositor-batch-photo")
                .disabled(workspace?.canSwitch != true)
            Divider()
            if let workspace {
                Button("关闭工程") { Task { [tabID = workspace.selectedID] in await workspace.close(tabID) } }
                    .configuredKeyboardShortcut("w")
                    .disabled(!workspace.canClose(workspace.current) || !workspace.canSwitch)
            } else {
                Button("关闭窗口") { NSApp.keyWindow?.performClose(nil) }
                    .keyboardShortcut("w", modifiers: .command)
            }
        }
        CommandGroup(replacing: .undoRedo) {
            Button("撤销") {
                if usesNativeUndo { responderUndoManager?.undo() }
                else { session?.undo() }
            }
            .configuredKeyboardShortcut("z")
            .disabled(usesNativeUndo ? responderUndoManager?.canUndo != true : session?.canUndo != true)
            Button("重做") {
                if usesNativeUndo { responderUndoManager?.redo() }
                else { session?.redo() }
            }
            .configuredKeyboardShortcut("z", modifiers: [.command, .shift])
            .disabled(usesNativeUndo ? responderUndoManager?.canRedo != true : session?.canRedo != true)
        }
        CommandGroup(replacing: .pasteboard) {
            Button("剪切", action: cut)
                .keyboardShortcut(workspace == nil ? KeyboardShortcut("x") : ShortcutSettings.shared.menu("x", modifiers: .command).keyboardShortcut)
            Button("复制", action: copy)
                .keyboardShortcut(workspace == nil ? KeyboardShortcut("c") : ShortcutSettings.shared.menu("c", modifiers: .command).keyboardShortcut)
            Button("粘贴", action: paste)
                .keyboardShortcut(workspace == nil ? KeyboardShortcut("v") : ShortcutSettings.shared.menu("v", modifiers: .command).keyboardShortcut)
            Divider()
            Button("全选", action: selectAll)
                .keyboardShortcut(workspace == nil ? KeyboardShortcut("a") : ShortcutSettings.shared.menu("a", modifiers: .command).keyboardShortcut)
        }
        CommandGroup(after: .pasteboard) {
            Button("复制合并画面") { session?.copyMergedSelection() }
                .configuredKeyboardShortcut("c", modifiers: [.command, .shift])
                .accessibilityIdentifier("compositor-copy-merged")
                .disabled(usesNativeTextCommands || session?.canCopyMerged != true)
            Button("填充前景色", action: fillForeground)
                .keyboardShortcut(workspace == nil ? nil : ShortcutSettings.shared.menu(.delete, modifiers: .option).keyboardShortcut)
                .disabled(workspace == nil || (!usesNativeTextCommands && session?.canEditPixels != true))
            Button("填充背景色", action: fillBackground)
                .keyboardShortcut(workspace == nil ? nil : ShortcutSettings.shared.menu(.delete, modifiers: .command).keyboardShortcut)
                .disabled(workspace == nil || (!usesNativeTextCommands && session?.canEditPixels != true))
            Button("清除选区像素") { Task { await session?.clearSelectedPixels() } }
                .disabled(session?.selection == nil || session?.canEditPixels != true)
            Button("内容感知填充…") {
                guard !usesNativeTextCommands else { return }
                session?.beginFilter(.contentAwareFill)
            }
            .keyboardShortcut(workspace == nil ? nil : ShortcutSettings.shared.menu(.delete, modifiers: .shift).keyboardShortcut)
            .disabled(usesNativeTextCommands || session?.canContentAwareFill != true)
            Button("马赛克画笔") { session?.activateQuickMosaic() }
                .disabled(usesNativeTextCommands || session?.canEditLayers != true)
            Divider()
            Button("键盘快捷键…") {
                ShortcutSettings.shared.show(availableMenuShortcuts: Self.boundMenuShortcuts)
            }
                .disabled(workspace == nil)
        }
        CommandGroup(after: .toolbar) {
            Button("搜索命令…") {
                guard let session, let workspace else { return }
                CommandPaletteController.shared.toggle(session: session, over: workspace.window, aliases: searchAliases)
            }
            .configuredKeyboardShortcut("f")
            .disabled(workspace?.canSwitch != true)
            Divider()
            Group {
                Button("适合窗口") { zoom(.fit) }.configuredKeyboardShortcut("0")
                Button("实际像素") { zoom(.actual) }.configuredKeyboardShortcut("1")
                Button("放大") { zoom(.zoomIn) }.configuredKeyboardShortcut("=")
                Button("缩小") { zoom(.zoomOut) }.configuredKeyboardShortcut("-")
            }
            .disabled(session?.document == nil)
            Toggle("导航缩略图（300% 起）", isOn: $showsNavigator)
                .disabled(session?.document == nil)
            Group {
                viewToggle("像素网格（800% 起）", \.showsPixelGrid)
                if session?.tool == .move {
                    viewToggle("显示变换控件", \.showsTransformControls).configuredKeyboardShortcut("h")
                } else {
                    viewToggle("显示辅助元素", \.showsExtras).configuredKeyboardShortcut("h")
                }
                viewToggle("标尺", \.showsRulers).configuredKeyboardShortcut("r")
                viewToggle("参考线", \.showsGuides).configuredKeyboardShortcut(";")
                viewToggle("网格", \.showsGrid).configuredKeyboardShortcut("'")
                viewToggle("图层距离", \.showsDistances)
                Menu("色彩与印刷") {
                    Button("查看色彩配置…") { session?.showsPhotoColorPanel = true }
                        .accessibilityIdentifier("compositor-color-settings")
                    viewToggle("CMYK 印刷打样预览", \.proofsColors)
                        .accessibilityIdentifier("compositor-proof-colors")
                    viewToggle("CMYK 超色域警告", \.showsGamutWarning)
                        .accessibilityIdentifier("compositor-proof-gamut")
                }
                .disabled(session?.document == nil)
                Button("网格设置…") { Task { await workspace?.current.controller.gridSettings() } }
                    .disabled(session?.document == nil)
                Button(session?.canvasOnly == true ? "退出全屏画布" : "全屏画布") {
                    if !isEditingText { workspace?.toggleCanvasOnly() }
                }
                .disabled(session?.canToggleCanvasOnly != true)
            }
            Group {
                Divider()
                viewToggle("吸附", \.snapEnabled).configuredKeyboardShortcut(";", modifiers: [.command, .shift])
                Menu("吸附到") {
                    viewToggle("参考线", \.snapToGuides)
                    viewToggle("网格", \.snapToGrid)
                    viewToggle("图层", \.snapToLayers)
                    viewToggle("文档边界", \.snapToDocumentBounds)
                }
                viewToggle("锁定参考线", \.locksGuides).configuredKeyboardShortcut(";", modifiers: [.command, .option])
                Button("清除参考线") { session?.clearGuides() }
                    .disabled(session?.canClearGuides != true)
            }
        }
        CommandGroup(replacing: .appVisibility) {
            Button("隐藏 IOSPS") { NSApp.hide(nil) }
                .keyboardShortcut(workspace == nil ? KeyboardShortcut("h") : nil)
            Button("隐藏其他应用") { NSApp.hideOtherApplications(nil) }
                .configuredKeyboardShortcut("h", modifiers: [.command, .option])
            Button("显示全部应用") { NSApp.unhideAllApplications(nil) }
        }
        CommandMenu("图层") {
            layerAdjustmentCommands
            Divider()
            Group {
                Button("新建空白图层") { session?.addBlankLayer() }
                    .configuredKeyboardShortcut("n", modifiers: [.command, .shift])
                    .disabled(session?.canEditLayers != true)
                Button("新建编组") { session?.addGroup() }
                    .disabled(session?.canEditLayers != true)
                Button(session?.selection != nil ? "通过拷贝的图层" : "复制图层") { session?.layerViaCopy() }
                    .configuredKeyboardShortcut("j")
                    .disabled(!canLayerViaCopy)
                Button("重命名图层…") {
                    if let id = session?.activeLayerID { session?.renamingLayerID = id }
                }
                .disabled(session?.canEditLayers != true || session?.activeLayer == nil || session?.selectedLayerIDs.count != 1)
                Button(layerVisibilityTitle) { session?.toggleSelectedLayersVisibility() }
                    .disabled(session?.canEditLayers != true || session?.activeLayer == nil)
                Button(layerDeleteTitle) { session?.deleteLayerOrMask() }
                    .disabled(session?.canEditLayers != true || session?.activeLayer == nil)
            }
            Group {
                Divider()
                Button(session?.releasesSelectedClipping == true ? "释放剪贴蒙版" : "创建剪贴蒙版") {
                    if !isEditingText { session?.toggleSelectedClipping() }
                }
                .configuredKeyboardShortcut("g", modifiers: [.command, .option])
                .disabled(session?.canToggleSelectedClipping != true)
                Menu("图层蒙版") {
                    Group {
                        Button("显示全部（白色）") { session?.addLayerMask(revealing: true) }
                            .disabled(session?.canEditMask != true || session?.activeLayer?.mask != nil)
                        Button("隐藏全部（黑色）") { session?.addLayerMask(revealing: false) }
                            .disabled(session?.canEditMask != true || session?.activeLayer?.mask != nil)
                        Button("显示选区") { session?.addMask(revealing: true) }
                            .disabled(session?.canEditMask != true || session?.activeLayer?.mask != nil || session?.selection == nil)
                        Button("隐藏选区") { session?.addMask(revealing: false) }
                            .disabled(session?.canEditMask != true || session?.activeLayer?.mask != nil || session?.selection == nil)
                    }
                    Group {
                        Divider()
                        Button(session?.activeLayer?.mask?.isEnabled == false ? "启用蒙版" : "停用蒙版") {
                            session?.toggleLayerMask()
                        }
                        .disabled(session?.canEditMask != true || session?.activeLayer?.mask == nil)
                        Button(session?.activeLayer?.mask?.isLinked == false ? "链接蒙版" : "取消链接蒙版") {
                            if let id = session?.activeLayerID { session?.toggleMaskLink(id) }
                        }
                        .disabled(session?.canEditMask != true || session?.activeLayer?.mask == nil
                                  || session?.activeLayer?.isGroup != false || session?.activeLayer?.adjustment != nil)
                        Button(session?.viewsMaskAlone == true ? "退出单独查看蒙版" : "单独查看蒙版") {
                            if let id = session?.activeLayerID { session?.toggleMaskAlone(id) }
                        }
                        .disabled(session?.canEditMask != true || session?.activeLayer?.mask == nil)
                        Divider()
                        Button("删除蒙版") { session?.deleteLayerMask() }
                            .disabled(session?.canEditMask != true || session?.activeLayer?.mask == nil)
                    }
                }
                .disabled(session?.canEditMask != true)
            }
            Group {
                Divider()
                Button("编组图层") { session?.groupSelectedLayers() }
                    .configuredKeyboardShortcut("g")
                    .disabled(session?.canEditLayers != true)
                Button("取消编组") { session?.ungroupLayers() }
                    .configuredKeyboardShortcut("g", modifiers: [.command, .shift])
                    .disabled(session?.canUngroupLayers != true)
                Button("移出编组") { session?.moveActiveLayerOutOfGroup() }
                    .disabled(session?.canEditLayers != true || session?.activeLayer?.parentID == nil)
            }
            Group {
                Divider()
                Button("上移一层") { session?.moveActiveLayer(by: 1) }
                    .configuredKeyboardShortcut("]")
                    .disabled(session?.canMoveActiveLayer(by: 1) != true)
                Button("下移一层") { session?.moveActiveLayer(by: -1) }
                    .configuredKeyboardShortcut("[")
                    .disabled(session?.canMoveActiveLayer(by: -1) != true)
                Button(layerMergeTitle) { session?.mergeLayers() }
                    .configuredKeyboardShortcut("e")
                    .disabled(session?.canMergeLayers != true)
            }
            Group {
                Divider()
                Button("自由变换") { session?.transformCommand() }
                    .configuredKeyboardShortcut("t")
                    .disabled(session?.canTransform != true && session?.canTransformSelection != true)
                Button("水平翻转图层") { session?.flipLayers(horizontally: true) }
                    .disabled(session?.canTransform != true)
                Button("垂直翻转图层") { session?.flipLayers(horizontally: false) }
                    .disabled(session?.canTransform != true)
                Menu("对齐") {
                    Button("左边缘") { session?.alignLayers(.left) }
                    Button("水平居中") { session?.alignLayers(.horizontalCenter) }
                    Button("右边缘") { session?.alignLayers(.right) }
                    Divider()
                    Button("顶边缘") { session?.alignLayers(.top) }
                    Button("垂直居中") { session?.alignLayers(.verticalCenter) }
                    Button("底边缘") { session?.alignLayers(.bottom) }
                }
                .disabled(session?.canAlignLayers != true)
                Menu("分布") {
                    Button("水平居中分布") { session?.distributeLayers(.horizontalCenters) }
                    Button("水平等距分布") { session?.distributeLayers(.horizontalSpacing) }
                    Divider()
                    Button("垂直居中分布") { session?.distributeLayers(.verticalCenters) }
                    Button("垂直等距分布") { session?.distributeLayers(.verticalSpacing) }
                }
                .disabled(session?.canDistributeLayers != true)
            }
        }
        CommandMenu("图像") {
            imageAdjustmentCommands
            Divider()
            Group {
                Button("画布大小…") { Task { [controller = workspace?.current.controller] in await controller?.canvasSize() } }
                    .configuredKeyboardShortcut("c", modifiers: [.command, .option])
                    .disabled(!canResizeDocument)
                Button("图像大小…") { Task { [controller = workspace?.current.controller] in await controller?.imageSize() } }
                    .configuredKeyboardShortcut("i", modifiers: [.command, .option])
                    .disabled(!canResizeDocument)
                Button("裁切透明边…") { Task { [controller = workspace?.current.controller] in await controller?.trim() } }
                    .disabled(!canResizeDocument)
                Divider()
                Button("顺时针旋转 90°") { session?.rotateCanvas(clockwise: true) }
                    .disabled(session?.canEditLayers != true)
                Button("逆时针旋转 90°") { session?.rotateCanvas(clockwise: false) }
                    .disabled(session?.canEditLayers != true)
                Button("水平翻转画布") { session?.flipCanvas(horizontally: true) }
                    .disabled(session?.canEditLayers != true)
                Button("垂直翻转画布") { session?.flipCanvas(horizontally: false) }
                    .disabled(session?.canEditLayers != true)
            }
            Group {
                Divider()
                Button(session?.isMaskSelected == true ? "反相蒙版" : "反相") {
                    if !isEditingText { Task { await session?.invertPixels() } }
                }
                .configuredKeyboardShortcut("i")
                .accessibilityIdentifier("compositor-image-invert")
                .disabled(session?.canInvert != true)
                Button("拆分 RGBA 通道为图层") { session?.splitChannels() }
                    .disabled(session?.canSplitChannels != true)
            }
        }
        CommandMenu("滤镜") {
            Button(session?.lastFilter.map { "上次滤镜 · " + $0.displayName } ?? "上次滤镜") {
                Task { await session?.repeatLastFilter() }
            }
            .configuredKeyboardShortcut("f", modifiers: [.command, .control])
            .accessibilityIdentifier("compositor-filter-repeat")
            .disabled(session?.canRepeatLastFilter != true)
            Divider()
            ForEach(FilterKind.workspaceFilters, id: \.self) { kind in
                Button(kind.displayName + "…") { session?.beginFilter(kind) }
                    .accessibilityIdentifier("compositor-filter-" + kind.controlID)
                    .disabled(kind == .vignette ? session?.canVignette != true : session?.canAdjustColors != true)
            }
        }
        CommandMenu("选择") {
            Group {
                Button("取消选择") {
                    if !isEditingText { session?.deselect() }
                }
                .configuredKeyboardShortcut("d")
                .disabled(session?.canEditSelection != true || session?.selection == nil)
                Button("反选") {
                    if !isEditingText { session?.invertSelection() }
                }
                .configuredKeyboardShortcut("i", modifiers: [.command, .shift])
                .disabled(session?.canEditSelection != true || session?.selection == nil)
                Divider()
                Button("选择主体") {
                    if !isEditingText { Task { await session?.selectSubject() } }
                }
                .configuredKeyboardShortcut("a", modifiers: [.command, .option])
                .disabled(session?.canSelectSubject != true)
                Button("色彩范围…") { session?.beginColorRange() }
                    .disabled(session?.canSelectColorRange != true)
            }
            Group {
                Divider()
                Button("载入图层像素") {
                    if let id = session?.activeLayerID { session?.loadLayerSelection(layerID: id) }
                }
                .disabled(session?.canEditSelection != true || session?.activeLayer?.isGroup != false
                          || session?.activeLayer?.asset == nil)
                Button("载入蒙版黑色区域") {
                    if let id = session?.activeLayerID { session?.loadMaskSelection(layerID: id) }
                }
                .disabled(session?.canEditSelection != true || session?.activeLayer?.mask == nil)
                Divider()
                Menu("修改") {
                    Button("扩展…") { session?.promptSelectionAmount(.expand) }
                    Button("收缩…") { session?.promptSelectionAmount(.contract) }
                    Button("羽化…") { session?.promptSelectionAmount(.feather) }
                }
                .disabled(session?.canModifySelection != true)
            }
        }
        CommandGroup(replacing: .help) {
            Button("修图快速上手指南…") {
                session?.showsQuickGuide = true
            }
            .disabled(workspace == nil)
            Menu("体验内置示例工程") {
                ForEach(BuiltInPracticeSample.allCases) { sample in
                    Button(sample.title) {
                        workspace?.openPracticeSample(sample)
                    }
                }
            }
            .disabled(workspace?.canSwitch != true)
        }
    }

    @ViewBuilder private var imageAdjustmentCommands: some View {
        ForEach(AdjustmentKind.imageAdjustments.filter(\.isEditable), id: \.self) { kind in
            Button(kind.displayName + "…") {
                guard let session else { return }
                switch kind {
                case .basicAdjustments: session.beginBasicAdjustmentLayer()
                case .lutFilter: session.beginLUTFilterLayer()
                case .levels: session.beginLevels()
                case .hsv: session.beginHueSaturation()
                default:
                    if let filter = kind.filterKind { session.beginFilter(filter) }
                }
            }
            .keyboardShortcut(imageAdjustmentShortcut(kind))
            .accessibilityIdentifier("compositor-image-" + kind.controlID)
            .disabled(kind == .basicAdjustments ? session?.canBeginBasicAdjustmentLayer != true
                      : kind == .lutFilter ? session?.canBeginLUTFilterLayer != true
                      : session?.canAdjustColors != true)
        }
    }

    private func imageAdjustmentShortcut(_ kind: AdjustmentKind) -> KeyboardShortcut? {
        let key: KeyEquivalent? = switch kind {
        case .curves: "m"
        case .levels: "l"
        case .hsv: "u"
        default: nil
        }
        guard let key else { return nil }
        return ShortcutSettings.shared.menu(key, modifiers: .command).keyboardShortcut
    }

    @ViewBuilder private var layerAdjustmentCommands: some View {
        Menu("新建调整层") {
            ForEach(AdjustmentKind.imageAdjustments, id: \.self) { kind in
                Button(kind.displayName + (kind.isEditable ? "…" : "")) { session?.addAdjustment(kind) }
                    .accessibilityIdentifier("compositor-new-adjustment-" + kind.controlID)
                    .disabled((kind == .basicAdjustments && session?.canBeginBasicAdjustmentLayer != true)
                              || (kind == .lutFilter && session?.canBeginLUTFilterLayer != true))
            }
        }
        .accessibilityIdentifier("compositor-new-adjustment")
        .disabled(session?.canEditLayers != true)
        Menu("新建滤镜层") {
            ForEach(AdjustmentKind.filters, id: \.self) { kind in
                Button(kind.displayName + "…") { session?.addAdjustment(kind) }
                    .accessibilityIdentifier("compositor-new-filter-layer-" + kind.controlID)
            }
        }
        .accessibilityIdentifier("compositor-new-filter-layer")
        .disabled(session?.canEditLayers != true)
        Button("编辑调整…") {
            if let session { session.adjustmentEditingID = session.activeLayerID }
        }
        .accessibilityIdentifier("compositor-edit-adjustment")
        .disabled(session?.canEditLayers != true || session?.activeLayer?.adjustment?.kind.isEditable != true)
        Menu("图层样式") {
            ForEach(LayerEffectKind.allCases, id: \.self) { kind in
                Button(kind.displayName + "…") { session?.addEffect(kind) }
                    .accessibilityIdentifier("compositor-layer-effect-" + kind.controlID)
            }
        }
        .accessibilityIdentifier("compositor-layer-effects")
        .disabled(session?.canEditEffects != true)
    }

    private func viewToggle(_ title: LocalizedStringKey, _ value: ReferenceWritableKeyPath<EditorSession, Bool>) -> some View {
        Toggle(title, isOn: Binding(get: { session?[keyPath: value] ?? false }, set: { session?[keyPath: value] = $0 }))
            .disabled(session?.document == nil)
    }

    private func zoom(_ action: EditorSession.PreviewZoomCommand) {
        guard let session else { return }
        if let preview = session.previewZoom {
            preview(action)
            return
        }
        guard !isEditingText else { return }
        switch action {
        case .fit: session.fit()
        case .actual: session.zoom(to: 1)
        case .zoomIn: session.zoomKeyboard(by: 1)
        case .zoomOut: session.zoomKeyboard(by: -1)
        }
    }

    private var isEditingText: Bool {
        NSApp.keyWindow is NSSavePanel || NSApp.keyWindow?.firstResponder is NSText
    }

    private var isOtherWindowKey: Bool {
        guard let keyWindow = NSApp.keyWindow else { return false }
        return workspace?.window != nil && keyWindow !== workspace?.window
    }

    private var usesNativeTextCommands: Bool {
        workspace == nil || isEditingText || isOtherWindowKey
    }

    private func cut() {
        guard let session, !usesNativeTextCommands else {
            NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: nil)
            return
        }
        if session.selection != nil, session.canCopyPixels { Task { await session.cutSelection() } }
        else { NSSound.beep() }
    }

    private func copy() {
        guard let session, !usesNativeTextCommands else {
            NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil)
            return
        }
        if session.canCopyPixels || session.canCopyLayer { session.copySelection() }
        else { NSSound.beep() }
    }

    private func paste() {
        if usesNativeTextCommands {
            NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil)
        } else if let session, session.canPasteImageAsNewCanvas {
            Task { await session.pasteImageAsNewCanvas() }
        } else if workspace?.pasteCopiedLayer() != true {
            if session?.canPaste == true { session?.paste() }
            else { NSSound.beep() }
        }
    }

    private func selectAll() {
        guard let session, !usesNativeTextCommands, session.document != nil else {
            NSApp.sendAction(#selector(NSResponder.selectAll(_:)), to: nil, from: nil)
            return
        }
        session.selectAll()
    }

    private func fillForeground() {
        guard let session, !usesNativeTextCommands else {
            NSApp.sendAction(#selector(NSResponder.deleteWordBackward(_:)), to: nil, from: nil)
            return
        }
        Task { await session.fillSelection(with: .foreground) }
    }

    private func fillBackground() {
        guard let session, !usesNativeTextCommands else {
            NSApp.sendAction(#selector(NSResponder.deleteToBeginningOfLine(_:)), to: nil, from: nil)
            return
        }
        Task { await session.fillSelection(with: .background) }
    }

    private var usesNativeUndo: Bool { usesNativeTextCommands }

    private var responderUndoManager: UndoManager? {
        let window = NSApp.keyWindow
        if let textView = window?.firstResponder as? NSTextView { return textView.undoManager }
        return workspace == nil || isOtherWindowKey ? window?.undoManager : nil
    }
}

private struct CompositorWorkspaceKey: FocusedValueKey {
    typealias Value = ProjectWorkspace
}

extension FocusedValues {
    var compositorWorkspace: ProjectWorkspace? {
        get { self[CompositorWorkspaceKey.self] }
        set { self[CompositorWorkspaceKey.self] = newValue }
    }
}
