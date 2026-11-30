---
id: T-0503
title: 回忆短片转场与文字叠加
milestone: M5
status: done
priority: P0
modules: VideoEngine
features: F-15
depends: T-0502
verify: L0,L2
owner: AI
updated: 2026-11-27
---

# T-0503 · 回忆短片转场与文字叠加

## 目标与范围

在 T-0502 的照片短片渲染路径使用模板中的溶解转场和镜头文字。由短片引擎验证合成产物，再由 T-0505 接预览与导出入口。

## 背景与依据

- [PRD F-15](../docs/product/prd.md)、[T-0502](T-0502-photo-movie-renderer.md)、[T-0501](T-0501-memory-templates-and-timeline.md)、[模板格式](../docs/product/memory-template-format.md)。

## 验收标准

- [x] AC1：模板定义两个 30 帧镜头和 12 帧溶解，导出 48 帧。下载逐帧查第一段、混合区和第二段的颜色、起止位置及最后一帧。零帧转场继续使用已有直接切换路径。证据见验收记录。
- [x] AC2：有文字的镜头在 1080p 成片显示完整合成中文，文字依时间轴出现并随镜头进出，省略文字时保持照片区域。核对匹配帧的截图和显示区域。证据见验收记录。
- [x] AC3：沿用 T-0502 的坏输入、权限及取消保留上次成功结果的路径。重试后回读溶解和文字成片，验证原件及临时文件清理。证据见验收记录。

## 实施要点

- 沿用 `PhotoMovieRenderer` 的原生编码、方向处理、相机运动和原子发布。复用 `TimelineKit` 的叠化帧计算，最多保留相邻镜头以供合成，末镜头没有后继时省去溶解。
- 首轮使用两张区别鲜明的合成图和短中文文字，以 30 fps 随帧计算合成权重（`(offset + 1) / (overlap + 1)` 使全部重叠帧严格介于 0 与 1 之间）。文字使用系统苹方字体（CoreText `PingFangSC-Semibold`）与半透明圆角底框和固定边距，视觉细化随成品模板评审。
- 先以 AppMac 宿主跑溶解、文字、退化硬切及失败重试。产物逐帧回读，记录命令、run、App 与工作流 SHA、环境和精确帧位置。

## 验收记录

[run 46025750258](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46025750258) 终态 `success`，App 和工作流均为 `0fd3464c02fbd49e586b443708b3c5d7eb030428`（分支 `codex/t-0503-movie-transitions`）。环境是 macOS 26.7.2／arm64、Xcode 26.6／Swift 6.3.3，54 个 SwiftPM（42 XCTest + 12 Swift Testing）、14 个宿主与 6 个原生 UI 全通过。失败时上传两步按条件跳过。产物已下载至 `artifacts/photo-movie/46025750258/`。

| AC | 正常入口、预期及实际结果 | 层级和文件 |
|---|---|---|
| AC1 | `PhotoMovieRenderer.write` 接入两个 30 帧红／蓝镜头与 12 帧溶解（末镜头多余转场自动省去），输出 1920×1080、H.264、30 fps、48 帧、1.600 秒、0 音轨。逐帧回读证实帧 0..17 纯红（帧 17 `[230, 0, 4]`）、帧 18..29 严格线性溶解（R 由 212 降至 18、B 由 20 升至 219）、帧 30..47 纯蓝（含末帧 47 `[2, 0, 241]`）。零帧硬切 `ordered.mp4` 仍为 12 帧且第 6 帧硬切，方向上绿下蓝 | L2，`testDissolvesTwoScenesWithExactFrameBoundaries`、`testWritesOrderedPhotosAndHonorsOrientation`。`windows-readback.txt`、`dissolve-frame-23.png` |
| AC2 | 三镜头模板（18 帧带中文 + 6 帧溶解 + 18 帧省略文字 + 6 帧溶解 + 18 帧带中文）导出 42 帧、1.400 秒。查看抽帧图确认帧 5 居中完整显示「生日快乐，拾光留念」、帧 14 随镜头淡出、帧 18..23 全程保持纯照片区域（0 亮白文字像素，与顶部照片色差 0.0）、帧 36 居中完整显示「下一段旅程」，原图字节一致 | L2，`testRendersChineseCaptionsAndPreservesUncaptionedFrames`。`captions-frame-05.png`、`captions-frame-14.png`、`captions-frame-21.png`、`captions-frame-36.png`、`windows-readback.txt` |
| AC3 | 同一入口触发空序列、损坏第二张图、取消与只读目录，每次返回可区分错误并保留先前成片字节。恢复目录权限后以 12 帧溶解＋中文文字模板重试，导出 48 帧、1.600 秒成片，帧 5 显示「重试后的祝福」、帧 24 绿蓝混合、帧 38 纯蓝无字，输入原件不变，输出目录仅保留 `saved.mp4` 无残留 `.part` | L2，`testFailedOrCancelledWritesKeepEarlierMovieAndCanRetry`。`retry-frame-05.png`、`windows-readback.txt`、`run.log` |

同一候选 arm64 Release 构建、解包验签和实际启动通过，部署目标 14.0。Windows 回读 ZIP CRC 通过、SHA-256 `601fbf5cccf23c9a6bb7420320165dc7f5644ed39ce080f3f4c848d237a8742f` 与随包校验一致，实际启动 Mach-O SHA-256 `6b44a9edf1244b3c5634faf739d6dbb394c26a4b3d7f776864bea389ab8fd929`。

## 进度日志

- 2026-11-26：T-0502 的顺序、方向、五种运动及失败恢复已验证。按短片任务顺序细化本卡，可与同样前置已齐的 T-0504 依 WIP 1 先后执行。
- 2026-11-27：从 `codex/t-0502-photo-movie`（`e8fdabbcb3e585bbca980850b448d67c1dd6dc0b`）建隔离工作树 `artifacts/worktrees/t-0503-movie-transitions`（分支 `codex/t-0503-movie-transitions`）。在 `PhotoMovieRenderer` 接入 `TimelineKit` 叠化计算、双镜头滑动窗口合成及 CoreText 苹方中文文字叠加，并补充溶解、中文文字及重试宿主测试。
- 2026-11-27：[run 46025750258](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46025750258) 一次通过，已下载全部 MP4 并完成 PyAV 逐帧回读与关键帧 PNG 肉眼检查，ZIP 与实际启动 Mach-O 已核对。自查通过：AC1–AC3 均有实测证据，无占位符或 TODO，未破坏 L1/L2 模块依赖，未新增第三方依赖或素材，受影响文档已同步，`python tools/check_repo.py` 为 0 error。
