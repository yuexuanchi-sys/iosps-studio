---
id: T-0410
title: 从修图入口恢复 Compositor 编辑工作区
milestone: M4
status: ready
priority: P0
modules: ImageEngine, AppMac
features: F-31
depends: T-0409
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0410 · 从修图入口恢复 Compositor 编辑工作区

## 目标

签名任务候选按迁移启动参数从正常修图入口进入 Compositor 工作区，画布、图层工具和项目标签在同一个窗口可操作。保留生日、回忆、短片和剪辑的导航。

## 背景与依据

- [恢复计划](../docs/workflow/compositor-restoration-plan.md)、[派生原型](T-0008-compositor-integrated-prototype.md)、[接入差异](T-0401-photo-editor-foundation.md)、[模块卡](../docs/architecture/modules.md)。

## 验收标准

- [ ] AC1　从产品「修图」导入两个合成图像为独立文档，原生标签、`LayersPanel` 与 `EditorCanvas` 可见。切标签后图层／画布同步，执行一次旋转并通过上游历史撤销，另一文档像素与历史保持。（L2/L3）
- [ ] AC2　进入生日页再返回修图时恢复同一个文档及焦点。常规菜单命令只落到活跃编辑会话。生日页、回忆、短片、剪辑和旧修图已有回归继续通过。（L2/L3）
- [ ] AC3　`python tools/check_repo.py`、`git diff --check` 通过。任务分支 macOS CI 全绿，在适中及窄窗口保存浅深色原生截图，独立验视图层入口、文档标签、画布和导航。解包签名 Release 实启并核对提交、Mach-O SHA 与最低系统。（L0/L2/L3）

## 实施要点

1. 在 T-0409 固定的累计候选上建立 `codex/t-0410-compositor-workspace` 隔离工作树。从固定上游和原型 `app/Prototype/Editor/` 对照迁入 `ContentView.swift`、`UI/ProjectTabs.swift`、`UI/ProjectWindowBridge.swift` 及其真实依赖，保留来源和文件改动理由。
2. 在 `app/Apps/Mac/IOSPSApp.swift` 用任务候选启动参数接通同一修图入口，每个进程选择一套工作区。对照 `app/ImageEngine/Compositor/Document/ProjectWorkspace.swift`、`IO/ProjectController.swift` 和现有适配层，识别文档的唯一会话持有者。以两个测试文档检查导航切换、关闭和命令路由。T-0430 完成测试迁移后统一切换默认入口并清理启动参数。
3. 在 `app/Tests/AppMacUITests/` 添加或迁移原生入口、标签、焦点及场景导航用例。用 `.github/workflows/ci.yml` 记录本切片截图。把完整工具的恢复和旧工程数据验收分别交给后续对应切片。

## 进度日志

- 2026-11-29　创建任务卡，待 T-0409 锁定基线后执行。
