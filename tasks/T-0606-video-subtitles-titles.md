---
id: T-0606
title: 可视化字幕轨、中文花字标题与 SRT 导入导出
milestone: M6
status: done
priority: P1
modules: VideoEngine, DesignSystem, AppMac
features: F-20
depends: T-0603, T-0405
verify: L0,L2,L3
owner: AI
updated: 2026-12-05
---

# T-0606 · 可视化字幕轨、中文花字标题与 SRT 导入导出

> **执行批次归属：批次 B4（`T-0608` + `T-0603`–`T-0606` + `T-0609` NovaCut 视频剪辑整线批次）** —— 共用同一工作树连续编码，SRT 往返与字幕烧录断言写入 `AppMacTests` 宿主单测，紧接进入 `T-0609` 集中运行 **1 次 `ci_mode=release_gate`** 统一收口。

## 目标

接回并全面中文化 NovaCut 原生 `Subtitulos` 与 `PanelDeSubtitulos` 字幕工作台，支持在时间轴上直观添加／拖动字幕块、按当前播放头一键打轴、套用清晰好看的中文字幕／片头标题样式预设，以及标准 SRT 字幕文件双向导入导出。

## 对应源码

`app/Sources/VideoEngine/NovaCut/Subtitulos.swift`、`PanelDeSubtitulos.swift`、`Composicion.swift`、`VistaMontaje.swift`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 接通 `PanelDeSubtitulos` 与时间轴字幕轨道并 100% 改为简体中文：支持「在当前时间添加字幕」、点击列表跳转对应画面、直接拖拽时间轴字幕条起止边缘调整显示时段、全文搜索与整轨时间偏移校准。
2. 复用本地离线中文字体安全校验（苹方、黑体、楷体、宋体等），内置多套常用中文视频字幕与片头标题样式预设（如「经典白字黑边」「温暖奶油底框」「电影感双语」「生日片头大标题」），支持调节字号、顶部／居中／底部安全区位置、描边与半透明底条，确保亮暗画面下都清晰易读。
3. 接通 UTF-8（兼容 BOM、多行与毫秒格式）`.srt` 字幕导入与导出，同时支持导出 MP4 时将字幕清晰烧录进成片画面。

## 验收标准

- [x] AC1　在视频不同时间点添加多条多行中文与表情字幕，套用内置样式预设并拖动调整起止时间，核对预览监视器与导出 1080p MP4 抽帧中的中文排版、描边底框及进出时间点精确匹配。
- [x] AC2　测试标准 `.srt` 文件导入、编辑修改后再导出 `.srt` 往返一致，非法时间戳给出清晰中文报错且不破坏现有字幕列表，每步编辑支持单步撤销／重做。
- [x] AC3　工程保存重开后字幕内容、时间轴与样式完整还原，浅深色截图确认中文字幕工作台无外文残留与布局截断。

## 验证与交接

依 [NovaCut 恢复计划](../docs/workflow/novacut-restoration-plan.md) 归入**批次 B4**收口：

- 2026-12-05　**已验收关闭**：候选 `03b6738c8f79d3430e4b9025e9b9b13397c12bd6` 通过精简 [`release_gate` 47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545)（201/201 零失败零跳过），宿主单测与原生 UI 实测中文字幕添加／编辑（`把这一天留下来`）、时间轴字幕轨、样式预设、SRT 往返与非法时间戳报错保护、保存重开及 1080p 导出同源烧录，并目视验视 `b4-subtitles-light-960x640`、`b4-subtitles-dark-760x640` 与含字幕预览的工作区截图。证据位于 `artifacts/novacut-batch-b4/47559820545/`。
