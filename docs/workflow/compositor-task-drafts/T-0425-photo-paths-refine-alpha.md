---
id: T-0425
title: 精细路径、选区与 Alpha 通道补齐
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac
features: F-33
depends: T-0414
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0425 · 精细路径、选区与 Alpha 通道补齐

## 目标

围绕精细合成补足上游现有选区与镂空工具缺少的路径、修边和可重复使用的 Alpha 通道。

## 对应源码

`app/ImageEngine/Compositor/Document/Selection.swift`、`SelectionEdits.swift`、`LayerMask.swift`、`ShapeTool.swift`、`SplitChannels.swift`、上游图层与工具面板。

## 实施顺序

1. 依据能力矩阵复用已有形状和选区。只实现已实测缺少的路径节点、编辑手柄、路径转选区或矢量蒙版，保留可重开的形状记录。
2. 完善边缘预览、局部修边、恢复原边界和从 Alpha 载入；保存命名的 Alpha 通道，并尊重图层、画布边界和当前选择。
3. 将路径、通道和蒙版的事务纳入同一文档历史与存储。对照旧 `.comp` 缺这些字段时的解码，保证普通用户仍使用既有一键抠图。

## 验收标准

- [ ] AC1　在含直线、弧线与软边的样本上调整路径节点，路径转选区，生成蒙版后继续修边。结构、透明边和撤销均可核对。
- [ ] AC2　把选区保存为命名 Alpha，关闭并重开后载入，通道内容逐像素一致；删除或取消不影响其他通道和原素材。
- [ ] AC3　从实际界面完成高级路径，导出后检查透明边及遮罩是否一致，读回渲染及工程记录。矩阵中底座已有项的验证与新增项分开标证据。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
