---
id: T-0426
title: 智能对象式非破坏工作流
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac, MediaIO
features: F-33
depends: T-0416, T-0420
verify: L0,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0426 · 智能对象式非破坏工作流

> **执行批次归属：批次 B2（`T-0425`–`T-0429` PS 核心补齐批次）** —— 与 `T-0425`、`T-0427`–`T-0429` 共用同一工作树连续编码，不在本卡末尾单独跑慢速 CI，于 `T-0429` 集中运行 **1 次 `ci_mode=batch_gate`** 统一收口。

## 目标

建立可无损反复缩放旋转、一键替换源图片内容且滤镜栈可随时回改排序的专业智能对象式非破坏工作流；**所有图层标识、操作菜单、滤镜栈控件与丢失素材重定位提示当场 100% 简体中文交付**。

## 对应源码

`app/ImageEngine/Compositor/Document/DeepLayers.swift`、项目图层、变换、滤镜与蒙版模型、`IO/ProjectStore.swift`、上游图层面板与缺失素材提示、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 基于现有高分辨率源资产与非破坏变换表达，完善嵌入源与外部链接源图层模型，在图层右键菜单与属性栏提供直观中文「转为非破坏源图层」「替换图片内容…」（替换原图时完整保留当前缩放、旋转、扭曲变换、混合模式与图层蒙版）。
2. 将挂接在该图层上的智能滤镜参数、执行顺序、单项显隐开关及共享／独立滤镜蒙版持久化进同一 `.comp` 文档（全部界面文案使用简体中文并绑定 `accessibilityIdentifier`），确保预览与全尺寸导出一致。
3. 补齐外部链接源缺失、移动、权限失效或格式不兼容时的中文状态徽标与一键「重新定位源文件…」恢复流程，保留上次有效渲染缓存，兼容旧 `.comp` 读取。

## 验收标准

- [x] AC1　原素材反复缩小至极小再放大回原尺寸不损失源清晰度；执行中文「替换图片内容…」换入带不同标记的新源图后，既有变换矩阵、蒙版与图层位置精确保持。
- [x] AC2　在同一图层叠加至少两种智能滤镜，验证重开工程后仍可双击中文滤镜项修改参数、拖拽调整顺序、单独开关显隐及涂绘滤镜蒙版；单步撤销只作用于当前文档。
- [x] AC3　外部链接源移位不可达时显示清晰中文提示并保留原 `.comp` 可读状态，一键重新定位后画面自动更新；复制或写入失败保持旧工程完好，浅深色截图确认全中文界面无截断。

## 进度日志

- 2026-12-03：完成 `SmartSource.swift`、`SmartSourcePane.swift`、`.comp` 源与滤镜栈持久化及 `CompositorSmartSourceTests`；将智能滤镜表单迁至外层弹窗通道确保浅深色正常对比。精确候选 `00f2af7e02ee30590e638d7a27f89b0c8a3fe5c0` 的 [B2 批次门禁 47097654704](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47097654704) 全绿通过（73 SwiftPM + 100 宿主 + 2 原生 UI），`smart-filters` 浅深色 960×640 截图已目视验收。证据位于 `artifacts/compositor-batch-b2/47097654704/`。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)归入**批次 B2（`T-0425`–`T-0429`）**连续实施：完成本卡代码与宿主单测后**直接继续编码 `T-0427`–`T-0429`**，由 `T-0429` 末尾单次 `ci_mode=batch_gate` 集中验证收口。
