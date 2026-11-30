---
id: T-0504
title: 回忆短片音乐时长节拍分配与淡入淡出
milestone: M5
status: done
priority: P0
modules: TimelineKit, VideoEngine
features: F-15
depends: T-0502
verify: L0,L1,L2
owner: AI
updated: 2026-11-27
---

# T-0504 · 回忆短片音乐时长节拍分配与淡入淡出

## 目标与范围

为回忆短片补齐 L1 音乐时长／节拍分配与淡入淡出模型（`TimelineKit`），并在 `VideoEngine` 的 `PhotoMovieRenderer` 中将本机音频轨道以立体声 AAC 同步混入 1080p MP4，实现截取、循环、淡入淡出以及音频错误与越界恢复。内置许可音频资源和界面入口分别归 T-0506、T-0505。

## 背景与依据

- [PRD F-15](../docs/product/prd.md)、[模块卡](../docs/architecture/modules.md)、[模板格式](../docs/product/memory-template-format.md)、[T-0501](T-0501-memory-templates-and-timeline.md)、[T-0502](T-0502-photo-movie-renderer.md)、[T-0503](T-0503-memory-movie-transitions-and-captions.md)。

## 验收标准

- [x] AC1：`TimelineKit` 提供纯逻辑音乐节拍／时长分配（`MusicBeatAllocator`）与音频播放／淡入淡出计划（`MusicAudioPlan`），不引入任何 Apple 专有框架。单测覆盖等分时长、BPM 节拍吸附、叠化安全钳制、极短成片淡入淡出缩放、截取越界与 10 分钟上限，且分配结果可直接构造合法 `Timeline`。证据见验收记录（[run 46037391531](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46037391531)，`MusicTimingTests` 5/5、全包 SwiftPM 59/59 通过）。
- [x] AC2：`PhotoMovieRenderer.write` 接入本机合成音频（恒定振幅正弦波）与 `MusicPacingPlan`／`PhotoMovieMusic`，输出含 1 条 1080p H.264 视频轨和 1 条 AAC 音轨的 MP4。下载逐帧与逐窗回读音轨时长、主频率、首段淡入单调递增、中段平稳与尾段淡出单调递减；验证短音频循环铺满成片及按 `startFrame`／`excerptFrames` 精确截取。证据见验收记录（[run 46037391531](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46037391531)，`artifacts/photo-movie/46037391531/windows-readback.txt`）。
- [x] AC3：损坏音频文件、截取范围超出音频源时长、取消与不可写目录返回可区分错误并保留先前成功短片；修复后重试导出成功，输入照片与音频字节不变且无残留临时文件。证据见验收记录（[run 46037391531](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46037391531)，`PhotoMovieRendererTests` 7/7 全绿）。

## 实施要点

- 假设：首版短片音频以 44.1 kHz 立体声 PCM 解码、经 L1 `MusicAudioPlan` 校验越界与施加逐采样线性淡入淡出（默认淡入 15 帧／0.5 秒、淡出 30 帧／1.0 秒），写入临时 WAV 后与单轨 H.264 视频经 `AVMutableComposition`＋`AVAssetExportSession(presetName: AVAssetExportPresetHighestQuality)` 封装为 MP4 再原子发布（规避无音频硬件虚拟机上单线程双轨 `AVAssetWriter` 写 AAC 的 10 秒交织等待问题）。
- 影响文件：`app/Sources/TimelineKit/MusicTiming.swift`、`app/Tests/TimelineKitTests/MusicTimingTests.swift`、`app/Sources/VideoEngine/PhotoMovieRenderer.swift`、`app/Tests/AppMacTests/PhotoMovieRendererTests.swift`、`app/Tests/AppMacUITests/VideoEditorUITests.swift`、`.github/workflows/ci.yml`。
- `PhotoMovieRenderer.write` 预留可选 `progress: (@Sendable (Double) -> Void)? = nil` 回调，供 T-0505 直接接入实时导出进度，保持现有调用方兼容。
- 为消除高负载 macOS 26 runner 上既有 `VideoEditorUITests` 系统文件面板偶发 5 秒超时，将面板等待超时放宽至 15–20 秒（提交 `b88761e850c7ee7df566e81837ae980acc8cde9a`）。

## 验收记录

| AC | 预期及实测事实 | 层级与证据 |
|---|---|---|
| AC1 | `TimelineKit/MusicTiming.swift` 通过 L0 L1-import 检查（仅 import `BirthdayCore`）。[run 46037391531](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46037391531)（`b88761e850c7ee7df566e81837ae980acc8cde9a`）在 macOS 26.7.2／arm64、Xcode 26.6／Swift 6.3.3 上运行 `swift test --package-path app`，`MusicTimingTests` 5/5 通过，全包 SwiftPM 59/59 通过（47 XCTest + 12 Swift Testing） | L0 / L1，`artifacts/photo-movie/46037391531/run.log` |
| AC2 | 同 run `AppMacTests` 16/16（含 `PhotoMovieRendererTests` 7/7）、`AppMacUITests` 6/6 全绿。`verify_t0504.py` 回读：`music.mp4` 1920×1080、90 帧、1 条 AAC 44100 Hz 立体声（3.0171 秒）、中段 440.0 Hz（RMS `0.5657`）、淡入 RMS `[0.0784, 0.2075, 0.3422, 0.4767]` 严格递增、淡出 RMS `[0.5099, 0.397, 0.284, 0.1726, 0.0653]` 严格递减；`music-loop.mp4` 1920×1080、60 帧、1 条 AAC 44100 Hz 立体声（2.0187 秒）、截取 660 Hz 段落并循环两遍（前半 660.0 Hz RMS `0.5652`、后半 660.0 Hz RMS `0.5629`、尾段淡出 RMS `0.1228`） | L2，`artifacts/photo-movie/46037391531/windows-readback.txt`、`artifacts/photo-movie/verify_t0504.py` |
| AC3 | 同 run `testLoopsShortExcerptAndRejectsOutOfRangeOrCorruptAudio` 实证损坏音频返回 `.unreadableAudio`、截取越界返回 `.audioExcerptOutOfRange`，保留原成片与输入文件字节且无 `.part` 残留；`testFailedOrCancelledWritesKeepEarlierMovieAndCanRetry` 实证取消／只读失败保留原成片与权限恢复后重试成功。ZIP CRC 完整、SHA-256 `9901544621539be211a4f4b2b421239fb20423032cb027d31f53552d7878132b` 核对一致，实际启动 Mach-O `7cae4ccf72dd3b92faac2705a14b79cbc542f149693ddc678c1a421707836d81`、`minos 14.0`、`valid on disk` | L2，`artifacts/photo-movie/46037391531/IOSPS.app.zip.sha256`、`launched-executable.txt`、`run.log` |

## 进度日志

- 2026-11-27：T-0503 验收通过后，从看板滚动细化本卡并开工。从 `codex/t-0503-movie-transitions`（`0fd3464c02fbd49e586b443708b3c5d7eb030428`）建隔离工作树 `artifacts/worktrees/t-0504-movie-music` 实施 L1 + L2 与测试。
- 2026-11-27：首轮 [run 46028373204](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46028373204)（`0e2416d97972f18c304a5171ae8abe8e7195f9ef`）失败，错误原文为 `PhotoMovieRenderer.swift:428:61: error: missing argument labels 'allocator:memoryBlock:blockLength:blockAllocator:customBlockSource:offsetToData:dataLength:flags:blockBufferOut:' in call`（日志留存于 `artifacts/photo-movie/46028373204/`）。已恢复 CoreMedia Swift 完整参数标签提交 `2e886744027931eb22b3df5252e1e8f628519e69` 并重跑 CI。
- 2026-11-27：二轮 [run 46029303246](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46029303246)（`2e886744027931eb22b3df5252e1e8f628519e69`）中 SwiftPM 59/59（含 5 项 `MusicTimingTests`）与 Release 构建全绿，音频错误／越界／权限恢复前置断言全过；仅在单线程双轨 `AVAssetWriter` 同时写视频与 AAC 时于无音频硬件虚拟机触发 10 秒交织等待失败（日志留存于 `artifacts/photo-movie/46029303246/`）。改为单轨 H.264 视频 `AVAssetWriter`＋本地淡入淡出 WAV＋`AVMutableComposition`／`AVAssetExportSession` 封装（提交 `f5e439060b6572ebf397c6f6609374fd49252058`）。
- 2026-11-27：三轮 [run 46032527813](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46032527813)（`f5e439060b6572ebf397c6f6609374fd49252058`）因 GitHub Actions 账户额度/计费限制未启动 runner（`steps: []`，原文见 `artifacts/photo-movie/46032527813/annotations.json`）。经零隐私审计并获用户授权后将仓库改为开发期临时公开恢复免费 macOS CI（并登记收尾切片 `T-0805`）。
- 2026-11-27：公开仓复测 [run 46034981477](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46034981477) 与 [run 46036169204](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46036169204)（均 `f5e43906`）中，SwiftPM 59/59、Release 构建及 `PhotoMovieRendererTests` 7/7 连续两次全部通过；仅既有 `VideoEditorUITests` 在高负载 macOS 26 runner 的 `open-panel` `OKButton` 5 秒等待超时（`46036169204` 失败层级快照证实文件已选中且 `OKButton` 刚变为可用）。已将 `VideoEditorUITests` 系统面板等待超时从 5 秒放宽至 15–20 秒（提交 `b88761e850c7ee7df566e81837ae980acc8cde9a`）。
- 2026-11-27：[run 46037391531](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46037391531)（`b88761e850c7ee7df566e81837ae980acc8cde9a`）全绿通过（59 SwiftPM + 16 宿主 + 6 UI），产物已下载至 `artifacts/photo-movie/46037391531/` 并经 `verify_t0504.py` 完成音画、频谱、淡入淡出包络与签名 ZIP 回读核对；搜索 `TODO|FIXME|fatalError` 为 0 命中，模块依赖无破坏，文档已同步，自查通过。标 `done`。
