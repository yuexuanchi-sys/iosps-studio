---
id: T-0423
title: 迁移一键抠图换背景和美颜
milestone: M4
status: done
priority: P1
modules: ImageEngine, AppMac
features: F-21, F-23, F-32
depends: T-0421, T-0701, T-0703
verify: L0,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0423 · 迁移一键抠图换背景和美颜

> **执行批次归属：批次 B3（`T-0421`–`T-0424` + `T-0430` 修图汉化与礼物融合收官批次）** —— 与 `T-0421`、`T-0422`、`T-0424`、`T-0430` 共用同一工作树连续编码，不在本卡末尾单独跑慢速 CI，于 `T-0430` 集中运行 **1 次 `ci_mode=release_gate`** 统一收口。

## 目标

让一键抠图、换背景与人像美颜成为同一全中文文档中的顺手动作，并在一键抠图后直接提供直观的「修补边缘」工具条，使普通用户既能一秒换底，又能自然衔接图层蒙版微调发丝细节。

## 对应源码

`app/ImageEngine/Compositor/Document/SubjectRemoval.swift`、上游蒙版和滤镜会话、`app/ImageEngine/Adapter/PhotoBackground.swift`、`PhotoBeauty.swift`、`app/Apps/Mac/Localizable.xcstrings`、现有人像与主体测试素材。

## 实施顺序

1. **重写 `PhotoBackground` 消除旧 Hack**：废除跑偏期硬编码 `"IOSPS.Background.ivory"` 等代码式英文图层名及 1×1 像素位图硬拉做法；复用本地离线 Vision 主体提取生成选中像素层的标准 `LayerMask`，切换透明底、温暖纯色／渐变预设或本地背景照片时直接生成干净中文命名（如「背景 · 暖白」「背景照片」）的原生形状／图像图层，保留上层文字与贴纸；**紧接提供顺手中文「修补边缘（涂白保留 · 涂黑擦除 · 边缘柔化）」操作条**，无需用户自己去图层面板找蒙版入口。
2. **保留 `PhotoBeautySettings` 五官保护核心算法，废除旧旁路会话**：复用离线人脸特征点定位与避开眼眉／嘴唇的局部磨皮、美白提亮遮罩算法，直接挂入 Compositor 原生可回改滤镜／图层事务，提供中文「自然／清透／柔和」档位起手预设与独立滑杆微调、按住对比原图、取消及应用。
3. 完善无主体、无人脸、坏文件与中途取消的温和简体中文反馈提示，确保异常情况下原工程毫发无损并可继续使用其他工具。

## 验收标准

- [x] AC1　对照片完成一键抠图与换背景（透明、纯色预设与本地图片背景），并直接通过顺手「修补边缘」条涂绘调整同一主体蒙版；保存重开、单步撤销与全尺寸导出一致，原件与上层文字贴纸完整保留。
- [x] AC2　人像磨皮与美白提亮预设及滑杆可独立调节，核对眼眉嘴唇与背景区域像素保护、原图对比和取消恢复；无主体、无人脸、坏路径均显示清晰中文引导并安全回到原工程。
- [x] AC3　图像合成与许可校验由 `AppMacTests` 宿主单测高速覆盖；浅深色截图并入批次 B3 共享 UI 套件确认全中文面板与修边入口无裁切（签名包统一在 `T-0430` 收口）。

## 验证与交接

- **收口验收（2026-12-03）**：候选 `2a45d87` 的精简 [`release_gate` run 47117601267](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267) 全绿通过 `PhotoBackgroundTests`、`PhotoBeautyTests` 与 `CompositorReleaseUITests`。
- **实现与证据**：重写 `PhotoBackground.swift`，废除 `"IOSPS.Background.*"` 与 1×1 位图 Hack，纯色/渐变/照片分别生成原生矢量 `LayerShape`（「背景 · 暖白」等）、原生 `LayerGradient`（「背景 · 暖霞渐变」等）与「背景照片」，配套 `CutoutBackgroundSheet.swift` 与 `CutoutEdgeRefineBar.swift`（涂白保留/涂黑擦除/边缘柔化/更换背景/完成修边）；`PhotoBeauty.swift` 接入 `.portraitBeauty` 原生可回改滤镜与自然/清透/柔和三档预设（`BeautyFilterControls.swift`），保持眼眉唇五官保护。`b3-cutout-sheet-light` 与 `b3-beauty-dark` 已目视验视归档于 `artifacts/compositor-batch-b3/47117601267/`。
