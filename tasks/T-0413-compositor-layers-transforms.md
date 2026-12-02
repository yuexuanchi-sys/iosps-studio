---
id: T-0413
title: 图层管理、非破坏变换与裁剪
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac
features: F-07, F-31
depends: T-0412, T-0402
verify: L0,L2,L3
owner: AI
updated: 2026-12-01
---

# T-0413 · 图层管理、非破坏变换与裁剪

## 目标

恢复完整图层管理和非破坏变换，并把既有裁剪快捷操作接回上游实现。

## 对应源码

`app/ImageEngine/Compositor/UI/LayersPanel.swift`、`UI/NativeLayerList.swift`、`UI/LayerAppearanceControls.swift`、`UI/BlendModePicker.swift`、`UI/TransformInspector.swift`、`UI/CropControls.swift`、`Document/Crop.swift`、`Document/CanvasRotation.swift`、`Document/LayerAlign.swift`、`Document/LayerFlip.swift`、`Document/LayerMerge.swift`、`Document/LayerGroups.swift`、`Document/LayerAppearance.swift`、`Document/Distort.swift`、`Document/LayerDistances.swift`、`app/Apps/Mac/CompositorWorkspaceCommands.swift`、`app/ImageEngine/Adapter/PhotoCropAspect.swift`。

## 实施顺序

1. 接回上游的增删、复制、重命名、嵌套、拖排序、显隐、混合、不透明度、合并与跨层复制入口。图层属性、菜单与画布沿用同一上游树。
2. 恢复对齐、分布、多层和编组变换、精确值、自由扭曲、吸附和非破坏缩放。区分画布旋转翻转与所选图层旋转翻转。
3. 用 T-0402 已有比例、EXIF 和方向用例校对裁剪。把常用及自定义比例映射到上游裁剪参数；保留上游尺寸、裁剪和历史行为。

## 验收标准

- [x] AC1　用三个带不同透明边缘的图层建组、改混合模式和组不透明度、移动层序。重开 `.comp` 后对照层级、模式、颜色以及合并前后撤销。
- [x] AC2　缩小再放大恢复源清晰度；多层对齐／分布、精确平移旋转及组选中可从 UI 操作。对比工程结构和全尺寸 PNG。
- [x] AC3　复跑用户已有全部裁剪比例与方向回归，含自定义比例、90° 四次回原、左右及上下翻转、带 EXIF 输入和一步撤销。完成浅深色图层面板验视。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。按本卡的原编号和验收目标执行。

### 交付物与检查

| 验收项 | 实际入口与检查 |
|---|---|
| AC1 | 补齐 `CompositorWorkspaceCommands` 中「图层」菜单的新建空白层（`⇧⌘N`）、新建编组、通过拷贝的图层/复制（`⌘J`）、重命名、显隐、删除、移出编组、上移/下移一层（`⌘]`/`⌘[`）及动态合并（`⌘E`），保留双语命令搜索别名与可重绑注册。宿主测试 `CompositorLayersTransformsTests` 使用三张带不同透明边缘的图层验证建组、嵌套、全部 24 种 `LayerBlendMode` 与组不透明度传递、层序移动、重命名、显隐、`.comp` 保存重开像素/结构一致及三种合并（Merge Down / Merge Layers / Merge Group）前后像素与撤销恢复。 |
| AC2 | 补齐「图层」菜单的自由变换（`⌘T`）、水平/垂直翻转图层、对齐（6 向）与分布（4 向）子菜单，以及「显示」菜单的「图层距离」。宿主测试验证非破坏缩小至 10% 再放大回 100% 保持原始源像素字节一致、多层与编组变换、6 向对齐 / 4 向分布（画布/多层/选区目标）、自由扭曲（`DistortWarp`/`commitDistort`）提交与撤销重开、图层距离标尺读数、图层翻转与画布翻转差异以及全尺寸 PNG 导出与 `.comp` 结构比对。原生 UI 测试 `CompositorLayersTransformsUITests` 从正常入口验证图层建组/混合模式/组不透明度/精确变换输入框/对齐面板操作。 |
| AC3 | 补齐「图像」菜单的画布大小（`⌥⌘C`）、图像大小（`⌥⌘I`）、裁切透明边及水平/垂直翻转画布；修复 `Crop.swift` 中 `changeCropRatio()` 对竖屏比例超出画布高度的边界越界缺陷（复用 `PhotoCropAspect.centeredCropRect`），在 `CropControls.swift` 补齐 `3:2`、`2:1` 预设、`Reset` 按钮与 `PhotoCropAspect.normalizedCustomRatio` 自定义校验。宿主测试复跑全部 10 项比例（含 `2.39:1` 及 T-0402 全部比例）、合法/非法自定义比例、重置/取消（零撤销）、应用/撤销/重做、90° 顺逆时针与四次回原、水平/垂直双翻回原、带 EXIF Orientation 6 的真实 JPEG 导入及原件只读保护，并覆盖 `CanvasSize`/`ImageSize`/`ImageTrim`。原生 UI 测试采集浅深色 960×640 图层面板与变换/裁剪界面截图并亲自打开验视。 |

## 进度日志

- 2026-12-01　T-0412 全量及独立验收完成后，从收口提交 `c8e68957a01be852654a8bb049130b7b81d9af4f` 建立 `codex/t-0413-compositor-layers-transforms` 隔离工作树，按原编号迁入正式任务卡。代码核查确认上游 `LayersPanel`、`NativeLayerList`、`LayerAppearanceControls`、`BlendModePicker`、`TransformInspector`、`CropControls` 及文档引擎均已在树内，真实缺口集中在三处：① `CompositorWorkspaceCommands` 尚未接入 `图层`（新建空白层/复制/重命名/显隐/删除/移出组/上下移/自由变换/图层翻转/对齐/分布/合并）、`图像`（画布大小/图像大小/裁切透明边/翻转画布）与 `显示`（图层距离）菜单命令及快捷键注册；② `CropControls` 缺少 T-0402 的 `3:2` 与 `2:1` 比例预设及 `Reset` 入口；③ `Crop.swift` 的 `changeCropRatio()` 仅按宽度除以比例计算高度，在横图切换竖向比例（如 `3:4`、`9:16`）时会超出画布上下边界，需复用 `PhotoCropAspect.centeredCropRect` 保持居中在画布内。
- 2026-12-01　补齐 `CompositorWorkspaceCommands` 的图层、图像、显示菜单命令与双语搜索别名及快捷键重绑注册；修复 `Crop.swift` 居中比例裁剪并添加 `resetCrop()` / `setCustomCropRatio(_:)`；在 `CropControls.swift` 补齐 `3:2`、`2:1`、`Reset` 与自定义比例校验；新增 `CompositorLayersTransformsTests`（含 L-04 折叠展开/取消编组/新建空组）、`CompositorTransformGeometryTests`、`CompositorLayersTransformsUITests`（修正 `.tableRows` 与 `@MainActor` 并发安全等待），扩展 `PhotoCropOrientationTests`（含 EXIF Orientation 6、九点锚定底右扩画与 `topLeftPixelColor` 边色修边），并在 `.github/workflows/ci.yml` 接入 T-0413 定向预检与 `compositor-layers` 证据导出。
- 2026-12-01　候选 `d0e03788cd8b63b304cc34171f85cdebd788e865` 推送后，定向预检 [run 46663942392](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46663942392) 一次性通过（73 SwiftPM + 15 T-0413 宿主 + 3 T-0413 原生 UI，日志归档于 `artifacts/compositor-layers/46663942392/`）；同一精确 SHA 派发全量验收 [run 46666318661](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46666318661) 172/172 一次性全绿通过（73 SwiftPM + 70 AppMac 宿主 + 29 原生 UI，零失败、零跳过）。已完成独立回读脚本 `artifacts/compositor-layers/verify_t0413.py` 校验、全部 4 张 960×640 原生截图亲自打开验视、签名 Release ZIP 与实启 Mach-O 核对及自查清单核验（无占位/TODO/未登记依赖，仓库检查 0 error / 0 warning），自查通过。

## 验收记录

候选 `d0e03788cd8b63b304cc34171f85cdebd788e865` 使用 Xcode 27.1 运行 [全量 run 46666318661](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46666318661)，SwiftPM 73/73（59 XCTest + 14 Swift Testing）、AppMac 宿主 70/70、原生 UI 29/29（共 172 项，零失败、零跳过）。

| 验收项 | 操作及结果 | 依据 |
|---|---|---|
| AC1 | 三张带不同透明边缘（0.5 / 0.25 / 0.75）的合成图层完成两级嵌套编组、改名、层序移动、全部 24 种 `LayerBlendMode` 数值核对、组不透明度乘法传递（0.5×0.5=0.25）、折叠展开/取消编组/新建空组/复制/移出/删除与撤销；保存 `nested.comp`（v22，96×64，5 条记录含 2 组，清单 SHA-256 `0338513ee1dd79cfb7f5a412b5539e60c95a7db83deff17a4d69f1007b6ce8dc`）重开后层级、源图像像素及复合 PNG（SHA-256 `de773a5e169b2043890000a7934a9f7eb0d372298afa3ddddd03acc1974c927d`）逐字节一致；Merge Group、Merge Down、Merge Layers（三份复合 PNG 均为 `05208aed41a613bc5647d3fd34df4b2f92519db3788b622a32ebc311a75d37fd`）前后像素及撤销/重做结构一致。原生 UI 验证 `Sun` 切 `Multiply`、`⌘]` 上移、`⌘G` 建 `Folder 1`、组不透明度 `70%`、另存重开深色外观及 `⌘E` 合并与 `⌘Z` 恢复 4 行。 | `CompositorLayersTransformsTests`（4 项）、`CompositorLayersTransformsUITests/testGroupBlendOpacityOrderAndMergeAfterReopen`（run `46666318661`）。 |
| AC2 | 宿主验证缩小至 10% 保存重开后再放大回 100% 与原源像素及全尺寸导出逐字节一致；多层小数平移、编组 `37.5°` 旋转保持成员关系与源像素；画布/多选/选区三种目标下 6 向对齐与 4 向分布（区分中心与间距）；移动与 `⌘` 悬停图层距离标尺读数及邻层吸附；自由扭曲（`DistortWarp`/`commitDistort`）提交、撤销、重做与 `.comp` 重开像素一致；图层翻转与画布翻转轴向和作用范围区分。原生 UI 通过 `alignLayersButton` 完成顶对齐与水平居中分布，保存 `Aligned.comp` 验证 `[10, 83, 156]`，编组后 `⌘T` 在变换输入框设 `X=24`、`°=15` 并点击 `Apply`，保存 `Turned.comp` 核对 3 子层旋转 `15°` 与中心坐标 `(97, 20)`。 | `CompositorTransformGeometryTests`（7 项）、`CompositorLayersTransformsUITests/testAlignDistributeAndTransformGroupedLayers`（run `46666318661`）。 |
| AC3 | 宿主复跑 T-0402 全部 9 项预设比例及 `2.39:1`（横图切竖比 `3:4`/`9:16` 严格居中在画布内）、合法/非法自定义比例（拒绝非法并保留当前框）、重置/取消（零撤销）、应用/撤销/重做、90° 顺逆时针与四次回原、水平/垂直双翻回原、带 EXIF Orientation 6 的真实 JPEG 导入及原件只读；覆盖中心与底右（anchor 8）白边 `CanvasSize`、透明与 `topLeftPixelColor` 边色 `ImageTrim` 及 `ImageSize`（40×30 @ 144 PPI）5 步撤销回原。原生 UI 从 `Crop` 验证 `3:2`/`2:1`/`3:4` 预览、`Reset`、`Custom…` 拒 `4:0` 接 `4:5`（`160 × 200 px`）、应用裁剪与 `⌘Z` 回 `320 × 200 px`。 | `PhotoCropOrientationTests`（4 项）、`CompositorLayersTransformsUITests/testCropRatioPreviewApplyAndUndo`（run `46666318661`）。 |

已亲自打开并验视全部 4 张 960×640 原生 PNG 截图：
- 浅色图层面板 `artifacts/compositor-layers/46666318661/compositor-layers/ui-groups/57B45AC2-8898-42D2-A160-F05D32269756.png`（SHA-256 `ec131493aab7756ab92c8eba7a9d29f7b2a04c1c0749662374496bb4dd3a823d`）：浅色标题与文档栏清晰，`Folder 1` 展开缩进显示 `Sun`/`Hills`/`Lake`、`Opacity 70 %`、`Blend` 依编组语义禁用，画布中 `Sun` 以 `Multiply` 叠加于 `Lake` 并呈现 70% 组透明度与蓝色变换框。
- 深色图层面板 `artifacts/compositor-layers/46666318661/compositor-layers/ui-groups/856C7D6D-EFE8-43D5-A5DB-A3F08D4BB836.png`（SHA-256 `a843690b63252f14c2b2cf87819dd8169cdb5cf71af3ea08be3f90fbc81f0ac2`）：独立进程深色外观从磁盘重开 `Grouped.comp`，选中 `Folder 1` 蓝色高亮、`70 %` 不透明度与混合渲染完全还原。
- 编组精确变换 `artifacts/compositor-layers/46666318661/compositor-layers/ui-transform/DD7844CD-B925-4DD5-8AA9-CF8BCBFA42CE.png`（SHA-256 `aac6e086d5f44860839b1f213f72af515b5b95b4c480f6d363663a3a96f62deb`）：顶部栏显示 `° 15` 焦点输入、`Sampling: High quality`、翻转按钮、`Align`、`Cancel`/`Apply`，画布呈 15° 实时旋转蓝色变换框，右侧图层面板在待提交变换期间正确置灰。
- 裁剪预设与自定义比例 `artifacts/compositor-layers/46666318661/compositor-layers/ui-crop/AFCDF8E3-56C6-422D-85CE-6AB7E209439E.png`（SHA-256 `085952e5daa6f64393657c258e6de83d2f766647e0ef19b7661fb18abce07d4a`）：顶部裁剪栏完整呈现 `Ratio: 4:5`、`160 × 200 px`、`Reset`、`Cancel`、`Apply Crop`，画布内三分线裁剪框严格居中且外侧遮罩与手柄清晰。

已下载并独立核对 `artifacts/compositor-layers/46666318661/IOSPS.app.zip`（10,580,383 字节，SHA-256 `15588382ffb52152f0136382edd78faab73d38676392d7172510e4f3fc3848cc` 与随包 `.sha256` 一致）：arm64、部署下限 macOS 26.0（`Info.plist` 与 `vtool` 一致）、ad-hoc 签名（1743 页、50 个资源封印）、空 entitlements `{}`、无测试夹具/Sparkle/未核权二进制；解包 Mach-O SHA-256 `5b1a1ac11cb60a0d2d4673ec3b8d760c8d5375fe0e66ee6ad1499546181b149e` 与 `--compositor-workspace` 实启记录一致。独立回读脚本与清单保存于 `artifacts/compositor-layers/verify_t0413.py` 及 `artifacts/compositor-layers/46666318661/windows-readback.txt`。本地 `git diff --check` 与 `python tools/check_repo.py` 均为 0 error、0 warning。

### 2026-12-01 · 界面中文化与易上手审计对齐记录

- 本切片已完成图层编组／24 种混合模式／合并、非破坏自由变换／扭曲／对齐分布与裁剪几何引擎及系统菜单恢复（维持 `done` 历史证据）。
- 审核确认遗留项：`CropControls`（`Crop / Ratio / Free / Canvas / Reset / Cancel / Apply Crop`）、`TransformInspector`（`Sampling / Align / Apply`）、`LayersPanel` 与 `BlendModePicker`（`Layers / Blend / Normal / Opacity`、24 种英文混合模式名、默认新建名 `Layer 1 / Folder 1`）、`CanvasSizeSheet`／`ImageSizeSheet`／`TrimSheet` 弹窗及底部提示仍为上游硬编码英文；且图层底部为无文字暗语图标、自由扭曲需背 `⌘+拖角`。上述全中文汉化、24 种混合模式中文用途分组、免修饰键「斜切扭曲」显式按钮、图层页脚直观中文提示及测试选择器迁移已统一划归 [T-0421](../docs/workflow/compositor-task-drafts/T-0421-compositor-chinese-quick-workspace.md) 执行，并由 [T-0430](../docs/workflow/compositor-task-drafts/T-0430-compositor-release-cutover.md) 终审。
