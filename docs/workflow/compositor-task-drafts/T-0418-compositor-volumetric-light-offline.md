---
id: T-0418
title: 体积光与离线深度模型
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac, Assets
features: F-31
depends: T-0416
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0418 · 体积光与离线深度模型

## 目标

让上游体积光在断网的首个编辑会话内可用，保留原有光效和撤销路径。

## 对应源码

`app/ImageEngine/Compositor/IO/DepthModel.swift`、上游体积光滤镜实现和面板、`app/project.yml`、`app/Resources/LICENSES.md`、`app/Resources/Notices/licenses.json`、`.github/workflows/ci.yml`。

## 实施顺序

1. 核对 DepthMini 成品及中间权重、模型文件、转换工具与依赖的再分发许可。将固定且获准的资源或有上游对照的离线等效模型接入原效果入口。
2. 复用上游光源、雾、光束与渲染控制。以本地包定位模型，失败时明确区分缺失、损坏和取消，保留可恢复编辑。
3. 固定合成场景、镜头参数、光源位置和模型哈希，设计断网首开、重复预览、取消、全尺寸渲染及资源缺失用例。

## 验收标准

- [ ] AC1　从签名 Release 在禁用取件路径的冷启动场景首次应用体积光，检查遮挡关系、雾随深度和光束方向。测试素材和基准对照有固定来源。
- [ ] AC2　编辑后保存重开并全尺寸输出；取消和坏资源保留此前画面。查看原生浅深色截图和导出；确认模型与 NOTICE 随包，许可和哈希能独立回读。
- [ ] AC3　效果、包体及离线依赖对照有记录。与上游等效性或明确再分发权未闭合时保留相关覆盖矩阵状态，并继续领取相互独立的任务。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
