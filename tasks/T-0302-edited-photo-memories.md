---
id: T-0302
title: 以已保存修图作品生成本地回忆时间线
milestone: M3
status: done
priority: P0
modules: BirthdayCore, MediaIO, AppMac
features: F-02
depends: T-0401
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-28
---

# T-0302 · 以已保存修图作品生成本地回忆时间线

## 目标与范围

从 App 内正常修图、保存到「回忆」找回作品。作品自动进入本地时间线，支持预览、回到工程继续编辑、选入短片。等待 T-0401 的正式编辑工程引用和成功保存入口。可用合成照片验收。

## 背景与依据

- [PRD §3/F-02](../docs/product/prd.md)、[交互流程](../docs/product/ux-flows.md)、[模块边界](../docs/architecture/modules.md)、[D-08](../STATUS.md)。

## 验收标准

- [x] AC1：在 App 内修改并成功保存两张合成照片工程，时间线立即出现两条并按最近编辑时间倒序排列。重启后顺序和条目保持，点击可以恢复对应工程。同一工程再次编辑成功保存，更新预览和时间并移到相应位置。另存为独立工程得到另一条，同时间时按稳定标识排序。（L1：`PhotoMemoryTimelineTests` 5/5；L2：`PhotoMemoryStoreTests` 2/2、`PhotoMemorySessionTests.testEndToEndSaveOrderRestartUpdateSaveAsAndTieBreak` 通过；L3：`PhotoMemoryUITests` 端到端在原生窗口保存 `memory-a`/`memory-b`、重开旋转再保存无重复置顶并 `⌘Q` 重启保持顺序，[run 46141649578](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46141649578) 全绿）
- [x] AC2：仅导入、打开旧工程浏览、未保存修改、无实质变化的重复保存、失败或取消保存、自动草稿与单独导出各自维持原列表和排序。验证失败写入后上一版作品仍可用，更新索引可重试且同一工程无重复记录。丢失工程、权限撤回或损坏缩略图时保留其他条目并提示操作。（L2：`PhotoMemoryStoreTests` 与 `PhotoMemorySessionTests.testNonSubstantiveActionsKeepTimelineIntactAndMovieHandoffUsesSavedVersion` 全覆盖验证 0o555 只读目录保留旧索引与幂等重试、丢失 `.comp`/0o000 权限撤回/损坏缩略图逐项隔离且健康条目可用）
- [x] AC3：空状态提供「去修图」，预览支持返回原位置，键盘能聚焦并打开条目。选择一条作品做短片时可解析已保存版本的素材引用。此处验收交接，完整模板预览与成片在 T-0506 验收。（L2：`PhotoMemorySessionTests` 实测交接至 `PhotoMovieSession` 的素材像素为保存后 `120×60` 而非原图 `200×120`；L3：`PhotoMemoryUITests` 验证空态「去修图」跳转、详情页 `Esc` 返回列表并保留焦点、点击「做短片」携 `memory-a` 进入短片页，并亲自回读 5 张 960×640 原生截图：`memories-empty`、`memories-light`、`memories-detail`、`memories-dark`、`memories-large`）
- [x] AC4：作品引用、时间和预览在本机应用数据范围内保存，使用合成图验证重启恢复。Git、CI 和截图只出现测试素材。（全部存储位于本机应用数据目录 `PhotoMemories/` 与 `Media/`，独立 Windows 回读 `artifacts/photo-memories/46141649578/windows-readback.txt` 与 5 张原生 PNG 已亲自打开审视，零隐私泄露）

## 实施要点

- 编辑工程以底座自身的稳定标识与本地引用为准，预览或成片素材用 MediaIO 的媒体引用。时间使用成功保存编辑的时点，日月分组在显示时按本机时区换算，排序用实际时点及稳定标识。
- 保存成功后幂等发布索引和预览。索引中断后可从成功保存的应用记录重试或补齐。保持最近一次有效记录可读，单个工程或缩略图出错时单独反馈。
- AppMac 接保存事件与列表，BirthdayCore 承载可测试的排序与更新规则，MediaIO 落盘并解析素材。验收使用 `swift test --package-path app`，加接入后的 AppMac scheme 测试与三种外观截图。

## 进度日志

- 2026-11-21：用户改定回忆来源。旧清单解析和原型示例继续作为历史证据。完成 T-0401 后将本卡解阻。
- 2026-11-24：明确同一工程无实质变化的保存保留条目及排序。仍待 T-0401 正常入口的成功保存回调与稳定工程引用。
- 2026-11-28：`T-0401` 已于 [run 46131867442](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46131867442)（`81e9575861e3`）验收通过并收口为 `done`，本卡前置清零并立即转为 `in-progress`。实施方案：在 `BirthdayCore` 落地 `PhotoMemoryEntry`／`PhotoMemoryTimeline`（纯逻辑倒序、稳定 `ProjectID` 去重与同时间戳次序、本机时区按日分组及 L1 单测）；在 `MediaIO` 落地 `PhotoMemoryStore`（与 `MediaLibrary` 协同原子发布已保存版本素材与 `timeline.json`，只读失败保护与幂等重试、逐项健康检测隔离丢失／权限撤回／坏缩略图）；在 `AppMac` 落地 `PhotoMemorySession`、`PhotoMemoryTimelineView`（空态「去修图」、列表／详情预览返回原位、键盘聚焦、点击继续编辑重开原 `.comp`、选入短片交接 `PhotoMovieSession`），接入主工具栏 `memories-entry` 并在 `xcode-27` 云端 CI 完成 L1/L2/L3 全量验收。
- 2026-11-28：在分支 `codex/t-0302-edited-photo-memories`（最终验证提交 `20986ce345349ec8b80922c153b5127b40ae6d44`）完成全部实现与两轮修复（修复 `PhotoMemorySessionTests` 异步断言自动闭包，以及离开回忆详情后未复位详情选中态的真实 UI 问题）。[run 46141649578](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46141649578)（`xcode-27`，macOS 27.0.1 / Xcode 27.1 / Swift 6.4，耗时 16m08s）全绿零跳过：SwiftPM **68/68**、宿主 `AppMacTests` **25/25**、原生 UI `AppMacUITests` **9/9** 全部通过。产物已下载至 `artifacts/photo-memories/46141649578/` 并执行独立回读（`verify_t0302.py` 全部通过，记录见 `windows-readback.txt`）：签名 Release ZIP 8.77 MB（SHA-256 `24ed84088de3107358b070b564b5eb58280cd3e2c58ecbe0d50eae3ebfb9387b`）、随包并实启 Mach-O 哈希一致（`cd7e01a2280247230f152b8d9cf6b7d22c6a4cf921a753f998d9d7baa3b2d548`、`minos 26.0`、`arm64`、`entitlements: {}`）；全部 5 张 960×640 原生截图（`927DE7CC-42DE-4385-95E9-B633DE9296CA.png` 空态、`7D4533B5-095A-44F4-9A77-D4B60AFE5EC4.png` 浅色列表、`496C3C91-B50E-4C86-AAFB-19879AF7B0B6.png` 作品详情、`9DC00952-B4AE-416A-B4D3-EF21669657EA.png` 深色重排重启一致、`ACDA31F9-4824-4257-ACC4-D54866AB33ED.png` 大字号外观）已亲自打开核验无误。全部 AC 达标，收口为 `done`。
