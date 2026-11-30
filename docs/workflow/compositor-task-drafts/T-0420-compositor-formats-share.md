---
id: T-0420
title: 上游格式、全尺寸导出与分享
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac, MediaIO
features: F-13, F-31
depends: T-0411, T-0408
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0420 · 上游格式、全尺寸导出与分享

## 目标

恢复固定上游的其它文件输入输出，并保留 IOSPS 快速导出、Finder 定位与系统分享。

## 对应源码

`app/ImageEngine/Compositor/IO/ImageImporter.swift`、`IO/ImageExporter.swift`、`IO/GIFDecoder.swift`、`UI/ExportAsSheet.swift`、`app/ImageEngine/Adapter/PhotoProjectAdapter.swift` 中的 `PhotoExportOptions`、`PhotoExportReceipt` 及其调用点。

## 实施顺序

1. 按矩阵把上游静态图片、SVG、PDF、多页和 GIF 入口交回原生导入。复用时间 / 页面处理和图层生成，沿用原件只读权限。
2. 接回上游完整「导出为」、每层 PNG、复制合并及支持的打印／GIF 参数。用 T-0408 既有 JPEG/PNG 快捷导出和回执向 Finder 与系统分享传出实际成品。
3. 准备方向、透明、多页带编号 PDF、多帧带间隔 GIF、高位深、ICC 和失败／取消用例，分别验证上游支持的组合与 IOSPS 回执。

## 验收标准

- [ ] AC1　支持的格式从真实入口导入，方向标记正确；多页 PDF 的层序和 GIF 的帧、时间轴、重排或时长修改可验证。异常组合沿用明确提示。
- [ ] AC2　导出全像素 JPEG／PNG、图层 PNG、上游支持的 PDF/GIF 后，回读尺寸、透明度、DPI、帧间隔和色彩配置；复制合并结果匹配复合画面。
- [ ] AC3　Finder 与系统分享使用本次成功写出的文件。取消、覆盖冲突或失败保持编辑和原文件，导出不会单独登记回忆。保留现有短片和素材库回归。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
