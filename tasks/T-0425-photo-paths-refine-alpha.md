---
id: T-0425
title: 精细路径、选区与 Alpha 通道补齐
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac
features: F-33
depends: T-0414, T-0420
verify: L0,L2,L3
owner: AI
updated: 2026-12-03
---

# T-0425 · 精细路径、选区与 Alpha 通道补齐

> **执行批次归属：批次 B2（`T-0425`–`T-0429` PS 核心补齐批次）** —— 开工时将 `T-0425`–`T-0429` 五张卡一并迁入 `tasks/`，在同一批次工作树连续写完五张卡代码、毫秒级 `AppMacTests` 宿主单测与合并套件 `CompositorBatchB2UITests`，**不在子切片中途跑慢速 CI**，于 `T-0429` 完成后集中运行 **1 次 `ci_mode=batch_gate`（约 10–14 分钟）** 统一收口。

## 目标

紧接开源底座恢复阶段，围绕精细合成补足任意贝塞尔钢笔路径、选择并修边及可重复存取的命名 Alpha 通道；**新增工具栏与面板当场 100% 简体中文交付，并提供免背修饰键的可视化路径与修边按钮**。

## 对应源码

`app/ImageEngine/Compositor/Document/Selection.swift`、`SelectionEdits.swift`、`LayerMask.swift`、`ShapeTool.swift`、`SplitChannels.swift`、上游图层与工具面板、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 依据能力矩阵复用已有形状和选区，实现任意贝塞尔路径节点添加／移动／删除、曲率控制手柄调整、闭合路径转选区及生成矢量蒙版，保留可保存重开的路径记录；**在路径工具顶部参数栏直接提供中文「直线节点／平滑曲线节点／闭合路径／转为选区／生成蒙版」显式按钮**，无需用户死记复杂修饰键。
2. 补齐全中文「选择并修边」面板（支持黑白底／叠加预览、边缘半径、平滑、羽化、移动边缘与净化杂色）以及命名 Alpha 通道面板（将当前选区保存为命名通道、重命名、删除、重开后一键载入为选区或与当前选区加减），尊重图层与画布边界。
3. 将路径、Alpha 通道和修边事务纳入同一文档撤销历史与 `.comp` 存储（所有 UI 控件配备 `accessibilityIdentifier`）；校对旧 `.comp` 缺少新字段时的向后兼容解码。

## 验收标准

- [x] AC1　在含直线、弧线与软边的样本上通过中文钢笔参数栏创建并调整直线／曲线节点，一键转为选区并打开「选择并修边」生成精细蒙版；路径结构、透明边缘与每步撤销重做均可核对。
- [x] AC2　将选区保存为命名 Alpha 通道，关闭工程重开后从中文通道面板重新载入并执行加选／减选，通道内容逐像素一致；删除或取消不影响其他通道和原素材。
- [x] AC3　从实际界面完成路径绘制、修边与通道存取并导出全尺寸 PNG，核对透明边缘与遮罩一致，浅深色原生截图确认新增路径／修边／通道界面全中文无截断。

## 进度日志

- 2026-12-03：完成 `PrecisionSelections.swift`、`SelectionRefinement.swift`、`PrecisionSelectionControls.swift`、`RefineSelectionSheet.swift` 及 `CompositorPathAlphaTests`；修复 960pt 钢笔参数栏间距、状态栏提示与浅色模式下透明通道／修边弹窗外观继承。精确候选 `00f2af7e02ee30590e638d7a27f89b0c8a3fe5c0` 的 [B2 批次门禁 47097654704](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47097654704) 全绿通过（73 SwiftPM + 100 宿主 + 2 原生 UI），18 张 960×640 浅深色原生截图（含 `pen-path`、`alpha-channels`、`refine-edge`）已逐张目视核验。证据位于 `artifacts/compositor-batch-b2/47097654704/`。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)归入**批次 B2（`T-0425`–`T-0429`）**连续实施：完成本卡代码与宿主单测后**直接继续编码同批下一卡**，待 `T-0429` 就绪后通过单次 `ci_mode=batch_gate` 集中验证并同步关闭 B2 五张卡。
