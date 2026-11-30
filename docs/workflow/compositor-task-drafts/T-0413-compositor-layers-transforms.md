---
id: T-0413
title: 图层管理、非破坏变换与裁剪
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac
features: F-07, F-31
depends: T-0412, T-0402
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0413 · 图层管理、非破坏变换与裁剪

## 目标

恢复完整图层管理和非破坏变换，并把既有裁剪快捷操作接回上游实现。

## 对应源码

`app/ImageEngine/Compositor/UI/LayersPanel.swift`、`UI/NativeLayerList.swift`、`UI/LayerAppearanceControls.swift`、`Document/Crop.swift`、`Document/CanvasRotation.swift`、`app/ImageEngine/Adapter/PhotoCropAspect.swift`。

## 实施顺序

1. 接回上游的增删、复制、重命名、嵌套、拖排序、显隐、混合、不透明度、合并与跨层复制入口。图层属性、菜单与画布沿用同一上游树。
2. 恢复对齐、分布、多层和编组变换、精确值、自由扭曲、吸附和非破坏缩放。区分画布旋转翻转与所选图层旋转翻转。
3. 用 T-0402 已有比例、EXIF 和方向用例校对裁剪。把常用及自定义比例映射到上游裁剪参数；保留上游尺寸、裁剪和历史行为。

## 验收标准

- [ ] AC1　用三个带不同透明边缘的图层建组、改混合模式和组不透明度、移动层序。重开 `.comp` 后对照层级、模式、颜色以及合并前后撤销。
- [ ] AC2　缩小再放大恢复源清晰度；多层对齐／分布、精确平移旋转及组选中可从 UI 操作。对比工程结构和全尺寸 PNG。
- [ ] AC3　复跑用户已有全部裁剪比例与方向回归，含自定义比例、90° 四次回原、左右及上下翻转、带 EXIF 输入和一步撤销。完成浅深色图层面板验视。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
