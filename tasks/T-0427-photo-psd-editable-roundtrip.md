---
id: T-0427
title: PSD 往返兼容补齐
milestone: M4
status: ready
priority: P0
modules: ImageEngine, AppMac, MediaIO
features: F-33
depends: T-0416, T-0419
verify: L0,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0427 · PSD 往返兼容补齐

> **执行批次归属：批次 B2（`T-0425`–`T-0429` PS 核心补齐批次）** —— 与 `T-0425`、`T-0426`、`T-0428`、`T-0429` 共用同一工作树连续编码，PSD 往返矩阵由 `AppMacTests` 宿主单测高速覆盖，于 `T-0429` 集中运行 **1 次 `ci_mode=batch_gate`** 统一收口。

## 目标

在 T-0419 基础上补齐核心 PSD 的双向可编辑往返（重点补上原写入器省略的调整图层等可编辑结构），不把复合图相似误判为图层结构正确；**转换差异报告与异常提示全程保持清晰易懂的简体中文**。

## 对应源码

`app/ImageEngine/Compositor/IO/PSD/PSDReader.swift`、`PSDWriter.swift`、`PSDTypes.swift`、`PSDDocumentBuilder.swift`、`UI/PSDConversionSheet.swift`、`UI/ExportAsSheet.swift`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 从 T-0419 的实测表选择合法许可、可追溯的样本，每组固定原始图层树、参考复合图、色彩模式／位深与来源信息。
2. 优先补齐 `PSDWriter` 当前省略的核心调整图层（如色阶、曲线、色相／饱和度、色彩平衡、曝光、黑白、反相等）写出与重读映射，并逐项校验普通像素层、嵌套编组、混合模式、图层／剪贴蒙版、可编辑水平文字与可安全透传的扩展块。
3. 同步更新全中文 `PSDConversionSheet` 转换报告，准确区分「完全保留可编辑」「栅格化合并为普通图层」与「暂不支持项」，导出前明确告知用户且绝不覆盖 `.comp` 原工程（UI 测试一律用 `accessibilityIdentifier`）。

## 验收标准

- [ ] AC1　代表性分层 PSD 完成「导入 → 修改文字／蒙版／调整层参数 → 导出 PSD → 重新读回／目标读器核验」，逐项验证图层名、编组层级、混合模式、蒙版、文本、调整参数与合成像素一致，记录覆盖格式与位深。
- [ ] AC2　用明确含超范围特性的样本验证导出／导入前弹出简体中文转换报告，支持取消并完整保留原工程；未知块、超大尺寸或损坏文件有清晰中文错误提示，不自动改动源文件。
- [ ] AC3　验收证据包含样本许可、输入输出 SHA-256、图层结构对照明细与浅深色中文报告截图；缺少外部商用软件实机回读的特性如实标记边界。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)归入**批次 B2（`T-0425`–`T-0429`）**连续实施：完成本卡代码与宿主单测后**直接继续编码 `T-0428`、`T-0429`**，由 `T-0429` 末尾单次 `ci_mode=batch_gate` 集中验证收口。
