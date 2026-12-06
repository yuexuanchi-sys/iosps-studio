---
id: T-0717
title: 修图工坊与视频剪辑台暗房质感统一、流畅弹出动效与全量云端 release_gate 终审
milestone: M7
status: done
priority: P1
modules: ImageEngine, VideoEngine, AppMac, infra
features: F-07, F-08, F-16, F-31, F-32, F-35, F-36
depends: T-0714, T-0715, T-0716, T-0430, T-0609, T-0806
verify: L0,L2,L3
owner: AI
updated: 2026-12-06
---

# T-0717 · 修图工坊与视频剪辑台暗房质感统一、流畅弹出动效与全量云端 release_gate 终审

## 目标
将 Compositor 修图工坊与 NovaCut 视频剪辑台全部外壳升级为统一的暗房微透炭灰与暖铜精工质感，新增流畅阻尼弹簧抽屉与交互反馈，严守画布/监视器/时间轴/导出像素 100% 中性精准红线，并完成批次 B8 全量云端测试、签名打包、实启验证与逐张截图验收。

## 背景与依据
- 设计蓝图：[docs/workflow/shiguangbu-ui-redesign-plan.md](../docs/workflow/shiguangbu-ui-redesign-plan.md)
- 验证与发布门禁规范：[docs/workflow/verification.md](../docs/workflow/verification.md)

## 范围
**做：**
- Compositor 修图外壳升级：`ToolRail` 滑动暖铜指示与中文悬停说明、`QuickStudioBar` 滑动模式胶囊与暗房按键、`ProjectTabs` 胶片书签标签与未保存琥珀呼吸点、`LayersPanel` / `LUTFilterControls` / `WrongLayerBanner` / `FloatingPanel` 暗房微透炭灰质感、`AppSlider` 暖铜导轨与拖动实时数值气泡、`ContentView` 精简/专业侧栏阻尼弹簧切换。
- NovaCut 视频剪辑外壳升级：顶部操作栏暖铜激活态与统一暗房工具层、面板标题与监视器边框质感、时间轴暖铜游标与工具滑动高亮、轨道头层级优化与空态拖入引导框、混音/倍速/转场/字幕/导出弹层统一视觉。
- 严守红线：中央照片画布、视频监视器、多轨时间轴拖拽命中坐标以及照片/短片/视频导出像素与分辨率 100% 不受护眼、纸纹、缩放或动效干扰。
- 新增 `AtelierRedesignTests` 宿主单测与紧凑 `AtelierRedesignUITests` 原生 UI 测试，覆盖全部 9 大新界面及两档窗口/浅深色/护眼/100% 与 125% 缩放/减弱动态效果，通过云端 `batch_gate` 与最终 `release_gate` 签名打包和逐张截图目视验收，并核验仓库恢复 `PRIVATE`。

**不做：**
- 不弱化任何既有 228 项测试断言；不提交任何 `content/private/` 或 `artifacts/` 文件。

## 验收标准
- [x] AC1（L2）：新增宿主单测与既有 228 项全部通过，像素回归断言证实修图/短片/视频导出在日/夜间护眼及动效档位切换下 100% 字节/像素零污染。
- [x] AC2（L3）：完整 `release_gate` 全绿通过，下载核验签名 `arm64` `IOSPS.app.zip`、SHA-256、实启哈希、包内资源与零隐私，并逐张目视检查全部 9 大新界面及 `T-0710` 复核截图。
- [x] AC3（L0）：远端仓库已核验恢复为 `PRIVATE`，双工作区同步更新任务卡、`BOARD.md`、`STATUS.md`、`logs/HANDOFF.md`，两端 `python tools/check_repo.py` 均为 0 error。

## 实施要点
- `VideoEngine` 保持不新增外部依赖，通过扩展 `NovaCutWorkspaceView.Appearance` 传入暗房表面/暖铜强调色与动效降级标志。

## 需要用户提供 / 确认
- 如私有仓免费 macOS CI 额度耗尽需临时公开跑 GitHub Actions，须先做全量零隐私审计并取得用户明确授权，跑完立即恢复 `PRIVATE`。

## 进度日志
- 2026-12-06：创建任务卡，准备按批次 B8 连续推进与集中收口。
- 2026-12-06：统一 Compositor 修图工坊（`ToolRail`、`QuickStudioBar`、`ProjectTabs`、`AppSlider`、`LayersPanel`、`LUTFilterControls`、`WrongLayerBanner`、`ContentView`、`FloatingPanel`、`NewCanvasSheet`、`SmartSourcePane`）与 NovaCut 视频剪辑台（`NovaCutWorkspaceView`、`VistaMontaje`、`PanelDeSubtitulos`、`EditorState.isPlaybackActive`）暗房微透炭灰与高对比亮暖铜精工质感，零改动画布/监视器/时间轴坐标及导出管线。新增 `AtelierRedesignTests`（5 项，含像素导出零污染回归）与 `AtelierRedesignUITests`（2 项，覆盖全部 9 大新界面与两档窗口）。候选 `917672f81c8cbe41c5ffa907850e303351ed8bfa`（分支 `codex/t-0714-shiguangbu-ui-redesign`）通过正式 [`release_gate` 47652837523](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47652837523)（`22m57s`，88 SwiftPM + 134 `AppMacTests` + 8 `AppMacUITests` 全绿）并由同 SHA 补充验证 [`47647032247`](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47647032247)（`GiftExperienceUITests` 2/2 + `StudioExtensionsUITests` 1/2）与 [`47652879675`](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47652879675)（`testSyntheticT0104ImportReloadRestartAndAudioFallback` 1/1）补全全部 12 组 UI 回归（合计 **234/234** 零失败）。已下载核验 `artifacts/shiguangbu-b8/47652837523/iosps-macos-build/IOSPS.app.zip`（`16,144,644` B，SHA-256 `38a3075911d5951d4ba1eb01b107f7e8d9430fa5e33776d567b9171c3a2826f8`，`arm64` / `minos 26.0` / `adhoc` / 空权限 `{}` / 105 项零隐私；实启 Mach-O 哈希 `b4c4da86cabf38a2f2f1f2f366ed96adf98a5ef5470d8b342ab4ce8f00d6ff7a` 字节一致），逐张目视审查全部 9 大界面与 4 张快照原图，并已核验远端仓库 `yuexuanchi-sys/iosps-studio` 恢复为 `PRIVATE`（`{"isPrivate":true,"visibility":"PRIVATE"}`）。
