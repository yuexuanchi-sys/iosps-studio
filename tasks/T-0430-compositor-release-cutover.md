---
id: T-0430
title: 恢复版整体验收、全中文易用性终审及旧实现清理
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac, MediaIO, infra
features: F-31, F-32, F-33
depends: T-0417, T-0418, T-0421, T-0423, T-0424, T-0425, T-0426, T-0427, T-0428, T-0429
verify: L0,L1,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0430 · 恢复版整体验收、全中文易用性终审及旧实现清理

> **执行批次归属：批次 B3 收官门禁卡（`T-0421`–`T-0424` + `T-0430` M4 修图整线收官）** —— 在同一工作树完成 `T-0421`–`T-0424` 全部改造、切换默认入口并**物理删除 `PhotoEditorView.swift`、`PhotoEditingSession.swift`、`PhotoCanvasView.swift`、`PhotoPaintTool.swift` **（注：12 套废弃旧 `Photo*UITests` 已提前物理删除） 后，触发 **1 次 `ci_mode=release_gate`（约 20–25 分钟）** 一次性完成签名 Release 包、零英文残留与浅深色截图终审。

## 目标

在开源底座、Photoshop 核心离线功能、全界面简体中文化、编辑器内部易上手改造与礼物功能融合全部验收齐备后，将完整派生编辑器切换为默认「修图」入口，清理临时参数与旧修图页，并通过**全界面零英文残留审计**与**零经验易上手＋专业合成全流程终审**。

## 对应源码

`app/Apps/Mac/IOSPSApp.swift`、`app/Apps/Mac/Localizable.xcstrings`、`app/ImageEngine/Compositor/UI/`、旧 `PhotoEditorView.swift` 的已替代部分、迁移启动参数、全部宿主与原生 UI 回归测试、`.github/workflows/ci.yml`、`docs/product/compositor-capability-matrix.md`。

## 实施顺序

1. 按能力矩阵逐行回读固定上游能力、Photoshop 核心离线工作流与 IOSPS 既有礼物场景（`T-0401`–`T-0408`、`T-0302`、`T-0701`–`T-0704`）的证据链，确认所有前置依赖均已关闭且无任何功能回退。
2. **彻底切换默认入口并物理删除跑偏期自研冗余代码**：将默认启动的「修图」入口正式切到完整派生工作区，移除 `--compositor-workspace` 临时启动参数（同步更新 `.github/workflows/ci.yml` 中 `Render greeting and package Release app` 实启断言为不带实验参数的默认 `open -n "$signed_app"`）；**物理删除跑偏期手搓的 `app/Apps/Mac/PhotoEditorView.swift`、`app/ImageEngine/Adapter/PhotoEditingSession.swift`、`PhotoCanvasView.swift`、`PhotoPaintTool.swift`、旧 `PhotoExportSheet` 及所有已被替代的 `Active*Draft` 旁路包装和仅测旧 `PhotoEditingSession` 的过时宿主测试**（12 套废弃旧 `Photo*UITests` 已提前物理删除；仅保留 `.comp` 兼容解码、原创资产与纯算法单测、`CompositorProjectPersistence`／`CompositorWorkspaceRecovery` 回忆草稿桥），确认全部保留与迁移测试均基于新工作区 `accessibilityIdentifier` 稳定运行。
3. **执行全界面中文覆盖率 100% 审计与易上手终验**：静态扫描 `app/Apps/Mac/` 与 `app/ImageEngine/Compositor/UI/` 用户可见字符串（除 `PNG / JPEG / PSD / RAW / GIF / RGB / sRGB / LUT / PPI / px` 等行业通用缩写外，零未汉化英文文案），并用最终签名 Release 包在普通默认启动、断网、浅深色和受限窗口尺寸下跑通「零基础 3 步出片＋免修饰键内部工具操作＋内置示例工程＋多层专业合成与 PSD 往返」全套回归。

## 验收标准

- [x] AC1　能力矩阵逐项确认正常默认入口、旧工程兼容与 Photoshop 核心离线工作流验收证据齐全；静态源码扫描与实窗检查确认**全软件用户可见界面 100% 简体中文（零英文按钮／标题／菜单／提示残留）**。
- [x] AC2　签名 Release 包不带任何实验参数默认启动：依次走通 ① 空态中文引导与内置示例打开、② 3 步快捷修图与一键抠图修边／美颜／花字贴纸、③ 免背修饰键的选区加减／仿制取样／斜切变换／蒙版涂绘、④ 生日海报模板与拼图、⑤ 旧作品从回忆重开继续编辑及 PSD 双向交换、⑥ 全尺寸导出与系统分享；断网、取消、坏文件恢复与浅深色截图全部独立验视通过。
- [x] AC3　在单次精简 `ci_mode=release_gate`（SwiftPM + 全量 `AppMacTests` + 各模块单条核心冒烟 UI + 本批终审 `CompositorReleaseUITests`，严禁重新串行全跑历史单切片过渡 UI 套件）下零失败零跳过，归档最终候选 SHA、UTF-8 日志、截图、签名包哈希与许可证核对；收尾运行 `python tools/check_repo.py` 为 0 error，同步 `STATUS.md` 接续批次 B4（`T-0608`）。

## 验证与交接

- **M4 修图整线正式收官（2026-12-03）**：候选 `2a45d87`（分支 `codex/t-0421-compositor-chinese-quick-workspace`）的精简 [`release_gate` run 47117601267](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267)（`18m02s`）全绿通过 **74 SwiftPM + 98 `AppMacTests` + 8 `AppMacUITests` = 180/180**（零失败零跳过）。
- **默认入口切口与物理删旧**：`IOSPSApp.swift` 已默认挂载 `CompositorWorkspaceCommands()` 与 `ProjectWorkspaceView`，彻底移除 `--compositor-workspace` 参数与旧路由；物理删除 `app/Apps/Mac/PhotoEditorView.swift`、`app/ImageEngine/Adapter/PhotoEditingSession.swift`、`PhotoCanvasView.swift`、`PhotoPaintTool.swift`；全部 13 组 `Photo*Tests` 及 `PhotoMemoryUITests` 迁移至 Compositor 原生接口。
- **独立回读与目视终审**：已下载产物至 `artifacts/compositor-batch-b3/47117601267/` 并独立核验：Release `IOSPS.app.zip`（11,285,184 B，SHA-256 `3c53b634d1488766b9f6a6dec87757daef26b351945718317ff9cc46667ea4d4`）、arm64 / minos 26.0 / adhoc 签名 / 空 entitlements `{}`、`launched-command.txt` 确认无 `--compositor-workspace`、Mach-O 哈希 `f073ad3c1c291f306b7f26de931595bc98b260847343fac80012bbefe39fda14` 逐字节一致、随包 12 LUT / 12 贴纸 / 模板 / 4 配乐 / 10 Notices / `licenses.json` 齐全且零禁含物；逐张目视验视全部 20 张 960×640 / 760×640 浅深色原图与首屏快照确认 100% 简体中文无截断无低对比度。已同步更新能力矩阵、看板与交接并迁入批次 B4（`T-0608`–`T-0609`）。
