---
id: T-0421
title: 编辑器全量中文化、内部易上手改造与轻量引导
milestone: M4
status: done
priority: P0
modules: AppMac, DesignSystem, ImageEngine
features: F-32
depends: T-0417, T-0418, T-0420, T-0425, T-0426, T-0427, T-0428, T-0429
verify: L0,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0421 · 编辑器全量中文化、内部易上手改造与轻量引导

> **执行批次归属：批次 B3（`T-0421`–`T-0424` + `T-0430` 修图全量汉化、易上手改造、礼物融合与默认切口清理批次）** —— 开工时将五张卡一并迁入 `tasks/`，共用同一工作树一气呵成完成全部遗留英文清偿、内部易上手改造、礼物功能无损融合及 `T-0430` 默认入口切换与旧代码删除，**不在子切片中途单独跑慢速 CI**，于 `T-0430` 集中运行 **1 次 `ci_mode=release_gate`** 统一收口整个 M4 修图模块。

## 目标

在开源底座恢复与 Photoshop 核心离线功能全部齐备之后，对同一个 Compositor 编辑工作区进行**全界面 100% 简体中文清偿**与**内部控件降门槛易上手改造**（核心重心是让软件本身直观顺手、不用背快捷键和猜图标也能自然用起来），并辅以不打扰日常使用的动态中文提示条与轻量入门示例。

## 对应源码

`app/Apps/Mac/IOSPSApp.swift`、`app/Apps/Mac/CompositorWorkspaceCommands.swift`、`app/Apps/Mac/Localizable.xcstrings`、`app/ImageEngine/Compositor/UI/` 下全部内部视图文件（含 `ToolRail.swift`、`CropControls.swift`、`TransformInspector.swift`、`BrushControls.swift`、`LassoControls.swift`、`GradientControls.swift`、`ShapeControls.swift`、`TypeControls.swift`、`LayersPanel.swift`、`BlendModePicker.swift`、`LayerMaskMenu.swift`、`ColorPaletteControls.swift`、`ColorPickerSheet.swift`、`ColorRangeSheet.swift`、`CanvasSizeSheet.swift`、`ImageSizeSheet.swift`、`TrimSheet.swift`、`GridSettingsSheet.swift`、`NewCanvasSheet.swift`、`CommandPaletteView.swift`、`KeyboardShortcuts.swift` 等）、`app/Sources/DesignSystem/`。

## 实施顺序

1. **全编辑器 100% 简体中文清偿与图标修正**：
   - 清盘并汉化 `T-0410`–`T-0415` 遗留的全部硬编码英文界面：左侧工具栏悬停提示、顶部全部工具参数栏、右侧图层面板（`图层 / 混合 / 不透明度`、空态提示、右键菜单、默认新建层命名 `图层 1 / 编组 1 / 矩形 1`）、画布尺寸／图像尺寸／裁切／色彩范围／拾色器／网格设置／新建画布弹窗、命令搜索与快捷键设置面板、底部实时状态栏。
   - 修复 `ToolRail.swift` 中文字工具使用系统 SF Symbol `textformat` 在中文系统下错显为「格式」二字的问题，改为清晰标准的文字工具 `T` 图标并配中文提示。
   - 将既有 UI 自动化测试中依赖英文按钮／图层名的选择器统一迁移到稳定的 `accessibilityIdentifier`，`.comp` 持久化字段保持上游兼容。
2. **内部控件易上手特化改造（重中之重：让普通人点选即用、不用背修饰键）**：
   - **同源常用快捷栏**：结合 `DesignSystem` 整理顶部常用操作区（打开、保存、撤销／重做、按住或点击对比原图、裁剪旋转、一键优化／调色、滤镜、抠图换底、人像美颜、加字／贴纸、模板／拼图、导出分享），与左侧工具栏、右侧图层等完整 PS 专业面板共享同一个 `EditorSession`、选区和历史，一键展开／收起紧凑或专业视图，窄窗横向参数（对照 T-0410 的 760×640）可完整发现与键盘访问。
   - **去暗语图标与专业术语通俗化**：为图层面板底部操作按钮（新建层／编组／蒙版／调色层／滤镜层／图层样式／删除）和对齐分布栏补齐直观中文标签或一眼看懂的中文说明；将 24 种混合模式按「常规／变暗（适合去白底）／变亮（适合去黑底）／增强对比／色彩调整」分组并附简短用途标注。
   - **免背修饰键的可视化直达按钮**：在选区工具参数栏直接提供「新建／加选／减选」可视化切换按钮（无需强记 `Shift`／`Option`）；在仿制图章参数栏提供醒目的「点击取样／重设取样点」开关与未取样点击画布直接引导取样（无需死记 `Option+点击`）；在自由变换栏直接提供「斜切扭曲」开关按钮（无需死记 `⌘+拖角`）；在蒙版编辑态提供直观的「涂黑隐藏 · 涂白恢复 · 50%半透」胶囊按钮。
   - **错层容错一键就绪**：当用户在文字层、形状层、贴纸层、编组或空画布上使用画笔、橡皮擦、马赛克、仿制或像素滤镜时，不再静默无反应，而是内联弹出温和中文快捷按钮（一键「在上方新建涂鸦层」或「切到底图照片层」）。
3. **轻量不打扰的新手引导（辅助学会使用）**：
   - 将底部状态栏升级为随当前工具阶段动态变化的中文「下一步操作提示条」（如套索未闭合、仿制待取样、裁剪待确认时实时给出人话指引）。
   - 在修图空态与「帮助」菜单提供可随时收起／重新打开的轻量快速上手提示及 2–3 个内置离线互动示例工程（如「体验一键抠图与修边」「体验去路人杂物」「体验双图蒙版融合」），零经验用户点开可跟着试手，日常修图零弹窗打扰。

## 验收标准

- [x] AC1　静态扫描与实窗巡检确认编辑器全部内部视图、参数栏、图层与混合模式、弹窗及状态提示均为自然简体中文（通用格式缩写除外），文字工具图标正常显示而非「格式」；既有宿主与 UI 测试在中文界面下全部通过。
- [x] AC2　不按任何键盘修饰键，仅用鼠标点击界面显式中文按钮即可完成：选区加选与减选、仿制图章取样与涂抹去瑕疵、自由变换斜切扭曲、蒙版涂黑隐藏与涂白恢复；在文字／编组层点画笔时可通过一键内联按钮新建涂鸦层或切层继续绘制。
- [x] AC3　从空态完成 3 步快捷修图（导入→一键调色／裁剪→保存或导出），再在同一文档展开专业面板叠加混合模式与蒙版，切换前后文档 ID、图层、选区、缩放与撤销历史完全一致；内置示例工程可离线打开操作；验视 960×640 与 760×640 浅深色截图确认全中文无截断，键盘导航与 VoiceOver 中文标签达标。

## 验证与交接

- **收口验收（2026-12-03）**：候选 `2a45d87`（分支 `codex/t-0421-compositor-chinese-quick-workspace`）的精简 [`release_gate` run 47117601267](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267) 全绿（74 SwiftPM + 98 `AppMacTests` + 8 `AppMacUITests` = 180/180，零失败零跳过）。
- **实现与证据**：完成全量中文清偿（含自定义衬线 `T` 图标 `TypeToolIcon`、6 组中文混合模式、图层底栏 2 字微标签、纯中文 `像素` 单位）、单排 `QuickStudioBar`（含精简/专业切换与对比原图）、免修饰键显式控件（选区新建/加选/减选、仿制图章点画布取样、自由变换斜切扭曲、蒙版三态胶囊）、`WrongLayerBanner` 错层容错条、`QuickStartGuideSheet` 与 3 组离线 Core Graphics 互动示例工程；浅深色 960×640 与 760×640 实窗截图已逐张目视核验归档于 `artifacts/compositor-batch-b3/47117601267/`。
