---
id: T-0412
title: 菜单、命令、快捷键、标签与工作区
milestone: M4
status: in-progress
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

- [ ] AC1　在 A 文档建组并把组复制或拖到 B，命令搜索执行一次可撤销编辑。核对 A/B 活跃图层及历史独立，`⌘Z` 随焦点作用。可重绑快捷键在重启后保留。
- [ ] AC2　缩放时验证标尺、参考线拖入、网格吸附和导航缩略图，切换全屏再退出后原面板与焦点恢复。保存浅深色原生证据。
- [ ] AC3　写入自身保存一次、合规外部修改一次及外部冲突一次，分别校对刷新与提示。无未保存修改被静默覆盖，另存／恢复并重开证据可回读。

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
