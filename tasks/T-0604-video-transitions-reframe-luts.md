---
id: T-0604
title: 拼接转场、横竖屏比例适配与原创 LUT 滤镜共享
milestone: M6
status: done
priority: P1
modules: VideoEngine, ImageEngine, Assets, AppMac
features: F-18
depends: T-0603, T-0404
verify: L0,L2,L3
owner: AI
updated: 2026-12-05
---

# T-0604 · 拼接转场、横竖屏比例适配与原创 LUT 滤镜共享

> **执行批次归属：批次 B4（`T-0608` + `T-0603`–`T-0606` + `T-0609` NovaCut 视频剪辑整线批次）** —— 共用同一工作树连续编码，转场与画幅/LUT 渲染断言写入 `AppMacTests` 宿主单测，不在本卡末尾单独跑慢速 CI，于 `T-0609` 集中运行 **1 次 `ci_mode=release_gate`** 统一收口。

## 目标

接通 NovaCut 片段间可视化转场、横竖屏混合拼接智能画幅适配（`Reframe`）以及与修图模块共享的 12 套原创 `.cube` LUT 滤镜，让朋友把横拍竖拍的日常视频拼在一起时过渡自然、色调温暖统一。

## 对应源码

`app/Sources/VideoEngine/NovaCut/Composicion.swift`、`Timeline.swift`、`VistaMontaje.swift`、`Reframe.swift`、`LUTs.swift`、`app/Resources/LUTs/`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 接通片段间中文转场面板与时间轴转场标记：支持柔和叠化（交叉溶解）、黑场淡入淡出、白场闪白、左右推拉与擦除等常用转场；支持一键「应用到所有拼接处」、调整转场时长（自动校验相邻片段可用余量并给出温和中文提示）。
2. 接通 `Reframe.swift` 画幅比例一键切换（16:9 横屏、9:16 手机竖屏、1:1 方形）：当横屏与竖屏素材混剪时，支持一键「适合画面＋背景柔和虚化填充」或「充满裁切」，告别难看的纯黑大边。
3. 将 `app/Resources/LUTs/` 下已登记许可的 12 套原创 `.cube` LUT 接入 NovaCut 调色检查器（中文名称、强度滑杆与一键还原），确保预览监视器与导出成片色彩一致。

## 验收标准

- [x] AC1　在两段及以上拼接片段间添加叠化、淡入黑场与推拉转场，调整转场时长并测试片段过短时的中文边界保护，核对预览与导出过渡帧平滑连续。
- [x] AC2　将横屏与竖屏视频混剪，切换 16:9 与 9:16 画幅并开启背景虚化填充，再套用内置原创 LUT 调节强度，核对保存重开与导出成片分辨率、色彩一致。
- [x] AC3　单步撤销／重做与浅深色中文面板截图核验通过，无外文硬编码或控件裁切。

## 验证与交接

依 [NovaCut 恢复计划](../docs/workflow/novacut-restoration-plan.md) 归入**批次 B4**收口：

- 2026-12-05　**已验收关闭**：候选 `03b6738c8f79d3430e4b9025e9b9b13397c12bd6` 通过精简 [`release_gate` 47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545)（201/201 零失败零跳过），`NovaCutWorkspaceTests` 与 `NovaCutWorkspaceUITests` 实测叠化／黑场／白场／推移转场、过短中文提示、16:9 与 9:16 混剪虚化填充及 12 套随包原创 LUT 预览与导出同色回读，并目视验视 `b4-transition-light-960x640`、`b4-transition-dark-960x640` 等全部 13 张原图。证据位于 `artifacts/novacut-batch-b4/47559820545/`。
