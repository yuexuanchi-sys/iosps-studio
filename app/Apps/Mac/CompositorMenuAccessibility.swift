import AppKit

/// Sets AppKit identifiers on the native menu items produced by SwiftUI Commands.
@MainActor
enum CompositorMenuAccessibility {
    private static let items: [String: String] = {
        var result: [String: String] = [
            "文件": "compositor-menu-file",
            "文件 › 导出为…": "compositor-export-as",
            "文件 › 批量处理照片…": "compositor-batch-photo",
            "显示": "compositor-menu-view",
            "显示 › 色彩与印刷": "compositor-color-menu",
            "显示 › 色彩与印刷 › 查看色彩配置…": "compositor-color-settings",
            "显示 › 色彩与印刷 › CMYK 印刷打样预览": "compositor-proof-colors",
            "显示 › 色彩与印刷 › CMYK 超色域警告": "compositor-proof-gamut",
            "编辑": "compositor-menu-edit",
            "编辑 › 复制合并画面": "compositor-copy-merged",
            "图像": "compositor-menu-image",
            "滤镜": "compositor-menu-filter",
            "图层": "compositor-menu-layer",
            "图层 › 新建调整层": "compositor-new-adjustment",
            "图层 › 新建滤镜层": "compositor-new-filter-layer",
            "图层 › 编辑调整…": "compositor-edit-adjustment",
            "图层 › 图层样式": "compositor-layer-effects",
            "图像 › 反相": "compositor-image-invert",
            "图像 › 反相蒙版": "compositor-image-invert",
        ]
        for kind in AdjustmentKind.imageAdjustments {
            let title = kind.displayName + (kind.isEditable ? "…" : "")
            if kind.isEditable { result["图像 › " + title] = "compositor-image-" + kind.controlID }
            result["图层 › 新建调整层 › " + title] = "compositor-new-adjustment-" + kind.controlID
        }
        for kind in FilterKind.workspaceFilters {
            result["滤镜 › " + kind.displayName + "…"] = "compositor-filter-" + kind.controlID
        }
        for kind in AdjustmentKind.filters {
            result["图层 › 新建滤镜层 › " + kind.displayName + "…"] = "compositor-new-filter-layer-" + kind.controlID
        }
        for kind in LayerEffectKind.allCases {
            result["图层 › 图层样式 › " + kind.displayName + "…"] = "compositor-layer-effect-" + kind.controlID
        }
        return result
    }()

    static func refresh() {
        guard let main = NSApp.mainMenu else { return }
        func visit(_ menu: NSMenu, path: String) {
            for item in menu.items where !item.isSeparatorItem {
                let key = path + item.title
                if let id = items[key] {
                    item.setCompositorAccessibilityIdentifier(id)
                } else if key.hasPrefix("滤镜 › 上次滤镜") {
                    item.setCompositorAccessibilityIdentifier("compositor-filter-repeat")
                }
                if let submenu = item.submenu, !path.isEmpty || items[key] != nil {
                    visit(submenu, path: key + " › ")
                }
            }
        }
        visit(main, path: "")
    }
}
