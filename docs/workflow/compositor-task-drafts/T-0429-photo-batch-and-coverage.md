---
id: T-0429
title: 批处理与 Photoshop 核心剩余项
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac, MediaIO
features: F-33
depends: T-0417, T-0418, T-0425, T-0426, T-0427, T-0428
verify: L0,L2,L3
owner: AI
updated: 2026-12-01
---

# T-0429 · 批处理与 Photoshop 核心剩余项

## 目标

补上简单直观的全中文多图批处理工作流，并在进入 `T-0421` 内部易上手特化阶段之前，对能力矩阵中全部开源底座与 Photoshop 核心离线差距完成封板收口，确保「几乎完整的 PS 功能底座」先一步扎实到位。

## 对应源码

上游命令注册与最近滤镜／调整、`app/ImageEngine/Compositor/IO/ImageImporter.swift`、`IO/ImageExporter.swift`、`app/Apps/Mac/CompositorWorkspaceCommands.swift`、`app/Apps/Mac/Localizable.xcstrings`、`docs/product/compositor-capability-matrix.md`。

## 实施顺序

1. 复用上游「重复上次滤镜／调整」、缩放裁切与导出管线，设计**三步式全中文批处理面板**（第 1 步选取或拖入多张照片 → 第 2 步选择要批量执行的调色预设／上次操作／统一尺寸与导出格式 → 第 3 步选输出文件夹并开始），各文件独立会话互不串扰（测试使用 `accessibilityIdentifier`）。
2. 提供清晰的中文逐项进度列表、单张损坏文件自动跳过与原因汇总、中途取消及重试机制；严禁覆盖原始输入照片，取消或重试时完整保留已成功导出的文件。
3. 作为第二阶段（PS 核心离线功能补齐）的收官卡，逐行审查 `docs/product/compositor-capability-matrix.md` 中 `W-* / L-* / S-* / P-* / E-* / CF-* / PS-*` 全部条目：确认笔刷预设、多画板组织、印前等核心离线能力均已有通过证据或在此卡内补齐闭环，确保进入 `T-0421` 时不再遗留未实现的底层 PS 功能缺口。

## 验收标准

- [ ] AC1　用至少三张正常合成照片与一个损坏／非法输入文件执行同一中文批处理设置：有效照片按目标格式与尺寸准确输出独立文件，坏文件给出清晰中文失败原因且不中断整批；中途取消和重试后输入原件与已产出文件哈希完好。
- [ ] AC2　验证同一文档「重复上次操作」与多图批量处理的参数及输出像素一致；浅深色实窗截图确认全中文批处理面板清晰展示待处理列表、进度、跳过项与完成回执。
- [ ] AC3　能力矩阵中全部开源底座与 Photoshop 核心离线工作流条目均已具备通过证据或明确记录离线边界，无循环依赖，满足进入第三阶段（`T-0421`–`T-0424` 全量中文化与内部易上手特化）的前置封板条件。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
