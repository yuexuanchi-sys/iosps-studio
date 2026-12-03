---
id: T-0428
title: 专业色彩与输出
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

# T-0428 · 专业色彩与输出

> **执行批次归属：批次 B2（`T-0425`–`T-0429` PS 核心补齐批次）** —— 与 `T-0425`–`T-0427`、`T-0429` 共用同一工作树连续编码，16 位精度与 ICC/软打样断言由 `AppMacTests` 覆盖，于 `T-0429` 集中运行 **1 次 `ci_mode=batch_gate`** 统一收口。

## 目标

补齐编辑器在 16 位／HDR 高位深、ICC 色彩配置、灰度、CMYK 印刷软打样及超色域警告上的专业色彩闭环；**所有色彩菜单、配置选项与软打样提示 100% 简体中文交付，并附通俗场景说明（如「日常屏幕浏览 sRGB／苹果广色域 P3／印刷打样预览 CMYK」）**。

## 对应源码

`app/ImageEngine/Compositor/Document/DeepLayers.swift`、`IO/CMYK.swift`、`IO/ImageImporter.swift`、`IO/ImageExporter.swift`、`UI/ExportAsSheet.swift`、`app/Apps/Mac/CompositorWorkspaceCommands.swift`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 核查并打通固定上游 8↔16 位图层转换、OpenEXR／HDR 导入导出及 ICC 配置文件读写限制；用许可明确的 sRGB、Display P3、灰阶和色卡样本确定基准容差与预期色彩转换。
2. 保证高位深工程保存 `.comp` 重开与导出 PNG／TIFF／EXR 完整保真；接通「显示」菜单与状态栏中的全中文色彩配置查看、CMYK 软打样预览、超色域警告开关及必要的色彩空间转换提示（测试一律用 `accessibilityIdentifier`）。
3. 核验打印物理尺寸与 PPI／DPI 在 `ImageSizeSheet` 与 PDF／TIFF 导出中的一致性；遇到目标格式不支持当前位深或色彩模式时，导出前用通俗中文提示可选转换方案并保护原工程。

## 验收标准

- [x] AC1　对 sRGB、Display P3、HDR／16 位及按矩阵支持的灰度／CMYK 样本，核对导入、调整、保存重开和导出后的嵌入 ICC 配置及色卡误差；对比高位深 PNG／TIFF／EXR 的真实通道精度。
- [x] AC2　验证 16 位平滑渐变经编辑、保存重开后不会退化为 8 位色带；在同一文档内通过中文菜单切换 CMYK 软打样与超色域警告，关闭后精确回到原色彩状态。
- [x] AC3　带物理尺寸标记的样本同时核对像素、PPI 与 PDF／TIFF 纸面尺寸一致；不支持组合给出清晰中文转换提示且保留原工程，浅深色截图确认色彩菜单与导出配置全中文无截断。

## 进度日志

- 2026-12-03：完成 `PhotoColor.swift`、`PhotoColorPanel.swift`、16 位 P3 渐变／半浮点 OpenEXR 高光保真、CMYK 软打样与超色域警告、灰度与印刷 PDF/TIFF 纸面尺寸校验及 `CompositorProfessionalColorTests`；将色彩与印刷面板提升至外层弹窗确保浅深色正常显示。精确候选 `00f2af7e02ee30590e638d7a27f89b0c8a3fe5c0` 的 [B2 批次门禁 47097654704](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47097654704) 全绿通过，`color-proof` 与 `color-export` 浅深色 960×640 截图已目视验收。证据位于 `artifacts/compositor-batch-b2/47097654704/`。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)归入**批次 B2（`T-0425`–`T-0429`）**连续实施：完成本卡代码与宿主单测后**直接继续编码 `T-0429`**，由 `T-0429` 末尾单次 `ci_mode=batch_gate` 集中验证收口。
