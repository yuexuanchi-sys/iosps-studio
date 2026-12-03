---
id: T-0420
title: 上游格式、全尺寸导出与分享
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac, MediaIO
features: F-13, F-31
depends: T-0411, T-0408
verify: L0,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0420 · 上游格式、全尺寸导出与分享

> **执行批次归属：批次 B1 收口卡（`T-0416`–`T-0420` 修图底座收口批次）** —— 在同一工作树完成 `T-0416`–`T-0420` 全部代码、宿主测试及合并 UI 套件 `CompositorBatchB1UITests` 后，**在本卡末尾集中触发 1 次 `ci_mode=batch_gate`（约 10–14 分钟）**，一次性验证并同步关闭 `T-0416`、`T-0417`、`T-0418`、`T-0419`、`T-0420` 五张卡。

## 目标

恢复固定上游的其它文件输入输出，保留 IOSPS 快速导出、Finder 定位与系统分享；**将 `ExportAsSheet`（含通道打包模式）、GIF 帧时间轴栏及图层导出菜单 100% 简体中文化，并提供面向日常用户的中文一键导出场景预设**。

## 对应源码

`app/ImageEngine/Compositor/IO/ImageImporter.swift`、`IO/ImageExporter.swift`、`IO/GIFDecoder.swift`、`UI/ExportAsSheet.swift`、`UI/GIFTimeline.swift`、`UI/NativeLayerList.swift`、`app/Apps/Mac/Localizable.xcstrings`、`app/ImageEngine/Adapter/PhotoProjectAdapter.swift` 中的 `PhotoExportOptions`、`PhotoExportReceipt` 及其调用点。

## 实施顺序

1. 按矩阵把上游静态图片（JPEG／PNG／HEIC／TIFF／WebP）、SVG、PDF（多页分层）和动画 GIF 入口交回原生导入，沿用原件只读权限；**将 `GIFTimeline` 帧播放、帧延迟、增删复制控件与导入提示全部改为简体中文**。
2. 接回上游完整「导出为」、图层右键「导出所选图层为 PNG」、复制合并及支持的打印／GIF 参数；**将 `ExportAsSheet` 全部分页（含常规格式、GIF 动画、PDF 印刷尺寸、通道打包 `红/绿/蓝/透明通道` 及按钮）彻底改为简体中文**（测试统一用 `accessibilityIdentifier`，同步更新 `CompositorSelectionsMasksUITests` 中涉及导出弹窗的旧定位符以保持兼容）。在导出面板顶部提供直观中文快捷用途预设（「高清原图保存」「适合聊天发送（轻量 JPEG）」「透明底贴纸图（PNG）」「动图表情（GIF）」），一键配好推荐参数并联动下方专业控件，导出成功后支持一键在 Finder 显示与 `NSSharingServicePicker` 系统分享。
3. 在 `AppMacTests` 宿主单测中完整覆盖方向、透明、多页 PDF、多帧带间隔 GIF、高位深、ICC、复制合并、分享回执及失败／取消保护用例；将 `T-0417`–`T-0420` 的原生界面与浅深色截图检查合并在紧凑的 `CompositorBatchB1UITests`（最多 2 个测试方法，复用 `UITestFastIO`）。

## 验收标准

- [x] AC1　支持的格式正常导入且方向正确；多页 PDF 的层序和中文 GIF 时间轴的帧选择、重排与时长修改经宿主与 UI 用例验证；异常输入沿用清晰中文提示。
- [x] AC2　通过中文快捷用途预设与完整「导出为」分别导出全像素 JPEG／PNG、图层 PNG、PDF／GIF，宿主单测回读尺寸、透明度、DPI、帧间隔和色彩配置，复制合并结果匹配复合画面；960×640 浅深色截图确认全中文 `ExportAsSheet` 与 `GIFTimeline` 无英文残留与裁切。
- [x] AC3　Finder 定位与系统分享使用本次成功写出的文件；取消、覆盖冲突或失败保持编辑和原文件完好，纯导出不单独触发回忆登记。

## 进度日志

- 2026-12-02：接入中文导出用途、通道映射、GIF 帧排序和时长、导出结果中的访达与分享。写出完整文件后以禁止覆盖的方式发布。补充多格式、冲突、取消、只读和 GIF 撤销重做用例；待本批门禁。
- 2026-12-02：`CompositorBatchB1Tests/testAnimatedGIFEditingAndAtomicExport` 与 `testStaticImportsOrientationTransparencyProfilesAndPrintPageOrder` 验证 GIF 排序、时间、撤销重做、导出冲突／取消／只读、静态多格式、ICC 和多页 PDF。两项及原生通道打包回归已在候选 `247de2a` 的[批次复验 47056627382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47056627382)通过。新候选的文件夹导入、导出回执与实窗图待整批复验。

- 2026-12-03　候选 `1366cbc6f347b5b51c0fece61caa6ce0657d5024` 的[批次门禁 47061618444](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47061618444)通过。88 个宿主用例和 6 个原生 UI 用例全部通过。已独立回读导出与全部 16 张 960×640 原生浅深色截图。证据位于 `artifacts/compositor-batch-b1/47061618444/`。

## 验证与交接（批次 B1 集中验收门禁）

完成 `T-0416`–`T-0420` 全部编码与本地 `python tools/check_repo.py`（0 error）后，推送分支并触发**单次批次联调 CI**：
`gh workflow run ci.yml --repo yuexuanchi-sys/iosps-studio --ref codex/t-0416-compositor-adjustments-effects -f ci_mode=batch_gate -f test_filter="AppMacUITests/CompositorAdjustmentsEffectsUITests,AppMacUITests/CompositorBatchB1UITests,AppMacUITests/CompositorSelectionsMasksUITests/testChannelPackMappingPreviewCancelAndSplitChannels"`
下载 `iosps-macos-preflight` 附件独立回读并亲眼目视检查本批次全部 960×640 浅深色中文截图无误后，按 `T-0416 → T-0417 → T-0418 → T-0419 → T-0420` 顺序将五张卡同步更新为 `done`，随后一次性迁入**批次 B2（`T-0425`–`T-0429`）**继续开发。
