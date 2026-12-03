---
id: T-0416
title: 调色、滤镜与图层效果
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac
features: F-08, F-31
depends: T-0415, T-0403, T-0404
verify: L0,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0416 · 调色、滤镜与图层效果

## 目标

恢复所有已登记的上游调整、滤镜和图层效果，归并新手快速调色与专业调色逻辑；**本切片涉及的所有菜单、调色／滤镜／图层样式弹窗与图层显示名当场 100% 简体中文交付**，并提供直观的中文调色场景起手式以降低上手门槛。

## 背景与依据

- [恢复计划](../docs/workflow/compositor-restoration-plan.md)、[能力矩阵 CF-01–CF-36／I-02](../docs/product/compositor-capability-matrix.md)、[PRD F-08／F-31](../docs/product/prd.md)、[易用性原则](../docs/product/ux-principles.md)、[修图交互](../docs/product/ux-flows.md)及[模块卡](../docs/architecture/modules.md)。
- 继承 [T-0415](T-0415-compositor-paint-retouch-type.md) 收口 `0db96e005e9668b006701a0049d5f22408fdb22a`。旧合成基准取自 [T-0403](T-0403-photo-basic-adjustments.md) 和 [T-0404](T-0404-photo-lut-filters.md)，短片基准见 [T-0502](T-0502-photo-movie-renderer.md) 及 [T-0506](T-0506-memory-movie-templates-and-flow.md)。

## 对应源码

`app/ImageEngine/Compositor/UI/FilterSheet.swift`、`UI/LevelsSheet.swift`、`UI/CurvesControls.swift`、`UI/HueSaturationSheet.swift`、`UI/EffectsSheet.swift`、`UI/LayersPanel.swift`、`Document/Filters.swift`、`Document/AdjustmentEditing.swift`、`Document/LayerAdjustment.swift`、`Document/LayerEffects.swift`、`Document/Curves.swift`、`app/Apps/Mac/CompositorWorkspaceCommands.swift`、`app/Apps/Mac/Localizable.xcstrings`、`app/ImageEngine/Adapter/PhotoBasicAdjustments.swift`、`PhotoFilterPreset.swift`、短片 LUT 调用点。

## 实施顺序

1. 按矩阵恢复原调整图层、滤镜层和图层效果入口，保留选择范围、预览、取消、重做及重复上次滤镜；**同步将「图像／滤镜／图层」新增菜单项、图层页脚调整／滤镜／效果下拉菜单、`LevelsSheet`、`CurvesControls`、`HueSaturationSheet`、`FilterSheet`、`EffectsSheet` 全部标题、参数标签、模式选项与确认取消按钮改为自然简体中文**（`.comp` 存储键值保持英文不变以兼容旧工程，自动化测试一律用 `accessibilityIdentifier` 定位）。RAW 与体积光验收由 T-0417、T-0418 承接。
2. 逐个映射 T-0403 的八项快捷调色维度，**优先直接采用 Compositor 原生非破坏调整层与色彩算子（允许直接重构或替换旧跑偏期临时 `PhotoBasicAdjustments` 的 Core Image 位图管线，无需为迁就旧临时管线的舍入细节而束手束脚，仅保留历史 `.comp` 旧记录兼容解码）**。在「基础调色」与核心调色面板顶部提供直观的中文场景起手式（如「原图默认／自动通透／逆光提亮／柔和人像／暖调胶片」）、显式「按住／切换对比原图」与「一键重置」按钮——点选预设后滑杆同步跳到对应参数位置，让零经验用户一点即出效果、拉滑杆即可微调。
3. 核对历史已存 `.comp` 的兼容解码、原图对比和滤镜结果。保证 T-0404 的 12 套 `.cube` LUT 资产与短片渲染继续正常回归，被替代的旧重复调色路径在 T-0430 统一删除。

## 验收标准

- [x] AC1　上游矩阵中本片所有调色、效果和滤镜有中文菜单／面板入口与测试证据；弹窗标题、滑杆标签、下拉项与按钮均为简体中文（无上游英文硬编码残留）。用色阶、曲线、色彩平衡、模糊及图层描边样例验证遮罩、选区限制、重新调整和撤销。
- [x] AC2　八项直观快速调色及中文场景起手式分别预览、驱动滑杆联动、对比原图、全零无损恒等、重置和应用；验证 sRGB 灰阶与高光阴影自然过渡，且历史旧 `.comp` 工程仍可正常解码显示。
- [x] AC3　快捷调色直接提交为标准可回改调整图层，从图层面板双击可继续修改同一参数（图层列表显示中文调整／效果名称，`.comp` 序列化保持兼容）。短片预览与已验收输出继续通过，保存并打开原生浅深色验收图核验全中文布局无截断。

## 实施要点

- 本轮实施顺序：先用真实图像菜单回归锁定缺失入口，再接回调色、滤镜和图层样式的现有会话与中文界面。随后把基础调色接入标准调整层历史和持久化，并按矩阵验证预览、选区、重开及短片输出。
- 假设：基础调色继续沿用 T-0403 的离线算子，以标准调整层保存参数和回改。场景起手式采用确定性的参数预设，应用后保留源图和原有图层。
- 融合与去包袱原则：快捷「基础调色」直接落入 Compositor 原生可回改调整层体系，内置确定性中文调色起手预设映射同一参数结构；允许修改或淘汰旧 `PhotoBasicAdjustments` 独立破坏性管线，只需保证旧已保存 `.comp` 可兼容读取。
- 中文化解耦：`AdjustmentKind` 与 `LayerEffectKind` 保留 `rawValue` 供 `.comp` 读写兼容，新增面向界面的简体中文 `displayName` 供菜单、图层行、`LayersFooter` 与各弹窗标题统一调用；所有新增／修改 UI 控件配备稳定 `accessibilityIdentifier`，禁止 UI 测试依赖英文按钮文案。
- 假设：用经 T-0404 调色的合成照片在已有回忆短片中预览和导出，保留 T-0404 API 与 12 个随包 .cube。当前 `PhotoMovieRenderer` 以输入图像渲染，没有直接调用 `PhotoFilterPreset`。内置 LUT 面板迁入完整工作区归 T-0422，剪辑 LUT 按剪辑任务验证。
- CF-24、CF-27、CF-28 分别由 T-0418、T-0417、T-0423 验收。当前图层页脚的调整层、滤镜层及效果入口继续复用并改为中文菜单项。
- `CompositorWorkspaceCommands.swift`／图层列表 → `EditorSession` → `Levels`、`HueSaturation`、`FilterEdit`、`AdjustmentEditing` 或 `LayerEffects` → `EditorCanvas` 和 `ImageExporter` → `ProjectStore`。快捷区调用同一会话与图层参数。修改前核对对应面板关闭、渲染、保存及撤销路径。

## 验收映射

| 验收项和覆盖 | 正常入口及交付位置 | 用例、输入和通过条件 |
|---|---|---|
| AC1 · CF-01–09 | 图像菜单、图层「新建调整层／编辑调整」→ `CompositorWorkspaceCommands.swift`、`Document/Levels.swift`、`HueSaturation.swift`、`ImageAdjustments.swift`、`AdjustmentEditing.swift` | `CompositorAdjustmentsEffectsTests/testColorAdjustmentsAndLayerRoundTrip` 核对下表，编辑后保存并重开核对 .comp 参数和像素，应用可单步撤销。`CompositorAdjustmentsEffectsUITests/testNativeColorMenusSelectionAndLayerEditing` 从真实菜单打开色阶、曲线、色彩平衡并从图层行重开。 |
| AC1 · CF-10–23、25–26、29 | 滤镜菜单及「上次滤镜」、图层页脚的滤镜层 → `CompositorWorkspaceCommands.swift`、`Filters.swift`、`LayerAdjustment.swift`、`FilterSheet.swift` | `CompositorAdjustmentsEffectsTests/testFilterOutputsSelectionPreviewRepeatAndUndo` 按下表核对各滤镜，比较关闭预览、取消前后状态、选区外全等、提交及撤销／重做，在同源另一层重用参数。`CompositorAdjustmentsEffectsUITests/testNativeFilterMenusAndLayerEffects` 从菜单打开和取消各面板，用模糊实测应用与重复。 |
| AC1 · CF-30–36 | 图层菜单、列表上下文及效果页脚 → `AdjustmentEditing.swift`、`LayerEffects.swift`、`EffectsSheet.swift` → 画布及导出 | `CompositorAdjustmentsEffectsTests/testFilterLayersAndEffectsMaskOrderUndoAndReopen` 对各可调整的 CF-01–17 和 CF-20–23 回读参数、alpha、遮罩与堆叠顺序，按下表验证六种图层效果。`testNativeFilterMenusAndLayerEffects` 从图层面板触发描边、应用、重开后回改并截图。 |
| AC2 · I-02 | 图像「基础调色」→ `FilterSheet.swift`、`PhotoBasicAdjustments.swift`、`LayerAdjustment.swift`、`AdjustmentEditing.swift` | `CompositorAdjustmentsEffectsTests/testQuickAdjustmentsKeepLegacySRGBPixelsAndParameters` 以 256 级 sRGB 灰阶、亮色块、半透明边缘和均色四角分别验证亮度、对比度、饱和度、曝光、色温、高光／阴影、锐化、暗角。逐项与 T-0403 对照。全零与复位后全像素一致，应用后重开参数一致。若有重采样或色彩舍入，记录实际容差和成因。旧 .comp 使用历史证据或固定旧版本输出的合成工程。 |
| AC3 · 同一图层参数和短片 | 图像快捷调色 → 图层「编辑调整」→ 保存／回忆短片 `PhotoMovieSession`、`PhotoMovieRenderer.swift`，保留 `PhotoFilterPreset` 旧入口 | `CompositorAdjustmentsEffectsUITests/testNativeQuickAdjustmentsReeditAndExport` 验证调节、复位、原图对比、应用和从同一图层回改，捕获浅深色 960×640。`PhotoFilterPresetTests` 宿主单测和既有短片宿主用例回归（不再运行待删除的旧 `PhotoFilterPresetUITests`）。`CompositorAdjustmentsEffectsTests/testEditedPhotoLookPersistsInMovieOutput` 用调色合成素材和对照帧核对短片预览及 1080p 解码，记录视频编码容差。 |
| 批次 B1 集中验证（`T-0416`–`T-0420`） | `.github/workflows/ci.yml`（`ci_mode=batch_gate`）、`artifacts/compositor-batch-b1/` | 本片代码与专属宿主／UI 用例已在 `47fc6cd` 通过定向验证 [run 46927919711](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46927919711)（`9m48s`）。**不再单独跑一小时全量打包**：直接在同一工作树连续实现同批 `T-0417`–`T-0420`，于 `T-0420` 完成后触发一次 `ci_mode=batch_gate` 集中回读像素、.comp 清单与全部 960×640 浅深色中文截图，将 `T-0416`–`T-0420` 五卡同步收口为 `done`（签名 Release 打包归口 `T-0430`）。 |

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

- 2026-12-01：候选 `1bf7c3b885c85a77752d9a09ab79870dde410ef1` 的[定向诊断 46826462593](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46826462593)已按精确 SHA 核对，运行中。Windows 已在 artifacts/compositor-adjustments-effects/baseline-readback.json 核实两套历史工程及合成哈希、T-0403 两张原生截图、T-0404 的 12 份 LUT 及 T-0506 旧短片 1080p/30fps 解码与抽帧，供本卡后续比较。

- 2026-12-01：[定向诊断 46826462593](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46826462593)完成，73 SwiftPM、3 个既有宿主和 2 个既有原生 UI 通过，1 个新增用例在 `CompositorAdjustmentsEffectsUITests.swift:42` 复现「图像 → 色阶…」缺少。真实修图入口、导入和创建选区走通。日志第 4615 行为准确断言。失败附件清单为空，完整 UTF-8 日志及 run.json 在 `artifacts/compositor-adjustments-effects/46826462593/`。下一步将菜单命令连接现有 `EditorSession.beginLevels()`，保留同一原生断言并扩展其余矩阵项。

- 2026-12-01：按用户审核对齐要求更新本卡：明确本片恢复的全部调色／滤镜／图层样式菜单与弹窗（色阶、曲线、色相／饱和度、全部滤镜及图层效果面板、图层页脚调整／滤镜／效果列表）当场 100% 简体中文交付、UI 测试统一采用 `accessibilityIdentifier`，并增加中文调色场景起手预设联动滑杆。

- 2026-12-02：按用户指令完成 macOS CI 编译与 XCUITest 提速改造并实测通过（候选 `24df0e6`）：接入 `actions/cache@v6.1.0` 缓存 SwiftPM、XcodeGen 及 Xcode `DerivedData`（含 `Build/Products/Debug` 与 `xcodegen generate --use-cache`，红灯诊断亦保留编译缓存）、拆分 `Debug: singlefile` 与 `Release: wholemodule`、修复 `ProjectTabs.swift` 空闲态 10Hz 拖拽剪贴板轮询阻塞 XCUITest 空闲检测、新增 `UITestFastIO`（`fastExists`/`fastGone`、短临时目录、回车键快速确认系统面板、`⌘S` 原地保存替代重复 `⇧⌘S` 弹窗）及 `test_filter` 定向过滤与未触碰旧 `PhotoEditorView` 废弃 UI 套件自动跳过（73 SwiftPM + 77 宿主测试始终全跑）。实测 [run 46882117969](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46882117969)、[run 46886075826](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46886075826)、[run 46889110035](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46889110035) 全绿通过，热缓存定向预检由 `12m39s` 降至 `6m52s`，复杂 UI 用例 `testNativeMosaicAndRetouchCommands` 降至 `97.25s`，全量回归预计缩短约 22–25 分钟且测试断言零删减。下一步继续实施本卡全中文调色／滤镜／图层效果功能。

- 2026-12-02：从 `d837cca7df394f635ec1130130caccc9bad1dc82` 接续。候选 `ad9b305f035a7d824aeeadd04996f750fa8b8f7b` 的[定向预检 46915923703](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46915923703) 通过 77 个宿主用例，原生 UI 仍未按标识符定位到「色阶」菜单项。完整日志及空失败附件清单位于 `artifacts/compositor-adjustments-effects/46915923703/`。
- 2026-12-02：在候选 `a26025206d0076ae7248878675bce3ce9f818b53` 接入 AppKit 菜单无障碍桥、基础调色调整层、中文参数面板与图层样式事务，[定向预检 46918639732](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46918639732) 已进入宿主和原生 UI 测试。候选 `396318b5bc077dabecad56180a16f1d14e26c3a2` 补入色差、扫描线方向、高光泛光阈值、模糊透明度、回改及短片取证，[定向预检 46921148236](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46921148236) 已触发。验收项继续按精确候选回读。

- 2026-12-02：[定向预检 46918639732](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46918639732) 编译通过，78 个宿主用例全绿，色阶、曲线、色彩平衡原生菜单回归及上一片修复画笔回归通过。基础调色用例在重启后进入恢复草稿，标签仍为 `Tone Source / modified`。随后原地保存唤起首次保存弹窗，落盘温度仍为 28。完整日志和两份无障碍树附件位于 `artifacts/compositor-adjustments-effects/46918639732/`。用例已改为等待首存标签变干净，并以独立深色会话显式打开磁盘工程后原地保存，再核对温度 6。

- 2026-12-02：候选 `47fc6cd1a2` 的[定向预检 46927919711](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46927919711)（`9m48s`）已全绿通过本卡宿主测试与全部原生中文调色／滤镜／图层样式 UI 用例；随后的 `run 46929469434` 因旧规则误传 `include_legacy_photo_ui=true` 跑了 36 个 UI 用例而在最后 1 个未改动用例处触碰旧 55 分钟上限取消。按用户最新指令，**自本卡起改为「批次连续开发 + 末尾集中联调测试」**：本卡代码已就绪，无需再单独重跑单卡全量 CI，直接在同一工作树接续实现同属**批次 B1** 的 [T-0417](T-0417-compositor-raw-offline.md)–[T-0420](T-0420-compositor-formats-share.md)，待 `T-0420` 编码完成后统一跑 1 次 `ci_mode=batch_gate`（约 10–15 分钟）集中回读收口五张卡。
- 2026-12-02：在候选 `247de2a` 的[批次复验 47056627382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47056627382)中，调色、滤镜样式及基础调色保存重开与导出三项原生回归通过。共享保存流程按原生按钮匹配保存面板，导出结果回执单独处理。最新候选继续等待整批门禁和实窗图验视。

- 2026-12-03　候选 `1366cbc6f347b5b51c0fece61caa6ce0657d5024` 的[批次门禁 47061618444](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47061618444)通过。88 个宿主用例和 6 个原生 UI 用例全部通过。已独立回读导出与全部 16 张 960×640 原生浅深色截图。证据位于 `artifacts/compositor-batch-b1/47061618444/`。

## 验证与交接

归属**功能批次 B1（`T-0416`–`T-0420` 修图底座收口批次）**首卡。在共享工作树 `artifacts/worktrees/t-0416-compositor-adjustments-effects`（分支 `codex/t-0416-compositor-adjustments-effects`）连续完成 `T-0416`–`T-0420` 全部编码后，运行一次 `ci_mode=batch_gate`（`test_filter="AppMacUITests/CompositorAdjustmentsEffectsUITests,AppMacUITests/CompositorBatchB1UITests,AppMacUITests/CompositorSelectionsMasksUITests/testChannelPackMappingPreviewCancelAndSplitChannels"`）集中验证并同步关闭 B1 五张任务卡；Release 签名包校验统一归口批次 B3 收官卡 `T-0430`。
