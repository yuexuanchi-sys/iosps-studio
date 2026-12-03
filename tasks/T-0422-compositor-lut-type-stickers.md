---
id: T-0422
title: 迁移原创 LUT、中文文字与礼物贴纸
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac, Assets
features: F-09, F-10, F-11, F-32
depends: T-0421, T-0404, T-0405, T-0406
verify: L0,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0422 · 迁移原创 LUT、中文文字与礼物贴纸

> **执行批次归属：批次 B3（`T-0421`–`T-0424` + `T-0430` 修图汉化与礼物融合收官批次）** —— 与 `T-0421`、`T-0423`、`T-0424`、`T-0430` 共用同一工作树连续编码，不在本卡末尾单独跑慢速 CI，于 `T-0430` 集中运行 **1 次 `ci_mode=release_gate`** 统一收口。

## 目标

在全中文、易上手特化后的 Compositor 工作区中，将 12 套原创 LUT 滤镜、一键中文花字／祝福文字样式与 12 枚生日贴纸无缝融入原生工具与图层，让用户点选预设即可出效果，又能随时用完整图层工具深度调整。

## 对应源码

`app/ImageEngine/Adapter/PhotoFilterPreset.swift`、`PhotoTextStyle.swift`、`PhotoSticker.swift`、上游滤镜会话、画布内文字工具（`TypeControls.swift`／`InlineTextEditor.swift`）和图层导入入口、现有 LUT／贴纸资源与许可、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. **保留 12 套 `.cube` LUT 资产，废除旧一次性旁路包装**：将 `PhotoFilterPreset` 与 `ParsedCubeLUT` 直接改造成 Compositor 原生可回改滤镜层（带实时缩略图与中文名称的滤镜画廊、强度滑杆、一键原图对比、取消和提交），不再沿用旧 `PhotoEditingSession` 的临时草稿状态。
2. **保留离线安全中文字体表 `InstalledPhotoFonts` 与配色板，彻底废除旧画布外输字与死锚点包装**：淘汰旧 `PhotoTextConfiguration` 上／中／下固定锚点与 `ActiveTextDraft`，直接改造成 Compositor 原生画布内直排文字工具（`InlineTextEditor`）＋原生 `LayerEffects`（描边与投影）的一键中文花字／祝福样式预设，点一下即可在画布直接打字和自由拖拽，同时兼容旧 `.comp` 文字层重开。
3. **保留 12 枚原创生日贴纸 PNG 资产，废除旧 `ActiveStickerDraft` 五向死锚点**：点击贴纸直接在画布中心创建干净中文命名（如「贴纸 · 生日蛋糕」）的标准原生图层并激活自由缩放／旋转变换框，支持透明度、混合模式与层序调整，兼容旧贴纸图层重开编辑。

## 验收标准

- [x] AC1　在同一全中文工作区预览 12 套 LUT 缩略图，用代表色板核对强度滑杆、原图对比、取消和应用（支持作为可回改滤镜层再次调整），对照代理预览和全尺寸输出；回读每个随包资源哈希。
- [x] AC2　一键套用中文文字样式预设并在画布输入多行中文与表情，验证字体、描边、阴影及文本框移动；点选添加生日贴纸后直接在画布与图层面板完成缩放、旋转、混合与重排，全流程界面均为简体中文。
- [x] AC3　新旧文字与贴纸装饰层保存重开后仍可继续编辑；一次操作对应一项撤销历史，撤销／重做和全分辨率渲染通过原生交互及浅深色实窗截图验视。

## 验证与交接

- **收口验收（2026-12-03）**：候选 `2a45d87` 的精简 [`release_gate` run 47117601267](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267) 全绿通过 `PhotoFilterPresetTests`、`PhotoTextToolTests`、`PhotoStickerTests`、`CompositorAdjustmentsEffectsTests` 与 `CompositorReleaseUITests`。
- **实现与证据**：`AdjustmentKind.lutFilter` 升格为原生实时可回改调整层（`LUTFilterControls.swift` 含 12 套实时缩略图画廊、强度滑杆、原图对比与恢复原图）；新增 6 套中文庆生花字预设 `PhotoTextStylePreset` 驱动原生 `LayerTextStyle` + `LayerEffects`；`PhotoStickerSheet.swift` 4×3 棋盘格贴纸库直接插入「贴纸 · <中文名>」原生图层。签名包已核对随包 12 份 `.cube` 与 12 枚透明 PNG，`b3-lut-panel-light`、`b3-stickers-light`、`b3-workspace-light-960x640` 已目视通过，归档于 `artifacts/compositor-batch-b3/47117601267/`。
