---
id: T-0412
title: 菜单、命令、快捷键、标签与工作区
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac
features: F-31
depends: T-0411
verify: L0,L2,L3
owner: AI
updated: 2026-12-01
---

# T-0412 · 菜单、命令、快捷键、标签与工作区

## 目标

从修图入口使用上游命令搜索、项目标签与布局工具，让菜单和快捷键始终作用于当前文档。

## 对应源码

`app/ImageEngine/Compositor/UI/ProjectTabs.swift`、`UI/ProjectTabLayout.swift`、上游命令注册和搜索视图、`IO/ProjectWatcher.swift`、`IO/ProjectController+ExternalChanges.swift`、`app/Apps/Mac/IOSPSApp.swift`。

## 实施顺序

1. 对照 T-0409 矩阵，把原项目标签、命令搜索、可重绑快捷键、跨文档复制和拖层接入当前窗口。保留上游英文命令键，给选定常用命令加中文别名，T-0421 补齐中文搜索。
2. 恢复原标尺、参考线、网格、对齐吸附、导航缩略图与全屏切换。沿用已有模型和命令，菜单按当前工作区和文字输入焦点启用。
3. 对照 T-0411 的保存事务接回本地文件观察。区分自身写入、无未保存编辑的外部修改、外部修改与未保存编辑冲突。后一种情况明确询问保留当前编辑还是重载，保留恢复副本。

## 验收标准

- [x] AC1　在 A 文档建组并把组复制或拖到 B，命令搜索执行一次可撤销编辑。核对 A/B 活跃图层及历史独立，`⌘Z` 随焦点作用。可重绑快捷键在重启后保留。
- [x] AC2　缩放时验证标尺、参考线拖入、网格吸附和导航缩略图，切换全屏再退出后原面板与焦点恢复。保存浅深色原生证据。
- [x] AC3　写入自身保存一次、合规外部修改一次及外部冲突一次，分别校对刷新与提示。无未保存修改被静默覆盖，另存／恢复并重开证据可回读。

## 验证与交接

依[恢复计划](../docs/workflow/compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。按本卡的原编号和验收目标执行。

### 交付物与检查

| 验收项 | 实际入口与检查 |
|---|---|
| AC1 | 产品修图页的菜单、命令搜索和快捷键设置复用上游注册与视图。原生测试从两张合成照片建立标签，使用原图层操作建组、通过剪贴板复制到另一标签，执行一条中英文可搜的命令并检查撤销及文档焦点。检查重绑冲突提示、实际新按键和重启后的持久设置。宿主对比两个工作区标签的图层 ID、父子关系、图像像素与历史。 |
| AC2 | 通过工作区菜单选择原标尺、参考线、网格、吸附、缩略图和全屏。原生从尺拖线并在缩放后检查参考线，验证全屏进出保留面板及快捷键焦点。宿主和保存重开检查参考线坐标及网格吸附。下载并打开实际浅深色窗口和签名 Release 证据。 |
| AC3 | 使用普通打开与保存入口、真实的本地磁盘包替换及现有文件观察器。宿主校验本次保存不重复刷新、干净工程复载与未保存冲突不静默替换；UI 检查冲突动作、保留当前版本并另存及原包重开。沿 T-0411 的完整内容校验、双槽草稿与回忆事件验证回归。 |

## 进度日志

- 2026-12-01　T-0411 完整及补证均已验收，从收口提交 `5eb2a9cdefc0dd5fb1797ffcbdd1b4ef085f182b` 建立 `codex/t-0412-compositor-commands-workspace`。产品当前 `CompositorWorkspaceCommands` 仅将保存、撤销和旋转注册到活动场景。上游命令搜索、快捷键、画布布局与包观察器源码在树内，先核对产品实际入口和命令路径。
- 2026-12-01　先行的原生用例 `CompositorWorkspaceUITests/testCommandSearchEditsTheActiveProjectAndReturnsKeyboardFocus` 由正常修图入口导入两张合成照片，要求活跃标签使用命令搜索并恢复键盘撤销。基线 `1cb2c6f3f221894aba08f1f5600847c5788dcd2e` 的 [run 46619298880](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46619298880) 最新仍排队。
- 2026-12-01　复用固定 Compositor 的原菜单实现、`CommandPaletteController`、`ShortcutSettings`、`ProjectWorkspace`、标尺／网格／缩放及 `ProjectWatcher`。目前工作树已接通双语关键词、菜单和剪贴板焦点、显示控制与全屏状态恢复；外部变化在已校验的正常包上区分自身保存、清洁复载与未保存冲突。重载时以新的未保存标签保留冲突版本。宿主回归覆盖上述文件实际写入，以及原有设置的冲突和持久化。尚需验证原生重绑、参考线拖入、跨文档编组／拖层、全屏和冲突提示，以及独立截图和签名包。
- 2026-12-01　初步实现已推送为 `ccb2eecce88bcae4d43f92987be41ae3a07a450f`。定向 [run 46621031571](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46621031571) 已核对 SHA，首次查询排队。基线诊断 [46619298880](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46619298880) 已核对为 `1cb2c6f3f221894aba08f1f5600847c5788dcd2e`，最新同样排队。
- 2026-12-01　基线 [46619298880](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46619298880) 托管 runner 未接单，注解位于 `artifacts/compositor-commands/46619298880/annotations.json`。初步实现 `ccb2eecce88bcae4d43f92987be41ae3a07a450f` 的 [run 46621031571](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46621031571) 通过 3 个定向宿主与 1 个原生 UI，覆盖活跃标签命令搜索、独立历史、快捷键设置持久化和文件外部变更保护。日志在 `artifacts/compositor-commands/46621031571/ci.log`。
- 2026-12-01　增补原生双语搜索、跨标签组复制、重绑冲突提示和重启、标尺拖入且保存重开、缩略图和全屏回到原框，以及外部包冲突后恢复副本真实保存重开；宿主增加像素及层级、网格吸附和保存回读。维护原产物门槛，新增对应浅深色截图的导出检查。上轮全量运行约 45 分钟，本轮新增多段原生交互，将 CI 作业上限设为 65 分钟。
- 2026-12-01　原生扩展候选 `66e967ead13523edaa5c54c15fd8e61816306eec` 已推送，定向 [run 46623221052](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46623221052) 已核对 SHA，首次查询排队。工作树与根目录仓库检查 0 error、0 warning，CI YAML 和 9 段 Bash 语法通过。
- 2026-12-01　独立复核后让冲突副本先使用现有双槽及顺序索引落盘，若写入失败或当前编辑在等待中改变就保留实时工程。补充故障与重试的宿主用例。外部复载等待未提交历史事务，连续强摘要核对非协调磁盘重写；全屏恢复关联进入时的会话，窗口切换与关闭确认按原布局还原。新建及关闭工程接入可重绑命令，键盘设置仅列已连到产品的菜单并保留原注册；原生用例在重启后验证新键。
- 2026-12-01　复核修订 `eadef9b0242ea07047544fffda9361e526b56322` 已推送。上一候选 run 46623221052 已获得 runner，正在跑原生检查。等待日志再派发复核修订，避免重复运行。
- 2026-12-01　下载 [run 46623221052](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46623221052) 日志与失败附件（`artifacts/compositor-commands/46623221052/`）：5 项宿主测试和命令搜索原生用例通过；两项 UI 失败定位为：`CompositorWorkspaceCommands` 替换 `.pasteboard` 时遗漏「全选（`⌘A`）」，导致保存面板及快捷键搜索框无法全选文本，另补齐辅助窗口焦点下的剪贴板分流；以及 `FloatingPanelController` 在 AX 树中为 `Dialog`、静态文本需匹配 `value`、标尺与导航缩略图补齐 `accessibilityIdentifier`。修复提交为 `b87a66481a928788c340a4ea94aa80cf986ca72f`，定向 [run 46628656526](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46628656526) 通过全部 73 项 SwiftPM、6 项 `CompositorWorkspaceTests` 与 3 项新增 `CompositorWorkspaceUITests`（归档于 `artifacts/compositor-commands/46628656526/`）。
- 2026-12-01　全量 [run 46630664070](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46630664070)（`b87a664`）通过 155/156 项，唯一失败为 `CompositorProjectCompatibilityUITests` 第 174 行 `app.menuItems["导出 PNG…"]` 因顶部「文件」菜单与工作区「导出」下拉菜单同名而命中多个元素（附件存档于 `artifacts/compositor-commands/46630664070/`）。将该查询限定到点击的导出菜单提交为 `aa06c27b2fe4ee06e911b9090d457c01f6533e48`，[全量 run 46640066978](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46640066978) 156/156 全绿通过。已完成独立产物回读、两张 960×640 浅深色截图亲自验视、签名 Release 实启核对与自查清单核验（无占位/TODO/未登记依赖，仓库检查 0 error / 0 warning），自查通过。

## 验收记录

候选 `aa06c27b2fe4ee06e911b9090d457c01f6533e48` 使用 Xcode 27.1 运行 [全量 run 46640066978](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46640066978)，SwiftPM 73/73（59 XCTest + 14 Swift Testing）、AppMac 宿主 57/57、原生 UI 26/26（共 156 项，零失败、零跳过）。

| 验收项 | 操作及结果 | 依据 |
|---|---|---|
| AC1 | 正常修图入口导入两张合成照片，通过 `⌘F` 命令搜索执行英文 `rotate clockwise` 与中文 `顺时针旋转`；在 A 文档执行 `group layers` 建 `Folder 1` 并用 `⌘C`/`⌘V` 跨标签复制到 B，分别验证活跃图层与 `⌘Z` 历史独立。打开「键盘快捷键」面板验证 `⌘S` 冲突提示与禁存，将 `Show Rulers`→`⇧⌘K`、`New Canvas`→`⌃⌘N`、`Close Project`→`⌃⌘W` 重绑并重启后逐项执行生效。宿主比对跨标签层级、像素字节与独立撤销，以及双语别名和设置持久。 | `CompositorWorkspaceUITests/testCommandSearchEditsTheActiveProjectAndReturnsKeyboardFocus`、`testRulersNavigatorAndCanvasOnlyWithPersistentShortcut`、`CompositorWorkspaceTests/testCopyGroupAcrossTabsKeepsHierarchyPixelsAndSeparateUndo`、`testBilingualCommandAliasesAndShortcutConflictPersistence`、`testProjectsKeepTheirOwnLayerPixelsAndHistoryAcrossTabs`（run `46640066978`）。 |
| AC2 | 使用重绑后的 `⇧⌘K` 显示标尺、`⌘'` 显示网格、命令搜索开启「吸附到 网格」，从水平标尺真实拖入参考线并 `⌘S` 保存为 `Guide.comp`，回读 `manifest.json` 确认水平参考线坐标；`⌘1` 后放大至 400% 验证导航缩略图出现；`F` 进入纯画布全屏隐藏面板、`Esc` 退出恢复精确原窗口尺寸、图层面板、标尺、缩略图与快捷键焦点；重启深色模式确认参考线坐标与「显示 › 清除参考线」可用。宿主验证网格吸附、关闭网格取消吸附与保存重开一致。 | `CompositorWorkspaceUITests/testRulersNavigatorAndCanvasOnlyWithPersistentShortcut`、`CompositorWorkspaceTests/testDraggedGuideSnapsToVisibleGridAndSurvivesPackageSave`（run `46640066978`）。 |
| AC3 | 宿主验证自身保存不重复刷新（`reloadCount == 0`）、编辑不透明度事务中延后外部复载并在提交后自动复载（`reloadCount == 1`）、未保存冲突不覆盖当前编辑并拒绝覆写原路径、另存为 `Kept.comp` 分配新 ID；另验冲突副本写入双槽草稿失败时保持实时编辑与不留残余标签，清理故障重试后草稿持久落盘。原生 UI 验证 `Watched.comp` 清洁外部复载（`320×224`→`384×224`）、未保存冲突弹出「磁盘上的工程已修改」并含双按钮，点击「重载并保留副本」后原标签更新至 `416×224` 且保留 `Watched（恢复副本）`（`224×384`），另存 `Recovered.comp`（新 `documentID`、原 `Watched.comp` 字节不变）并关闭重开通过。 | `CompositorWorkspaceTests/testProjectFileWatcherReloadsAnExternalPackageAndProtectsDirtyEdits`、`testConflictCopyRequiresDurableDraftAndCanRetryWithoutLosingCurrentEdit`、`CompositorWorkspaceUITests/testExternalPackageChangeReloadsAndPreservesAnEditableCopy` 与全量兼容回归 `CompositorProjectCompatibilityUITests`（run `46640066978`）。 |

已亲自打开并验视两张 960×640 原生 PNG 截图：
- 浅色 `artifacts/compositor-commands/46640066978/compositor-commands/1CEE2144-F553-48D7-AEFE-6BF10C89D1D2.png`（SHA-256 `59c860685bac7377c167f396af4502c9f655f447a28a8a35db9055f463529957`）：浅色标题栏与文档标签栏清晰可读，画布 400% 缩放，顶部/左侧像素标尺、网格及细分线、青色水平参考线与右上角导航缩略图完整呈现，底部状态栏与右侧图层面板无裁切重叠。
- 深色 `artifacts/compositor-commands/46640066978/compositor-commands/A4ED9637-51E8-4ED4-A303-12F58F3C82B9.png`（SHA-256 `96bb9f4aa186fc364edea0e34d499f6a0e2ace7fb8747c4b9f241e35ce87e5d5`）：重启深色外观下显示「已恢复草稿」标记、100% 缩放 `360 × 240 px` 变换框、持久化重绑按键切出的标尺、网格及同一青色参考线，对比度与焦点反馈正常。

已下载并独立核对 `artifacts/compositor-commands/46640066978/IOSPS.app.zip`（10,554,745 字节，SHA-256 `22594a51576a6288d4f45ee6944f6fe24fedd5ee7a09e8616a4754b73920720c` 与随包 `.sha256` 一致）：arm64、部署下限 macOS 26.0（`Info.plist` 与 `vtool` 一致）、ad-hoc 签名（1735 页、50 个资源封印）、空 entitlements、无测试夹具/Sparkle/未核权二进制；解包 Mach-O SHA-256 `1f548d4db20ff6a91fcf976b63d84d12dc3430f78d5d4b049901a9f23dda0b48` 与 `--compositor-workspace` 实启记录一致。独立回读清单保存于 `artifacts/compositor-commands/46640066978/windows-readback.txt`。本地 `git diff --check` 与 `python tools/check_repo.py` 均为 0 error、0 warning。

### 2026-12-01 · 界面中文化与易上手审计对齐记录

- 本切片已完成工作区标签、命令搜索、快捷键重绑、标尺／网格／吸附、导航缩略图与外部变更保护的底层及菜单恢复（维持 `done` 历史证据）。
- 审核确认遗留项：快捷键设置面板（`KeyboardShortcuts.swift`）、命令搜索面板占位文案（`CommandPaletteView.swift`）、网格设置弹窗（`GridSettingsSheet.swift`）、标签右键菜单及底部状态栏仍保留上游硬编码英文。上述英文界面清偿、自动化测试向 `accessibilityIdentifier` 迁移及动态中文操作提示条已统一划归 [T-0421](../docs/workflow/compositor-task-drafts/T-0421-compositor-chinese-quick-workspace.md) 执行，并由 [T-0430](../docs/workflow/compositor-task-drafts/T-0430-compositor-release-cutover.md) 进行全界面零英文残留终审。
