---
id: T-0428
title: 专业色彩与输出
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac, MediaIO
features: F-33
depends: T-0416, T-0420
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0428 · 专业色彩与输出

## 目标

补齐上游和当前产品在高位深、配置文件、印刷和专业输出流程上的真实缺口。

## 对应源码

`app/ImageEngine/Compositor/Document/DeepLayers.swift`、原生色彩配置与软打样入口、`IO/ImageImporter.swift`、`IO/ImageExporter.swift`、`UI/ExportAsSheet.swift`。

## 实施顺序

1. 记录固定上游支持的色彩模式、ICC、8／16 位实际行为与限制。用无版权或来源明确的配置、灰阶和色卡确定允许的容差和预期色彩转换。
2. 优先保证高位深工程和配置文件完整往返；按差距矩阵补灰度、CMYK、软打样或必要的转换提示，区分预览配置与写出配置。
3. 验证打印尺寸和 DPI，支持的导出格式按真实写出路径检查。遇到不能保存的模式，导出前明确可选转换并保护原始工程。

## 验收标准

- [ ] AC1　对 sRGB、Display P3 与按矩阵支持的灰度／CMYK 样本，核对导入、调整、保存重开和导出配置及色卡差。对比 PNG／TIFF 等对应位深的真实输出。
- [ ] AC2　检查高位深渐变不会意外变成 8 位，影响精度的调整明确记边界。软打样在同一文档可切换，记录压缩／转换路径和可逆性。
- [ ] AC3　一组有尺寸标记的样本同时核对像素、DPI 和纸面尺寸，不支持的组合有明确提示及原工程保留证据。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
