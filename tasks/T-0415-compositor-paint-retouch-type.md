---
id: T-0415
title: 绘画、修复、形状与画布内排字
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac
features: F-10, F-12, F-31
depends: T-0414, T-0405, T-0407
verify: L0,L2,L3
owner: AI
updated: 2026-12-01
---

# T-0415 · 绘画、修复、形状与画布内排字

## 目标

通过上游画笔和画布内工具保留绘画、修复、形状和文字编辑，并迁回现有马赛克。

## 背景与依据

- [恢复计划](../docs/workflow/compositor-restoration-plan.md)、[能力矩阵 P-01–P-11](../docs/product/compositor-capability-matrix.md)、[PRD F-10／F-12／F-31](../docs/product/prd.md)及[易用性原则](../docs/product/ux-principles.md)。
- 已验收的 [T-0414](T-0414-compositor-selections-masks.md)、[T-0405 中文字体](T-0405-photo-text-tool.md)及 [T-0407 马赛克](T-0407-photo-doodle-mosaic.md)。

## 对应源码

`app/ImageEngine/Compositor/UI/ToolRail.swift`、`Rendering/EditorCanvas.swift`、`Rendering/InlineTextEditor.swift`、`Document/BrushStroke.swift`、`Document/BlurTool.swift`、`Document/CloneStamp.swift`、`Document/ContentFill.swift`、`Document/ShapeTool.swift`、现存中文字体校验。

## 实施顺序

1. 恢复上游画笔和橡皮擦、笔压、对齐／非对齐仿制、污点修复、像素和蒙版模糊、取色、内容感知填充、渐变、矢量形状和画布内排字。复用渲染和工具栏状态。
2. 把 T-0407 的像素化接入已有模糊采样。专业工具遵守活跃像素层或蒙版，快捷马赛克遇到文字与贴纸时提示并定位可画层。
3. 把 T-0405 的本地字体名检查接到上游文字工具。用 CoreText 本机字体清单检查后再加载；对照多行中文、字距和文本框变换。

## 验收标准

- [x] AC1　受控测试笔迹跨两个图层；比较大小、硬度、压力、橡皮、取色及模糊结果。马赛克每笔一次撤销，未选择有效目标时不误改文字或蒙版。 证据为宿主像素和历史断言、原生快捷马赛克用例及 320×200 sRGB 回读。局部梯度 94.92 → 10.79，未画区域字节一致。蒙版与文字直接作为马赛克目标时不产生编辑。快捷入口在文字层选中时定位到像素层，单笔可撤销和重做。
- [x] AC2　在规则标记图跑仿制、污点修复和内容填充。对照采样起点、选区内结果和外部不变；原件校验值保持。压感对照合成输入事件，实物反馈记录可用条件。 证据为双层仿制四组取样、原生 Option 取样和填充菜单、污点修复与补边用例。Windows 回读 160×120 sRGB 结果，24×24 选区外逐像素不变，原件 SHA-256 保持为 `60e3a0eb7d6a3aaa2e5720d3f3ecc759a2d6d75fc613ccb4789c50aa7830a10b`。压感以 0.25 与 1.0 输入复验，实体手写板手感待实物。
- [x] AC3　在画布输入中文多行文字，创建渐变及矢量形状，保存重开仍可编辑。验证上游支持的文字和形状外观、缺字体回退及全尺寸结果。 证据为原生操作与宿主全尺寸像素断言。独立清单回读确认渐变端点、矩形／圆角、椭圆、线和多行中文仍为可编辑数据，缺失字体请求保留且有离线回退。重开前后 sRGB 320×220 的 70,400 个 RGBA 像素全等，包括 15,482 个透明像素。重开回改端点、圆角和文字后通过正常导出入口生成 sRGB 320×220 PNG。

## 实施要点

- 隔离分支为 `codex/t-0415-compositor-paint-retouch-type`，基于 T-0414 收口提交 `7d1177f4e238e2d0617f08f7b3c790f84b6abb17`。上游的画布输入和编辑事务继续由 `EditorSession` 管理。
- 假设：在现有模糊工具的模式选择中提供专业马赛克，并从命令搜索提供快捷入口（沿用上游共用笔刷设置，且 960×640 工具栏无需增加一组独立控制）。快捷入口仅在非像素层定位到有效像素层，显式选中的蒙版由专业工具尊重。失效目标保持像素、蒙版和历史。
- 假设：保留上游可直接绘入像素／蒙版的渐变，并在同一渐变工具提供可编辑渐变图层（固定上游的渐变只在应用前保留控制点，AC3 要求重开后可以回改）。用同一端点、颜色与形状计算生成栅格预览资源，随原生图层保存参数，保留旧工程解码及既有像素工具语义。
- 延用 T-0405 的本机 PostScript 字体索引，统一覆盖画布输入、字体菜单和全文／字符范围渲染。回退保留工程中请求的字体名称，方便安装字体后重新选择。

| 验收项 | 正常入口与交付文件 | 用例、输入及通过标准 |
|---|---|---|
| AC1 · P-01、P-02、P-05、P-10、P-11 | 修图 → 工具条/命令搜索 → `BrushControls.swift` 与取色器 → `EditorCanvas.swift` → `EditorSession+Brush.swift`、`BrushStroke.swift`、`BlurTool.swift`、`SmudgeLiquify.swift` → 保存／导出 | `CompositorPaintRetouchTypeTests/testBrushPressureMosaicAndTargetProtection` 在双层色块、棋盘格及蒙版上回放压力样本，比较实际笔宽、覆盖值、软边、取色及橡皮透明度和蒙版灰度。度量模糊和棋盘格马赛克的局部像素梯度，逐字节比较笔迹外像素；每笔撤销一次并重做，验证错误目标和原始文件。 `CompositorPaintRetouchTypeUITests/testNativeMosaicAndRetouchCommands` 从工具条和命令搜索实际操作，确认目标提示、单笔历史以及浅色 960×640 截图。 |
| AC2 · P-02–P-06 | 修图 → 仿制工具 Option 取样、污点修复、选区后「编辑」菜单或快捷键 → `CompositorWorkspaceCommands.swift`、`CloneStamp.swift`、`EditorSession+Brush.swift`、`Filters.swift`、`ContentFill.swift` | `CompositorPaintRetouchTypeTests/testCloneHealingAndContentFillPreserveSource` 对有方向标记的双层纹理验证对齐／非对齐及各采样源，比较选区内的修复像素、选区外逐字节不变及导入文件 SHA-256。失败、取消、重试和撤销检查同一文档。`CompositorPaintRetouchTypeUITests/testNativeMosaicAndRetouchCommands` 走实际画布、菜单、取消和确认。压力事件来自可重放样本，手写板手感仅可用实物核实。 |
| AC3 · P-07–P-09 | 修图 → 渐变、形状和文字工具 → `Gradient.swift`、`ShapeTool.swift`、`InlineTextEditor.swift`、`TypeTool.swift` 和原生工具面板 → `ProjectStore.swift`、`ImageExporter.swift` | `CompositorPaintRetouchTypeTests/testEditableGradientShapeAndOfflineTypeRoundTrip` 在带透明区的合成画布创建两端已知颜色的渐变、矢量形状和含缺失字体字串的多行中文，保存重开后核对可编辑参数、逐像素匹配原尺寸输出，并回改后验证像素和单步历史。`CompositorPaintRetouchTypeUITests/testNativeTypeShapeGradientSaveAndReopen` 通过画布和工具栏输入、拖曳、保存、重开与再编辑，导出 UTF-8 附件，捕获浅深色 960×640 原生截图。 |
| 发布验证 | `ci.yml`、`artifacts/compositor-paint-retouch-type/` | 精确候选 SHA 的全量 CI、Windows 独立读取 .comp 清单、原图与全尺寸 PNG、Release ZIP、签名和启动 Mach-O，逐张验视浅深色截图。 |

## 进度日志

- 2026-12-01：核对全量 run 46714901164 和预检 run 46711684284 均已结束并成功，headSha 为 T-0414 候选 `5d7c3ce6c2de8849c35fb8fb16ce109933a60135`。从其仅含状态文档改动的收口提交新建隔离工作树，领取本卡。
- 2026-12-01：[首轮预检 46729394659](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46729394659) 在候选 87cdb9152a3d761d39e7fc1ad539f66581f1e59a 编译通过。真实失败在 `CompositorWorkspaceUITests.swift:424`，新用例将 PNG 交给 `ProjectWorkspace.open` 的 .comp 专用系统面板。改用既有 `compositor-workspace-import` 导入后复跑，原断言保持。UTF-8 日志留在 `artifacts/compositor-paint-retouch-type/46729394659/`。
- 2026-12-01：[定向复现 46731015414](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46731015414) 从真实修图入口导入照片并打开「编辑」菜单。候选 `8c7b773` 在新用例第 32 行准确复现缺少内容感知填充菜单，完整 UTF-8 日志与附件目录已保存。
- 2026-12-01：接入内容感知填充及快捷马赛克，在现有模糊笔刷加入马赛克模式。空白层的无选区渐变将端点和调节参数纳入图层记录，重开后用原渐变控制点编辑。像素层和显式蒙版仍沿用上游渐变。类型与字体清单统一使用本机字体索引。AC1–AC3 测试与产物提取已接入 CI，运行及截图验收待完成。
- 2026-12-01：[预检 46734404776](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46734404776) 编译 App 后在宿主用例第 6 行报错。将测试导入改为工程的实际 Swift 模块 `IOSPS`。
- 2026-12-01：[预检 46735698655](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46735698655) 在 `1d7a8491318ebe5a3b3aed0c3a1bfe9202470e49` 通过 73 个 SwiftPM、3 个新增宿主用例和原生文字／形状／渐变保存重开。修复工具 UI 到达内容感知填充面板，失败附件的辅助功能树证实面板是 `Dialog`，已有「Cancel」与「OK」按钮。修正定位，并补充涂抹／液化、第四组仿制、画布外补边、各形状及原生 PNG 导出的验收。
- 2026-12-01：候选 `5f2cd93c920fbd9c765759c885bd19a2d7d2776c` 已推送。[定向预检 46737928033](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46737928033) 已派发，在线核对为 `queued`。结果及全部验收仍待收口。
- 2026-12-01：[预检 46737928033](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46737928033) 两个原生 UI 通过。宿主仿制断言用文档坐标索引自动裁边后的图层位图，崩溃栈定位于 `Pixels.at` 与用例第 200 行。用同一文档点读全尺寸合成，保留精确像素断言。
- 2026-12-01：[预检 46741083311](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46741083311) 78/78（73 SwiftPM、3 宿主、2 原生 UI），零失败零跳过。Windows 独立回读通过，马赛克局部梯度 94.92 降至 10.79，内容填充 24×24 选区外与原件一致，渐变／矢量／多行中文重开 sRGB 320×220 RGBA 相同。人眼打开全部 5 张 960×640 图，定位笔刷强度、渐变透明度和形状描边标签裁切，仍待修复复验。
- 2026-12-01：[预检 46814086205](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46814086205) 开始运行候选 `88456e68a1f5333c2c7e31cde55aec83b382a9e5`。本轮缩短滑杆和菜单宽度以恢复关键控件可达性，补布局回归，确认同文档复制与粘贴共用构造入口后保留渐变元数据并补副本重开断言。
- 2026-12-01：[预检 46814086205](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46814086205) 零失败零跳过，独立回读通过，渐变副本保存重开覆盖通过。目视图仍发现仿制透明度数值框右侧裁切、形状 Fill 标签换行，缩短仿制采样菜单并固定 Fill 标签，再加上数值框与目标徽标间距和单行高度断言。
- 2026-12-01：候选 `bb0a052f9b7ffc54d4628e0e8c5f83e8a24c5853` 的[预检 46815293161](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46815293161) 78/78，回读及五张 960×640 截图预验通过。浅色马赛克／仿制与排字的主要控件、焦点和目标提示，深色渐变／形状的可编辑控制点、数值与标签均可见。[全量 run 46816835149](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46816835149) 已核对精确 SHA 和运行状态，等待全量证据。

## 验证与交接

### 最终全量验收 · 2026-12-01

- 候选 `bb0a052f9b7ffc54d4628e0e8c5f83e8a24c5853`，分支 `codex/t-0415-compositor-paint-retouch-type`。同 SHA 的[预检 46815293161](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46815293161) 78/78，`workspace_preflight=false` 的[全量 run 46816835149](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46816835149) 183/183（73 SwiftPM + 77 AppMac 宿主 + 33 AppMac 原生 UI），零失败、零跳过。
- `artifacts/compositor-paint-retouch-type/46816835149/` 留有 UTF-8 `run.json`、`ci.log`、`iosps-macos-build` 原始文件和 `windows-readback.txt`。使用 `artifacts/compositor-paint-retouch-type/verify_t0415.py` 独立回读。
- `IOSPS.app.zip` 为 10,674,319 字节，SHA-256 `cdce85c69fcbefb3390664e812f3f88e4e312a66b2f6d77c14311efc01b24d87`。解包实启的 Mach-O 与 ZIP 内文件同为 SHA-256 `6b1a2bf6b431fbd279edbb60809f5b4eec722e636aa31993214aedc3a0fa4564`。已核对 arm64、最低 macOS 26.0、ad-hoc 签名代码页及 50 项封存资源、空 entitlements、夹具／Sparkle／禁含二进制检查。
- AC3 `.comp` 压缩取证 SHA-256 为 `7a2fa9f37f38fc526e244267ae87aecade890aeef110c022c9160824485ea371`。原生 PNG 导出 SHA-256 为 `3ad96f5f17e092028949f30bb3edb32e1ab4c69c4d6fbb1f91953b89c95cde30`。
- 逐张打开全量 run 的五张 960×640 实窗 PNG。下表相对于 `artifacts/compositor-paint-retouch-type/46816835149/compositor-paint-retouch-type/`。截图尺寸与哈希已写入 `windows-readback.txt`。

| 场景 | 原始 PNG | 目视核验 |
|---|---|---|
| 浅色马赛克 | `ui-retouch/FCF7BE35-194B-49A5-8B1B-A12B987FA020.png` | 方块大小和强度完整，文字层和选中像素层易辨，目标徽标与笔迹预览对应 |
| 浅色仿制 | `ui-retouch/3A5E8023-BB7A-4306-B52E-E44C8899D31E.png` | 对齐、采样范围、硬度和透明度完整，取样十字和画笔圈清晰 |
| 浅色排字 | `ui-type/E2C371B1-D852-4903-A73B-E95FA734CB7E.png` | 文本框手柄、插入光标和多行文字完整，字号到 Done 均无需滚动 |
| 深色渐变 | `ui-type/A522724A-98EE-457E-88F9-7E5490356EBB.png` | 端点线、透明度数值、选中层徽标及 Cancel/Apply 均完整 |
| 深色形状 | `ui-type/D5017179-B347-4328-B6F3-C4F1F90E3385.png` | Fill、Stroke、Width 和 Radius 单行可读，圆角预览与图层选中一致 |

完成前核对候选源码与工作流、`git diff --check`，根工作区与隔离工作树均通过 `python tools/check_repo.py`，0 error。下一张为 [T-0416 调色、滤镜与图层效果](T-0416-compositor-adjustments-effects.md)。

### 2026-12-01 · 界面中文化与易上手审计对齐记录

- 本切片已完成画笔（含压感）、橡皮擦、仿制图章、污点修复、模糊／涂抹／液化、马赛克、内容感知填充、可编辑渐变、矢量形状与画布内多行中文排字的底层恢复（维持 `done` 历史证据）。
- 审核确认遗留项：① `BrushControls`、`GradientControls`、`ShapeControls`、`TypeControls`、`FontListPanel`、`ColorPickerSheet`、内容感知填充对话框（`Cancel / OK`）及大部分工具底部提示仍为上游硬编码英文；② `ToolRail.swift` 文字工具使用系统 SF Symbol `textformat`，在中文环境下被渲染为错义的「格式」二字；③ 仿制图章必须背 `Option+点击` 才能取样，非像素层使用绘画／擦除／仿制工具缺少内联一键新建涂鸦层或切层按钮。上述全中文汉化、文字工具图标修正为标准 `T` 字形图标、仿制图章「点击取样／重设取样」可视化按钮与错层一键容错改造均已划归 [T-0421](../docs/workflow/compositor-task-drafts/T-0421-compositor-chinese-quick-workspace.md) 执行，并由 [T-0430](../docs/workflow/compositor-task-drafts/T-0430-compositor-release-cutover.md) 终审。
