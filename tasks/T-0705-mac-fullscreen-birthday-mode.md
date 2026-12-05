---
id: T-0705
title: Mac 全屏生日模式与温暖欢庆动效
milestone: M7
status: done
priority: P1
modules: AppMac, DesignSystem, GiftKit
features: F-25, F-05
depends: T-0301, T-0303, T-0430
verify: L0,L2,L3
owner: AI
updated: 2026-12-05
---

# T-0705 · Mac 全屏生日模式与温暖欢庆动效

> **执行批次归属：批次 B5（`T-0705` + `T-0707`–`T-0709` 庆生氛围、全局导航统一与礼物小功能批次）** —— 开工时将四张卡一并迁入 `tasks/` 共用同一工作树连续写完，不在子切片中途单独跑慢速 CI，于 `T-0709` 集中运行 **1 次 `ci_mode=release_gate`** 统一收口。

## 目标

升级此前仅做简单透明度渐变的 `BirthdayCelebrationPanel`，提供随时可从首页按钮或「生日」菜单主动开启的沉浸式 Mac 全屏生日模式，加入柔和彩带／暖金星点庆生氛围动效与烛光互动，同时严格兼容系统「减弱动态效果」。

## 对应源码

`app/Apps/Mac/BirthdayCelebrationPanel.swift`、`app/Apps/Mac/IOSPSApp.swift`、`app/Sources/DesignSystem/BirthdayGreetingView.swift`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 在生日首页与顶部「生日」菜单开放不受日期限制的主动入口「进入全屏生日模式」（保留生日当天首次自动弹出的既有逻辑），支持 `Esc` 或「返回主页」按钮随时退出并将键盘焦点归还触发入口。
2. 在 `DesignSystem` 中实现纯离线 SwiftUI `Canvas`／粒子绘制的温暖庆生氛围层（柔和飘落彩带、暖金星光与蜡烛微光摇曳，取代此前单调的静态卡片淡入），展示祝福正文、年龄／相识天数纪念标签及可选许愿轻互动。
3. 当系统开启「减弱动态效果」时自动切换为精致静态庆生插画版式，无闪烁与位移眩晕；全部文案 100% 简体中文并配备稳定 `accessibilityIdentifier`。

## 验收标准

- [x] AC1　非生日日期亦可从首页按钮及「生日」菜单主动开启全屏生日模式，`Esc` 与按钮退出后窗口及焦点准确恢复；生日当天首次启动自动触发与同日重播逻辑保持回归通过。
- [x] AC2　正常模式下呈现温暖彩带与星光烛光氛围，开启「减弱动态效果」时呈现静态无动效版式，浅深色全屏截图清晰美观无裁切。
- [x] AC3　逻辑与减弱动态效果断言并入 `AppMacTests` 宿主单测与批次 B5 合并 UI 套件 `GiftExperienceUITests`（签名 Release 实启统一在批次末尾 `T-0709` 执行一次）。

## 验收记录（2026-12-05）

- 候选 `4fc26c2ff45a673426606911eb8098e622a20663`（分支 `codex/t-0705-gift-experience`）精简 [`release_gate` 47569597437](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47569597437) 全绿（84 SwiftPM + 117 `AppMacTests` + 8 `AppMacUITests` = 209/209，0 失败 0 跳过）。
- 实测 `GiftExperienceSessionTests`、`BirthdayCelebrationUITests` 与 `GiftExperienceUITests` 覆盖非生日手动开启（首页按钮 + 顶部「生日」菜单）、`Esc`/按钮退出还原焦点、纯离线 `Canvas` 彩带/星光/烛光氛围及 Reduce Motion 静态版式；已逐张目视验视 `b5-fullscreen-light-960x640` 与 `b5-fullscreen-dark-static-960x640`（`artifacts/gift-batch-b5/47569597437/`）。

## 验证与交接

归入**批次 B5（`T-0705` + `T-0707`–`T-0709`）**连续实施：完成本卡代码与宿主单测后**直接继续编码 `T-0707`–`T-0709`**，由 `T-0709` 单次 `ci_mode=release_gate` 集中验证收口。
