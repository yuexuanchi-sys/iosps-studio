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
updated: 2026-12-01
---

# T-0420 · 上游格式、全尺寸导出与分享

## 目标

恢复固定上游的其它文件输入输出，保留 IOSPS 快速导出、Finder 定位与系统分享；**将 `ExportAsSheet`（含 Channel Pack 模式）、GIF 帧时间轴栏及图层导出菜单 100% 简体中文化，并提供面向日常用户的中文一键导出场景预设**。

## 对应源码

`app/ImageEngine/Compositor/IO/ImageImporter.swift`、`IO/ImageExporter.swift`、`IO/GIFDecoder.swift`、`UI/ExportAsSheet.swift`、`UI/GIFTimeline.swift`、`UI/NativeLayerList.swift`、`app/Apps/Mac/Localizable.xcstrings`、`app/ImageEngine/Adapter/PhotoProjectAdapter.swift` 中的 `PhotoExportOptions`、`PhotoExportReceipt` 及其调用点。

## 实施顺序

1. 按矩阵把上游静态图片（JPEG／PNG／HEIC／TIFF／WebP）、SVG、PDF（多页分层）和动画 GIF 入口交回原生导入。复用时间轴／页面处理和图层生成，沿用原件只读权限；**将 `GIFTimeline` 帧播放、帧延迟、增删复制控件与导入提示全部改为简体中文**。
2. 接回上游完整「导出为」、图层右键「导出所选图层为 PNG」、复制合并及支持的打印／GIF 参数；**将 `ExportAsSheet` 全部分页（含常规格式、GIF 动画、PDF 印刷尺寸、通道打包 `红/绿/蓝/透明通道` 及按钮）彻底改为简体中文**（迁移 T-0414 涉及的弹窗英文文案，测试统一用 `accessibilityIdentifier`）。在导出面板顶部提供直观中文快捷用途预设（「高清原图保存」「适合聊天发送（轻量 JPEG）」「透明底贴纸图（PNG）」「动图表情（GIF）」），一键配好推荐参数，同时支持展开专业选项微调。复用 T-0408 回执向 Finder 与系统分享传出实际成品。
3. 准备方向、透明、多页带编号 PDF、多帧带间隔 GIF、高位深、ICC 和失败／取消用例，分别验证快捷用途预设、上游支持的专业组合与 IOSPS 回执。

## 验收标准

- [ ] AC1　支持的格式从真实入口导入，方向标记正确；多页 PDF 的层序和中文 GIF 时间轴的帧选择、重排与时长修改可验证。异常组合沿用清晰中文提示。
- [ ] AC2　通过中文快捷用途预设与完整「导出为」分别导出全像素 JPEG／PNG、图层 PNG、PDF／GIF，回读尺寸、透明度、DPI、帧间隔和色彩配置；复制合并结果匹配复合画面；浅深色截图确认 `ExportAsSheet` 与 `GIFTimeline` 全中文无裁切。
- [ ] AC3　Finder 定位与系统分享使用本次成功写出的文件。取消、覆盖冲突或失败保持编辑和原文件，导出不会单独登记回忆。保留现有短片和素材库回归。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
