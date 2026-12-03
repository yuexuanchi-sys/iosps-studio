---
id: T-0417
title: RAW 显影、相机调整及离线色表核对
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

# T-0417 · RAW 显影、相机调整及离线色表核对

> **执行批次归属：批次 B1（`T-0416`–`T-0420` 修图底座收口批次）** —— 与 `T-0416`、`T-0418`、`T-0419`、`T-0420` 共用工作树 `artifacts/worktrees/t-0416-compositor-adjustments-effects` 连续编码，**不在本卡结束时单独触发慢速 UI／打包 CI**；像素与色卡矩阵由 `AppMacTests` 宿主单测高速覆盖，UI 交互与浅深色截图并入批次共享套件 `CompositorBatchB1UITests`，待 `T-0420` 完成后集中运行 **1 次 `ci_mode=batch_gate`** 统一验收收口。

## 目标

保存上游 RAW 显影与 Camera Raw 风格专业调色能力，证明资源和运算可合法离线交付；**将 RAW 显影界面与 Camera Raw 十组调参面板 100% 简体中文化，并提供直观的中文显影场景起手预设**，让没有专业显影经验的用户也能一键获得自然色彩再按需微调。

## 对应源码

`app/ImageEngine/Compositor/UI/RawDevelopSheet.swift`、`UI/CameraRawControls.swift`、`UI/CameraRawColorControls.swift`、`UI/CameraRawDetailOpticsControls.swift`、`UI/CameraRawGeometryCalibrationControls.swift`、`UI/CameraRawSlider.swift`、`IO/RawImporter.swift`、`Document/CameraRaw.swift`、`Document/CameraRawTables.swift`、`Document/CameraRawShadows.swift`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 为每份色表核对具体字节的来源、授权条款和编译打包路径。来源不清时对照上游输出，优先以可审计、允许再分发的材料或合法系统依赖（Core Image / CIRAWFilter 离线管线 + 程序化确定性曲线表）实现离线等效，确保零网络请求。
2. 恢复 RAW 打开后的显影步骤，以及光线、颜色、效果、曲线、混色器、色彩分级、细节、光学、几何和校准十组面板；**将全部面板分组名、滑杆标签、白平衡预设、直方图提示、分区重置、确认／取消按钮及坏文件报错完整改为简体中文**（测试使用 `accessibilityIdentifier` 定位，禁止依赖英文文案）。
3. 在显影面板顶部内置直观中文起手式预设（如「相机标准／人像柔和／风景通透／暗光提亮降噪」），点击后实时更新画面并驱动对应滑杆位置。用确定性合成 DNG/RAW 测试样本与色卡在 `AppMacTests` 宿主单测中验证全部参数、重开与导出容差。

## 验收标准

- [x] AC1　离线状态下打开 RAW／在图层启用 Camera Raw 滤镜，验证全简体中文显影面板的起手预设、方向、位深、白平衡、曲线、饱和度、降噪和镜头修正；各分区可独立重置，坏文件有清晰中文提示且取消恢复原状（算子矩阵由 `AppMacTests` 宿主单测覆盖，面板交互并入 `CompositorBatchB1UITests`）。
- [x] AC2　另存 `.comp` 后重开，参数与中文面板显示一致，全尺寸导出与源素材色卡符合容差；960×640 浅深色原生截图确认中文显影面板无英文残留与文字截断。
- [x] AC3　静态与宿主单测确认无外部未授权 `.bin` 依赖、首次运行零网络取件（最终 Release 包体资源核验在批次 B3 收官卡 `T-0430` 的 `release_gate` 统一执行）。

## 进度日志

- 2026-12-02：接入中文 RAW 显影及十组相机滤镜、四种场景预设、内部生成色表和保留滤镜原像素的工程记录。首轮宿主验证通过本地色彩算子；实际 DNG 方向、16 位显影、工程回改及原生截图仍待本批验收。
- 2026-12-02：`CompositorBatchB1Tests/testLocalCameraRawGradeChangesEachColorSectionAndKeepsAlpha` 验证各组有像素效果并保留透明度。`testRawDNGDevelopsWithOrientationAndEditableGradeSurvivesReopen` 验证合成 DNG 原生方向、16 位显影、预设、滤镜源及参数重开、独立重置、损坏提示与取消。两项已在候选 `247de2a` 的[批次复验 47056627382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47056627382)通过。工程内可回改的是应用在显影结果上的相机滤镜。

- 2026-12-03　候选 `1366cbc6f347b5b51c0fece61caa6ce0657d5024` 的[批次门禁 47061618444](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47061618444)通过。88 个宿主用例和 6 个原生 UI 用例全部通过。已独立回读导出与全部 16 张 960×640 原生浅深色截图。证据位于 `artifacts/compositor-batch-b1/47061618444/`。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)归入**批次 B1**连续实施：写完本卡代码、宿主单测与 `CompositorBatchB1UITests` 对应段落后，**直接继续实现 `T-0418`–`T-0420`**，在 `T-0420` 完成后通过单次 `ci_mode=batch_gate` 集中验证并同步收口。
