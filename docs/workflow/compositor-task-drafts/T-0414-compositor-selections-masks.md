---
id: T-0414
title: 选区、蒙版与上游通道工具
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac
features: F-31
depends: T-0413
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0414 · 选区、蒙版与上游通道工具

## 目标

恢复固定上游的选区、图层蒙版和通道打包工具。

## 对应源码

`app/ImageEngine/Compositor/Document/Selection.swift`、`SelectionEdits.swift`、`ObjectSelection.swift`、`LayerMask.swift`、`LiveLayerMask.swift`、`SplitChannels.swift`、`UI/LayerMaskMenu.swift`、`IO/ChannelPack.swift`。

## 实施顺序

1. 登记并逐项接通矩形／圆形选框、自由与多边形套索、魔棒和物体／主体选区，复用上游增减、收扩、羽化、反选、移动和加载图层像素操作。
2. 让当前图层、组与剪贴关系能够使用原生蒙版；保留黑白灰绘制、填充、反相、羽化、联动和独立变换。在工具栏显示当前编辑目标。
3. 恢复 Channel Pack 与颜色通道拆层，核对 RGBA、遮罩和缺省通道。保存可重复使用的 Alpha 通道与专业路径在 T-0425 补齐。

## 验收标准

- [ ] AC1　在包含毛发边缘和透明区域的有许可样本中，用选区增减和羽化生成蒙版。用黑、白、灰编辑并变换蒙版，保存重开后像素和蒙版仍可改。
- [ ] AC2　对两层及嵌套组分别验证图层、组和剪贴蒙版，切目标时画笔更新正确层或蒙版，每次命令可以撤销。跑浅深色原生截图。
- [ ] AC3　用四张不同灰度标记图打包再拆分 RGBA，逐通道对照像素与透明度。取消或无有效目标保持工程，导出前能看出通道映射。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
