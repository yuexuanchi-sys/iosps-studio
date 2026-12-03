---
id: T-0424
title: 迁移生日模板、贺卡和拼图
milestone: M4
status: done
priority: P1
modules: TemplateKit, ImageEngine, AppMac, Assets
features: F-22, F-24, F-32
depends: T-0422, T-0702
verify: L0,L1,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0424 · 迁移生日模板、贺卡和拼图

> **执行批次归属：批次 B3（`T-0421`–`T-0424` + `T-0430` 修图汉化与礼物融合收官批次）** —— 与 `T-0421`–`T-0423`、`T-0430` 共用同一工作树连续编码，不在本卡末尾单独跑慢速 CI，紧接进入 `T-0430` 切换默认入口并删除旧修图实现后集中运行 **1 次 `ci_mode=release_gate`** 统一收口。

## 目标

将四套生日海报／贺卡模板与三种拼图布局（九宫格网格／自由拼贴／长图拼接）迁入全中文完整工作区，提供「选模板→点槽位换照片→双击改祝福词」的超低门槛体验，同时底层生成标准多图层工程供随时自由深加工。

## 对应源码

`app/Sources/TemplateKit/BirthdayPrintTemplate.swift`、`PhotoCollageLayout.swift`、`app/ImageEngine/Adapter/PhotoPrintTemplate.swift`、`PhotoCollage.swift`、`app/Apps/Mac/Localizable.xcstrings`、上游工作区与原图层构建逻辑。

## 实施顺序

1. **保留四套原创模板 JSON 几何规范，重写 `PhotoPrintTemplate` 装配逻辑**：彻底废除 `"IOSPS.PrintDecoration.paper"` 等代码式英文图层名，以及旧 `PhotoLayoutLayers.cover()` **直接 `cropping` 破坏性裁掉原图边缘像素**的做法！改为新建独立项目标签，生成干净中文命名（「相纸底色」「相框装饰」「模板照片」「标题文字」「祝福正文」「装饰贴纸」）的原生矢量形状／完整原图＋原生蒙版／剪贴构图框／画布内可编辑文字层，支持槽位一键「更换照片」以及在相框内随时无损拖拽缩放重调构图。
2. **保留 `PhotoCollageLayout` 纯几何算法，重写 `PhotoCollage` 非破坏多图层装配**：废除 `"IOSPS.CollageDecoration.*"` 代码名与破坏性裁图；在完整工作区内提供中文拼图向导（支持 2–9 张网格、自由拼贴与竖向／横向长图，直观调节照片顺序、间距与背景色），确认后生成保留每张照片完整原图与独立构图蒙版的标准 `.comp` 工程。
3. 保证预览与未提交阶段随时可取消，不污染当前正在修的源照片工程；每个新建模板／拼图作品按独立稳定 ID 接入保存与回忆时间线规则，兼容历史已存旧模板工程打开。

## 验收标准

- [x] AC1　四套生日海报／贺卡模板逐一从中文画廊打开，完成槽位一键换照片、双击修改中文祝福词、移动贴纸并在专业图层面板继续编辑；与旧工程等价样本核对尺寸和版式位置一致。
- [x] AC2　拼图的 2–9 张、自由布局边界和最长宽高限制通过 L1；通过中文界面实测照片增删重排、间距背景调节、三种布局切换与取消；生成的 `.comp` 保存重开后各照片仍为独立可调图层。
- [x] AC3　源照片工程校验和与编辑状态保持不变，新建模板／拼图作品保存后拥有独立回忆 ID，导出 PNG 尺寸与复合像素可回读；浅深色实窗截图核验全中文模板与拼图面板无截断。

## 验证与交接

- **收口验收（2026-12-03）**：候选 `2a45d87` 的精简 [`release_gate` run 47117601267](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267) 全绿通过 `TemplateKitTests`（含新增 `horizontalLong` 横向长图 L1 几何单测）、`PhotoPrintTemplateTests`、`PhotoCollageTests` 与 `CompositorReleaseUITests`。
- **实现与证据**：重写 `PhotoPrintTemplate.swift` 与 `PhotoCollage.swift`，废除 `"IOSPS.PrintDecoration.*"`/`"IOSPS.CollageDecoration.*"` 代码名与破坏性裁剪，生成原生矢量「相纸底色」「相框装饰」「照片画框」「拼图底色」「拼图画框 N」并以 `maskSourceID` 剪贴完整原图，支持独立标签隔离与 `replaceActiveFramedPhoto` 槽位换图；新建 `BirthdayTemplateSheet.swift` 与 `PhotoCollageSheet.swift`（4 种布局、自适应亮度对比度预览框）。`b3-templates-light`、`b3-template-result-light` 与 `b3-collage-dark` 已目视验视归档于 `artifacts/compositor-batch-b3/47117601267/`。
