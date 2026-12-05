---
id: T-0605
title: 多轨背景音乐、原声混音闪避与麦克风配音
milestone: M6
status: done
priority: P1
modules: VideoEngine, Assets, AppMac
features: F-19
depends: T-0603, T-0506
verify: L0,L2,L3
owner: AI
updated: 2026-12-05
---

# T-0605 · 多轨背景音乐、原声混音闪避与麦克风配音

> **执行批次归属：批次 B4（`T-0608` + `T-0603`–`T-0606` + `T-0609` NovaCut 视频剪辑整线批次）** —— 共用同一工作树连续编码，音轨混音与闪避 RMS 包络断言写入 `AppMacTests` 宿主单测，不在本卡末尾单独跑慢速 CI，于 `T-0609` 集中运行 **1 次 `ci_mode=release_gate`** 统一收口。

## 目标

基于 NovaCut 原生多音轨（`A1/A2`）与 `Mezclador` 混音器，实现一键添加内置免版权背景音乐或本地音乐、原声与配乐音量平衡、淡入淡出、人声自动压低背景乐（一键闪避）以及离线麦克风旁白配音。

## 对应源码

`app/Sources/VideoEngine/NovaCut/Mezclador.swift`、`Sonoridad.swift`、`Timeline.swift`、`VistaMontaje.swift`、`app/Resources/Music/`、`app/Config/AppMac-Info.plist`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 在音轨与中文配乐面板直接接入 `app/Resources/Music/` 已登记许可的 4 首原创合成 M4A 配乐（八音盒、温暖木吉他等）及 Finder 本地音频导入；支持在 `A1/A2` 轨道直观裁切配乐区间、对齐视频总长、调节首尾淡入淡出时长。
2. 简化并中文化 `Mezclador` 混音控制：提供直观的「视频原声音量」「背景音乐音量」双滑杆、单轨静音开关，以及面向新手的一键「人声清晰（说话时自动压低背景乐）」开关。
3. 接入离线麦克风录音配音入口（含 `NSMicrophoneUsageDescription` 中文权限说明，仅在点击录音时按需申请，未授权或无麦克风设备时给出清晰中文提示并保持原工程可用），录制的语音直接落入音轨参与混音、撤销与导出。

## 验收标准

- [x] AC1　导入带原声视频并叠加内置原创配乐，调节原声／BGM 比例、首尾淡入淡出及「说话时自动压低背景乐」，导出 MP4 解码音轨验证双路混音与包络生效。
- [x] AC2　验证音轨静音、删除配乐、坏音频文件拒绝恢复，以及录音管线（CI 无硬件麦克风时通过注入／模拟音频采集源验证落轨与权限拒绝保护）保存重开一致。
- [x] AC3　核对 `Info.plist` 权限说明与随包音乐许可合规，浅深色截图确认中文混音与配乐面板直观无截断。

## 验证与交接

依 [NovaCut 恢复计划](../docs/workflow/novacut-restoration-plan.md) 归入**批次 B4**收口：

- 2026-12-05　**已验收关闭**：候选 `03b6738c8f79d3430e4b9025e9b9b13397c12bd6` 通过精简 [`release_gate` 47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545)（201/201 零失败零跳过），`NovaCutAudioTests` 与 `NovaCutWorkspaceUITests` 实测内置 4 首原创 M4A 配乐（八音盒等）、静音／淡入淡出／人声闪避 AAC 频谱与包络、坏音频保护及注入麦克风落轨／权限拒绝保护；`verify_release.py` 独立回读 `Info.plist` 含中文 `NSMicrophoneUsageDescription` 及成片 AAC 48kHz（272,320 samples，peak `0.9207`）；已目视验视 `b4-mix-light-960x640`、`b4-mix-dark-760x640`。证据位于 `artifacts/novacut-batch-b4/47559820545/`。
