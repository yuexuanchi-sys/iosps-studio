---
id: T-0714
title: 「拾光簿」光影典藏室设计底座、动效引擎、全局检索与设置/关于页升级
milestone: M7
status: done
priority: P1
modules: DesignSystem, AppMac
features: F-01, F-26, F-35, F-36
depends: T-0707, T-0712, T-0713
verify: L0,L2,L3
owner: AI
updated: 2026-12-06
---

# T-0714 · 「拾光簿」光影典藏室设计底座、动效引擎、全局检索与设置/关于页升级

## 目标
在 `DesignSystem` 沉淀原创「拾光簿 · 光影典藏室」视觉与物理弹簧动效底座，升级顶栏悬浮暖铜滑动导航胶囊与全局 `⌘K` 拾光目录检索浮层，并全面升级「拾光簿设置」与「关于拾光簿」藏书票页面。

## 背景与依据
- 设计蓝图：[docs/workflow/shiguangbu-ui-redesign-plan.md](../docs/workflow/shiguangbu-ui-redesign-plan.md)
- 易用性与视觉规范：[docs/product/ux-principles.md](../docs/product/ux-principles.md)、[docs/product/visual-style.md](../docs/product/visual-style.md)

## 范围
**做：**
- 在 `DesignSystem` 新增 `ShiguangbuMotion` 四套物理弹簧令牌、`MotionLevel` 三档动效偏好（完整光影 / 轻量流畅 / 静态护眼，自动联动 Reduce Motion 并持久化）及纯离线合成微音反馈 `AtelierSoundFeedback`（与音乐/剪辑隔离）。
- 新增程序化宣纸与夜馆暗房微肌理背景 `ArchivalPaperBackdrop`（接入日/夜间护眼色板）、等宽滚轮数字 `KineticNumberText`、快翻暖铜书签条 `SpineRibbonHeader`、3D 悬停倾角光泽修饰器与骨架屏组件。
- 顶栏 5 个主入口升级为 `matchedGeometryEffect` 滑动暖铜胶囊，右侧紧凑图标栏新增全局 `⌘K`「拾光目录检索」浮层（检索功能入口、作品回忆、素材模板与设置项），确保 `960×640` 与 `760×640`（含 125% 缩放）零 `>>` 溢出。
- 升级「拾光簿设置」（护眼实时迷你预览卡、缩放比例标尺与实时样例、动效等级与轻音开关卡片）与「关于拾光簿」（藏书票装帧、图标微光泽微倾、13 项许可搜索与折叠展开，兼容既有 `license-picker` / `license-text` 断言）。

**不做：**
- 不引入 WebView / Electron / JS 或任何未授权第三方库与素材。
- 不修改画布、监视器与媒体导出色彩管线。

## 验收标准
- [x] AC1（L2）：宿主单测验证 `MotionLevel` 与轻音偏好跨重启持久化、系统 Reduce Motion 强制静默联动、离线合成 WAV 声纹合法性及全局 `⌘K` 目录检索引擎分类命中。
- [x] AC2（L3）：原生 UI 验收 `⌘K` 浮层检索与直达、设置页护眼迷你预览卡与动效/轻音切换、藏书票「关于拾光簿」许可搜索与折叠，以及 `960×640` / `760×640`（100% 与 125% 缩放）零溢出。

## 实施要点
- `AppDisplaySettings` 扩充 `motionLevel` 与 `interactionSoundEnabled` 持久化键；环境值注入 `shiguangbuMotionLevel` 与 `shiguangbuSoundFeedbackEnabled`。
- `AtelierSoundFeedback` 在 XCTest 环境下自动静默避免无头音频卡顿，播放时检查当前播放态防止与生日音乐/剪辑音频串音。

## 需要用户提供 / 确认
- 无

## 进度日志
- 2026-12-06：创建批次 B8 首卡，开始实现设计底座与全站 Chrome 升级。
- 2026-12-06：落地 `ShiguangbuMotion.swift`（4 套物理弹簧、3 档 `MotionLevel` 持久化与 Reduce Motion 联动、`AtelierSoundFeedback` 纯离线 44.1kHz PCM WAV 合成微音）、`AtelierVisualKit.swift`（程序化宣纸与夜馆暗房微肌理、`KineticNumberText`、`SpineRibbonHeader`、`TactilePressButtonStyle`、`HoverTilt3DModifier`、`CopperShimmerPlaceholder`）、`GlobalSearchPaletteView.swift`（全局 `⌘K` 拾光目录检索浮层）、顶栏 `matchedGeometryEffect` 滑动暖铜胶囊以及新版「拾光簿设置」与藏书票「关于拾光簿」。精确代码提交 `917672f81c8cbe41c5ffa907850e303351ed8bfa` 通过完整 [`release_gate` 47652837523](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47652837523)（`AtelierRedesignTests` 5/5 宿主单测 + `AtelierRedesignUITests` 2/2 + `LicenseNoticeUITests` 全绿），并逐张目视核验 `artifacts/shiguangbu-b8/47652837523/screenshots/` 中浅色/夜间护眼及 960×640 / 760×640（100% 与 125% 缩放）设置页、全局检索与藏书票关于页原图。
