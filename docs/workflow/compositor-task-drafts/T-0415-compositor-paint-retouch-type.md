---
id: T-0415
title: 绘画、修复、形状与画布内排字
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac
features: F-10, F-12, F-31
depends: T-0414, T-0405, T-0407
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0415 · 绘画、修复、形状与画布内排字

## 目标

通过上游画笔和画布内工具保留绘画、修复、形状和文字编辑，并迁回现有马赛克。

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

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
