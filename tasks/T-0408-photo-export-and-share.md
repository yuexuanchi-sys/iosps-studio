---
id: T-0408
title: 照片原图分辨率导出、保存与系统分享
milestone: M4
status: done
priority: P0
modules: ImageEngine, MediaIO, AppMac
features: F-13
depends: T-0401
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0408 · 照片原图分辨率导出、保存与系统分享

## 目标

完善 F-13 照片独立导出与交付闭环：按原图／当前裁剪画布全像素无降采样导出 JPEG（支持可调品质滑杆）与无损 PNG，取消或写入失败时完整保留原文件与当前草稿，导出成功后展示文件大小/像素回执并亮起「在 Finder 中显示」与 macOS 原生「分享…」入口，同时严格遵守 D-08（单独导出不登记回忆时间线）。

## 背景与依据

- [PRD §3/F-13](../docs/product/prd.md)、[功能清单](../docs/product/features.md)、[交互流程 §8](../docs/product/ux-flows.md)、[模块边界](../docs/architecture/modules.md)、[T-0401](T-0401-photo-editor-foundation.md)、[T-0302](T-0302-edited-photo-memories.md)。

## 范围

**做：**
- 在 `app/ImageEngine/Adapter/` 补齐 `PhotoExportOptions`（格式 JPEG/PNG + JPEG 品质 `0.1...1.0`）与 `PhotoExportReceipt`（输出文件路径、格式、像素宽高、字节大小、导出时刻），增强 `PhotoEditingSession.exportImage(format:quality:to:)` 保持全像素渲染、拒绝覆盖只读原图、只读目录失败保护原文件/原回执/原草稿、且绝不发射 `onSubstantiveProjectSaved`。
- 提供「在 Finder 中显示」（`NSWorkspace.shared.activateFileViewerSelecting`）与 macOS 原生系统分享（`NSSharingServicePicker`），严格仅在导出成功且文件存在时启用。
- 在 `PhotoEditorView` 增加中文导出配置弹窗（显示精确全像素分辨率、JPEG/PNG 切换、JPEG 品质滑杆、取消与选择保存位置）以及导出完成结果栏（文件名、像素、大小、「在 Finder 中显示」、「分享…」与关闭按钮）。
- 编写 L2 宿主单测（`PhotoExportTests`：验证高分辨率 PNG/JPEG 精确像素维度、JPEG 高低品质文件体积差异、覆盖原图拒绝、0o555 只读失败保护已有文件与原回执并允许恢复权限后重试、零回忆回调）与 L3 原生 UI 测试（`PhotoExportUITests`：走通裁剪+调色→导出弹窗配置→系统保存面板→核验导出文件真实像素与格式→结果栏 Finder/分享按钮就绪→确认回忆时间线保持空态，捕获浅色导出面板与结果栏两张原生截图）。

**不做：**
- 不增加云端上传、第三方社交 SDK 或任何联网传输。
- 不改变「仅工程有实质编辑且成功保存才登记回忆」规则（D-08）。

## 验收标准

- [x] AC1（全像素精度与格式品质）：导出 PNG 与 JPEG 均精确保持原图或当前裁剪画布完整像素分辨率（零意外缩放）；JPEG 高品质（0.95）与低品质（0.25）均生成合法可解码 JPEG 且高品质体积严格大于低品质；拒绝覆盖原始输入照片。（L2：`PhotoExportTests` 实测 `1920×1280` 无损 PNG、`1920×1080` 高/低品质 JPEG 真实 `CGImageSource` 解码像素、格式与体积差异及原图防覆盖全绿）
- [x] AC2（取消/失败安全与零回忆污染）：只读目标目录导出失败时完整保留目标路径既有文件字节、保留上一次成功导出回执、不破坏当前画布与草稿，恢复权限后重试成功；全部独立导出操作零触发 `onSubstantiveProjectSaved`。（L2：`PhotoExportTests` 0o555 只读目录失败保护与重试 + 零回忆事件断言全绿）
- [x] AC3（完整 UI 流程、结果回执与分享入口）：原生 macOS 窗口可打开导出配置页查看精确像素尺寸、调节格式与 JPEG 品质、经 `NSSavePanel` 写出真实全像素图片，成功后展示结果回执并启用「在 Finder 中显示」与 macOS 系统「分享…」，且回忆时间线无新增记录；捕获 `export-sheet-light` 与 `export-result-light` 两张原生截图并由人工审视。（L3：`PhotoExportUITests` 62.28s 全绿，磁盘解码 `final-photo.jpg` 精确为 `640×360` JPEG，已亲自打开审视 `2D518B76-487E-4D46-BC57-85948615359A.png` 导出配置弹窗与 `11D44CBB-E0BB-4362-85A7-18A9673C1E24.png` 结果回执与 Finder/分享栏）
- [x] AC4（零回归与离线纯净）：既有全部 68 SwiftPM + 29 宿主 + 11 UI 用例零回归零跳过，Release 签名包保持 `arm64`、`minos 26.0`、空权限 `{}` 与零联网权限。（L0/L1/L2/L3：[run 46159702660](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46159702660) 110/110 全绿，`artifacts/photo-export/46159702660/windows-readback.txt` 全部通过）

## 实施要点

- **分支与基线**：基于已验收通过的 `codex/t-0403-photo-basic-adjustments`（`04dd2254e0dab6f4eb0cd957683856596a9ae77e`）新建隔离 worktree `artifacts/worktrees/t-0408-photo-export-share` 与分支 `codex/t-0408-photo-export-share`。
- **兼容既有调用**：`PhotoEditingSession.exportImage(format:quality:to:)` 给 `quality` 设默认值 `0.9`，确保已有 `PhotoEditingSessionTests` 与 `PhotoMemorySessionTests` 零改动通过。
- **原子落盘保护**：通过同目录临时暂存文件写入后再 `replaceItemAt`／`moveItem`（或检查目录可写）确保 0o555 只读目录失败时目标旧文件字节 100% 不受损。
- **原生系统分享**：使用轻量 `NSViewRepresentable` 封装 AppKit `NSSharingServicePicker`，点击「分享…」直接锚定按钮弹出 macOS 原生分享菜单，完全离线合规且无需网络权限。

## 需要用户提供 / 确认

- 无

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-28：`T-0403` 全绿收口为 `done` 后滚动细化创建本卡并转为 `in-progress`（WIP = 1），基于 `codex/t-0403-photo-basic-adjustments`（`04dd2254`）启动实现。
- 2026-11-29：在分支 `codex/t-0408-photo-export-share`（提交 `820a3f24bf678b395e756efbcafed0be4e5109bb`）一次性通过 [run 46159702660](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46159702660)（`xcode-27`，macOS 27.0.1 / Xcode 27.1 / Swift 6.4，耗时 24m08s）：SwiftPM **68/68**、宿主 `AppMacTests` **30/30**、原生 UI `AppMacUITests` **12/12**（总计 **110/110** 零跳过）。产物下载至 `artifacts/photo-export/46159702660/` 并经 `verify_t0408.py` 独立回读（`windows-readback.txt`）：签名 Release ZIP 8.88 MB（SHA-256 `f20dd3937db2aa804466a2457562a2371ae9b8422ddf021b4e2c3e435cac536d`）、随包并实启 Mach-O 哈希一致（`c40c6596103e46c5ffed909be00ae8d776a9fd3f88760adf3a9e7a6f2b368a05`、`minos 26.0`、`arm64`、`entitlements: {}`）；两张 960×640 原生截图（`2D518B76-487E-4D46-BC57-85948615359A.png` 导出配置弹窗与 `11D44CBB-E0BB-4362-85A7-18A9673C1E24.png` 结果回执与 Finder/分享栏）已亲自打开核验无误。全部 AC 达标，收口为 `done`。
