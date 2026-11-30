---
id: T-0429
title: 批处理与 Photoshop 核心剩余项
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac, MediaIO
features: F-33
depends: T-0412, T-0420
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0429 · 批处理与 Photoshop 核心剩余项

## 目标

补上本地重复工作流程，并确保能力矩阵里的真实专业差距都有验收去向。

## 对应源码

上游命令搜索与注册、`app/ImageEngine/Compositor/IO/ProjectWatcher.swift`、`IO/ImageExporter.swift`、现有批量素材入口与 `docs/product/compositor-capability-matrix.md`。

## 实施顺序

1. 复用固定上游重复上次操作和本地 `.comp` 交互，核查可安全批处理的调整及导出命令。不同工程作用于各自会话，使用明确的输入和目标。
2. 提供素材清单、处理设置、输出位置、进度、坏输入逐项报告及取消。只写合法目标路径，重试时保持已通过的输出和源文件。
3. 回看已恢复的上游能力和 Photoshop 工作流。将尚缺的轨迹、笔刷、画板、印前或其他真实核心差距逐项立卡，给 T-0430 加入可机器读取的依赖。

## 验收标准

- [ ] AC1　用至少三个合成输入和一个错误输入跑同一设置，成功项目按独立文件输出，失败可追踪；取消和重试后已有产物及输入哈希正确。
- [ ] AC2　同一文档重复上次滤镜和多文档批量导出参数一致。原生界面易区分处理对象、进度、取消与已完成结果。
- [ ] AC3　矩阵每个核心流程都有已通过证据、明确范围差异或关联的修复卡。核对新增依赖无环且 T-0430 等待所有需关闭的项。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
