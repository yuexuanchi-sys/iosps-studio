---
id: T-0419
title: 上游 PSD／PSB 工作流及转换提示
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac, MediaIO
features: F-31, F-33
depends: T-0411
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0419 · 上游 PSD／PSB 工作流及转换提示

## 目标

从完整编辑器入口开放 Compositor 已具备的 PSD／PSB 能力，并说清上游转换边界。

## 对应源码

`app/ImageEngine/Compositor/IO/PSD/PSDReader.swift`、`PSDWriter.swift`、`PSDDocumentBuilder.swift`、`UI/PSDConversionSheet.swift`、`UI/ExportAsSheet.swift`。

## 实施顺序

1. 接回原生 PSD／PSB 导入路由，验上游读入位深、RGB 限制、画板拆标签、像素层、文字、蒙版、组和混合。按固定源码登记资产支持表。
2. 接回上游写入和导出预检，保留扁平复合图和可编辑组分。对照写入器已知省略的调整图层，及栅格化、未支持模式和超大文件报告。
3. 用 T-0409 基线与来源合法的分层文件建立结构测试、图像对照及取消和错误用例。新增可编辑往返能力在 T-0427 承接。

## 验收标准

- [ ] AC1　正常入口打开带组、蒙版、混合与水平文字的 PSD 和带画板的样本，对照层级、可编辑性、活跃标签及合成图。报告可在接受或取消前检查。
- [ ] AC2　写出上游支持的 PSD 并重读，逐项列出保留、合成、栅格化、省略情况；检查支持的 RGB／位深和拒绝损坏或不兼容样本的文案。
- [ ] AC3　取消转换或导出失败保持 `.comp` 与旧文件。对照测试包含用户实际看到的导入导出提示和签名 Release 证据。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
