---
id: T-0414
title: 选区、蒙版与上游通道工具
milestone: M4
status: in-progress
priority: P0
modules: ImageEngine, AppMac
features: F-31
depends: T-0413
verify: L0,L2,L3
owner: AI
updated: 2026-12-01
---

# T-0414 · 选区、蒙版与上游通道工具

## 目标

恢复固定上游的选区、图层蒙版和通道打包工具，补齐工作区菜单命令、快捷键注册、工具栏当前编辑目标指示及 Channel Pack 缺省／空通道反馈，并在含毛发边缘与透明区域的有许可样本及四张灰度标记图上完成自动化宿主与原生 UI 回归验收。

## 对应源码

`app/ImageEngine/Compositor/Document/Selection.swift`、`SelectionEdits.swift`、`MagicWand.swift`、`ObjectSelection.swift`、`SubjectRemoval.swift`、`ColorRangeSelection.swift`、`MaskTracing.swift`、`FloatingSelection.swift`、`LayerMask.swift`、`LiveLayerMask.swift`、`SplitChannels.swift`、`ColorPalette.swift`、`EditorSession+Brush.swift`、`IO/ChannelPack.swift`、`UI/LassoControls.swift`、`UI/ColorRangeSheet.swift`、`UI/LayerMaskMenu.swift`、`UI/BrushControls.swift`、`UI/TransformInspector.swift`、`UI/GradientControls.swift`、`UI/ToolHeaderStyle.swift`、`UI/ExportAsSheet.swift`、`UI/ColorPaletteControls.swift`、`UI/ToolRail.swift`、`app/Apps/Mac/CompositorWorkspaceCommands.swift`。

## 实施顺序

1. 登记并逐项接通矩形／圆形选框、自由与多边形套索、魔棒和物体／主体选区，复用上游增减、收扩、羽化、反选、移动、色彩范围和加载图层像素／蒙版黑色区域操作；在 `CompositorWorkspaceCommands` 接通「选择」菜单、前景／背景填充与清除选区像素、剪贴蒙版与图层蒙版子菜单、图像反相与通道拆层，并同步 `boundMenuShortcuts` 与中英文命令搜索别名。
2. 让当前图层、组与剪贴关系能够使用原生蒙版；保留黑白灰绘制（含 50% 灰直接绘／填及透明度／软边灰阶）、填充、反相、羽化、联动和独立变换；修复组蒙版独立偏移的导出渲染一致性，并在工具栏固定位置显示当前编辑目标徽标（`EditTargetBadge`）。
3. 恢复 Channel Pack 与颜色通道拆层，修复 `ChannelPack.defaultSource` 跳过调整层及缺失源层校验；在 `ExportAsSheet` 采用紧凑 2×2 通道映射与导出前通道映射摘要／空通道及无可用源层提示，核对 RGBA、遮罩和缺省通道。保存可重复使用的 Alpha 通道与专业路径在 T-0425 补齐。

## 交付物与检查

| 验收项 | 矩阵覆盖 | 交付物 | 检查方法 |
|---|---|---|---|
| AC1 | S-01–S-09、S-11、S-13、K-04、K-06–K-08 | `CompositorWorkspaceCommands.swift`、`ColorPalette.swift`、`EditorSession.swift`、`EditorSession+Brush.swift`、`BrushControls.swift`、`ColorPaletteControls.swift`、`LassoControls.swift`、`ColorRangeSheet.swift` | `AppMacTests/CompositorSelectionsMasksTests`：使用 CC0 1.0 `PhotoBackgroundFixtures/chelsea.png`（毛发边缘）叠加透明画布边距，依次验证矩形／椭圆选框、自由与多边形套索（含撤点与取消）、魔棒（邻接／非邻接／容差）、Vision 物体与主体选区（含有主体与无主体恢复）、Color Range 抽色与取消、选区增减／反选／移动轮廓／收扩／羽化、浮动像素变换与移动／复制选中像素、加载图层像素与蒙版黑区；由羽化选区生成蒙版并用黑（0）、50% 灰（128）、白（255）编辑后解绑并独立变换蒙版，保存 `.comp` 重开核对像素、蒙版与可再编辑性 |
| AC2 | S-10–S-13、K-03–K-05 | `CompositorWorkspaceCommands.swift`、`ToolHeaderStyle.swift`（`EditTargetBadge`）、`BrushControls.swift`、`LassoControls.swift`、`TransformInspector.swift`、`GradientControls.swift`、`LayerMaskMenu.swift`、`LiveLayerMask.swift`、`ImageExporter.swift` | `AppMacTests/CompositorSelectionsMasksTests` + `AppMacUITests/CompositorSelectionsMasksUITests`：两层与嵌套组验证图层蒙版（四初值）、组蒙版及剪贴蒙版（含文字图层作为剪贴基底），验证切目标时工具栏目标徽标更新且画笔／填充／清除／反相只作用于对应目标，启停／删除／复制／联动与每步撤销重做一致；原生 UI 从 `--compositor-workspace` 正常入口完成选区、蒙版、剪贴与目标切换，采集 960×640 浅深色原生截图 |
| AC3 | S-14、E-13 | `IO/ChannelPack.swift`、`UI/ExportAsSheet.swift`、`CompositorWorkspaceCommands.swift` | `AppMacTests/CompositorChannelPackTests` + `AppMacUITests/CompositorSelectionsMasksUITests`：四张带独特标记的灰度图打包为直通 RGBA PNG（含 `alpha = 0` 下 RGB 保真），再经 `splitChannels()` 拆为四层逐通道比对像素与透明度；验证空通道默认填充、缺失源层拒绝、调整层过滤、无像素层文档提示与取消导出保持工程原样；原生 UI 打开「导出为… → Channel Pack」验证导出前通道映射摘要可见、取消保持原工程，并执行「图像 › 拆分 RGBA 通道为图层」与撤销 |

## 验收标准

- [ ] AC1　在包含毛发边缘和透明区域的有许可样本中，用选区增减和羽化生成蒙版。用黑、白、灰编辑并变换蒙版，保存重开后像素和蒙版仍可改。
- [ ] AC2　对两层及嵌套组分别验证图层、组和剪贴蒙版，切目标时画笔更新正确层或蒙版，每次命令可以撤销。跑浅深色原生截图。
- [ ] AC3　用四张不同灰度标记图打包再拆分 RGBA，逐通道对照像素与透明度。取消或无有效目标保持工程，导出前能看出通道映射。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)在隔离任务分支 `codex/t-0414-compositor-selections-masks` 运行本地仓库检查（`git diff --check`、`python tools/check_repo.py`）和对应层级（L0/L2/L3）的 macOS CI（SwiftPM + AppMac 宿主 + AppMac 原生 UI + Release 签名 ZIP 与实启），独立回读产物并亲自打开浅深色原生截图后才可标 `done`。
