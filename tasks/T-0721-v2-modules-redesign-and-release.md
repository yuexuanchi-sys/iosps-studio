---
id: T-0721
title: 全端 10 大模块深度美学重构、集中单测与云端 batch_gate/release_gate 终审
milestone: M7
status: ready
priority: P1
modules: DesignSystem, ImageEngine, VideoEngine, AppMac, infra
features: F-07, F-08, F-15, F-16, F-26, F-34, F-35, F-36, F-37, F-38
depends: T-0718, T-0719, T-0720
verify: L0,L2,L3,L4
owner: AI
updated: 2026-12-06
---

# T-0721 · 全端 10 大模块深度美学重构、集中单测与云端 batch_gate/release_gate 终审

## 目标
彻底抛弃旧版圆角白框与重复按钮堆砌骨架，以 V2「拾光簿 · 光学典藏馆」统一美学推倒重构全端剩余模块外壳，通过轻量 `batch_gate` 验证云端 `xcode-27` WebGL2 稳定出图后跑通完整 `release_gate` 签名交付、逐张目视核验终版实拍截图，并将仓库立即恢复私有与同步双端档案。

## 范围
**做：**
- 全局壳层与自适应液态玻璃顶栏：启用顶部融屏并在切入修图/剪辑时自动切换 `.toolbarColorScheme(.dark, for: .windowToolbar)` 消除顶栏色差割裂；确保 `760×640 + 125%` 缩放下全 8 枚顶栏控件零 `>>` 溢出、精准命中。
- 全面升级：回忆短片（撤除右侧列表、居中 60% 暗房银幕、底部 35mm 齿孔照片带与精装胶片模板匣架）、素材库（168pt 建筑分栏典藏抽屉 + 差异化展示）、修图工坊与视频剪辑台（四栏精炼合二释放画布空间、纯中性 `#111111`/`#171717` 暗房零色偏、`<820pt` 自适应零裁切）、全局 `⌘K`（修复同帧 sheet 竞争并纳入拾光盒检索）、设置页（4 分区左导航、修复夜间护眼白块、新增 3D 画质与释放 GPU 开关）及藏书票关于页（15 项许可）。
- 补全单测与紧凑 UI 回归套件，严禁删弱既有测试断言。
- 零隐私审计 → 按用户授权临时公开仓运行 `batch_gate` 验证 `WKWebView` WebGL2 与单测 → 修净云端问题后运行完整 `release_gate` → 下载核验签名 `arm64` `IOSPS.app.zip`（SHA-256、包内 `StageCore`/`Notices`/空权限/零 `content/private/`）与逐张目视审视终版 macOS 实拍截图 → 立即恢复仓库 `PRIVATE` 并核验 → 双工作区同步任务卡、`BOARD.md`、`STATUS.md`、`logs/HANDOFF.md`，两端 `python tools/check_repo.py` 0 error。

## 验收标准
- [ ] AC1（L2）：SwiftPM + `AppMacTests` 全绿，包含像素零污染隔离、`LicenseNoticeTests` 15 项、`MemoryLightBoxStore`、音频/QQ 音乐互斥及 `OpticalStage` 桥接单测。
- [ ] AC2（L3/L4）：精确候选 SHA 通过完整 `release_gate`，下载核验签名 `IOSPS.app.zip` 与全部终版 960×640 / 760×640 浅/深/日/夜实拍截图无裁切无色偏无英文残留；仓库已恢复 `PRIVATE` 且双端 `check_repo.py` 为 0 error。

## 进度日志
- 2026-12-06：完成任务切片建档，作为批次 B9 终审收官卡。
