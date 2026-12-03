---
id: T-0418
title: 体积光与离线深度模型
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac, Assets
features: F-31
depends: T-0416
verify: L0,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0418 · 体积光与离线深度模型

> **执行批次归属：批次 B1（`T-0416`–`T-0420` 修图底座收口批次）** —— 与 `T-0416`、`T-0417`、`T-0419`、`T-0420` 共用同一工作树连续编码，**不在本卡结束时单独跑慢速 CI**；离线深度与光束渲染断言写入 `AppMacTests` 宿主单测，面板截图并入 `CompositorBatchB1UITests`，于 `T-0420` 完成后集中运行 **1 次 `ci_mode=batch_gate`** 统一收口。

## 目标

让上游体积光在断网的首个编辑会话内即开即用，保留原有光效和撤销路径；**控制面板与异常恢复提示 100% 简体中文交付，并内置一键氛围光预设与画布拖拽提示**，使零基础用户点选即可做出自然光影效果。

## 对应源码

`app/ImageEngine/Compositor/IO/DepthModel.swift`、`Document/VolumetricLight.swift`、`Rendering/MetalVolumetricLight.swift`、`UI/FilterSheet.swift`、`app/Apps/Mac/Localizable.xcstrings`、`app/project.yml`、`app/Resources/LICENSES.md`、`app/Resources/Notices/licenses.json`。

## 实施顺序

1. 核对 `DepthModel` 权利与离线要求：禁止任何联网下载权重行为；若上游外部 CoreML 权重缺少明确宽松再分发权，直接接入纯本地离线合法等效深度估计管线（基于 Apple 原生 Vision 主体／前景分割距离场 + 亮度先验平滑深度图，零外部未授权模型文件），确保断网首开 100% 可用。
2. 复用上游光源、景深雾气、光束与渲染控制；**将体积光菜单项、面板全部参数标签、进度状态及异常／取消提示改为通俗简体中文**（测试使用 `accessibilityIdentifier`），并提供 3–4 个一键中文氛围预设（如「柔和晨光／逆光丁达尔／暖色夕照」）及画布内拖拽光源中心的中文引导提示。
3. 在 `AppMacTests` 宿主单测中固定合成前后景场景、光源坐标与参数，验证离线首开、预设切换、前后景遮挡光束、保存重开、取消恢复与全尺寸渲染。

## 验收标准

- [x] AC1　完全断网零下载条件下首次应用体积光即可实时预览与全尺寸渲染，验证中文一键氛围预设、光源坐标变化、前后景遮挡关系、景深雾气与光束方向（算子断言由 `AppMacTests` 覆盖）。
- [x] AC2　编辑后保存 `.comp` 重开可继续回改并全尺寸输出；取消或异常输入给出清晰中文提示并保留原画面；`CompositorBatchB1UITests` 捕获原生浅深色截图确认中文面板无截断、无英文残留。
- [x] AC3　记录离线深度实现方案与许可合规说明（最终签名 Release 包禁含物校验统一在 `T-0430` 的 `release_gate` 执行）。

## 进度日志

- 2026-12-02：接入 Vision 轮廓、距离场与亮度先验本地估深，复用 Compositor 雾气光束。三套中文预设、光源拖动、深度提取及保存重开接线已推送或在同工作树。待宿主与原生截图证据。
- 2026-12-02：`CompositorBatchB1Tests/testVolumetricDepthAndLightPositionsSurviveReopen` 验证合成前后景相对深度、预设与中心移动、原尺寸光效、参数重开及取消的像素一致性，已在候选 `247de2a` 的[批次复验 47056627382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47056627382)通过。本地 Vision 轮廓、亮度深度后备路径和开源渲染许可见 [随包许可证说明](../app/Resources/LICENSES.md)。

- 2026-12-03　候选 `1366cbc6f347b5b51c0fece61caa6ce0657d5024` 的[批次门禁 47061618444](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47061618444)通过。88 个宿主用例和 6 个原生 UI 用例全部通过。已独立回读导出与全部 16 张 960×640 原生浅深色截图。证据位于 `artifacts/compositor-batch-b1/47061618444/`。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)归入**批次 B1**连续实施：完成本卡代码与测试后**直接继续实现 `T-0419`、`T-0420`**，待批次 B1 全部就绪后由单次 `ci_mode=batch_gate` 统一验证收口。
