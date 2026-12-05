---
id: T-0609
title: 剪辑内部易上手特化、快捷导出分享及旧手搓视图清理
milestone: M6
status: done
priority: P0
modules: VideoEngine, AppMac, DesignSystem, MediaIO
features: F-16, F-17, F-18, F-19, F-20
depends: T-0604, T-0605, T-0606
verify: L0,L1,L2,L3
owner: AI
updated: 2026-12-05
---

# T-0609 · 剪辑内部易上手特化、一键导出分享及旧手搓视图清理

> **执行批次归属：批次 B4 收官门禁卡（`T-0608` + `T-0603`–`T-0606` + `T-0609` M6 剪辑整线收官）** —— 在同一工作树完成全部剪辑功能、切换默认入口、**物理删除旧手填帧号表单 `VideoEditorView.swift`／`VideoEditingSession.swift`** 并编写精简合并套件 `NovaCutWorkspaceUITests`（2–3 个端到端用例）后，触发 **1 次 `ci_mode=release_gate`（约 20–25 分钟）** 统一验收收口六张剪辑卡。

## 目标

作为视频剪辑模块（M6）的收官卡，对已具备完整功能的 NovaCut 剪辑工作区做面向零剪辑经验用户的降门槛顺手改造，打通从「回忆／修图」一键送入剪辑与导出后 Finder 定位／系统分享，**物理删除 T-0602 跑偏手搓的旧帧号表单视图**，完成剪辑全界面 100% 简体中文终审。

## 对应源码

`app/Sources/VideoEngine/NovaCut/`、`app/Apps/Mac/IOSPSApp.swift`、待清理的旧 `VideoEditorView.swift` 与 `VideoEditingSession.swift`、`app/Apps/Mac/Localizable.xcstrings`、`.github/workflows/ci.yml`。

## 实施顺序

1. **内部易上手顺手改造（不做繁琐教程，让界面自己好懂好用）**：
   - 在时间轴上方整理一目了然的**中文常用操作栏**（「导入视频／照片」「在此处分割」「删除片段」「添加转场」「添加配乐」「添加字幕」「撤销／重做」），所有图标按钮均带清晰中文文字或直观提示，专业参数（如示波器、EDL／XML 工程交换等）收折进「更多专业工具」菜单不干扰新手。
   - 底部状态栏提供动态中文下一步提示，剪辑空状态提供拖放引导及 1 个可选离线快速体验示例；支持从「回忆」已修照片或「回忆短片」一键将素材送入剪辑时间轴继续混剪。
2. **傻瓜化中文导出预设与分享回执**：在导出弹窗顶部提供清晰中文用途预设（「1080p 高清横屏 MP4」「手机竖屏 9:16 MP4」「适合聊天发送（轻量快速）」「仅导出音频 M4A」），支持实时进度、随时取消与失败保护，导出成功后直接提供「在 Finder 中显示」与 macOS 原生「分享」按钮。
3. **清理跑偏旧代码与全中文终审**：物理删除 `T-0602` 遗留的手搓帧号输入框 `app/Apps/Mac/VideoEditorView.swift`、`VideoEditingSession.swift`、旧 `app/Tests/AppMacUITests/VideoEditorUITests.swift` 及仅测旧会话的过时单测，将剪辑宿主断言与精简 `NovaCutWorkspaceUITests` 统一建立在新工作区 `accessibilityIdentifier` 上；静态扫描源码并验视浅深色截图，确保剪辑模块零西班牙语、零未汉化英语残留。

## 验收标准

- [x] AC1　零基础路径实测：默认启动进入「剪辑」，不记任何快捷键即可在 3 步内完成「拖入两段视频＋一张已修照片 → 时间轴分割删废片、加叠化转场、加内置配乐与一句中文字幕 → 一键导出 1080p MP4 并唤起分享／Finder 定位」。
- [x] AC2　旧 `VideoEditorView.swift` 手填帧号表单与重复状态包装已物理删除；静态扫描确认剪辑模块用户可见文案（除 `MP4 / MOV / M4A / SRT / LUT / fps / 1080p` 等通用缩写外）100% 为自然简体中文。
- [x] AC3　通过单次精简 `ci_mode=release_gate`（SwiftPM + 全量 `AppMacTests` + 各模块单条核心冒烟 UI + 本批合并 `NovaCutWorkspaceUITests`），960×640 浅深色截图确认布局无截断，签名 Release 离线实启与成片音画回读通过。

## 验证与交接

依 [NovaCut 恢复计划](../docs/workflow/novacut-restoration-plan.md) 作为**批次 B4 与 M6 视频剪辑整线收官门禁**：

- 2026-12-05　**已验收关闭（M6 剪辑整线清零）**：候选 `03b6738c8f79d3430e4b9025e9b9b13397c12bd6`（分支 `codex/t-0608-novacut-full-workspace-chinese`）通过精简 [`release_gate` 47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545)（`23m18s`，**80 SwiftPM + 113 `AppMacTests` + 8 `AppMacUITests` = 201/201**，零失败零跳过）。已物理删除旧 `VideoEditorView.swift`、`VideoEditingSession.swift`、`VideoEditorUITests.swift`；静态扫描 `TODO`/`FIXME`/`fatalError` 与外文残留清零；`verify_release.py` 独立校验签名 ZIP（12,918,881 B，SHA-256 `9f4b5ac59a4b08e1d78f11869bdd8ec521abea0c4ed192f09b3aa03797b5021a`）、arm64／minos 26.0／adhoc（2,453 页）／空权限 `{}`、无参数实启 Mach-O 哈希 `3c6fa62b97807278869b7553f07be478f8ed4b28b9f0ba4c5335ceff258f8cde`、导出成片 `b4-native-export.mp4`（H.264 1920×1080 170 帧严格递增 PTS + AAC 48kHz 272,320 samples peak `0.9207`，SHA-256 `776fd37f5a76fb7d357c59275e2fa6ff11217313c8c6c8fb84e88c2787f6c7ee`），并逐张目视验视全部 13 张浅深色 960×640／760×640 原图。完整回读报告位于 `artifacts/novacut-batch-b4/47559820545/windows-readback.json`。下接批次 B5（`T-0705` + `T-0707`–`T-0709`）。
