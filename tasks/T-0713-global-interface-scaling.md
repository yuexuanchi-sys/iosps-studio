---
id: T-0713
title: 全局界面缩放、剪辑缩放统一与两档窗口适配
milestone: M7
status: done
priority: P1
modules: DesignSystem, VideoEngine, AppMac
features: F-36
depends: T-0707, T-0609
verify: L0,L1,L2,L3
owner: AI
updated: 2026-12-06
---

# T-0713 · 全局界面缩放、剪辑缩放统一与两档窗口适配

## 目标
在统一设置中提供持久化的全局界面缩放比例与「恢复 100%」入口，统一视频剪辑既有界面缩放与全局设置的关系，确保界面缩放、照片画布缩放、时间轴缩放与导出分辨率各司其职，并在 960×640 和 760×640 下验证五个主页面与设置页的布局可达与鼠标命中准确。

## 背景与依据
- 易用性原则与窄窗基线：[docs/product/ux-principles.md](../docs/product/ux-principles.md)、[docs/product/visual-style.md](../docs/product/visual-style.md)

## 范围
**做：**
- 统一全局界面缩放偏好（`AppPreferences` / `iosps.ui.interfaceScale`，范围 85%–150%，步进与快捷档位 `85% / 90% / 100% / 115% / 125% / 135% / 150%` 及一键「恢复 100%」），与 `NovaCutWorkspaceView` 原 `iosps.video.interfaceScale` 合并统一为同一全局源，剪辑内快捷菜单同步读写全局比例且不双重叠加缩放。
- 采用排版/控件尺寸自适应（动态字号、间距、`controlSize` 与布局重排/可滚动容器）而非破坏鼠标命中或压扁画布的全局 `scaleEffect` 强行缩放，确保照片画布缩放（`viewport.zoom`）、视频监视器缩放（`zoomDeMonitor`）、时间轴缩放（`escalaDeTiempo`）与导出分辨率完全独立，鼠标点击命中坐标 100% 准确。
- 保障五个主页面（生日主页、作品回忆、修图、回忆短片、视频剪辑）与设置页在 `960×640` 和 `760×640`、常规 100% 与较大缩放（如 125%/135%）下自动重排或滚动，主要控件可达无裁切。

**不做：**
- 不修改照片导出像素尺寸、视频 1080p/自定义导出分辨率或时间轴帧精度。

## 验收标准
- [x] AC1（L2/L3）：设置页提供全局界面缩放选择与「恢复 100%」入口，修改即时生效并跨重启持久化；与剪辑内界面大小菜单共用同一全局配置，杜绝双重缩放。
- [x] AC2（L2）：宿主单测验证修改全局界面缩放不会改变照片画布缩放、时间轴缩放比例与图片/视频导出分辨率。
- [x] AC3（L3）：原生 UI 测试与截图覆盖 `960×640` 和 `760×640` 下的五个主页面与设置页（含较大缩放比例下的真实鼠标点击命中校验与无裁切检查）。

## 实施要点
- 将 `AppInterfaceScale` 注入 SwiftUI `Environment`（`\.interfaceScale`）并在 `DesignSystem`、`AppMac`、`Compositor` 面板与 `NovaCutWorkspaceView` 统一读取，移除 `NovaCutWorkspaceView` 上会缩小有效视口并影响鼠标/窄窗最小尺寸的顶层 `.scaleEffect(escalaDeInterfaz)`，改为统一的响应式字号、控制尺寸与可滚动工具栏/侧栏重排。

## 需要用户提供 / 确认
- 无

## 进度日志
- 2026-12-05：创建任务卡。
- 2026-12-06：完成 `AppDisplayPreferences` 全局界面缩放（85%–150% + 一键恢复 100%）、`NovaCutWorkspaceView` 移除顶层 `.scaleEffect` 并统一读写全局缩放键、顶栏紧凑双图标胶囊与窄窗两行布局适配。候选 `eb0a9f6d76fa9eadfa0d9032cd17b7244449701f` 通过 [`release_gate` 47634802348](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47634802348)（`StudioExtensionsTests.testGlobalScaleUnificationAndIndependence` + `StudioExtensionsUITests` 覆盖 `960×640` 与 `760×640` 在 100% / 125% 下的五主页面与设置页点击命中），已逐张目视确认零 `>>` 溢出、零裁切、自动 2×2 重排与滚动可达。
