---
id: T-0304
title: 生日歌与语音祝福离线播放
milestone: M3
status: in-progress
priority: P0
modules: GiftKit, DesignSystem, AppMac, Assets
features: F-04
depends: T-0301, T-0306
verify: L0,L2,L3
owner: AI
updated: 2026-12-05
---

# T-0304 · 生日歌与语音祝福离线播放

> **执行批次归属：批次 B6（`T-0104` / `T-0304` / `T-0803`–`T-0805` 最终交付与恢复私有仓批次）** —— 契约已由 `T-0104` AC1（`content/README.md` 与 `GiftManifest.audioPath`）锁定；`T-0104` AC2 为用户本机私密装填步骤，绝不入库也不阻塞 CI 构建与签名打包。

## 目标

在生日主页与庆生面板提供温暖简洁的中文音频祝福播放器：内置原创免版权八音盒生日旋律作为默认兜底，当 `content/private/` 放入朋友专属录音或歌曲时自动优先加载，支持播放、暂停、停止、进度显示与切页自动停止。

## 对应源码

`app/Sources/GiftKit/GiftManifest.swift`、`app/Sources/DesignSystem/BirthdayAudioStatus.swift`、`app/Sources/DesignSystem/BirthdayGreetingView.swift`、`app/Sources/DesignSystem/BirthdayCelebrationView.swift`、`app/Apps/Mac/BirthdayAudioPlayer.swift`、`app/Apps/Mac/BirthdayHomeSession.swift`、`app/Apps/Mac/BirthdayCelebrationPanel.swift`、`app/Apps/Mac/IOSPSApp.swift`、`app/Resources/Music/music-box.m4a`。

## 实施顺序

1. 复用已登记 CC0 许可的原创八音盒生日旋律 `app/Resources/Music/music-box.m4a`，并在 `BirthdayAudioPlayer` 与 `BirthdayHomeSession` 接入 `content/private/` 本地语音祝福解析校验（缺私人语音、符号链接或文件损坏时不报错崩溃，优雅回退至内置旋律或纯文字祝福并给出温和中文提示）。
2. 在生日主页卡片与全屏庆生面板提供直观中文「播放祝福／暂停祝福／重头播放」按钮与时长进度条，离开生日主页或进入修图／剪辑／短片／回忆模块时立即自动停止播放，绝不与视频剪辑声音冲突。
3. 用合成／内置合法音频与损坏音频在 CI 验证播放状态机、切页自动停止、损坏音频容错与隐私隔离（私人目录绝不入库）。

## 验收标准

- [ ] AC1　模拟本地语音素材与内置默认旋律两种场景均能正常播放、暂停、重播，离开主页立即自动停止。
- [ ] AC2　音频缺失或损坏时保留完整文字祝福并给出温和提示，不阻塞任何其他功能。
- [ ] AC3　音频播放逻辑由宿主单测覆盖，随最终交付批次 `T-0803` 的精简 `ci_mode=release_gate` 一并核验 Release 包与 Git 树零私人语音文件泄露。

## 验证与交接

与 `T-0803`、`T-0804` 同批在 `codex/t-0304-final-delivery` 完成最终精简 `release_gate` 验收收口。
