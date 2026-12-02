---
id: T-0416
title: 调色、滤镜与图层效果
milestone: M4
status: in-progress
priority: P0
modules: ImageEngine, AppMac
features: F-08, F-31
depends: T-0415, T-0403, T-0404
verify: L0,L2,L3
owner: AI
updated: 2026-12-01
---

# T-0416 · 调色、滤镜与图层效果

## 目标

恢复所有已登记的上游调整、滤镜和图层效果，并归并新手快速调色与专业调色逻辑。

## 背景与依据

- [恢复计划](../docs/workflow/compositor-restoration-plan.md)、[能力矩阵 CF-01–CF-36／I-02](../docs/product/compositor-capability-matrix.md)、[PRD F-08／F-31](../docs/product/prd.md)、[修图交互](../docs/product/ux-flows.md)及[模块卡](../docs/architecture/modules.md)。
- 继承 [T-0415](T-0415-compositor-paint-retouch-type.md) 收口 `0db96e005e9668b006701a0049d5f22408fdb22a`。旧合成基准取自 [T-0403](T-0403-photo-basic-adjustments.md) 和 [T-0404](T-0404-photo-lut-filters.md)，短片基准见 [T-0502](T-0502-photo-movie-renderer.md) 及 [T-0506](T-0506-memory-movie-templates-and-flow.md)。

## 对应源码

`app/ImageEngine/Compositor/UI/FilterSheet.swift`、`Document/Filters.swift`、`Document/AdjustmentEditing.swift`、`Document/Curves.swift`、`app/ImageEngine/Adapter/PhotoBasicAdjustments.swift`、`PhotoFilterPreset.swift`、短片 LUT 调用点。

## 实施顺序

1. 按矩阵恢复原调整图层、滤镜层和图层效果入口，保留选择范围、预览、取消、重做及重复上次滤镜。RAW 与体积光验收由 T-0417、T-0418 承接。
2. 逐个映射 T-0403 的八项快捷控制，先使用上游调整。没有等价操作的参数只补单一算子，依据旧样本保留 sRGB 高光阴影预期。
3. 核对保存过的旧参数、原图对比和滤镜结果。保证 T-0404 现有公共接口和短片产物可回归，重复实现通过迁移验证后才清理。

## 验收标准

- [ ] AC1　上游矩阵中本片所有调色、效果和滤镜有入口与测试证据。用色阶、曲线、色彩平衡、模糊及图层描边样例验证遮罩、选区限制、重新调整和撤销。
- [ ] AC2　T-0403 八项分别预览、重置和应用；对比标准 sRGB 灰阶与高光样本、旧工程的合成图和参数。记录必要的像素容差及原因。
- [ ] AC3　从快速调色切到调整图层后可继续修改同一参数。短片滤镜的预览与已验收输出继续通过，保存并打开原生浅深色验收图。

## 实施要点

- 假设：快捷「基础调色」和图层「编辑调整」使用同一组 T-0403 参数。已有兼容算子和 sRGB 高光阴影曲线优先复用。先核对上游算子的中性值、色彩域和边缘行为再决定复用层级。快捷入口提交可回改调整，旧工程仍按原参数渲染。
- 假设：用经 T-0404 调色的合成照片在已有回忆短片中预览和导出，保留 T-0404 API 与 12 个随包 .cube。当前 `PhotoMovieRenderer` 以输入图像渲染，没有直接调用 `PhotoFilterPreset`。内置 LUT 面板迁入完整工作区归 T-0422，剪辑 LUT 按剪辑任务验证。
- CF-24、CF-27、CF-28 分别由 T-0418、T-0417、T-0423 验收。当前图层页脚的调整层、滤镜层及效果入口继续复用。
- `CompositorWorkspaceCommands.swift`／图层列表 → `EditorSession` → `Levels`、`HueSaturation`、`FilterEdit`、`AdjustmentEditing` 或 `LayerEffects` → `EditorCanvas` 和 `ImageExporter` → `ProjectStore`。快捷区调用同一会话与图层参数。修改前核对对应面板关闭、渲染、保存及撤销路径。

## 验收映射

| 验收项和覆盖 | 正常入口及交付位置 | 用例、输入和通过条件 |
|---|---|---|
| AC1 · CF-01–09 | 图像菜单、图层「新建调整层／编辑调整」→ `CompositorWorkspaceCommands.swift`、`Document/Levels.swift`、`HueSaturation.swift`、`ImageAdjustments.swift`、`AdjustmentEditing.swift` | `CompositorAdjustmentsEffectsTests/testColorAdjustmentsAndLayerRoundTrip` 核对下表，编辑后保存并重开核对 .comp 参数和像素，应用可单步撤销。`CompositorAdjustmentsEffectsUITests/testNativeColorMenusSelectionAndLayerEditing` 从真实菜单打开色阶、曲线、色彩平衡并从图层行重开。 |
| AC1 · CF-10–23、25–26、29 | 滤镜菜单及「上次滤镜」、图层页脚的滤镜层 → `CompositorWorkspaceCommands.swift`、`Filters.swift`、`LayerAdjustment.swift`、`FilterSheet.swift` | `CompositorAdjustmentsEffectsTests/testFilterOutputsSelectionPreviewRepeatAndUndo` 按下表核对各滤镜，比较关闭预览、取消前后状态、选区外全等、提交及撤销／重做，在同源另一层重用参数。`CompositorAdjustmentsEffectsUITests/testNativeFilterMenusAndLayerEffects` 从菜单打开和取消各面板，用模糊实测应用与重复。 |
| AC1 · CF-30–36 | 图层菜单、列表上下文及效果页脚 → `AdjustmentEditing.swift`、`LayerEffects.swift`、`EffectsSheet.swift` → 画布及导出 | `CompositorAdjustmentsEffectsTests/testFilterLayersAndEffectsMaskOrderUndoAndReopen` 对各可调整的 CF-01–17 和 CF-20–23 回读参数、alpha、遮罩与堆叠顺序，按下表验证六种图层效果。`testNativeFilterMenusAndLayerEffects` 从图层面板触发描边、应用、重开后回改并截图。 |
| AC2 · I-02 | 图像「基础调色」→ `FilterSheet.swift`、`PhotoBasicAdjustments.swift`、`LayerAdjustment.swift`、`AdjustmentEditing.swift` | `CompositorAdjustmentsEffectsTests/testQuickAdjustmentsKeepLegacySRGBPixelsAndParameters` 以 256 级 sRGB 灰阶、亮色块、半透明边缘和均色四角分别验证亮度、对比度、饱和度、曝光、色温、高光／阴影、锐化、暗角。逐项与 T-0403 对照。全零与复位后全像素一致，应用后重开参数一致。若有重采样或色彩舍入，记录实际容差和成因。旧 .comp 使用历史证据或固定旧版本输出的合成工程。 |
| AC3 · 同一图层参数和短片 | 图像快捷调色 → 图层「编辑调整」→ 保存／回忆短片 `PhotoMovieSession`、`PhotoMovieRenderer.swift`，保留 `PhotoFilterPreset` 旧入口 | `CompositorAdjustmentsEffectsUITests/testNativeQuickAdjustmentsReeditAndExport` 验证调节、复位、原图对比、应用和从同一图层回改，捕获浅深色 960×640。`PhotoFilterPresetTests`、`PhotoFilterPresetUITests` 和既有短片用例全部回归。`CompositorAdjustmentsEffectsTests/testEditedPhotoLookPersistsInMovieOutput` 用调色合成素材和对照帧核对短片预览及 1080p 解码，记录视频编码容差。 |
| 全量与独立回读 | `.github/workflows/ci.yml`、`artifacts/compositor-adjustments-effects/` | 精确候选 SHA 的 SwiftPM、宿主、原生 UI、arm64 签名及从解包路径实启。Windows 回读尺寸、透明区、颜色、旧工程、重开像素、短片抽帧、ZIP/Mach-O/签名/禁含物，逐张目视打开要求的原生 960×640 截图。 |

### AC1 样本与判定

| 项 | 输入和通过条件 |
|---|---|
| CF-01 曲线 | RGB 三段渐变。主曲线改变三个通道，单色曲线只改变目标通道，保存重开控制点及像素一致。 |
| CF-02 色阶 | 灰阶和亮色标记。Auto、RGB/亮度取样移动相应端点，预览切换回基准，重开参数一致。 |
| CF-03 色相／饱和度 | 红绿蓝与中性块。全局饱和度产生预期灰度，单色调整保护未覆盖色域和选区外。 |
| CF-04 曝光 | 暗中亮三段梯度。EV、偏移和 Gamma 逐项改变对应的受测像素。 |
| CF-05 渐变映射 | 带透明边的灰阶。端点接近指定色，交换端点结果对称，参数重开可改。 |
| CF-06 颗粒 | 平坦色块。固定种子重复相同，粒度和强度改变纹理，分区和整图采样匹配。 |
| CF-07 黑白 | 混色色块。单独改变红色贡献时红色块灰度变化，无关色块及 alpha 保持。 |
| CF-08 色彩平衡 | 三段中性色。阴影、中间调和高光各自的通道偏向、保留亮度和重开参数可测。 |
| CF-09 反相 | 半透明色块与灰阶蒙版。像素 RGB 取负且保留 alpha，蒙版灰度单独反相，反相调整层启停可逆。 |
| CF-10 高斯模糊 | 透明背景孤立斑点。颜色向外扩散，保留透明度开关保持 alpha 轮廓。 |
| CF-11 动感模糊 | 孤立斑点。切换角度改变扩散轴，距离增大延长亮斑。 |
| CF-12 渐进模糊 | 重复格纹。线性、径向、端点及反转按位置改变局部梯度，全尺寸输出与预览同向。 |
| CF-13 锐化 | 斜边及透明边。中心边缘梯度增强，透明轮廓保持，调整层可重开。 |
| CF-14 降噪 | 带细纹和硬边的确定性噪声。平坦区局部方差下降，硬边差值保持。 |
| CF-15 加噪 | 平坦色块。黑白/彩色、均匀/高斯均分别对照，种子保存重开时全图一致。 |
| CF-16 暗角 | 统一色块。四角变暗而中心保留，控制范围和羽化后重开。 |
| CF-17 泛光 | 暗底高亮点。超过阈值的亮点扩散，低于阈值的远处保持，独立观察 alpha。 |
| CF-18 抖动 | 低色阶渐变。各可用模式匹配对应图案及调色盘颜色，选区外全等。 |
| CF-19 扫描线 | 纯色及细边。行／列周期和方向与参数一致，尺寸保持。 |
| CF-20 RGB 分离 | 单白边与独立原色。测量线性位移方向及径向中心，通道拆层沿 T-0414 回归。 |
| CF-21 镜头效果 | 非中心亮点和暗区。变形光晕、星芒、雾、棱镜各在预期区域有不同输出，重开位置。 |
| CF-22 散景 | 非中心高亮斑点。圆、六边形、椭圆、猫眼扩散和轮廓可区分，修改形状后重开。 |
| CF-23 色调对比 | 混合低频和高频纹理。强度、半径影响不同尺度，滤镜层参数重开保持。 |
| CF-25 轮廓光 | 透明背景不对称物体。分别切换最多三盏光，核对外溢、方向、颜色和 alpha。 |
| CF-26 镜头校正 | 定量网格及白色标线。畸变改边缘位置、色差改通道偏移，选区外全等。 |
| CF-29 预览与上次滤镜 | 通用硬边选区和半透明边。逐项核对取消、提交和可重复滤镜对等源图层重用设置。 |
| CF-30 编辑调整 | 双层不同尺寸的纹理和半遮挡蒙版。编辑各支持类型，往返设置后核查图层顺序、混合、遮罩及旧项目解码。 |
| CF-31 描边 | 不规则半透明轮廓。内外描边对照尺寸、颜色和 alpha，源图哈希保持。 |
| CF-32 投影 | 半透明形状。偏移、方向和模糊改变影区，抽样对照 alpha。 |
| CF-33 颜色叠加 | 原色带 alpha 梯度。颜色变化，alpha 保持，禁用回基准。 |
| CF-34 内阴影 | 带透明边矩形。轮廓内方向增强，重开参数和像素相同。 |
| CF-35 外发光 | 不对称图层。外轮廓发光衰减，验证缩放后与半径关系。 |
| CF-36 内发光 | 半黑蒙版图层。核对边内亮区、遮罩边界、撤销移除后恢复。 |

## 进度日志

- 2026-12-01：T-0415 全量 183/183、Windows 回读和五张实窗图通过，从收口提交领取本卡。已对照派生「图像」菜单的画布、反相与通道拆层，以及现有图层页脚的调整／滤镜／效果入口。新的菜单与快捷基础调色入口待接并逐项验收。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)在隔离任务分支 `codex/t-0416-compositor-adjustments-effects` 完成本地检查和全量 macOS CI。通过后登记各项入口、像素及原始截图证据。
