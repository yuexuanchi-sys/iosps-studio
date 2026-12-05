---
id: T-0603
title: 可视化时间轴直观裁切、多段拼接与变速定格
milestone: M6
status: done
priority: P0
modules: VideoEngine, AppMac
features: F-16, F-17
depends: T-0608
verify: L0,L2,L3
owner: AI
updated: 2026-12-05
---

# T-0603 · 可视化时间轴直观裁切、多段拼接与变速定格

> **执行批次归属：批次 B4（`T-0608` + `T-0603`–`T-0606` + `T-0609` NovaCut 视频剪辑整线批次）** —— 共用同一工作树连续编码，帧精度与变速时长断言写入 `AppMacTests` 宿主单测，不在本卡末尾单独跑慢速 CI，于 `T-0609` 集中运行 **1 次 `ci_mode=release_gate`** 统一收口。

## 目标

在全中文 NovaCut 可视化时间轴工作区上打磨零门槛剪辑操作（鼠标直接拖拉边缘裁切、播放头一键分割、拖拽换序自动吸附拼接，彻底告别手填帧号），并接通 0.25x–4x 变速与定格帧能力。

## 对应源码

`app/Sources/VideoEngine/NovaCut/Timeline.swift`、`VistaMontaje.swift`、`Composicion.swift`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 接通并优化时间轴片段直观交互：支持直接拖动片段左右手柄裁切入出点、在播放头位置点击「分割片段」按钮（或快捷键）一刀切开、删除废片后自动波纹吸附拼合（不留黑场空隙，亦可切换保留空隙）、鼠标拖拽自由调整多段拼接顺序及时间轴缩放。
2. 接通 NovaCut 原生变速（`0.25x–4x`）与定格帧（Freeze Frame）管线：在右侧中文属性栏提供直观的一键常用倍速胶囊（「0.5x 慢动作」「1x 原速」「1.5x 轻快」「2x 快进」「4x 延时」）、精细倍速滑杆、「插入定格画面」按钮及变速后音画同步校验。
3. 每一次裁切、分割、删除、换序、变速与定格均支持多步 `⌘Z` 撤销／重做，并与工程保存重开及离线 MP4 导出保持逐帧一致。

## 验收标准

- [x] AC1　在原生 UI 中完全通过鼠标时间轴交互（不输入任何帧数字）完成三段视频导入、播放头分割、删掉中间废片自动吸附拼接、拖拉收短片尾及拖拽换序，撤销／重做准确还原。
- [x] AC2　对片段分别应用 0.5x 慢放、2x 快放与插入定格帧，核对预览时长变化、音画同步无错位，保存工程重开后倍速与切点完全一致。
- [x] AC3　离线导出 MP4 并逐帧回读验证画面顺序、切点、变速后总帧数与音轨连续性，浅深色截图确认时间轴手柄与中文倍速面板清晰无截断。

## 验证与交接

依 [NovaCut 恢复计划](../docs/workflow/novacut-restoration-plan.md) 归入**批次 B4**收口：

- 2026-12-05　**已验收关闭**：候选 `03b6738c8f79d3430e4b9025e9b9b13397c12bd6` 通过精简 [`release_gate` 47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545)（201/201 零失败零跳过），覆盖原生鼠标拖动播放头、分割、删除、拖边裁尾、长短片段拖拽换序（`finishDraggingClip`）、0.5x/2x 变速与定格帧、多步撤销重做、播放结束状态复位、1080p MP4 逐帧时钟回读（170 帧 H.264 / AAC 48kHz），并目视验视 `b4-speed-light-960x640`、`b4-speed-dark-760x640` 等全部 13 张浅深色截图。证据位于 `artifacts/novacut-batch-b4/47559820545/`。
