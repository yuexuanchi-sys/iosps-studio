---
id: T-0716
title: 作品回忆立体展册、回忆短片暗房放映室与素材库抽屉全面升级
milestone: M7
status: done
priority: P1
modules: DesignSystem, MediaIO, AppMac
features: F-02, F-15, F-34
depends: T-0714, T-0302, T-0506, T-0711
verify: L0,L2,L3
owner: AI
updated: 2026-12-06
---

# T-0716 · 作品回忆立体展册、回忆短片暗房放映室与素材库抽屉全面升级

## 目标
全面升级「作品回忆」「回忆短片」与「素材与模板库」三大内容创作浏览界面，落定光影横卷、本地收藏星标、抽取式暗房展台、暗房放映银幕框、胶片模板匣架、齿孔素材轨与磨砂典藏素材抽屉。

## 背景与依据
- 设计蓝图：[docs/workflow/shiguangbu-ui-redesign-plan.md](../docs/workflow/shiguangbu-ui-redesign-plan.md)
- 既有卡片：[T-0302](T-0302-edited-photo-memories.md)、[T-0506](T-0506-memory-movie-templates-and-flow.md)、[T-0711](T-0711-asset-library-import-templates.md)

## 范围
**做：**
- 作品回忆：保留按日分组列表并升级卡片质感，新增「光影横卷」视图、等宽滚轮页码、macOS Dock 式底部缩略索引带、实体抽出式暗房展台详情（含 `Esc` 归位）、本地收藏星标持久化（原子落盘 `favorites.json` + 仅看收藏筛选）与立体相框空态。
- 回忆短片：深灰暗房放映银幕框（像素 100% 中性）+ 机械时间码/时长滚轮、带色板标识与滑动暖铜选中框的胶片模板匣架、齿孔风格照片序列轨与流体光带导出进度条。
- 素材与模板库：磨砂典藏抽屉表现、双层 `matchedGeometryEffect` 滑动来源与分类胶囊、卡片悬停微抬升与轻勾回馈、在线 CC0 检索流光输入栏与骨架屏加载态及下载进度环反馈。

**不做：**
- 不破坏短片 8 套内置模板文案、照片排序/预览/导出行为或素材库既有离线/在线零自动联网契约。

## 验收标准
- [x] AC1（L2）：宿主单测验证回忆收藏星标原子持久化、重启保留、仅看收藏筛选与缺失条目清理。
- [x] AC2（L3）：原生 UI 验收作品回忆横卷视图/收藏/抽出详情、回忆短片暗房银幕框与模板匣架、素材库抽屉与在线骨架屏界面，全部既有 `PhotoMemoryUITests` / `PhotoMovieUITests` / `StudioExtensionsUITests` 零回归。

## 实施要点
- 在 `PhotoMemoryStore` 增设原子 `loadFavoriteIDs` / `saveFavoriteIDs`，由 `PhotoMemorySession` 统一管理并驱动 `PhotoMemoryTimelineView` 与全局 `⌘K` 检索。

## 需要用户提供 / 确认
- 无

## 进度日志
- 2026-12-06：创建任务卡，准备按批次 B8 连续推进。
- 2026-12-06：升级 `PhotoMemoryStore.swift`（原子落盘 `favorites.json`）与 `PhotoMemorySession.swift`，重构 `PhotoMemoryTimelineView.swift`（按日展册 + 新增「光影横卷」视图、等宽滚轮页码、Dock 缩略索引带、实体抽出暗房展台、收藏星标筛选与立体相框空态），升级 `PhotoMovieView.swift`（暗房银幕框 + 机械时间码、色板胶片模板匣架、齿孔素材轨与流体光带导出进度条）及 `StudioAssetLibraryView.swift`（磨砂典藏抽屉、双层滑动胶囊、悬停微抬与在线 CC0 骨架屏/下载环）。提交 `917672f81c8cbe41c5ffa907850e303351ed8bfa` 通过 [`release_gate` 47652837523](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47652837523)（含 `PhotoMemoryUITests`、`PhotoMovieUITests`、`AtelierRedesignUITests`）与 `47647032247`（`StudioExtensionsUITests.testAssetLibraryTemplatesEyeCareScalingPersistenceAndCompactLayouts`），并逐张目视核验横卷、暗房展台、放映室与全行零裁切素材库抽屉截图。
