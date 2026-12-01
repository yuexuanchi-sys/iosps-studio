---
id: T-0413
title: 图层管理、非破坏变换与裁剪
milestone: M4
status: in-progress
priority: P0
modules: ImageEngine, AppMac
features: F-07, F-31
depends: T-0412, T-0402
verify: L0,L2,L3
owner: AI
updated: 2026-12-01
---

# T-0413 · 图层管理、非破坏变换与裁剪

## 目标

恢复完整图层管理和非破坏变换，并把既有裁剪快捷操作接回上游实现。

## 对应源码

`app/ImageEngine/Compositor/UI/LayersPanel.swift`、`UI/NativeLayerList.swift`、`UI/LayerAppearanceControls.swift`、`UI/BlendModePicker.swift`、`UI/TransformInspector.swift`、`UI/CropControls.swift`、`Document/Crop.swift`、`Document/CanvasRotation.swift`、`Document/LayerAlign.swift`、`Document/LayerFlip.swift`、`Document/LayerMerge.swift`、`Document/LayerGroups.swift`、`Document/LayerAppearance.swift`、`Document/Distort.swift`、`Document/LayerDistances.swift`、`app/Apps/Mac/CompositorWorkspaceCommands.swift`、`app/ImageEngine/Adapter/PhotoCropAspect.swift`。

## 实施顺序

1. 接回上游的增删、复制、重命名、嵌套、拖排序、显隐、混合、不透明度、合并与跨层复制入口。图层属性、菜单与画布沿用同一上游树。
2. 恢复对齐、分布、多层和编组变换、精确值、自由扭曲、吸附和非破坏缩放。区分画布旋转翻转与所选图层旋转翻转。
3. 用 T-0402 已有比例、EXIF 和方向用例校对裁剪。把常用及自定义比例映射到上游裁剪参数；保留上游尺寸、裁剪和历史行为。

## 验收标准

- [ ] AC1　用三个带不同透明边缘的图层建组、改混合模式和组不透明度、移动层序。重开 `.comp` 后对照层级、模式、颜色以及合并前后撤销。
- [ ] AC2　缩小再放大恢复源清晰度；多层对齐／分布、精确平移旋转及组选中可从 UI 操作。对比工程结构和全尺寸 PNG。
- [ ] AC3　复跑用户已有全部裁剪比例与方向回归，含自定义比例、90° 四次回原、左右及上下翻转、带 EXIF 输入和一步撤销。完成浅深色图层面板验视。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。按本卡的原编号和验收目标执行。

### 交付物与检查

| 验收项 | 实际入口与检查 |
|---|---|
| AC1 | 补齐 `CompositorWorkspaceCommands` 中「图层」菜单的新建空白层（`⇧⌘N`）、新建编组、通过拷贝的图层/复制（`⌘J`）、重命名、显隐、删除、移出编组、上移/下移一层（`⌘]`/`⌘[`）及动态合并（`⌘E`），保留双语命令搜索别名与可重绑注册。宿主测试 `CompositorLayersTransformsTests` 使用三张带不同透明边缘的图层验证建组、嵌套、全部 24 种 `LayerBlendMode` 与组不透明度传递、层序移动、重命名、显隐、`.comp` 保存重开像素/结构一致及三种合并（Merge Down / Merge Layers / Merge Group）前后像素与撤销恢复。 |
| AC2 | 补齐「图层」菜单的自由变换（`⌘T`）、水平/垂直翻转图层、对齐（6 向）与分布（4 向）子菜单，以及「显示」菜单的「图层距离」。宿主测试验证非破坏缩小至 10% 再放大回 100% 保持原始源像素字节一致、多层与编组变换、6 向对齐 / 4 向分布（画布/多层/选区目标）、自由扭曲（`DistortWarp`/`commitDistort`）提交与撤销重开、图层距离标尺读数、图层翻转与画布翻转差异以及全尺寸 PNG 导出与 `.comp` 结构比对。原生 UI 测试 `CompositorLayersTransformsUITests` 从正常入口验证图层建组/混合模式/组不透明度/精确变换输入框/对齐面板操作。 |
| AC3 | 补齐「图像」菜单的画布大小（`⌥⌘C`）、图像大小（`⌥⌘I`）、裁切透明边及水平/垂直翻转画布；修复 `Crop.swift` 中 `changeCropRatio()` 对竖屏比例超出画布高度的边界越界缺陷（复用 `PhotoCropAspect.centeredCropRect`），在 `CropControls.swift` 补齐 `3:2`、`2:1` 预设、`Reset` 按钮与 `PhotoCropAspect.normalizedCustomRatio` 自定义校验。宿主测试复跑全部 10 项比例（含 `2.39:1` 及 T-0402 全部比例）、合法/非法自定义比例、重置/取消（零撤销）、应用/撤销/重做、90° 顺逆时针与四次回原、水平/垂直双翻回原、带 EXIF Orientation 6 的真实 JPEG 导入及原件只读保护，并覆盖 `CanvasSize`/`ImageSize`/`ImageTrim`。原生 UI 测试采集浅深色 960×640 图层面板与变换/裁剪界面截图并亲自打开验视。 |

## 进度日志

- 2026-12-01　T-0412 全量及独立验收完成后，从收口提交 `c8e68957a01be852654a8bb049130b7b81d9af4f` 建立 `codex/t-0413-compositor-layers-transforms` 隔离工作树，按原编号迁入正式任务卡。代码核查确认上游 `LayersPanel`、`NativeLayerList`、`LayerAppearanceControls`、`BlendModePicker`、`TransformInspector`、`CropControls` 及文档引擎均已在树内，真实缺口集中在三处：① `CompositorWorkspaceCommands` 尚未接入 `图层`（新建空白层/复制/重命名/显隐/删除/移出组/上下移/自由变换/图层翻转/对齐/分布/合并）、`图像`（画布大小/图像大小/裁切透明边/翻转画布）与 `显示`（图层距离）菜单命令及快捷键注册；② `CropControls` 缺少 T-0402 的 `3:2` 与 `2:1` 比例预设及 `Reset` 入口；③ `Crop.swift` 的 `changeCropRatio()` 仅按宽度除以比例计算高度，在横图切换竖向比例（如 `3:4`、`9:16`）时会超出画布上下边界，需复用 `PhotoCropAspect.centeredCropRect` 保持居中在画布内。
