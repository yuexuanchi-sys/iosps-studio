---
id: T-0502
title: 照片短片渲染器与镜头运动
milestone: M5
status: done
priority: P0
modules: VideoEngine
features: F-15
depends: T-0501
verify: L0,L2
owner: AI
updated: 2026-11-26
---

# T-0502 · 照片短片渲染器与镜头运动

## 目标与范围

按模板和素材顺序，将本机照片用 30 fps 帧网格渲染为 1080p 的 H.264 短片。支持静态、放大、缩小及左右平移，使用系统 `AVAssetWriter`。T-0503 接叠化和文字，T-0504 接音乐，T-0505 接 App 预览、导出进度与重试，T-0506 验收实际短片入口和成品模板。

## 背景与依据

- [PRD F-15](../docs/product/prd.md)、[T-0501 帧网格和模板](T-0501-memory-templates-and-timeline.md)、[模板格式](../docs/product/memory-template-format.md)、[T-0010 的静帧短片](T-0010-compositor-prototype-offline-movie.md)、[原生编解码](../docs/decisions/ADR-0002-no-ffmpeg.md)。

## 验收标准

- [x] AC1：给两个 `MediaID` 对应的本机合成照片和两个镜头，渲染为 1920×1080、30 fps H.264。逐帧读回画面顺序、镜头边界、方向和时长。源文件字节保持一致。证据见验收记录。
- [x] AC2：同一带定位标记的图验证静态、放大、缩小、左右平移的首／中／末帧，镜头移动连续且边缘没有越出图像。证据见验收记录。
- [x] AC3：空输入、损坏照片、取消和不可写目标返回可区分的错误，保留上次成功短片。以同一正常调用路径重试，成功文件可读回且无残留临时文件。证据见验收记录。

## 实施要点

- T-0501 的模板解析和帧网格可直接复用。参考 T-0010 固定照片到 H.264 的实际回读，主线保留 macOS 14.0 的 `AVAssetWriter` 接口及已有媒体路径，不引入原型的 26.0 部署约束。
- `VideoEngine` 接收按顺序解析的本机照片 URL、素材 ID 和模板镜头。`MediaIO` 继续管理本机素材与权限，后续 App 组装层解析媒体和工程引用。写同目录临时文件，编码完成后原子发布。
- 默认 1920×1080、30 fps，按原图方向处理，居中等比覆盖画布后按镜头方向插值。使用合成定位图验证首末裁切、方向、短边和竖图；固定帧数而非墙钟时间决定切点。
- 先以 macOS 宿主测试验证可解析、可导出及失败保护，再在 `xcodebuild -project IOSPS.xcodeproj -scheme AppMac -configuration Debug -destination 'platform=macOS' test` 保存合成 MP4。下载逐帧回读并记录实际 App、工作流 SHA、环境及 run。

## 验收记录

[run 45957110663](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45957110663) 终态 `success`，App 和工作流均为 `e8fdabbcb3e585bbca980850b448d67c1dd6dc0b`。环境是 macOS 26.7.2／arm64、Xcode 26.6／Swift 6.3.3，54 个 SwiftPM、12 个宿主与 6 个原生 UI 全通过。失败时上传这两步按条件跳过。产物已下载至 `artifacts/photo-movie/45957110663/`。

| AC | 正常入口、预期及实际结果 | 层级和文件 |
|---|---|---|
| AC1 | `PhotoMovieRenderer.write` 采用两个素材 ID 和两个镜头，输出 1920×1080、H.264、30 fps、12 帧、0.400 秒。在第 6 帧切换，旋转照片为上绿下蓝，输入 JPEG 字节保持一致 | L2，`testWritesOrderedPhotosAndHonorsOrientation`。下载 `ordered.mp4` 并逐帧解码，查看 `ordered-frame-6.png`，数据见 `windows-readback.txt` |
| AC2 | 同一文件的五个镜头分别验证静止、扩大、缩小和两种横移，共 35 帧。逐帧统计标记宽度与中心位置，前后方向正确，画面左右边缘保持有效内容 | L2，`testWritesAllFiveCameraMotions`。`motions.mp4` 与 `windows-readback.txt` |
| AC3 | 同一渲染入口区分空序列、坏照片、取消与不可写。损坏第二张图会终止，保留先前成功文件。恢复权限后重试，两张图的成片可读，目录没有残留临时文件 | L2，`testFailedOrCancelledWritesKeepEarlierMovieAndCanRetry` 的字节对比、结果和磁盘回读见 `run.log` |

同一候选 arm64 Release 构建、解包验签和启动通过，部署目标 14.0。Windows 回读 ZIP SHA-256 `be94a6bd597a38f71ce275a8f5518e5d60f91a6bb717e22405a898c506742d97`、ZIP CRC、真实启动 Mach-O `a42c48070811b87230f39d776f5a58e0ee9a66555c0a36478cfafb48f38288c9`。短片的 App 用户入口和完整模板流程由 T-0505、T-0506 分别验收。

## 进度日志

- 2026-11-26：T-0602 正常入口和交付产物的客观验证通过并进入评审。按现有排期细化本卡，T-0501 已验收。复用现有模板、帧网格及静帧原型证据。渲染器实现、测试及产物均待执行。
- 2026-11-26：从 T-0602 已通过的 `7da23af4f4fae654235ee46a99354c6c6a294881` 建隔离工作树 `artifacts/worktrees/t-0502-photo-movie`。先用合成定位图补 AppMac 宿主回读测试，再接原生编码器。
- 2026-11-26：基线 [45956774532](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45956774532) 为 `failure`，App 和工作流 `052391fff9da0965f32856bfec641a3ea1312ea9`，测试发现 `cannot find 'PhotoMovieRenderer' in scope`。已接 `AVAssetWriter`、`TemplateKit` 和 `TimelineKit` 的固定帧网格，逐镜头读取已经应用方向的本机照片，原子发布 MP4。候选 [45957110663](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45957110663)（`e8fdabbcb3e585bbca980850b448d67c1dd6dc0b`）在跑宿主及打包验证，之后回读两个实际导出的短片。
- 2026-11-26：回读两个实际短片、方向截图、签名 ZIP 和启动文件。引擎验收通过。自查通过，模块依赖、帧网格、失败清理及受影响文档已核对。可安排 T-0503 转场文字及 T-0504 音乐。
