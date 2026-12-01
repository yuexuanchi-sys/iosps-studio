---
id: T-0415
title: 绘画、修复、形状与画布内排字
milestone: M4
status: in-progress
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

- [ ] AC1　受控测试笔迹跨两个图层；比较大小、硬度、压力、橡皮、取色及模糊结果。马赛克每笔一次撤销，未选择有效目标时不误改文字或蒙版。
- [ ] AC2　在规则标记图跑仿制、污点修复和内容填充。对照采样起点、选区内结果和外部不变；原件校验值保持。压感对照合成输入事件，实物反馈记录可用条件。
- [ ] AC3　在画布输入中文多行文字，创建渐变及矢量形状，保存重开仍可编辑。验证上游支持的文字和形状外观、缺字体回退及全尺寸结果。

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

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。将候选的测试、回读和截图证据附到相应验收项。
