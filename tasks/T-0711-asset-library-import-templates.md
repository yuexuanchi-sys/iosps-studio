---
id: T-0711
title: 统一素材库、合规开源素材扩展、本机导入与跨模块模板复用
milestone: M7
status: done
priority: P1
modules: TemplateKit, MediaIO, ImageEngine, VideoEngine, AppMac, Assets
features: F-34
depends: T-0422, T-0424, T-0506, T-0609, T-0706
verify: L0,L1,L2,L3
owner: AI
updated: 2026-12-06
---

# T-0711 · 统一素材库、合规开源素材扩展、本机导入与跨模块模板复用

## 目标
提供可复用的统一素材库入口，接入合规的开源宽松许可素材来源，支持用户在「修图」「回忆短片」「视频剪辑」正常工作流中切换来源、导入贴纸/LUT/特效预设/模板，并从当前成果保存可复用模板及导出默认占位保护隐私的分享模板包。

## 背景与依据
- 视觉与许可登记：[docs/product/visual-style.md](../docs/product/visual-style.md)、[app/Resources/LICENSES.md](../app/Resources/LICENSES.md)
- 离线与社区边界：[CLAUDE.md](../CLAUDE.md)、[docs/charter.md](../docs/charter.md)、[docs/product/ux-principles.md](../docs/product/ux-principles.md)

## 范围
**做：**
- 统一可复用素材库（顶部工具栏、菜单及修图/回忆短片/视频剪辑内直接呼出，支持按来源切换：`拾光簿内置`、`Fluent 3D 表情贴纸 (MIT)`、`Noto 彩色表情贴纸 (Apache-2.0)`、`GTG 电影 LUT (CC0-1.0)`、`本机导入`，以及获准后的主动触发只读在线 CC0 目录）。
- 新增合规随包素材与各模块可直接应用的资产：修图新增 20 枚开源贴纸、3 套 CC0 电影 LUT、多套一键特效预设及扩展模板；回忆短片新增带真实 LUT 渲染的电影感短片模板与用户自定义模板；视频剪辑新增 3 套 CC0 电影 LUT、多套剪辑风格特效预设与可套用的剪辑工程模板。
- 本机导入贴纸（PNG/JPEG/HEIC/TIFF/WebP）、LUT（`.cube` 1D/3D，支持最高 65³ 自动三线性重采样兼容 `CIColorCube`）、版本化特效预设（`.iosps-fx.json` v1）和模板/模板包（`.iosps-template.json` / `.iosps-pack` v1），处理坏文件、SHA-256 重复去重和失效引用隔离。
- 修图、回忆短片、视频剪辑均支持从当前成果保存为自定义模板并持久化跨重启；支持导出可分享模板包（默认使用媒体占位符，或明确选择是否打包自定义贴纸/配乐/LUT），保护原工程与个人媒体。
- 核查多个外部素材库官方许可与条款，登记已接入来源的版本/许可/再分发条件，隔离并记录 Pixabay/Pexels/Unsplash/Freesound/OpenMoji 等不合规或受限来源缺口。

**不做：**
- 不接入账号体系、云同步、社区发帖、非商用（NC）或强传染（GPL/CC BY-SA）素材。

## 验收标准
- [x] AC1（L0/L2/L3）：统一素材库可从顶栏、菜单及修图/回忆短片/视频剪辑内打开并切换来源（内置/Fluent 3D/Noto/GTG/本机导入及主动触发在线 CC0），三个模块均能实际应用新增素材与模板。
- [x] AC2（L0/L2）：`app/Resources/LICENSES.md`、`app/Resources/Notices/licenses.json` 与 `Notices/*.txt` 完整登记所有已接入开源素材的来源、固定提交、SPDX 许可、SHA-256 与再分发条件，并在「关于拾光簿」离线展示；隔离来源缺口明确登记。
- [x] AC3（L1/L2）：本地导入贴纸、`.cube` LUT、版本化特效预设与模板包均有单测覆盖，验证合法导入、坏文件拒绝、重复导入去重与失效引用降级处理。
- [x] AC4（L1/L2/L3）：修图、回忆短片、视频剪辑从当前成果保存自定义模板，重启后仍可见并能应用到新工程；导出可分享模板包默认不含原媒体文件（仅保留安全占位槽），并可重新导入复用。
- [x] AC5（L0/L2）：明确核清在线目录与离线约束，经用户授权通过 [ADR-0008](../docs/decisions/ADR-0008-optional-online-cc0-catalog.md) 接入仅由用户主动触发的 Openverse (`license=cc0,pdm`) 与 Wikimedia Commons CC0 只读检索与本地下载；核心编辑、模板与已导入素材 100% 离线可用。

## 实施要点
- L1 `TemplateKit` 新增 `StudioAssetFormats.swift` 定义版本化 `schemaVersion: 1` 的特效预设、修图模板、短片模板、剪辑模板与可分享模板包数据结构及严格校验（零 Apple 框架依赖）。
- `AppMac` 新增 `StudioAssetLibrary.swift`（持久化至 `Application Support/org.iosps.birthday/AssetLibrary/`，索引原子写入、SHA-256 去重、损坏/丢失引用健康检查）、`StudioAssetLibraryView.swift`（可复用多来源素材库面板）与 `OnlineCC0AssetCatalog.swift`（用户主动触发只读 CC0 检索与本地落盘）。
- 扩展 `PhotoLUTFilterSettings`、`EditorSession.insertExternalSticker`、`PhotoMovieRenderer`（支持 `scene.filterID` LUT 渲染）和 `NovaCut`（共享全部内置+GTG+导入 LUT、特效预设与模板应用/保存）。

## 需要用户提供 / 确认
- 已确认（2026-12-06，D-14 / ADR-0008）：获准接入用户主动触发的 Openverse (`license=cc0,pdm`) 与 Wikimedia Commons CC0 只读检索，严禁后台自动联网。

## 进度日志
- 2026-12-05：创建任务卡，完成 Microsoft Fluent Emoji (MIT)、Google Noto Emoji (Apache-2.0 / OFL-1.1)、GTG Color Grading (CC0-1.0) 拉取、校验与许可登记，并记录 Pixabay/Pexels/Unsplash/Freesound/OpenMoji/Twemoji 隔离缺口。
- 2026-12-06：完成全部代码与测试实现，落地 `ADR-0008` 与 `OnlineCC0AssetCatalog`，修复 `noto-emoji.txt` 完整 Apache-2.0 原文、`openStudioPhotoTemplate` 小画布文本框校验及回忆短片计数文案兼容。候选 `eb0a9f6d76fa9eadfa0d9032cd17b7244449701f`（分支 `codex/t-0711-studio-extensions`）通过完整 [`release_gate` 47634802348](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47634802348)（88 SwiftPM + 129 `AppMacTests` + 11 `AppMacUITests` = 228/228，含 `StudioAssetFormatsTests`、`StudioExtensionsTests`、`LicenseNoticeTests` 13 份许可核对及 `StudioExtensionsUITests`），目视验收 `b7-asset-library-fluent-960x640.png`、`b7-asset-library-gtg-lut-960x640.png` 与包内 `AssetPacks`（24 文件）/`Notices`（14 文件）完整无缺。
