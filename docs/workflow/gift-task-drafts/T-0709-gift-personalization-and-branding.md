---
id: T-0709
title: 礼物专属小功能、纪念互动与正式命名图标终审
milestone: M7
status: backlog
priority: P2
modules: GiftKit, DesignSystem, AppMac, Assets
features: F-01, F-03, F-27
depends: T-0303, T-0708
verify: L0,L1,L2,L3
owner: AI
updated: 2026-12-02
---

# T-0709 · 礼物专属小功能、纪念互动与正式命名图标终审

## 目标

承接 D-09 完成软件正式中文名称与精美应用图标定稿，并在生日主页与彩蛋中补入贴心有趣的礼物专属小功能（如吹蜡烛许愿轻互动、相识纪念日小卡片／时光寄语签），让它既是一套强大的日常修图剪辑工具，也是一份独一无二、有温度的生日礼物。

## 对应源码

`app/Sources/GiftKit/`、`app/Sources/DesignSystem/`、`app/Apps/Mac/`、`app/Config/AppMac-Info.plist`、`app/Resources/`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. **正式中文应用名与 macOS 原生图标定稿**：落实 D-09 选定方向（默认「拾光簿」或用户最终指定名称），生成符合 macOS 圆角规范的高清原创 `.icns`／Asset Catalog 应用图标并登记原创许可，同步窗口标题与关于页。
2. **温暖礼物小功能增强**：
   - 在首页生日蛋糕插画区增加可交互「点亮／吹灭蜡烛许愿」趣味微互动（点击或按键触发温暖许愿签提示）；
   - 丰富彩蛋与纪念小卡片（支持展示多条悄悄话签／纪念日里程碑，以及在本地安全保存朋友自己写下的心愿便签，完全离线存储于本机应用目录）；
   - 保持无个人隐私素材时的温暖通用默认展示，一旦装入 `content/private/` 素材即可无缝切换专属文案与图片。
3. 补齐 L1 逻辑单测与 L3 原生交互测试，确保所有小功能全中文、键盘与 VoiceOver 可达。

## 验收标准

- [ ] AC1　Finder 与 Dock 显示正式中文应用名称与高清图标，`Info.plist` 与关于页信息一致且许可齐全。
- [ ] AC2　实测首页蜡烛许愿互动、多条彩蛋切换与本地心愿便签保存重启恢复；缺省公开态与模拟本地素材态均正常美观。
- [ ] AC3　全仓测试与签名 Release 包离线实启验收通过，仓库与构建产物零私人隐私文件混入。

## 验证与交接

在隔离任务分支运行本地仓库检查和 macOS CI。待 `T-0708` 验收后迁入 `tasks/` 执行。
