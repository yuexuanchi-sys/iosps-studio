---
id: T-0607
title: 开源多段视频剪辑底座评估与隔离验收
milestone: M6
status: done
priority: P0
modules: VideoEngine, TimelineKit, MediaIO, AppMac
features: F-16
depends: T-0003, T-0202, T-0501
verify: L0,L2
owner: AI
updated: 2026-11-21
---

# T-0607 · 开源多段视频剪辑底座评估与隔离验收

## 目标

找出符合仓库许可和 macOS 要求、能适配共享素材和工程接口的开源剪辑底座，实际跑通多段剪辑。选型独立于 D-12 的修图正式迁移。

## 背景与依据

- [ADR-0007](../docs/decisions/ADR-0007-open-source-editor-reuse.md)、[现有编解码约束](../docs/decisions/ADR-0002-no-ffmpeg.md)、[T-0501 时间轴模型](T-0501-memory-templates-and-timeline.md)、[T-0010 单图短片证据](T-0010-compositor-prototype-offline-movie.md)。

## 验收标准

- [x] AC1：记录候选上游版本、来源、活跃度、直接及传递许可、编解码栈、可适配范围、实际最低系统与 arm64 构建路径。发布候选符合宽松许可并具备随包声明。
- [x] AC2：针对符合门槛的候选，在隔离环境用合成 MOV/MP4 导入两段、裁切或分割、换序并拼接，能预览，能保存并重开工程，离线导出可播放 MP4。下载文件核对画面次序、剪辑点、时长与音轨。记录固定 SHA、构建和测试命令、run 与产物。
- [x] AC3：记录进入 T-0602 的适配边界、哪些能力可复用、待补的 F-17 至 F-20、上游更新和回归做法。候选需要变更现行部署或编解码政策时明确列出需要用户确认的事项。若无候选符合门槛，记录具体失败和可复验依据并保持阻塞。

## 实施要点

- 先只读查许可证和最新正式源码，符合门槛后再走获准的隔离原型流程。验证用素材由仓库产生。主线接入需要保留 macOS 14.0／arm64 及公共工程恢复路径，平台变更另行决定。
- 可复用现有 MediaID 引用与模板短片测试。多段剪辑验收以实际裁切拼接输出为证据。把代码接入、中文 UI 和后续能力分在 T-0602 至 T-0606。
- 假设：先验证 MIT NovaCut 的原生 macOS 核心，固定上游 `722178133bc8d82592ddc093382511e3e8e591b2`。只编译审核过的 AVFoundation、时间轴、混音和工程源码，不执行上游安装、脚本、Rust 或 Windows 组件。
- 影响：隔离分支 `codex/t-0607-novacut` 的 `spikes/novacut/` 与独立 CI，加本卡与模块文档。AppMac 主线部署目标保持现有设置。
- AC1：用 `gh api repos/JesusMonjeGonzalez/NovaCut/commits/722178133bc8d82592ddc093382511e3e8e591b2`、构建声明及源码 import 清单确认来源与依赖，原许可随隔离包。预期 `arm64-apple-macos14.0` 严格 Swift 6 编译。
- AC2：隔离 CI 执行 `bash spikes/novacut/verify.sh`。预期生成带合成音轨的 MOV/MP4，验证两段裁切换序、工程回读、合成预览帧及 MP4 离线导出。下载复核导出内容和工程 JSON。
- AC3：对照 `MediaID`、`VideoProject` 和现有 30 fps 模型记录正式适配、后续编辑功能和未解决的兼容性。

## 候选复核

| 候选及固定提交 | 许可、部署与依赖 | 本轮结论 |
|---|---|---|
| [NovaCut `7221781`](https://github.com/JesusMonjeGonzalez/NovaCut/tree/722178133bc8d82592ddc093382511e3e8e591b2)（2026-10-13） | [MIT 声明](https://github.com/JesusMonjeGonzalez/NovaCut/blob/722178133bc8d82592ddc093382511e3e8e591b2/LICENSE)，[原生构建](https://github.com/JesusMonjeGonzalez/NovaCut/blob/722178133bc8d82592ddc093382511e3e8e591b2/build-mac.sh) 的 Swift 入口声明 arm64/macOS 14.0。选定编译单元只使用 Apple 系统框架。Windows 音频模型、Rust 核心和 FFmpeg 安装路径在当前原生子集中无依赖。[第三方声明](https://github.com/JesusMonjeGonzalez/NovaCut/blob/722178133bc8d82592ddc093382511e3e8e591b2/THIRD_PARTY_NOTICES.md) | 将原生时间轴、合成、工程和导出做隔离验证；Swift 6 兼容性以 CI 结果为准。上游 ZIP SHA-256 `6295c9db25b3ff3e4bf0985028841254a7a9c2fbd4218c9a30cd4c90ffba51ae` |
| [TimelineKit `e7b65d9`](https://github.com/tuxi/TimelineKit/blob/e7b65d9cd4f8b95cff3f737f85f7e7b19a62c382/Package.swift)（2026-10-31） | MIT；Swift tools 6.2，无外部 SwiftPM 依赖，清单要求 macOS 15 | 现有清单高于主线部署下限 |
| [LocalCut Studio `234db71`](https://github.com/shenghaoc/localcut-studio/blob/234db71755a9c963bbbbb472a02737ee287d7796/Packages/LocalCutCore/Package.swift)（2026-08-04） | MIT；项目和核心包 macOS 26，平台包锁定 Lottie、WebRTC | 现有工程超过部署下限，完整应用涉及额外依赖 |
| [PicoClip `1af4dde`](https://github.com/laborin/picoclip/tree/1af4ddef4e662a28d75669404ce3eaf6aeb8119b)（2026-07-01） | MIT 上层代码，macOS 26.2，核心拼接和输出走 FFmpeg | 同时触及部署下限和 ADR-0002 |
| [mini-cut `66f7dec`](https://github.com/fwcd/mini-cut/tree/66f7dec2b3e2451af85cc848d0be2c764b5f580a)（2022-01-12） | GPL-3.0 | 许可证不符合仓库政策 |

## T-0602 适配边界

- `AppMac` 可继续用 `MediaLibrary` 导入并通过 `MediaID` 定位只读副本。持久化层应以 IOSPS 的 `VideoProject` 稳定引用和 30 fps 帧区间为准，在 `VideoEngine` 生成隔离的上游时间轴。上游工程 v2 使用文件路径，版本解码接受大于等于 2，正式接入时由适配层限制已支持版本并校验媒体引用。
- 候选核心生成 AVFoundation 合成及音视频指令，适配层负责主线 `AVPlayerItem`、进度、取消、原子发布和用户路径。剪辑分割、撤销历史和恢复仍按主线卡验证。F-17 需验速度范围及音画对齐，F-18 需验允许的转场边界，F-19 需验混音和录音授权，F-20 需验字幕与导出。上游有这些相关单元的源码，尚无本项目的通过证据。
- 后续更新先固定新提交与许可，再审 Swift 6 兼容补丁、依赖、最小系统和相同媒体的剪辑回归，最后才更新主线依赖及随包声明。

## 验收记录

| AC | 预期 | 实际结果 | 环境 | 命令或 run ID＋SHA | 证据路径 |
|---|---|---|---|---|---|
| AC1 | 固定 MIT 上游；严格 Swift 6；arm64／最低 macOS 14.0；仅系统依赖 | 编译通过，arm64，Mach-O `minos 14.0`，动态链接清单仅 Apple 系统框架及运行库，产物附 MIT 文本 | macOS 27.0.1、Xcode 27.1、Swift 6.4 | [44934004505](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44934004505)，`0357d9ea31b25d59552ea95e14ddfc9c2e5389c6`，`bash spikes/novacut/verify.sh "$RUNNER_TEMP/novacut-evidence"` | `artifacts/video-spike/44934004505/` 的 `LICENSE-NovaCut.txt`、`build-target.txt`、`linked-libraries.txt`、`run.log` |
| AC2 | MOV 和 MP4 裁切后换序拼接，复开工程可渲染同一预览，断网导出 MP4，可回读音画及剪辑点 | 上游切到 B 源第 30–59 帧、A 源第 0–29 帧，工程重开一致。用播放器项目同款合成预览取帧；拒绝网络的进程输出 2.0 秒 H.264/AAC，30 fps。下载解码 60 帧与音频，1.0 秒处绿→红，音频 660→440 Hz | 同一 macOS CI；Windows PyAV 独立回读 | 同 run／SHA，`python artifacts/video-spike/44934004505/readback.py` | 同目录 `project.editorcito`、`edited.mp4`、四张预览／输出切点 PNG、`windows-readback.txt`、`SHA256SUMS.txt` |
| AC3 | 正式适配边界、回归办法和后续能力可执行 | 本卡已记录；当前子集符合 AVFoundation 政策和构建目标。主线接入还需 T-0205 和 T-0601，目标 Mac 运行、实际 UI 播放、macOS 14 旧系统导出分支及 F-17–F-20 留到对应卡 | 源码、主线模型、隔离 macOS CI | 对照 `app/Sources/BirthdayCore/Project.swift`、`app/Sources/TimelineKit/Timeline.swift`，同 run／SHA | 本卡「T-0602 适配边界」及模块卡 |

## 进度日志

- 2026-11-21：从开源复用决策细化。选型和多段剪辑尚无通过的运行证据。
- 2026-11-21：首次 run 44933471388 暴露新 SDK 的像素缓冲字典类型和共享静态状态诊断。后续 44933638290、44933746229、44933887066 依次定位摘取类型缺 import、已加锁的 LUT／混音缓存，以及验收帧生成器跨隔离域的问题。隔离补丁标注现有锁，预览回读固定在同一执行域，run 44934004505 成功。自查通过，逐项证据已落盘，查阅了四张帧图，无主线运行依赖变动。上游仍有已弃用 API 及继承 Sendable 声明相关的编译 warning。
