---
id: T-0505
title: 回忆短片预览与导出（进度、取消、失败恢复）
milestone: M5
status: done
priority: P0
modules: VideoEngine, AppMac
features: F-15
depends: T-0503, T-0504
verify: L0,L2,L3
owner: AI
updated: 2026-11-27
---

# T-0505 · 回忆短片预览与导出（进度、取消、失败恢复）

## 目标与范围

在 `AppMac` 打通回忆短片的正常入口、素材选取与排序、模板实时预览、1080p MP4 导出进度条、取消与失败恢复，复用 `MediaLibrary` 与 `PhotoMovieRenderer`。8 套成品模板内容和许可配乐资源归 T-0506。

## 背景与依据

- [PRD F-15](../docs/product/prd.md)、[交互线框 §9–10](../docs/product/ux-flows.md)、[易用性原则](../docs/product/ux-principles.md)、[T-0503](T-0503-memory-movie-transitions-and-captions.md)、[T-0504](T-0504-memory-movie-music-and-fades.md)、[T-0602](T-0602-appmac-multi-clip-editor.md)。

## 验收标准

- [x] AC1：从主窗口工具栏正常进入「回忆短片」，经系统文件面板选择多张合成照片（覆盖坏文件混合批次与取消保留），支持调整顺序、移除及保留素材切换模板，原文件字节不变。证据见验收记录（[run 46041981877](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46041981877)，`PhotoMovieSessionTests` 3/3、`PhotoMovieUITests` 1/1 通过）。
- [x] AC2：在短片页面原地生成并播放预览（使用 AppKit `AVPlayerView` 承载 `AVPlayer`，规避 macOS 26.7 SwiftUI `VideoPlayer` 崩溃），验证播放时间前进、暂停及离开页面自动停止。证据见验收记录（`PhotoMovieSessionTests.testPreviewPlaysAdvancesPausesAndStopsOnLeave` 与原生截图 `artifacts/photo-movie/46041981877/photo-movie-ui/ui/5AB6F3D5-2E96-4658-A597-BFDDC8058B74.png`）。
- [x] AC3：经系统保存面板导出 1080p MP4，显示实时进度条并支持「取消导出」；取消、目录不可写或坏音频失败均保留上一次成功文件并可按同一入口重试，导出完成后无残留 `.part` 文件，下载回读实际画面、时长与音轨。证据见验收记录（`artifacts/photo-movie/46041981877/windows-readback.txt` 与抽帧 PNG）。

## 实施要点

- 假设：T-0505 提供 3 套经 `MemoryTemplate` JSON 校验构造的基础内置短片模板（暖光纪念、轻快画卷、静谧相册）以及可选本机配乐选取入口，用于打通完整的「选图 → 排序／换模板／配乐 → 原地预览 → 导出进度／取消／失败恢复」闭环；T-0506 再扩展为 8 套正式模板 JSON 与随包许可原创音乐。
- 影响文件：`app/project.yml`、`app/Sources/VideoEngine/PhotoMovieRenderer.swift`、`app/Apps/Mac/PhotoMovieSession.swift`、`app/Apps/Mac/PhotoMovieView.swift`、`app/Apps/Mac/IOSPSApp.swift`、`app/Apps/Mac/Localizable.xcstrings`、`app/Tests/AppMacTests/PhotoMovieSessionTests.swift`、`app/Tests/AppMacUITests/PhotoMovieUITests.swift`、`.github/workflows/ci.yml`。
- 从 `codex/t-0504-movie-music`（`b88761e850c7ee7df566e81837ae980acc8cde9a`）建隔离工作树 `artifacts/worktrees/t-0505-movie-preview-export`（分支 `codex/t-0505-movie-preview-export`）。
- `PhotoMovieSession`（`@MainActor @Observable`）复用 `MediaLibrary` 与 `PhotoMovieRenderer`，以 `Task.detached` + `withTaskCancellationHandler` 在后台执行编码与混流，实时回传 `progress`（0…1）且不阻塞主线程取消；预览使用 AppKit `AVPlayerView`（`NSViewRepresentable`），规避 macOS 26.7 SwiftUI `VideoPlayer` 崩溃，并在页面 `onDisappear` 自动暂停。
- `PhotoMovieSessionTests` 验证混合导入、排序移除、换模板保留素材、播放推进与暂停、实时进度、中途取消、坏音频／只读目录保留先前文件与重试恢复；`PhotoMovieUITests` 验证原生工具栏入口、面板取消／选图／排错、排序换模板、挂配乐、原地预览、离开返回状态保留及系统保存导出。

## 验收记录

| AC | 预期及实测事实 | 层级与证据 |
|---|---|---|
| AC1 | [run 46041981877](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46041981877)（`c876e615c94e982a74bae69b3a768082f5763e6b`）在 macOS 26.7.2／arm64、Xcode 26.6／Swift 6.3.3 上全绿通过（59 SwiftPM + 19 宿主 + 7 UI）。`PhotoMovieSessionTests` 验证混合导入（好图入列、坏图／缺失／视频归入 `importIssues`）、上移／移除、切换 3 套模板保留照片且更新时长、`MediaLibrary` 副本与原图字节一致；`PhotoMovieUITests` 经主窗口工具栏 `photo-movie-entry`、系统文件面板选图／排错／Esc 取消、上移排序与换模板实测通过 | L0 / L2 / L3，`artifacts/photo-movie/46041981877-run.log` |
| AC2 | `PhotoMovieSessionTests.testPreviewPlaysAdvancesPausesAndStopsOnLeave` 证实原地生成 52 帧含音轨预览、`AVPlayer` 播放推进 ≥ 0.2 秒且 `pausePreview()` 后停止推进；原生 UI 窗口截图（720×492）已亲眼审读，`AVPlayerView` 正常呈现播放控件与视频画面无崩溃，切回首页再返回状态完整保留且自动暂停（顶部透明标题栏微切边细节已转交 T-0506 优化） | L2 / L3，`artifacts/photo-movie/46041981877/photo-movie-ui/ui/5AB6F3D5-2E96-4658-A597-BFDDC8058B74.png`、`435D9043-AA7D-4A3C-B585-AD91D0F277F8.png` |
| AC3 | `PhotoMovieSessionTests.testExportProgressCancellationCorruptAudioAndReadOnlyRecovery` 证实实时进度达 1.0、中途取消／损坏音频／只读目录均保留先前成功成片且无 `.part` 残留，权限恢复后按同一入口重试导出成功；`verify_t0505.py` 回读：`session_recovered` 1920×1080、52 帧、AAC 660.0 Hz（1.74s），`ui_exported` 1920×1080、52 帧、AAC 520.0 Hz（1.74s），抽帧 `ui_frame_004/025/045.png` 亲眼确认排序后蓝底黄条「此刻相伴」→ 8 帧柔和溶解 → 红底绿条无残留。ZIP CRC 完整、SHA-256 `b668ae9c329a8c594eea085c34cc070bbbf0751fce9d985460c4c24203891eaa` 核对一致，实际启动 Mach-O `61f9dd736df33ef4f402e2a5cfdcd54bbf20dccfcb0c797cbd9f4a57c1f1aba0`、`minos 14.0`、`valid on disk` | L2 / L3，`artifacts/photo-movie/46041981877/windows-readback.txt`、`artifacts/photo-movie/46041981877/extracted-frames/` |

## 进度日志

- 2026-11-27：按滚动细化规则提前细化本卡为 `ready`；需待 T-0504 解除 CI 额度阻塞并完成 L2 验收后再开工。
- 2026-11-27：T-0504 通过 L2 验收后正式开工，建隔离工作树 `artifacts/worktrees/t-0505-movie-preview-export`，完成 `PhotoMovieSession`、`PhotoMovieView`、工具栏 `photo-movie-entry`、`PhotoMovieSessionTests`、`PhotoMovieUITests` 及 CI 证据导出配置，推送 `15798c6` 触发首轮 [run 46040478532](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46040478532)。
- 2026-11-27：首轮 [run 46040478532](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46040478532) 中 SwiftPM 59/59、arm64 Release 构建、`AppMacTests` 19/19（含新增 `PhotoMovieSessionTests` 3/3）及新增 `PhotoMovieUITests` 1/1 全部通过；仅紧随其后的 `VideoEditorUITests` 启动时因前序 `PhotoMovieUITests` 以 `app.terminate()` 强杀进程导致 macOS 26 窗口恢复未自动打开主窗口（失败树记录于 `artifacts/photo-movie/46040478532/failures/`）。已改为 `⌘Q` 优雅退出并在 `openPhotoMovie` / `openEditor` 补齐无主窗时 `⌘N` 兜底（提交 `c876e61`），正在运行 [run 46041981877](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46041981877)。
- 2026-11-27：二轮 [run 46041981877](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46041981877)（`c876e615c94e982a74bae69b3a768082f5763e6b`）全绿通过（59 SwiftPM + 19 宿主 + 7 UI）。已下载并运行 `verify_t0505.py` 回读两段导出 MP4 与签名 ZIP，亲眼审读 2 张原生窗口截图与 3 张 1080p 抽帧图；搜索 `TODO|FIXME|fatalError` 为 0 命中，模块依赖无破坏，文档已同步，自查通过。标 `done`。
