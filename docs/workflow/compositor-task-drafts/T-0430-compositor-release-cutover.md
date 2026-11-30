---
id: T-0430
title: 恢复版整体验收及旧实现清理
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac, MediaIO, infra
features: F-31, F-32, F-33
depends: T-0417, T-0418, T-0423, T-0424, T-0425, T-0426, T-0427, T-0428, T-0429
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0430 · 恢复版整体验收及旧实现清理

## 目标

在所有编辑、兼容与迁移验收齐备后切换默认修图入口，并回收旧入口与重复实现。

## 对应源码

`app/Apps/Mac/IOSPSApp.swift`、旧 `PhotoEditorView.swift` 的已替代部分、迁移启动参数、现有宿主与原生 UI 回归、`.github/workflows/ci.yml`、`docs/product/compositor-capability-matrix.md`。

## 实施顺序

1. 按矩阵回读上游功能、已验证 IOSPS 场景和 Photoshop 核心工作流。每个缺口以证据或用户明确批准的范围处理为准，各依赖均已关闭。
2. 把原有用户能力的回归断言迁到新入口。默认进入完整工作区，清理临时启动参数、被替代的旧页面和重复代码。保留仍服务旧工程读取、短片与 IOSPS 的代码和测试。
3. 由任务分支签名 Release 进行终验。记录上一个全绿候选和可复现回归素材，在普通启动、断网、浅深色和窄窗条件核对所有主流程。

## 验收标准

- [ ] AC1　功能矩阵逐项确认正常入口、旧工程与 Photoshop 核心验收证据。已完成的 T-0401–T-0408、T-0302、T-0701–T-0704 逐项找到迁移或经批准舍弃的实现记录。
- [ ] AC2　从签名 Release 默认启动完成快捷修图、图层蒙版、导入 PSD、礼物模板、旧作继续编辑，以及共享导出。断网、取消、损坏恢复和浅深截图有独立验视。
- [ ] AC3　现有包、宿主和 UI 回归均通过，保留 SHA、日志、截图、产物和许可。收尾 `python tools/check_repo.py` 为 0 error，再更新 STATUS 接续 T-0705。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
