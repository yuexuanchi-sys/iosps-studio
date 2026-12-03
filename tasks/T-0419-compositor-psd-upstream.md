---
id: T-0419
title: 上游 PSD／PSB 工作流及转换提示
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac, MediaIO
features: F-31, F-33
depends: T-0411
verify: L0,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0419 · 上游 PSD／PSB 工作流及转换提示

> **执行批次归属：批次 B1（`T-0416`–`T-0420` 修图底座收口批次）** —— 与 `T-0416`–`T-0418`、`T-0420` 共用同一工作树连续编码，**不在本卡结束时单独跑慢速 CI**；分层 PSD 读写矩阵全部由毫秒级 `AppMacTests` 宿主单测覆盖，中文转换提示弹窗与截图并入 `CompositorBatchB1UITests`，于 `T-0420` 完成后集中运行 **1 次 `ci_mode=batch_gate`** 统一收口。

## 目标

从完整编辑器入口开放 Compositor 已具备的 PSD／PSB 能力，说清上游转换边界；**将 PSD 导入导出界面与 `PSDConversionSheet` 转换预检报告 100% 改为通俗易懂的简体中文**，让普通用户清楚知道哪些图层仍可改、哪些效果已合并为图片。

## 对应源码

`app/ImageEngine/Compositor/IO/PSD/PSDReader.swift`、`PSDWriter.swift`、`PSDDocumentBuilder.swift`、`UI/PSDConversionSheet.swift`、`UI/ExportAsSheet.swift`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 接回原生 PSD／PSB 导入路由（含 Finder 选择与拖入），核验上游读入位深、RGB 限制、画板拆分为独立标签、像素层、文字、蒙版、组和混合。
2. 接回上游写入和导出预检，保留扁平复合图和可编辑组分；**将 `PSDConversionSheet` 标题、逐项转换说明（如调整层提示、样式栅格化提示、超出画布裁边提示）、不支持色彩模式／位深／损坏文件的报错及确认／取消按钮全部改为清晰简体中文**（测试使用 `accessibilityIdentifier`）。
3. 在 `AppMacTests` 宿主单测中构造带组、蒙版、混合、文字与画板的合法分层样本，验证读写结构、像素对照、损坏拒绝与取消保护；新增可编辑调整层往返在批次 B2 的 `T-0427` 承接。

## 验收标准

- [x] AC1　打开带组、蒙版、混合与水平文字的 PSD 和画板样本，对照层级、可编辑性、活跃标签及合成图；中文转换报告可在接受或取消前清晰查看。
- [x] AC2　写出上游支持的 PSD 并重读，逐项核验保留、合成、栅格化、省略情况与不兼容样本的简体中文提示文案；`CompositorBatchB1UITests` 浅深色截图确认转换弹窗全中文无英文残留。
- [x] AC3　取消转换或导出失败保持 `.comp` 与旧文件完好（Release 签名包统一归口 `T-0430` 校验）。

## 进度日志

- 2026-12-02：接回中文 PSD／PSB 导入、转换预检、分组／蒙版和画板标签，以及可编辑文字读入和导出栅格化说明。测试使用确定性生成的分层 PSD／PSB，待云端通过及原生图验视。
- 2026-12-02：`CompositorBatchB1Tests/testPhotoshopLayerImportReportCancelAndExportRoundTrip` 验证合成 PSD／PSB、画板切分、组、文字、蒙版、混合、导出转换说明、成功写回与不支持位深，已在候选 `247de2a` 的[批次复验 47056627382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47056627382)通过。导出文字栅格化会在转换报告说明，可编辑 PSD 写出由 T-0427 承接。

- 2026-12-03　候选 `1366cbc6f347b5b51c0fece61caa6ce0657d5024` 的[批次门禁 47061618444](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47061618444)通过。88 个宿主用例和 6 个原生 UI 用例全部通过。已独立回读导出与全部 16 张 960×640 原生浅深色截图。证据位于 `artifacts/compositor-batch-b1/47061618444/`。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)归入**批次 B1**连续实施：完成本卡代码与测试后**直接继续实现 `T-0420`**，待 `T-0420` 完成后运行单次 `ci_mode=batch_gate` 统一验证收口。
