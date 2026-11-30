---
id: T-0402
title: 照片裁剪、旋转、翻转与画幅比例
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac
features: F-07
depends: T-0401
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-28
---

# T-0402 · 照片裁剪、旋转、翻转与画幅比例

## 目标

在已完成融合的 Compositor 修图底座与 `PhotoEditingSession`／`PhotoEditorView` 上，补齐完整的 F-07 构图与方向工具：自由／原图／常见固定比例与自定义比例裁剪、裁剪框重置与取消、90° 顺逆时针无损旋转及水平／垂直翻转，保证每步可撤销／重做、不改动原图且保存后同步刷新回忆时间线。

## 背景与依据

- [PRD §3/F-07](../docs/product/prd.md)、[功能清单](../docs/product/features.md)、[交互流程 §7](../docs/product/ux-flows.md)、[模块边界](../docs/architecture/modules.md)、[T-0401](T-0401-photo-editor-foundation.md)、[T-0302](T-0302-edited-photo-memories.md)。

## 范围

**做：**
- 在 `app/ImageEngine/Adapter/` 增加 `PhotoCropAspect` 纯值模型，覆盖「自由」「原图比例」「1:1」「4:3」「3:4」「3:2」「16:9」「9:16」「2:1」以及「自定义（宽:高）」比例校验与居中整数像素裁剪框计算（复用 Compositor `CropGeometry` 与 `CanvasResizer`）。
- 在 `PhotoEditingSession` 补全比例切换、裁剪框重置、自定义比例校验（拒绝 `0`/负数/非法格式且不破坏当前状态）、90° 向左/向右旋转及水平/垂直翻转的无损操作与撤销/重做闭环。
- 在 `PhotoEditorView` 提供完整中文「裁剪与方向」面板（比例网格/菜单、自定义比例输入与实时报错提示、裁剪预览尺寸、`重置裁剪框`/`取消裁剪`/`应用裁剪`、左旋 90°、右旋 90°、水平翻转、垂直翻转及快捷键），支持浅色/深色外观。
- 编写 L2 宿主像素级单测（覆盖全部 9 种预设 + 自定义比例 + 4 象限非对称图的顺/逆旋转、4 次 90° 恒等复原、水平/垂直翻转像素校验与 2 次翻转恒等复原、撤销/重做及保存重开联动回忆）与 L3 原生 macOS UI 端到端测试及截图验视。

**不做：**
- 不引入基础调色 8 项（留给 T-0403）、滤镜 LUT（T-0404）、文字/贴纸/涂鸦/马赛克（T-0405–T-0407）或导出品质设置/系统分享面板（T-0408）。
- 不做任意角度斜向自由拉直重采样（本切片聚焦 F-07 裁剪、比例、90° 旋转与水平/垂直翻转）。

## 验收标准

- [x] AC1（比例与裁剪）：全部内置比例（自由、原图、1:1、4:3、3:4、3:2、16:9、9:16、2:1）与有效自定义比例（如 `5:4`）均按目标纵横比生成整数像素居中裁剪框，应用后导出与渲染像素尺寸精确匹配；非法自定义比例被拒绝并给出中文提示；裁剪取消不改画布且不新增撤销步。（L2：`PhotoCropOrientationTests.testAllAspectRatiosCustomRatioValidationAndCancelCommit` 覆盖全部 9 预设 + `5:4` + 6 类非法输入 + 重置/取消/应用/撤销/重做全绿）
- [x] AC2（四向无损旋转与翻转）：在四象限非对称合成图上验证向右 90°、向左 90°、水平翻转、垂直翻转后的实际渲染像素象限落位正确；连续 4 次同向 90° 旋转、1 次右旋+1 次左旋、连续 2 次水平翻转与连续 2 次垂直翻转均精确复原原始像素与尺寸，每一步均可独立撤销与重做。（L2：`PhotoCropOrientationTests.testFourWayLosslessRotationAndFlipPixelQuadrantsAndProjectPersistence` 逐象限 RGB 采样与全图 RGBA 字节恒等断言全绿）
- [x] AC3（工程保存、回忆联动与 UI 闭环）：裁剪与翻转/旋转组合后保存 `.comp` 工程并重开，像素尺寸与方向像素一致，且触发回忆时间线更新；原始输入照片文件字节保持零修改；原生 macOS 窗口完整走通裁剪比例切换、取消、应用、左旋、垂直翻转、撤销/重做，并捕获浅色裁剪框与深色方向变换原生截图由人工审视。（L2 + L3：`PhotoCropOrientationUITests` 92.60s 通过，已亲自打开审视 `0FA2E4CD-D8A7-46F1-ADC9-C6B0D7278643.png` 浅色 16:9 裁剪框与 `316D74F8-1265-43DA-8F3D-CD1736AF85AA.png` 深色 300×375 旋转翻转结果）
- [x] AC4（零回归与离线纯净）：既有全部 68 SwiftPM + 25 宿主 + 9 UI 用例零回归零跳过，Release 签名包保持 `arm64`、`minos 26.0`、空权限 `{}` 与零联网/零未核实二进制。（L0/L1/L2/L3：[run 46152170414](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46152170414) 105/105 全绿，`artifacts/photo-crop/46152170414/windows-readback.txt` 全部通过）

## 实施要点

- **分支与基线**：基于已验收通过的 `codex/t-0302-edited-photo-memories`（`20986ce345349ec8b80922c153b5127b40ae6d44`）新建隔离 worktree `artifacts/worktrees/t-0402-photo-crop-orientation` 与分支 `codex/t-0402-photo-crop-orientation`。
- **比例计算隔离**：`PhotoCropAspect` 与 `PhotoCropAspect.centeredRect(in:)` 统一放在 `app/ImageEngine/Adapter/PhotoCropAspect.swift`，调用 Compositor `CropGeometry.ratio`／`CropGeometry.snapped` 并保证输出矩形完全落在画布 `[0, width] × [0, height]` 内（修复原有 `changeCropRatio()` 未钳制到画布边界的问题）。
- **无损方向操作**：直接复用 `EditorSession.rotateCanvas(clockwise:)` 与 `EditorSession.flipCanvas(horizontally:)`，两者仅变换图层几何与画布尺寸而不重采样像素，且每次调用自动写入单条撤销历史。
- **UI 交互与辅助功能**：保持所有新增控件有稳定中文文案与 `accessibilityIdentifier`（如 `photo-editor-crop-ratio-*`、`photo-editor-rotate-left`、`photo-editor-flip-v`、`photo-editor-crop-reset`、`photo-editor-crop-custom-input`、`photo-editor-crop-custom-apply`），并保留已有 `photo-editor-crop-square`/`photo-editor-crop-wide`/`photo-editor-rotate`/`photo-editor-flip-h` 标识确保已有 `PhotoEditorUITests` 与 `PhotoMemoryUITests` 100% 兼容。

## 需要用户提供 / 确认

- 无

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-28：`T-0302` 验收收口为 `done` 后滚动细化创建本卡并转为 `in-progress`（WIP = 1），基于 `codex/t-0302-edited-photo-memories`（`20986ce34534`）启动实现。
- 2026-11-28：在分支 `codex/t-0402-photo-crop-orientation`（提交 `d876ffdc85b5bb164de85fa26d3e31845422fe32`）一次性通过 [run 46152170414](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46152170414)（`xcode-27`，macOS 27.0.1 / Xcode 27.1 / Swift 6.4，耗时 20m57s）：SwiftPM **68/68**、宿主 `AppMacTests` **27/27**、原生 UI `AppMacUITests` **10/10**（总计 **105/105** 零跳过）。产物已下载至 `artifacts/photo-crop/46152170414/` 并完成独立回读（`verify_t0402.py` 全绿，`windows-readback.txt`）：签名 Release ZIP 8.79 MB（SHA-256 `743a2444acb2ad8dba68ba6676b5b9ab1f92b8f4f257e63dd225c2c7f8cc22fd`）、随包并实启 Mach-O 哈希一致（`53cbf09ad1f5e9f2c77c7c3b64c13f65629f39c293e3f5cb3525263342201017`、`minos 26.0`、`arm64`、`entitlements: {}`）；两张 960×640 原生截图（`0FA2E4CD-D8A7-46F1-ADC9-C6B0D7278643.png` 浅色 16:9 裁剪叠加框与 `316D74F8-1265-43DA-8F3D-CD1736AF85AA.png` 深色 300×375 旋转翻转结果）已亲自打开审视无误。全部 AC 达标，收口为 `done`。
