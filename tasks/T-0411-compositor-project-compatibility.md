---
id: T-0411
title: 保留旧修图工程、草稿和回忆连接
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac, MediaIO, BirthdayCore
features: F-02, F-14, F-31
depends: T-0410, T-0302
verify: L0,L2,L3
owner: AI
updated: 2026-12-01
---

# T-0411 · 保留旧修图工程、草稿和回忆连接

## 目标

原型和 IOSPS 已保存的 `.comp` 工程从新的完整工作区继续编辑。保存、双槽草稿恢复及回忆登记沿一个工程标识和提交事务运行。

## 背景与依据

- [恢复计划](../docs/workflow/compositor-restoration-plan.md)、[T-0401 保存与恢复](T-0401-photo-editor-foundation.md)、[T-0302 作品时间线](T-0302-edited-photo-memories.md)、[基线清单](T-0409-compositor-upstream-inventory.md)。

## 验收标准

- [x] AC1　T-0409 两组历史 `.comp` 可用正常入口读取、副本保存、关闭和重开。对照项目 ID、画布、层级、变换、蒙版、文字／贴纸及基准渲染。无法读取的版本或资源有可恢复提示，源工程的文件校验和保持。（L2/L3）
- [x] AC2　一次实质保存更新一次原回忆条目；另存为分配新工程标识，后续保存更新相应项目。取消、失败、仅导出、草稿写入和恢复保持回忆列表不变。以既有边界用例覆盖写入失败、重复保存、目标冲突及重试。（L2）
- [x] AC3　同一文档退出后从有效草稿或回忆重开。主槽损坏使用备槽，失败不覆盖有效文件，多个标签顺序写入各自的草稿。签名 Release 实启、浅深色恢复截图及仓库检查有独立证据。（L0/L2/L3）

## 实施要点

1. 对照 `ProjectController`、`ProjectStore` 和 T-0401 的 `PhotoEditingSession`／`PhotoProjectAdapter`，把保存回调挂到成功提交的文档事务。沿用 `PhotoProjectReference`、`PhotoProjectSavedEvent` 和 `PhotoContentFingerprint`，每个项目协调写入、活跃会话与最近成功版本。
2. 复用同目录暂存、原子替换和双槽校验；给多个活动文档测试不同草稿键和退出时的冲刷顺序。保留旧版本解码。已解码的一般图层直接在完整工作区编辑；遇到额外的 IOSPS 数据用兼容读取处理并保留基准工程。
3. 迁移 `PhotoEditingSessionTests` 的保存矩阵和回忆回归，扩充旧包的结构检查、同路径冲突、连续成功保存和失败重试。将回忆「继续编辑」路由到已打开的文档或从 `.comp` 打开新标签，继续验证短片交接。

### 交付物与检查

| 验收项 | 交付和证据 |
|---|---|
| AC1 | 将 T-0409 已逐文件验收的工程迁入独立测试资源目标。原生 UI 用 Finder 打开旧工程，宿主比较工程和图层的结构、合成 PNG 与原件哈希，另存后重新打开测试副本 |
| AC2 | 由 `ProjectController` 的实际保存提交调用回忆事件。以同一宿主路径检查首次保存、无变更保存、另存身份、目标占用、写入失败、重试和仅导出。UI 通过真实另存面板验证取消与保存 |
| AC3 | 通过现有 `PhotoDraftRecoveryStore` 提供每文档的双槽和有序恢复入口。检查旧草稿兼容、损坏回退、两文档身份与回忆条目。完整 CI 下载并验视浅深色截图和签名包 |

假设：多个文档恢复到一个工作区的标签中，优先保留原工程、标签序和活跃文档。派生恢复有独立存储目录，检查旧双槽时只读旧数据。失败会保留有效草稿与上次成功保存的文件。

## 进度日志

- 2026-11-29　创建任务卡，待 T-0410 工作区验收后执行。
- 2026-11-30　T-0410 完整验收已核实。自累计提交 `e8234d102f87727a78080ca94d6e5b61adb55f2a` 创建 `codex/t-0411-compositor-project-compatibility`。对照正常入口当前调用的 `ProjectWorkspace.open`、`ProjectController.save` 及旧 `PhotoEditingSession`，保留上游 `EditorSession` 持有唯一文档。用两个已回读样本建立兼容回归，已复查样本来源、逐文件哈希和测试目标边界。
- 2026-11-30　旧工程基线用例提交为 `d77fa838c7e62badbb5aa63798c988b4fb36b3ef`，诊断 run `46465921288` 已派发，截至实现提交前仍排队。实现接通同一保存事务的回忆事件和新工程 ID，复用旧草稿格式并按标签存储双槽；回归覆盖两组原件逐文件字节、复制重开、权限冲突重试、回忆重开和双标签草稿。当前 `git diff --check` 与 `python tools/check_repo.py` 通过（0 error，0 warning）；等待候选的 macOS 编译、宿主、UI、截图和签名包实启。
- 2026-11-30　实现候选 `c45b86e9db305ecc3cdcfa3e64a8aaa39d53a5be` 的 [run 46468453784](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46468453784) 已通过 SwiftPM 和 Release 构建，正在跑 AppMac 测试。基线 run `46465921288` 首次未分配托管 runner，保留注解于 `artifacts/compositor-compatibility/46465921288/attempt-1/`，已按相同 SHA 重试。
- 2026-11-30　独立复核后的改动：以安装到编辑会话的规范快照作为旧工程基线，跨窗口检查保存目的路径；提供备用工作区索引并保护首次写入中断后的有效槽；恢复时核对磁盘项目 ID、保存代次与草稿状态，内容冲突时用新 ID 另存；取消的预览不会进入草稿，主动退出提交变换。新增宿主回归需要在精确新 SHA 上验证。
- 2026-11-30　run 46472187072 对应 `5065350e0435315c976eecb7b92516731ca01963`，因未获托管 runner 终止，AppMac 未运行。注解位于 `artifacts/compositor-compatibility/46472187072/annotations.json`。复核修订将完整内容比对放进协调替换，使用最新已提交标签名单镜像为备用索引，其他窗口的已提交编辑可在当前窗口预览时独立写入。新宿主回归及独立产物仍待验证。
- 2026-11-30　首轮完整 [run 46468453784](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46468453784) 在 `c45b86e9db305ecc3cdcfa3e64a8aaa39d53a5be` 通过 SwiftPM、Release 编译、46/47 宿主和 23/23 原生 UI。保存事件、损坏主槽回退、真实另存与取消、回忆重开和重启均通过。唯一失败用例在 `packageBytes` 以未解析的 /var 路径长度截取 /private/var 路径，两个项目的相对键均被截错。修复比较规范化路径组件，保留所有文件的逐字节断言。日志和失败附件位于 `artifacts/compositor-compatibility/46468453784/`。失败 run 未进入签名包回读与成功截图导出。
- 2026-11-30　当前候选 `301d1f7e9b96495fa33dee459b5774bd95e40a02` 已推送，[完整 run 46475747896](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46475747896) 已核对 SHA，首次查询排队。
- 2026-12-01　run 46475747896 第一次未分配托管 runner，注解已保存在 `artifacts/compositor-compatibility/46475747896/attempt-1/`。第二次完整运行仍为同一 SHA，已开始 SwiftPM。
- 2026-12-01　同一 run 的第二次尝试通过 73 个 SwiftPM 测试，固定 XcodeGen 下载收到 HTTP 618。已存日志和注解于 `artifacts/compositor-compatibility/46475747896/attempt-2/`。同一公开资产重新下载后两个请求均返回 200，SHA-256 均与固定值一致。第三次仍为同一候选，已经通过下载并开始 Release 构建。
- 2026-12-01　run 46475747896 第三次尝试通过 SwiftPM 和固定 XcodeGen 下载，Release 编译的唯一报错为草稿恢复文件读取 `NSWindow.isKeyWindow` 时在 `MemberImportVisibility` 下缺少显式 AppKit 导入。日志保存于 `artifacts/compositor-compatibility/46475747896/attempt-3/`。已补显式导入，继续验收精确新候选。
- 2026-12-01　产品候选 `6226254ef1e4fa9d4a5ef3263a566798f5bbeda2` 在 [run 46607793667](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46607793667) 通过 73 个 SwiftPM、52 个 AppMac 宿主、23 个原生 UI。独立打开两张 960×640 截图，并回读签名 ZIP 的 1722 个代码页、50 个资源封印、空权限和实际带参数的实启 Mach-O。证据在 `artifacts/compositor-compatibility/46607793667/windows-readback.txt`。逐条回查发现 AC1 的坏版本／坏图片正常入口提示缺单独证据。补充同一原生用例验证提示、保留当前标签和继续操作，并从普通导出入口验证实质编辑后取消另存与只导出时回忆为空。产品源码与通过上述回归的候选逐字节一致。
- 2026-12-01　补证提交 `9d160281d35ae6678a435c3d145a6c82dc0fefa3` 只改原生测试和任务卡。[定向 run 46615396274](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46615396274) 已确认 SHA，首次查询排队。
- 2026-12-01　[定向 run 46615396274](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46615396274) 通过 8 个宿主测试，坏版本的 NSAlert 标题与详情断言通过。测试原先复用 Finder 保存按钮定位，无法匹配警告的 `action-button-1`。改按实际警告按钮操作并断言警告关闭。日志和失败附件已保存。
- 2026-12-01　补证提交 `3b285167981d75dcadedd869b3edc4e925f46b32` 的定向 [run 46616728619](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46616728619) 已确认 SHA，当前排队。

## 验收记录

产品候选 `6226254ef1e4fa9d4a5ef3263a566798f5bbeda2` 使用 Xcode 27.1 的 [完整 run 46607793667](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46607793667)。SwiftPM 73/73、AppMac 宿主 52/52、原生 UI 23/23，零失败及跳过。补证候选 `3b285167981d75dcadedd869b3edc4e925f46b32` 的 [run 46616728619](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46616728619) 通过 8 个定向宿主和 1 个强化原生 UI。用 `git diff --exit-code <产品候选>..<补证候选> -- app ':(exclude)app/Tests' .github tools` 确认产品及构建输入无差异。

| 验收项 | 操作及结果 | 依据 |
|---|---|---|
| AC1 | 正常窗口从系统工程面板打开原型及 IOSPS v22 工程。宿主校验 ID、画布、层级、图层资源、文字、变换、蒙版及可信合成像素；逐字节比对原件、存储副本并用工作区重新打开。补证通过不受支持的版本和损坏图层实体，确认原生警告详情、可关闭及当前标签、图层、尺寸保持。 | `CompositorProjectCompatibilityTests/testHistoricalFixturesOpenWithEditableLayersAndBaselinePixels`、`CompositorProjectCompatibilityUITests/testOpenHistoricalProjectsAndSaveCopyThroughNormalEntry`。原始 14 个样本文件核对在 `artifacts/compositor-compatibility/pinned-fixture-readback.txt`，补证日志位于 `artifacts/compositor-compatibility/46616728619/ci.log`。 |
| AC2 | 原生另存取消后从导出菜单写出 PNG，回忆仍为空。成功另存分配新 ID，回忆「继续编辑」重开已关闭副本。宿主验证无变化保存、旧版本升级、同路径或跨窗口冲突、权限失败重试、后续同 ID 保存，以及协调替换保护等长资源变更。原回忆至短片的原生回归继续通过。 | `testSaveEventsRetainIdentityAndProtectConflictingDestinations`、`testUneditedHistoricalFormatUpgradeDoesNotPublishAnEditedMemory`、`testCoordinatedReplacementDetectsSameSizeExternalAssetChange`、`PhotoMemoryUITests/testEmptyStateSaveTwoMemoriesReorderContinueEditMovieHandoffRestartAndAppearances`。 |
| AC3 | 旧双槽只读迁移，主槽和主索引损坏可回退，首次索引缺失可从有效槽恢复。正常退出提交变换，取消的预览不进入草稿；另一窗口可同步持久化自己的标签。改动过的磁盘包和冲突草稿均可保留。正常 App 重启恢复两个有序标签、选中当前标签和未保存旋转；保存包内容维持原已保存状态。 | `testRestoreLegacyDraftAndRecoverOneDamagedTabWithoutChangingTheOther`、`testIndexedDraftsSurviveMissingFirstIndexAndCorruptPrimaryIndex`、`testDraftShutdownCommitsTransformAndExcludesCancelledAdjustmentPreview`、`testRecoveryUsesNewerSavedPackageAndPreservesConflictingDraft` 与强化原生 UI。 |

已独立打开两张 960×640 PNG。浅色 `artifacts/compositor-compatibility/46607793667/compositor-compatibility/4C4D2485-84ED-4DC0-BDF2-FE9A68281DFC.png` 显示由回忆重开的 `Legacy Copy`，画布 224×320，文字选区与合成图层可见。深色 `C1704072-4A21-4741-A7F7-8BF10E0983C1.png` 处于同一目录，显示活跃副本的未保存标记、已恢复草稿提示及 320×224 画布。顶部悬停提示来自原生按钮，选中标签及恢复提示仍清楚可读。

已下载并校验 `artifacts/compositor-compatibility/46607793667/IOSPS.app.zip`（10,496,492 字节，SHA-256 `9ac734f6d88660d302483b02c6d5bfcf9359b0792e2d6573ae5609fab79afe32`）。独立回读 arm64、部署下限 macOS 26.0、ad-hoc 签名、1722 个代码页和 50 个资源封印、空 entitlements。解包 Mach-O SHA-256 `f7a1b0ba577e4067f0c367169a9429344486b5e70f9b9084ee66937d61962bb7` 与 run 记录的 `--compositor-workspace` 实启一致。详细命令、校验和及路径见同一目录的 `windows-readback.txt`。本地 `git diff --check`、`python tools/check_repo.py` 通过，0 error、0 warning。
