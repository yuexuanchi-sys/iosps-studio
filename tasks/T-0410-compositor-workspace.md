---
id: T-0410
title: 从修图入口恢复 Compositor 编辑工作区
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac
features: F-31
depends: T-0409
verify: L0,L2,L3
owner: AI
updated: 2026-11-30
---

# T-0410 · 从修图入口恢复 Compositor 编辑工作区

## 目标

签名任务候选按迁移启动参数从正常修图入口进入 Compositor 工作区，画布、图层工具和项目标签在同一个窗口可操作。保留生日、回忆、短片和剪辑的导航。

## 背景与依据

- [恢复计划](../docs/workflow/compositor-restoration-plan.md)、[派生原型](T-0008-compositor-integrated-prototype.md)、[接入差异](T-0401-photo-editor-foundation.md)、[模块卡](../docs/architecture/modules.md)。

## 验收标准

- [x] AC1　从产品「修图」导入两个合成图像为独立文档，原生标签、`LayersPanel` 与 `EditorCanvas` 可见。切标签后图层／画布同步，执行一次旋转并通过上游历史撤销，另一文档像素与历史保持。（L2/L3）
- [x] AC2　进入生日页再返回修图时恢复同一个文档及焦点。常规菜单命令只落到活跃编辑会话。生日页、回忆、短片、剪辑和旧修图已有回归继续通过。（L2/L3）
- [x] AC3　`python tools/check_repo.py`、`git diff --check` 通过。任务分支 macOS CI 全绿，在适中及窄窗口保存浅深色原生截图，独立验视图层入口、文档标签、画布和导航。解包签名 Release 实启并核对提交、Mach-O SHA 与最低系统。（L0/L2/L3）

## 实施要点

1. 在 T-0409 固定的累计候选上建立 `codex/t-0410-compositor-workspace` 隔离工作树。从固定上游和原型 `app/Prototype/Editor/` 对照迁入 `ContentView.swift`、`UI/ProjectTabs.swift`、`UI/ProjectWindowBridge.swift` 及其真实依赖，保留来源和文件改动理由。
2. 在 `app/Apps/Mac/IOSPSApp.swift` 用任务候选启动参数接通同一修图入口，每个进程选择一套工作区。对照 `app/ImageEngine/Compositor/Document/ProjectWorkspace.swift`、`IO/ProjectController.swift` 和现有适配层，识别文档的唯一会话持有者。以两个测试文档检查导航切换、关闭和命令路由。T-0430 完成测试迁移后统一切换默认入口并清理启动参数。
3. 在 `app/Tests/AppMacUITests/` 添加或迁移原生入口、标签、焦点及场景导航用例。用 `.github/workflows/ci.yml` 记录本切片截图。把完整工具的恢复和旧工程数据验收分别交给后续对应切片。

### 交付物与检查

| 验收项 | 交付和证据 |
|---|---|
| AC1 | 从原型迁入工作区外观、标签条和窗口桥。AppMac UI 从真实修图入口经 Finder 分别导入两张合成图，按图层名和画布尺寸核对两标签，在图像菜单旋转，再通过原有历史撤销 |
| AC2 | 将菜单路由绑定到当前场景的活跃工作区，离开修图时菜单禁用。原生 UI 跨生日页往返后直接用画布键切工具，检查历史归属；完整 CI 保留原应用回归 |
| AC3 | 在同一个签名 ZIP 的迁移启动路径验证启动哈希。下载任务候选的浅、深色原生窗口截图，实际窗口尺寸检查标签、画布、图层及导航，回读全量 CI 和本地自检 |

假设：采用进程参数 `--compositor-workspace` 进入派生编辑器，隔离验证数据。此切片优先恢复可视工作区及当前文档的最小命令入口，旧工程持久化语义由 T-0411 复验，完整菜单和重绑由 T-0412 收口。

## 进度日志

- 2026-11-29　创建任务卡，待 T-0409 锁定基线后执行。
- 2026-11-30　从已推送 T-0409 累计提交 `191f938f40d133b3b5fd0b1f87988a9b71d34079` 建立 `artifacts/worktrees/t-0410-compositor-workspace`。复用现有 `ProjectWorkspace`、`EditorSession` 及 `ProjectController`。先在 `CompositorWorkspaceUITests` 写正常入口和多标签命令路由的回归用例。
- 2026-11-30　入口回归提交 `442169e27088d253405b21b7c1dce03f75f6c702` 已推送，并派发同 SHA 的 [run 46386272484](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46386272484)。用例应在旧修图视图找不到派生工作区导入控件处失败，待 macOS 日志证实。已核对原型的 `ContentView`、`ProjectTabs`、`ProjectWindowBridge` 与产品的 `ControlHelpers` 和 `ProjectWorkspace.receive`。拟把原型标签放在修图页内，继续让产品原有 App 工具栏负责页面切换。
- 2026-11-30　实现提交 `714e88833509bd506f0ab389643fec57802224f3` 已推送，[run 46387486718](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46387486718) 已核对 SHA 并运行。来源 `ec71c690` 的 `ContentView.swift` 保留原画布、图层和浮动面板，复用已在产品的 `ControlHelpers`；`UI/ProjectTabs.swift` 把标签、拖放和导入接到页内栏；`UI/ProjectWindowBridge.swift` 沿用窗口代理，在切页时保留工程关闭保护。`IOSPSApp` 的实验参数启用派生工作区，`CompositorWorkspaceCommands` 限定旋转及历史命令的活跃会话。
- 2026-11-30　Windows 上 `git diff --check`、`python tools/check_repo.py`、CI YAML 与各脚本 `bash -n` 通过。新增宿主用例比对活跃标签切换时独立像素、工程 ID 和历史；新增两张原生截图的导出和实际签名 Release 进程参数、SHA 的核对步骤。等待 macOS 编译、UI 和 ZIP 证据。
- 2026-11-30　回读负向候选 [run 46386272484](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46386272484)。原生用例从正常修图入口运行，在缺少派生工作区导入控件处按预期失败，其余 20 项 UI 通过。
- 2026-11-30　[run 46387486718](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46387486718) 进入派生工作区并完成实际 Finder 导入。SwiftPM、Release 和 44 项宿主检查通过，两项新 UI 失败，其余 20 项 UI 通过。失败附件证实尺寸暴露为 AX `value`，外层标签组覆盖了文档按钮的 AX 名称。深色重启时主窗未恢复，既有用例通过正常的 ⌘N 重建窗口。按证据补齐独立标签语义、尺寸读法及窗口入口。日志和失败附件在 `artifacts/compositor-workspace/46387486718/`。
- 2026-11-30　CI 手动参数 `workspace_preflight=true` 用于定向诊断三个新增宿主和 UI 用例。完整验收仍用默认分支运行，包括全量回归、两张实际尺寸截图和签名包实启。
- 2026-11-30　修正候选 `a604f309f43b80003b85e8b3b1bada7eec3031df` 已推送，[run 46454637374](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46454637374) 已核对 SHA 及排队状态。
- 2026-11-30　修正 SHA 的 [run 46454637374](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46454637374) 定向通过三个用例。宿主检查两文档独立像素和历史，原生用例验证真实导入、菜单旋转、生日页往返与快捷键，以及深色窗缩至宽度不超过 800pt 后的标签与图层。日志保存在 `artifacts/compositor-workspace/46454637374/ci.log`。
- 2026-11-30　同 SHA `a604f309f43b80003b85e8b3b1bada7eec3031df` 的 [run 46457269255](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46457269255) 已运行，采用默认完整验收路径。待核实全量回归、两种窗口截图与签名 ZIP。
- 2026-11-30　AC1：[run 46457269255](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46457269255) 对 `a604f309f43b80003b85e8b3b1bada7eec3031df` 通过宿主 `testProjectsKeepTheirOwnLayerPixelsAndHistoryAcrossTabs`，以及正常修图入口、Finder 导入两张合成图、选择对应标签和图层、菜单旋转及撤销的原生用例。另一文档工程 ID、PNG 和历史独立，源文件字节一致。
- 2026-11-30　AC2：同 run 的 `testActiveProjectAndKeyboardRoutingThroughProductNavigation` 验证生日页时旋转菜单禁用，返回恢复同一标签，立即通过键盘进入裁剪，⌘Z 作用于旋转过的活跃文档。原有生日、回忆、短片、剪辑及旧修图回归继续通过。共 73 SwiftPM、44 宿主、22 UI，139 项零失败零跳过。
- 2026-11-30　AC3：已打开 `artifacts/compositor-workspace/46457269255/compositor-workspace/` 的浅色 `light/810CBAF8-CA0A-474A-B94E-23C28C4095FC.png`（960×640）和深色 `dark/E581958D-BD15-41F8-A013-EA80DBF2D893.png`（760×640）。两个标签、App 导航、当前画布、图层和焦点轮廓都可见。窄窗下横向变换栏只显示部分字段，滚动可继续查看，发现性和布局交由 T-0421 复验。
- 2026-11-30　ZIP SHA-256 `021b6ce10915a89a6254c506d29a60b1008d71fe71a890f622c370e4db73a3f5`。独立验证 arm64／macOS 26.0、ad-hoc 签名代码页 1,702 个、资源封印 50 个、空权限，实际启动路径含 `--compositor-workspace` 且 Mach-O SHA-256 `55edce69695028780552d769f3284fb73f3b9216d945a6ea6b6eda6df9c84bc2` 与 ZIP 一致。本地 `git diff --check`、仓库自检及 CI YAML/Bash 检查通过。产物、`ci.log` 和 `windows-readback.txt` 在同 run 目录，自查通过。
