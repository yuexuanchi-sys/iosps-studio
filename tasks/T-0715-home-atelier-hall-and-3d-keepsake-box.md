---
id: T-0715
title: 重做首页「拾光簿 · 光影典藏大厅」、360° 可拆解拾光盒及庆生/彩蛋/便签动效
milestone: M7
status: done
priority: P1
modules: DesignSystem, AppMac
features: F-01, F-03, F-04, F-05, F-25, F-27
depends: T-0714, T-0705, T-0709, T-0304
verify: L0,L2,L3
owner: AI
updated: 2026-12-06
---

# T-0715 · 重做首页「拾光簿 · 光影典藏大厅」、360° 可拆解拾光盒及庆生/彩蛋/便签动效

## 目标
重做生日首页为原创「拾光簿 · 光影典藏大厅」，引入可跳过启封序幕、5 章节循环空间典藏带与交互式「360° 端详与 6 层拆解拾光盒」，并同步升级全屏生日模式、彩蛋 3D 翻签与心愿便签暖纸墙，同时 100% 保留既有祝福与零终端导入契约。

## 背景与依据
- 设计蓝图：[docs/workflow/shiguangbu-ui-redesign-plan.md](../docs/workflow/shiguangbu-ui-redesign-plan.md)
- 既有卡片与润色契约：[T-0705](T-0705-mac-fullscreen-birthday-mode.md)、[T-0709](T-0709-gift-personalization-and-branding.md)、[T-0710](T-0710-birthday-home-polish.md)

## 范围
**做：**
- 重做 `BirthdayGreetingView`：新增可跳过/可重播的「启封光影」序幕（减弱动态效果下直接静态完成）、5 章节循环空间典藏带（左右键/按钮循环、记忆停驻位置、等宽滚轮页码 `01 / 05`、快翻暖铜书签条、3D 悬停倾角与抽出转场）。
- 新增纯原生 3D 交互「360° 端详与拆解拾光盒」：支持 360° 拖拽旋转、滚轮或 `+/-` 缩放、方向平移、一键重置、「澄澈玻璃 / 磨砂宣纸」两种材质无损切换，以及「拆解拾光结构」为 6 层可点击记忆夹层（外封光晕罩、烫金书脊铭牌、专属祝福信笺、烛光许愿画、悄悄话密笺、八音盒声纹基底）并一键重组归位。
- 完整保留 `T-0104` 祝福文案与零终端导入、日期倒计时/年龄/相识天数、隐蔽小爱心 3 连点与 `⌘⇧E`、默认自动播放八音盒与专属语音、吹蜡烛许愿及全部既有 `accessibilityIdentifier`。
- 升级 `BirthdayCelebrationView`（分层景深星尘、烛光水波扩散与静态典藏版）、多签彩蛋 3D 翻卡与心愿便签暖纸便签墙。

**不做：**
- 不破坏 `BirthdaySmokeSnapshot` 离屏 4 变体 PNG 渲染与既有 `BirthdayHomeUITests` / `BirthdayCelebrationUITests` / `GiftExperienceUITests` 断言。

## 验收标准
- [x] AC1（L2）：宿主单测覆盖 5 章节循环状态机与停驻记忆、360° 拾光盒旋转/缩放/平移/重置/材质切换视角保持/6 层拆解与重组归位状态机。
- [x] AC2（L3）：原生 UI 验收首页大厅、章节带循环切换、进入 360° 拾光盒拆解与材质切换、点选夹层触发对应互动、全屏生日模式、彩蛋 3D 翻签与心愿便签墙，并采集浅深色及 `960×640` / `760×640` 截图。

## 实施要点
- `KeepsakeBox3DView` 使用纯 SwiftUI 3D 数学投影与深度排序，保证 6 层夹层均具备独立原生 `Button` 与稳定 `accessibilityIdentifier`，且在虚拟 macOS GPU 与真机均 60fps 清晰渲染。

## 需要用户提供 / 确认
- 无

## 进度日志
- 2026-12-06：创建任务卡，准备按批次 B8 连续推进。
- 2026-12-06：落地 `AtelierHomeState.swift`（5 章节循环与 `UserDefaults` 停驻记忆、360° 6 层透视深度排序与状态机）、`KeepsakeBox3DView.swift`（360° 拖拽旋转/缩放/平移/重置、澄澈玻璃与磨砂宣纸材质无损切换、6 层记忆夹层扇形拆解与一键重组归位及层内联动直达），全面重做 `BirthdayGreetingView.swift`（可跳过/重播启封序幕、烫金书脊扉页卡与 5 章节典藏带，100% 保留 T-0104/T-0304/T-0710 全部交互与 ID），并升级 `BirthdayCelebrationView.swift`、多签 3D 翻卡彩蛋与双列暖纸心愿墙。提交 `917672f81c8cbe41c5ffa907850e303351ed8bfa` 通过 [`release_gate` 47652837523](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47652837523)（含 `BirthdayHomeUITests`、`BirthdayCelebrationUITests`、`AtelierRedesignUITests`）及并发回归 `47647032247`（含 `GiftExperienceUITests` 2/2）与 `47652879675`（`testSyntheticT0104ImportReloadRestartAndAudioFallback`），已逐张目视核验浅色/夜间护眼及 360° 双材质拆解、全屏、3D 翻签与暖纸墙截图。
