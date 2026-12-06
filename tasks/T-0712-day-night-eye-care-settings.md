---
id: T-0712
title: 日间与夜间护眼模式设置及色彩像素隔离
milestone: M7
status: done
priority: P1
modules: DesignSystem, AppMac
features: F-35
depends: T-0707
verify: L0,L1,L2,L3
owner: AI
updated: 2026-12-06
---

# T-0712 · 日间与夜间护眼模式设置及色彩像素隔离

## 目标
在统一设置入口提供「跟随系统」「日间」「夜间」及按本地时间自动切换护眼外观，柔和调整界面亮度与配色并保持高可读对比度，同时严格保证修图画布、视频监视器、导出颜色及原素材像素不受护眼设置影响。

## 背景与依据
- 视觉与对比度规范：[docs/product/visual-style.md](../docs/product/visual-style.md)
- 易用性原则：[docs/product/ux-principles.md](../docs/product/ux-principles.md)

## 范围
**做：**
- 在 `DesignSystem` 新增 `EyeCareAppearance` 模型（`system` / `day` / `night` + `autoScheduleEnabled`、`dayStartHour`、`nightStartHour` 本地时间判定 + 护眼柔和滤暖开关），并接入 `WarmAlbumPalette` 与中性深灰 `StudioPalette`。
- 统一设置入口（顶部工具栏「设置」入口与菜单 `⌘,`）提供即时预览与 `UserDefaults` 持久化，重开应用后保留用户选择。
- 严格隔离媒体内容区域：修图画布（`EditorCanvas` 与导出管线）、视频剪辑节目/源监视器、回忆短片播放器与导出视频像素、原素材文件均完全独立于护眼配色。

**不做：**
- 不对照片画布、视频监视器或导出文件叠加任何软件暖色滤镜或亮度遮罩。

## 验收标准
- [x] AC1（L1/L2/L3）：统一设置页提供「跟随系统」「日间」「夜间」及本地时间自动切换（可配置日间/夜间起止小时），切换即时生效并跨重启持久化。
- [x] AC2（L2/L3）：日间护眼与夜间护眼在浅深色下均满足正文 ≥ 4.5:1、关键控件 ≥ 3:1 对比度；首页保留暖色纸相册，回忆与短片保留展册特色，修图与剪辑保留中性深灰工作台。
- [x] AC3（L2）：宿主单测验证在日间/夜间护眼切换前后，修图导出像素、回忆短片导出与视频剪辑合成导出及原素材字节 100% 一致。

## 实施要点
- `EyeCareSchedule` 使用本机当前时区 `Calendar` 判定日间/夜间时段（支持跨午夜区间如 19:00–07:00，L1/L2 单测覆盖边界小时）。
- 仅在 UI Chrome（背景、纸面、工具面板、文字与边框令牌）应用护眼色板与柔和对比，绝不在 `EditorCanvas`、`PlayerView`、`PhotoMoviePlayerView`、`ImageExporter` 或 `VideoMontage` 施加任何 colorMultiply/overlay。

## 需要用户提供 / 确认
- 无

## 进度日志
- 2026-12-05：创建任务卡。
- 2026-12-06：完成 `AppDisplayPreferences`（`DesignSystem`）、`AppSettingsView` 护眼设置与 `WarmAlbumPalette` 护眼令牌隔离接线；宿主单测 `StudioExtensionsTests.testEyeCareSchedulePersistenceAndPixelIsolation`（`AVAssetReader` 像素回读）与原生 UI 测试 `StudioExtensionsUITests` 均在候选 `eb0a9f6d76fa9eadfa0d9032cd17b7244449701f` 的 [`release_gate` 47634802348](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47634802348) 全绿通过；已逐张目视验收 `b7-settings-day-960x640.png`、`b7-settings-night-960x640.png`、`b7-home-day-960x640.png` 与 `b7-night-scale125-{photo,movie,video,memories}-760x640.png`。
