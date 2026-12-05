---
id: T-0708
title: 模块切换过渡动画、跨模块联动与焦点连贯
milestone: M7
status: done
priority: P2
modules: DesignSystem, AppMac
features: F-02, F-15, F-16, F-32
depends: T-0707
verify: L0,L2,L3
owner: AI
updated: 2026-12-05
---

# T-0708 · 模块切换过渡动画、跨模块联动与焦点连贯

> **执行批次归属：批次 B5（`T-0705` + `T-0707`–`T-0709` 庆生氛围、全局导航统一与礼物小功能批次）** —— 与 `T-0705`、`T-0707`、`T-0709` 共用同一工作树连续编码，于 `T-0709` 集中运行 **1 次 `ci_mode=release_gate`** 统一收口。

## 目标

打磨「生日主页 ↔ 作品回忆 ↔ 修图 ↔ 回忆短片 ↔ 视频剪辑」切换时的柔和过渡动效、跨模块一键素材流转与键盘焦点记忆，让整个软件用起来浑然一体。

## 对应源码

`app/Apps/Mac/IOSPSApp.swift`、`app/Sources/DesignSystem/`、`app/Apps/Mac/PhotoMemoryTimelineView.swift`、`app/Apps/Mac/PhotoMovieView.swift`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 为五大页面切换加入克制流畅的过渡动画（系统开启「减弱动态效果」时自动瞬时切换无动画），切换页面时自动暂停后台音视频播放，返回原模块时精准恢复原打开工程、图层／时间轴选中项、滚动位置与键盘焦点。
2. 串联跨模块顺手流转闭环：支持在「作品回忆」中多选已修好的照片一键「生成回忆短片」或一键「送去视频剪辑拼接」，以及将导出的回忆短片一键送入视频剪辑继续加字幕或配音。
3. 全路径核验 `Tab` 焦点环、快捷键上下文隔离（修图快捷键与剪辑快捷键互不误触）及 VoiceOver 播报连贯性。

## 验收标准

- [x] AC1　在已打开修图工程、剪辑时间轴与回忆短片的状态下往返切换各模块，验证编辑状态零丢失、后台播放自动暂停、焦点准确恢复且快捷键互不串扰。
- [x] AC2　实测「修图保存 → 回忆时间线选中 → 一键送入短片及视频剪辑」端到端流转成功，正常与减弱动态效果两种模式均通过原生 UI 验证。
- [x] AC3　跨模块流转断言并入 `AppMacTests` 宿主单测与批次 B5 合并 UI 套件 `GiftExperienceUITests`（签名 Release 实启统一在批次末尾 `T-0709` 执行一次）。

## 验收记录（2026-12-05）

- 候选 `4fc26c2ff45a673426606911eb8098e622a20663` 精简 [`release_gate` 47569597437](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47569597437) 209/209 全绿。
- 已实测 `GiftExperienceSessionTests` 与 `GiftExperienceUITests`：五模块平滑过渡（Reduce Motion 下自动瞬时无动画）、切页自动暂停回忆短片/视频剪辑播放、非修图页面修图菜单项禁用且 `⌘W` 正确关闭辅助窗口、往返保留 Compositor 多标签、作品回忆多选批量送入回忆短片及导出 MP4 直接一键送入 NovaCut 时间轴（`b5-movie.mp4` 落轨成片可见）。

## 验证与交接

归入**批次 B5（`T-0705` + `T-0707`–`T-0709`）**连续实施：完成跨模块流转与过渡动效后**立即接续 `T-0709`**，由 `T-0709` 集中验证收口。
