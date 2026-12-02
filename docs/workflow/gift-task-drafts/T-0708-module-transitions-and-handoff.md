---
id: T-0708
title: 模块切换过渡动画、跨模块联动与焦点连贯
milestone: M7
status: backlog
priority: P2
modules: DesignSystem, AppMac
features: F-02, F-15, F-16, F-32
depends: T-0707
verify: L0,L2,L3
owner: AI
updated: 2026-12-02
---

# T-0708 · 模块切换过渡动画、跨模块联动与焦点连贯

## 目标

打磨「生日主页 ↔ 作品回忆 ↔ 修图 ↔ 回忆短片 ↔ 视频剪辑」切换时的柔和过渡动效、跨模块一键素材流转与键盘焦点记忆，让整个软件用起来浑然一体。

## 对应源码

`app/Apps/Mac/IOSPSApp.swift`、`app/Sources/DesignSystem/`、`app/Apps/Mac/PhotoMemoryTimelineView.swift`、`app/Apps/Mac/PhotoMovieView.swift`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 为五大页面切换加入克制流畅的过渡动画（系统开启「减弱动态效果」时自动瞬时切换无动画），切换页面时自动暂停后台音视频播放，返回原模块时精准恢复原打开工程、图层／时间轴选中项、滚动位置与键盘焦点。
2. 串联跨模块顺手流转闭环：支持在「作品回忆」中多选已修好的照片一键「生成回忆短片」或一键「送去视频剪辑拼接」，以及将导出的回忆短片一键送入视频剪辑继续加字幕或配音。
3. 全路径核验 `Tab` 焦点环、快捷键上下文隔离（修图快捷键与剪辑快捷键互不误触）及 VoiceOver 播报连贯性。

## 验收标准

- [ ] AC1　在已打开修图工程、剪辑时间轴与回忆短片的状态下往返切换各模块，验证编辑状态零丢失、后台播放自动暂停、焦点准确恢复且快捷键互不串扰。
- [ ] AC2　实测「修图保存 → 回忆时间线选中 → 一键送入短片及视频剪辑」端到端流转成功，正常与减弱动态效果两种模式均通过原生 UI 验证。
- [ ] AC3　全仓测试与签名 Release 实启通过，浅深色截图核验无异常。

## 验证与交接

在隔离任务分支运行本地仓库检查和 macOS CI。待 `T-0707` 验收后迁入 `tasks/` 执行。
