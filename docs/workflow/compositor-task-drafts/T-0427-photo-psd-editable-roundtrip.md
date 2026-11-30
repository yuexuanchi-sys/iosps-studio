---
id: T-0427
title: PSD 往返兼容补齐
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac, MediaIO
features: F-33
depends: T-0416, T-0419
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0427 · PSD 往返兼容补齐

## 目标

在上游现有 PSD 支持上验证和补齐核心可编辑往返，不把复合图正确误判为结构正确。

## 对应源码

`app/ImageEngine/Compositor/IO/PSD/PSDReader.swift`、`PSDWriter.swift`、`PSDTypes.swift`、`PSDDocumentBuilder.swift`、`UI/PSDConversionSheet.swift`、`UI/ExportAsSheet.swift`。

## 实施顺序

1. 从 T-0419 的实测表选择可合法使用、可追溯到 Photoshop 生成的样本。每组保存本来图层信息、参考复合图、格式模式和软件版本。
2. 优先补当前省略的调整图层，验证原生曲线和色阶等实际样本。再查普通层、组、蒙版、混合、可编辑文字、变换及可安全保留的扩展块。
3. 将每项判定记入转换报告，容许继续时明确列出栅格化和丢失，保留 `.comp` 原本。按样本的真实性区分应用自读、第三方读取和 Photoshop 目标回读。

## 验收标准

- [ ] AC1　有代表性的 PSD 导入→编辑→导出→目标应用回读。逐项验证结构名称、分组、混合、蒙版、文本、调整参数和合成像素；报告中注明覆盖哪些格式和位深。
- [ ] AC2　一个明确不兼容样本验证转换提示、取消以及保留原工程。未知块、文件过大或损坏有可追踪错误，重复导出未自动修改源文件。
- [ ] AC3　验收证据包含版本、样本许可、原／产物 SHA、结构检查和目标回读证据。目标应用证据不齐的特性保持待验证状态。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
