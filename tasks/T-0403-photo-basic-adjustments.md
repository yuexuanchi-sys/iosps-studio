---
id: T-0403
title: 照片基础调整（亮度、对比度、饱和度、曝光、色温、高光阴影、锐化、暗角）
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac
features: F-08
depends: T-0401
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-28
---

# T-0403 · 照片基础调整（亮度、对比度、饱和度、曝光、色温、高光阴影、锐化、暗角）

## 目标

在已融合的 Compositor 修图底座上实现完整离线、零未核实二进制依赖的 F-08 统一基础调整面板（8 大项：亮度、对比度、饱和度、曝光、色温、高光/阴影、锐化、暗角），提供实时画布预览、原图对比、单项/一键重置、单次撤销提交与工程/回忆联动。

## 背景与依据

- [PRD §3/F-08](../docs/product/prd.md)、[功能清单](../docs/product/features.md)、[交互流程 §7](../docs/product/ux-flows.md)、[模块边界](../docs/architecture/modules.md)、[T-0401](T-0401-photo-editor-foundation.md)、[T-0402](T-0402-photo-crop-and-orientation.md)。

## 范围

**做：**
- 在 `app/ImageEngine/Adapter/` 新增纯离线 Core Image 调色管线 `PhotoBasicAdjustments` 与 `PhotoBasicAdjustmentEngine`，覆盖 F-08 全部 8 大项（亮度、对比度、饱和度、曝光、色温、高光与阴影、锐化、暗角），全零参数时保证逐像素恒等，严禁引用未核实的 `CameraRawTables.bin`／`CameraRawShadows.bin`。
- 将基础调整接入 Compositor `FilterKind` / `FilterEdit` 实时预览与单步撤销提交管线（或统一 `PhotoEditingSession` 调色会话），支持实时更新画布预览、切换「对比原图」、单项复位、一键全部复位、取消无残留、应用后计入 1 条撤销记录并可完整撤销/重做与 `.comp` 保存重开。
- 在 `PhotoEditorView` 提供清晰中文「基础调色」滑杆面板（8 项参数与当前数值、对比原图开关、全部重置、取消与应用），同时保留既有曝光/饱和度快捷入口及无障碍标识确保已有测试 100% 兼容。
- 编写 L2 宿主像素级单测（验证全零恒等、8 项参数各自按预期方向显著改变目标像素统计——如亮度/曝光提亮、对比度拉大明暗差、饱和度 -100 去色、色温正值偏暖红/负值偏冷蓝、阴影提亮暗部/高光压暗亮部、锐化增强边缘梯度、暗角压暗四角且保持中心亮度——以及单项/全部重置、取消无撤销记录、应用后撤销/重做与 `.comp` 保存联动回忆）与 L3 原生 macOS UI 端到端测试及浅/深色截图验视。

**不做：**
- 不引入 LUT 滤镜预设（留给 T-0404）、文字/贴纸/涂鸦/马赛克（T-0405–T-0407）或高级导出质量与系统分享面板（T-0408）。
- 不启用任何联网模型下载或来源未核实的第三方查找表。

## 验收标准

- [x] AC1（8 项全离线精确渲染）：全零参数渲染与原图逐像素一致；亮度、对比度、饱和度、曝光、色温、高光、阴影、锐化、暗角每项在可控合成测试图上产生数学方向正确的像素变化，且全链路 100% 离线、零 `CameraRawTables.bin`/`CameraRawShadows.bin` 依赖。（L2：`PhotoBasicAdjustmentTests.testAllEightBasicAdjustmentsZeroIdentityAndDirectionalPixelEffects` 全部 8 大项含高光/阴影双向 sRGB 曲线实测全绿，且 `verify_t0403.py` 复核随包无未核实二进制）
- [x] AC2（实时预览、原图对比、重置与撤销）：打开基础调色后拖动滑杆实时刷新画布预览；切换「对比原图」临时显示未调色画面且不丢失当前参数；单项重置与一键全部重置恢复零值；取消调色不改变画布且不产生撤销记录；应用调色仅提交 1 条撤销记录，可完整撤销/重做并支持保存 `.comp` 重开与刷新回忆时间线。（L2：`PhotoBasicAdjustmentTests.testSessionLivePreviewCompareOriginalResetCancelUndoRedoAndProjectSave` 全绿）
- [x] AC3（原生 UI 闭环与外观）：原生 macOS 窗口从「基础调色」入口调节多项滑杆、切换原图对比、验证一键重置后重新调节并应用，保存工程并捕获浅色调色面板与深色调色结果两张原生截图并由人工审视；原图文件保持只读零修改。（L3：`PhotoBasicAdjustmentUITests` 108.12s 通过，已亲自打开审视 `BC4EFC20-9D3C-4BE5-9A2B-8BB9173E4D4D.png` 浅色 9 滑杆实时预览面板与 `4DF55FD9-0193-4196-A307-2221D60C3BC9.png` 深色应用后草稿恢复效果）
- [x] AC4（零回归与离线纯净）：既有全部 68 SwiftPM + 27 宿主 + 10 UI 用例零回归零跳过，Release 签名包保持 `arm64`、`minos 26.0`、空权限 `{}` 与零联网/零未核实二进制。（L0/L1/L2/L3：[run 46157076329](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46157076329) 108/108 全绿，`artifacts/photo-adjust/46157076329/windows-readback.txt` 全部通过）

## 实施要点

- **分支与基线**：基于已验收通过的 `codex/t-0402-photo-crop-orientation`（`d876ffdc85b5bb164de85fa26d3e31845422fe32`）新建隔离 worktree `artifacts/worktrees/t-0403-photo-basic-adjustments` 与分支 `codex/t-0403-photo-basic-adjustments`。
- **管线架构**：直接在 Compositor `FilterKind` 扩展 `.basicAdjustments`（或挂入 `FilterSettings.basicAdjustments`）复用其成熟的多线程异步预览、缩放代理与 `commitFilter()` 单步撤销框架，所有核心 Core Image 像素计算封装在 `app/ImageEngine/Adapter/PhotoBasicAdjustments.swift`，确保 `EditorCanvas` 原生呈现实时预览并支持 `isComparingOriginal`（通过切换 `filterEdit.preview` 实现零开销原图对比！）。
- **核心滤波器选型（全 Apple 原生 Core Image，零外部依赖）**：
  - 曝光：`CIExposureAdjust`（`inputEV`）
  - 亮度 / 对比度 / 饱和度：`CIColorControls`（`inputBrightness`、`inputContrast`、`inputSaturation`）
  - 色温：线性 sRGB 白平衡通道矩阵（`CIColorMatrix` 暖色增红减蓝 / 冷色减红增蓝，方向确定、跨 macOS 版本行为完全一致）
  - 高光 / 阴影：`CIHighlightShadowAdjust`（`inputHighlightAmount` / `inputShadowAmount`）与高光增益配合，确保双向调节均有清晰像素响应
  - 锐化：`CIUnsharpMask`（沿画布边延展避免黑边）
  - 暗角：`CIVignette`（`inputIntensity` + `inputRadius`，四角压暗而中心几乎不变）

## 需要用户提供 / 确认

- 无

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-28：`T-0402` 一次性全绿收口为 `done` 后滚动细化创建本卡并转为 `in-progress`（WIP = 1），基于 `codex/t-0402-photo-crop-orientation`（`d876ffdc`）启动实现。
- 2026-11-28：在分支 `codex/t-0403-photo-basic-adjustments` 首轮 [run 46154881861](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46154881861)（`c2460c09`）测出 Core Image `CIToneCurve` 在无色彩管理上下文中对 sRGB 暗部做线性转码导致阴影未提亮的真实缺陷；改为严格单调的 sRGB 一维曲线 LUT（`levels_apply`）并补全高光/阴影双向断言后，提交 `04dd2254e0dab6f4eb0cd957683856596a9ae77e` 于 [run 46157076329](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46157076329)（`xcode-27`，macOS 27.0.1 / Xcode 27.1 / Swift 6.4，耗时 23m18s）全绿零跳过：SwiftPM **68/68**、宿主 `AppMacTests` **29/29**、原生 UI `AppMacUITests` **11/11**（总计 **108/108**）。产物下载至 `artifacts/photo-adjust/46157076329/` 并经 `verify_t0403.py` 独立回读（`windows-readback.txt`）：签名 Release ZIP 8.84 MB（SHA-256 `9b946948c309e54fabed7862f0b7bba3ac08f251e0b0d0ff80aa502ae8c4b180`）、随包并实启 Mach-O 哈希一致（`1c5b636ed277827eff7b4d27c6d605af9bb540ffd42c075ff624677d4825065f`、`minos 26.0`、`arm64`、`entitlements: {}`，无任何 `CameraRawTables.bin`/`CameraRawShadows.bin`）；两张 960×640 原生截图（`BC4EFC20-9D3C-4BE5-9A2B-8BB9173E4D4D.png` 浅色 9 滑杆调色面板与 `4DF55FD9-0193-4196-A307-2221D60C3BC9.png` 深色应用后草稿恢复）已亲自打开核验无误。全部 AC 达标，收口为 `done`。
