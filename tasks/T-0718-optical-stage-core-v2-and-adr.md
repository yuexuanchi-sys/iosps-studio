---
id: T-0718
title: 离线 3D 光学引擎 stage-core V2、ADR-0009 与 MIT 许可合规登记
milestone: M7
status: in-progress
priority: P1
modules: DesignSystem, AppMac, Assets, docs
features: F-26, F-37
depends: T-0714, T-0715
verify: L0,L2,L3
owner: AI
updated: 2026-12-06
---

# T-0718 · 离线 3D 光学引擎 stage-core V2、ADR-0009 与 MIT 许可合规登记

## 目标
补签 `ADR-0009` 与升级 V2 全端架构方案，将 `stage-core` 升级至复用 `LBEILC/RhineLabUI` MIT 真实光学与物理管线（`SharedDepthAO`/`SharedDepthBokeh`/PR #15 优化）、彻底解决按列不切换与波动偏弱问题、打造大厅与 360° 完全一致的雕塑级六层程序化拾光盒与实景封面图集，离线封装入 `AppMac` 并完整登记 MIT 许可。

## 范围
**做：**
- 新增 `docs/decisions/ADR-0009-offline-optical-stage-and-music-boundary.md`，升级 `docs/workflow/shiguangbu-ui-redesign-plan.md` 与 `docs/product/features.md`。
- 在 `stage-prototype` 升级 `stage-core`：集成 `EffectComposer` + `SharedDepthAO` + `SharedDepthBokeh` + `frostedTransmissionGLSL` + PR #15 `ArchiveDrawCoverage`/`ArchiveShadowCoverage` 阴影缓存；修复 `(lane, row)` 映射使按列+按行双向拖拽均切换活跃拾光盒；拖拽实时激发强波动涟漪并大幅增强波浪起伏与斜率；以统一雕塑级六层程序化拾光盒几何取代分裂模型，支持动态 Cover Texture Atlas 渲染实景照片封面与 360° 六层真联动拆解（含音乐播放时底层黄铜音筒实时旋转）。
- Windows 本地 Playwright 自动化验证与逐张截图检查。
- 将离线构建产物封装进 `app/Resources/StageCore/`，在 `app/Apps/Mac/` 实现 `OpticalStageWebView` + `WKURLSchemeHandler`（`shiguangbu-stage://`，零端口零联网、路径穿越防护、离页/静态模式自动休眠释放 GPU），并在 `DesignSystem` 提供 `stageBackdrop` 矢量精装静帧槽位保障 `BirthdaySmokeSnapshot` 与静态护眼。
- 在 `app/Resources/Notices/`、`LICENSES.md` 与 `LicenseNoticeTests` 完整新增 `rhinelab-ui`（MIT）与 `threejs`（MIT）许可登记。

**不做：**
- 严禁引入 `RhineLabUI` 原仓库的 `.glb` 模型、商标、商业字体或 `.ogg` 音频。
- 严禁让 WebGL 渗入修图/剪辑核心引擎。

## 验收标准
- [ ] AC1（L0/本地）：`ADR-0009`、V2 计划与 B9 卡片通过 `python tools/check_repo.py` 0 error；`stage-core` 本地 Playwright 验证按列拖拽与按行拖拽均切换拾光盒、波动起伏明显、大厅与 360° 模型完全一致、封面照片清晰显示。
- [ ] AC2（L2）：`OpticalStageSchemeHandler` 路径穿越拦截、目录编解码、休眠状态机与 `LicenseNoticeTests` 15 项许可单测全绿。
- [ ] AC3（L3）：云端 `xcode-27` `batch_gate` / `release_gate` 实测离线 `WKWebView` WebGL2 正常出图，且 `BirthdaySmokeSnapshot` 4 变体保持零退化。

## 进度日志
- 2026-12-06：创建 B9 首卡并设为 `in-progress`（遵循 WIP=1），完成 `ADR-0009`、V2 蓝图升级与任务切片建档，开始升级 `stage-core` V2 光学与统一拾光盒引擎。
