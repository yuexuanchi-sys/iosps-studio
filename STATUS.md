# STATUS — 项目当前状态

当前交付目标是 **macOS 26.0+（`arm64`）**。具备基本完整 Photoshop 能力且新手易上手的照片编辑（MIT Compositor）与可视化多轨视频剪辑拼接（MIT NovaCut）是双主线，回忆显示 App 内成功保存的修图作品并可一键生成回忆短片，生日首页承载祝福、彩蛋与庆生小互动。范围与分期见 [PRD v1.3](docs/product/prd.md)。

- **最后更新**：2026-12-05
- **当前阶段**：M0–M3 既有核心已验收，私人素材和语音留到最后。M4、M6 已按 2026-12-02 全仓审查彻底对齐开源底座复用与去包袱原则：**修图线**先完成 Compositor 开源底座恢复（T-0409–T-0420）与 PS 核心功能补齐（T-0425–T-0429），再完成全量简体中文化清偿、内部易上手改造、轻量引导及旧跑偏代码重构／删除（T-0421–T-0424 → T-0430）；**视频剪辑线**随后直接恢复完整 NovaCut 原生可视化多轨时间轴工作区、100% 汉化原西班牙语界面、兼容手机 VFR 并删除旧手填帧号表单（T-0608 → T-0603–T-0606 → T-0609）；M5 一键回忆短片 8 套中文模板已完备验收。
- **当前任务**：无在制任务；**M4 照片编辑整线（B1–B3）与 M6 视频剪辑整线（B4，六卡）均已全部验收收官**，接下来从已验收 B4 基线（`03b6738c8f79d3430e4b9025e9b9b13397c12bd6`）开启**批次 B5（M7 庆生氛围、全局导航与礼物小功能四卡合一）**。
- **B4 与 M6 收官证据**　已验收关闭 T-0608、T-0603–T-0606、T-0609，M6 视频剪辑整线全部 9 卡清零。候选 `03b6738c8f79d3430e4b9025e9b9b13397c12bd6`（分支 `codex/t-0608-novacut-full-workspace-chinese`）通过精简 [`release_gate` 47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545)（`23m18s`，**80 SwiftPM + 113 `AppMacTests` + 8 `AppMacUITests` = 201/201**，零失败零跳过）。已物理删除旧 `VideoEditorView.swift`、`VideoEditingSession.swift`、`VideoEditorUITests.swift`；`verify_release.py` 独立回读 Release `IOSPS.app.zip`（12,918,881 B，SHA-256 `9f4b5ac59a4b08e1d78f11869bdd8ec521abea0c4ed192f09b3aa03797b5021a`，71 项零隐私文件）、arm64／minos 26.0／adhoc（2,453 页逐页核验）／空权限 `{}`、无旧参数实启 Mach-O 哈希 `3c6fa62b97807278869b7553f07be478f8ed4b28b9f0ba4c5335ceff258f8cde`、实际导出 `b4-native-export.mp4`（H.264 1920×1080 170 帧严格递增 PTS + AAC 48kHz 272,320 samples peak `0.9207`，SHA-256 `776fd37f5a76fb7d357c59275e2fa6ff11217313c8c6c8fb84e88c2787f6c7ee`），并逐张目视验视全部 13 张浅深色 960×640／760×640 原生截图。证据位于 `artifacts/novacut-batch-b4/47559820545/`。
- **B3 与 M4 收官证据**　已验收 T-0421 至 T-0424 与 T-0430，M4 修图整线全部 25 卡清零。候选 `2a45d87`（分支 `codex/t-0421-compositor-chinese-quick-workspace`）的精简 [`release_gate` 47117601267](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267)（`18m02s`）全绿（**74 SwiftPM + 98 `AppMacTests` + 8 `AppMacUITests` = 180/180**，零失败零跳过）。已物理删除旧 `PhotoEditorView`、`PhotoEditingSession`、`PhotoCanvasView`、`PhotoPaintTool` 并移除 `--compositor-workspace`；独立回读 Release `IOSPS.app.zip`（11,285,184 B，SHA-256 `3c53b634d1488766b9f6a6dec87757daef26b351945718317ff9cc46667ea4d4`）、arm64 / minos 26.0 / adhoc / 空权限 `{}`、无参数实启 Mach-O 哈希 `f073ad3c1c291f306b7f26de931595bc98b260847343fac80012bbefe39fda14`、全套随包资源（12 LUT / 12 贴纸 / 4 模板 / 4 配乐 / 10 Notices / `licenses.json`），并逐张目视验视全部 20 张 960×640 / 760×640 浅深色原生截图。证据位于 `artifacts/compositor-batch-b3/47117601267/`。
- **B2 证据**　已验收 T-0425 至 T-0429。精确候选 `00f2af7e02ee30590e638d7a27f89b0c8a3fe5c0` 的[批次门禁 47097654704](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47097654704)全绿（73 SwiftPM + 100 AppMac 宿主 + 2 原生 UI，零失败零跳过）。已逐张目视验视全部 18 张 960×640 浅深色原图（钢笔路径、透明通道、选择并修边、智能滤镜、CMYK 色彩打样、导出色彩、PSD 转换报告与批处理回执），并独立回读 6,162 B 导出 PSD（SHA-256 `b8d9e21a1e3456112f667c55cd109d80935a272056de911f9691fa7c152a03a8`，含全部 7 项可编辑调整层块 `levl/curv/hue2/expA/blnc/blwh/nvrt`）。证据位于 `artifacts/compositor-batch-b2/47097654704/`。
- **B1 证据**　已验收 T-0416 至 T-0420。精确候选 `1366cbc6f347b5b51c0fece61caa6ce0657d5024` 的[批次门禁 47061618444](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47061618444)全绿，覆盖 88 个 AppMac 宿主与 6 个原生 UI。已逐张验视 16 张 960×640 浅深色原图，并回读 JPEG 的 sRGB ICC、16×16 尺寸和 72 DPI。证据位于 `artifacts/compositor-batch-b1/47061618444/`。
- **最近验收**：[T-0415 绘画、修复、形状与画布内排字](tasks/T-0415-compositor-paint-retouch-type.md) 已验收，候选 `bb0a052f9b7ffc54d4628e0e8c5f83e8a24c5853` 的 [全量 run 46816835149](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46816835149) 183/183（73 SwiftPM + 77 宿主 + 33 原生 UI，零失败、零跳过）。Windows 回读了签名 Release ZIP、实启 Mach-O、.comp 清单、sRGB 全尺寸重开与导出像素，并逐张验视五张 960×640 浅深色截图。证据位于 `artifacts/compositor-paint-retouch-type/46816835149/`。[T-0414 选区、蒙版与上游通道工具](tasks/T-0414-compositor-selections-masks.md) 已验收，候选 `5d7c3ce6c2de8849c35fb8fb16ce109933a60135` 的 [全量 run 46714901164](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46714901164) 178/178 通过（73 SwiftPM + 74 宿主 + 31 原生 UI），签名 Release ZIP、Mach-O 实启、AC1/AC2 重开一致性、AC3 64×48 直通 RGBA 全像素回读与 3 张 960×640 浅深色/通道打包原生截图独立验收位于 `artifacts/compositor-selections/46714901164/`（定向预检 [run 46711684284](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46711684284) 归档于 `46711684284/`）。[T-0413 图层管理、非破坏变换与裁剪](tasks/T-0413-compositor-layers-transforms.md) 已验收，候选 `d0e03788cd8b63b304cc34171f85cdebd788e865` 的 [全量 run 46666318661](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46666318661) 172/172 通过（73 SwiftPM + 70 宿主 + 29 原生 UI），签名 Release ZIP、Mach-O 实启与 4 张 960×640 浅深色/变换/裁剪原生截图独立回读位于 `artifacts/compositor-layers/46666318661/`（定向预检 [run 46663942392](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46663942392) 归档于 `46663942392/`）。[T-0412 菜单、命令、快捷键、标签与工作区](tasks/T-0412-compositor-commands-workspace.md) 已验收，候选 `aa06c27b2fe4ee06e911b9090d457c01f6533e48` 的 [全量 run 46640066978](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46640066978) 156/156 通过，签名 Release ZIP、Mach-O 实启与 960×640 浅深色截图独立回读位于 `artifacts/compositor-commands/46640066978/`。[T-0411 旧工程、草稿与回忆兼容](tasks/T-0411-compositor-project-compatibility.md) 已验收，[完整 run 46607793667](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46607793667) 148 项及签名实启、浅深色截图，另有定向补证 [run 46616728619](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46616728619)。T-0410 迁移候选 `a604f309f43b80003b85e8b3b1bada7eec3031df` 的 [run 46457269255](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46457269255) 已独立验收，139 项通过，证据位于 `artifacts/compositor-workspace/46457269255/`。T-0409 已完成[能力矩阵](docs/product/compositor-capability-matrix.md)与[两组工程基准](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46384347540)。恢复从 T-0704 已独立验收的 `61f36281e449691984189e52cfb186a225e8a771` 开始，[run 46301911382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46301911382)。
- **执行方式**：按 [executor-prompt.md](docs/workflow/executor-prompt.md) 连续推进，WIP = 1

## 新对话接续入口

以 `D:/IOSPS` 根工作区的本文件、[最新交接](logs/HANDOFF.md)、[Compositor 恢复计划](docs/workflow/compositor-restoration-plan.md)、[NovaCut 恢复计划](docs/workflow/novacut-restoration-plan.md)和[看板](tasks/BOARD.md)为准。由旧任务分支另开工作树时，先读根工作区这五份文件。**B1–B3（M4 修图整线）与 B4（M6 视频剪辑整线）均已验收收官**（B4 基线 `03b6738c8f79d3430e4b9025e9b9b13397c12bd6`，分支 `codex/t-0608-novacut-full-workspace-chinese`）；接下来开启**批次 B5（庆生氛围、全局导航与礼物小功能：`T-0705` + `T-0707`–`T-0709`）**，随后进入 **B6（最终签名包交付与恢复私有仓 `T-0104`/`T-0304`/`T-0803`–`T-0805`）**。

## 下一步（六大集中联调批次路线，告别单切片一小时慢测）

1. **批次 B1（修图底座收口，五卡已验收）**　[批次门禁 47061618444](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47061618444)和独立回读证据齐备。
2. **批次 B2（PS 核心补齐：`T-0425`–`T-0429`，五卡已验收）**　[批次门禁 47097654704](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47097654704)（候选 `00f2af7e`）全绿，18 张 960×640 浅深色原图与 7 项调整层 PSD 独立回读证据位于 `artifacts/compositor-batch-b2/47097654704/`。
3. **批次 B3（修图全量汉化、易上手、礼物融合与默认切口删旧：`T-0421`–`T-0424` + `T-0430`，五卡已验收，M4 收官）**　精简 [`release_gate` 47117601267](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267)（候选 `2a45d87`）180/180 全绿，签名 Release ZIP、无参数实启与 20 张浅深色原图独立验视证据位于 `artifacts/compositor-batch-b3/47117601267/`。
4. **批次 B4（视频剪辑整线：`T-0608` + `T-0603`–`T-0606` + `T-0609`，6 卡已验收，M6 收官）**　精简 [`release_gate` 47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545)（候选 `03b6738c`）201/201 全绿，签名 Release ZIP、无参数实启、1080p 成片音画与全部 13 张浅深色原图独立验视证据位于 `artifacts/novacut-batch-b4/47559820545/`。
5. **批次 B5（庆生氛围、全局导航与礼物小功能：`T-0705` + `T-0707`–`T-0709`，4 卡合一，下一批次）**：共用 1 个工作树完成全屏生日欢庆氛围、首页四大中文直达入口与清理冗余 `MediaImportView`、跨模块流转及吹蜡烛许愿／正式图标命名，跑 **1 次精简 `ci_mode=release_gate`（~18–20m）** 收官 M7。
6. **批次 B6（个人素材接入与最终发行收官：`T-0104` → `T-0304` → `T-0803`–`T-0805`）**：私下准备个人祝福与录音，跑最后 **1 次精简 `ci_mode=release_gate`** 最终包验收并恢复私有仓库。当前[图文安装说明](docs/workflow/mac-install-guide.md)离线单文件在 `artifacts/release/45428067451/mac-install-guide.html`。

## 待用户决策

| ID | 问题 | 影响 | 关联 | 状态 |
|---|---|---|---|---|
| D-01 | 目标平台 | 技术与分发 | ADR-0003 | ✅ 用户于 2026-11-20 确认 macOS |
| D-02 | 最晚交付日期 | 倒排工期 | charter / PRD | ✅ 用户于 2026-11-27 确认无固定时间限制，不设硬截止日与倒排 |
| D-03 | 是否使用付费开发者账号公证 | Mac ZIP 首开流程 | ADR-0005 | ⚠️ 暂定：免费 M-0（ad-hoc ZIP + 图文说明） |
| D-04 | GitHub 仓库公开还是私有 | CI 额度、项目可见范围 | ADR-0004 | ✅ 2026-11-20 建私有仓；2026-11-27 因私有 Actions 额度耗尽，经零隐私审计并获用户授权改为开发期临时公开（Public）以获标准 macOS runner 免费 CI，最终全部验收后由 [T-0805](tasks/T-0805-restore-private-repository.md) 改回私有 |
| D-05 | Git 初始化、提交与推送的授权范围 | 首次上传和触发 CI | T-0004 | ✅ 首次上传及后续任务分支提交、推送获准。本轮向 `main` 推送需另获明确授权 |
| D-06 | 开发和验收分工 | 任务分配 | task-system | ⚠️ 暂定：AI 写代码，用户验收 |
| D-07 | 目标 MacBook 配置 | 部署目标及真机测试 | ADR-0003 | ✅ 用户于 2026-11-27 回传：Apple M4（arm64）、macOS Golden Gate 27.0.1；并确认真机默认通过，以云端 macOS CI 验收为准 |
| D-08 | 回忆内容来源 | 作品索引和本地隐私 | PRD §3 / T-0302 | ✅ 2026-11-21 用户确认以 App 内编辑过的照片串联时间线；2026-11-24 明确有实质变化且成功保存才登记或更新 |
| D-09 | 视觉方向、App 名称和图标 | DesignSystem 与交付外观 | T-0103 / T-0707 | ✅ 功能阶段锁定默认参考方案 A（暖色纸相册／暂名「拾光簿」），正式视觉与命名移交整体功能验收后的 T-0707／T-0709 终审 |
| D-10 | 2 月 29 日生日在平年何时祝福 | 倒计时、年龄、全屏祝福 | T-0305 | ⚠️ 已按默认推进：2 月 28 日 |
| D-11 | 短片首版帧率与时长 | 时间轴与导出 | T-0501 | ⚠️ 已按默认推进：30 fps 整数帧，最长 10 分钟 |
| D-12 | Compositor 完整编辑器与首版部署目标 | 修图功能、工作区和目标 Mac 兼容性 | T-0008 / T-0409–T-0430 / ADR-0007 | ✅ 2026-11-27 选定方案 A，macOS 26.0（arm64）起。2026-11-29 用户明确保留固定上游完整编辑功能；2026-12-01 审核确认严格按「先复用开源底座并补齐 PS 核心功能 → 再对内部做易上手特化改造、轻量引导与礼物融合 → 全界面 100% 简体中文（零英文残留）」顺序执行。 |
| D-13 | 编辑器复用与实现顺序 | 修图、剪辑及阶段验收 | ADR-0007 / T-0607–T-0609 | ✅ 2026-11-21 确认优先复用开源底座；2026-12-02 审查明确视频剪辑同样直接接回完整 NovaCut 原生可视化多轨时间轴工作区、100% 汉化并淘汰 T-0602 手输帧号表单 |

## 阻塞

（当前**已无待用户拍板的决策阻塞，GitHub Actions 云端 macOS 免费额度已通过临时公开仓库恢复**；以下 2 项均为用户指定留到最后的收尾项，最终验收完成后由 [T-0805](tasks/T-0805-restore-private-repository.md) 将仓库改回私有：）

- **个人生日素材（排至最后）**：按用户 2026-11-27 决定，[T-0104](tasks/T-0104-gift-content-checklist.md)（及依赖它的 T-0304）留到全功能收尾后再私下准备，不阻塞开发。
- **最终交付包云端回归（排至最后）**：[T-0803](tasks/T-0803-target-mac-acceptance.md) 已取消实体真机要求，仅等首版全功能合入并生成最终签名 ZIP 后，在云端 macOS CI 完成最终包回归收口。

## 环境和边界

- 冒烟 [run 44775125352](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44775125352) 为 `success`，47 个测试通过，AppMac arm64 Release 和签名通过，已打开首屏 PNG 并验证 ZIP，详见 [T-0005](tasks/T-0005-ci-smoke-test.md)。
- 主线正式 CI [run 44777973616](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44777973616) 跑过 47 个 SwiftPM 用例、1 个 AppMac 宿主用例及 Release 签名包回读，详见 [T-0202](tasks/T-0202-mac-ci-pipeline.md)。
- 隔离原型产物 `artifacts/prototype/44784457809/IOSPSCompositorPrototype.app.zip` 已核对。编译使用 Xcode 27.1／Swift 6.4，原型下限 26.0；主线构建自 `T-0401` 起已随 D-12 正式升级为 **macOS 26.0／`arm64`** 部署目标（`xcode-27` runner）。
- Windows 11 有 git、Python 和 Node；Apple 构建使用 macOS GitHub runner。
- Swift 6、SwiftUI、Core Image/Metal、AVFoundation、Vision；工程先做 AppMac，L1 模块保持跨平台。
- 构建只含公开资源；个人目录由 `.gitignore` 排除。最低平台见 [ADR-0003](docs/decisions/ADR-0003-target-platform.md)，签名路径见 [ADR-0005](docs/decisions/ADR-0005-distribution.md)。
- 最新 Release 候选位于 `codex/t-0801-mac-release`，SHA `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`。将同一候选固定检出到 `macos-15` arm64 的 [45428067451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45428067451) 全绿，ZIP、权限和截图已回读。产物在 `artifacts/release/45428067451/`。
- 隔离 [自测 run 45602236677](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45602236677) 在 macOS 15.8.2／arm64 直接启动原 ZIP 的 Release，3 个原生 UI 用例通过，12 份素材副本与合成输入按哈希一致。证据在 `artifacts/release/self-test/45602236677/`。目标设备仍需验证实际交付渠道、安全提示、离线和键盘焦点。
- 本地和远端 `main` 为 `e33d49fb9b81f7cd4c76bc4834acf4456024a077`。主工作区仍在 `codex/t-0801-mac-release`，产品文档和交接保留为本地改动，暂存区为空。本轮提交和推送在 `codex/t-0803-ci-self-test` 和 `codex/t-0301-birthday-card`。后者的独立评审候选为 `fac52e0edf22e27e3a9d2fa07ff9002e7f237693`。
- T-0303 提交与推送在 `codex/t-0303-birthday-celebration`，候选 `77edc9706c8f5685a1a60fcba5d9b03c26eb47d9`。证据在 `artifacts/birthday-celebration/45615785273/`，原签名安装和素材 A／B 继续用 T-0801 已固定的候选。
- T-0602 位于 `codex/t-0602-appmac-editor`，App 与工作流 `7da23af4f4fae654235ee46a99354c6c6a294881`。证据 `artifacts/video-editor/45955616291/` 的 `editor-reopened.png`、`editor-project.json`、`editor-exported.mp4`、`windows-readback.txt` 与签名 ZIP 已回读。
- T-0502 位于 `codex/t-0502-photo-movie`，App 与工作流 `e8fdabbcb3e585bbca980850b448d67c1dd6dc0b`。证据 `artifacts/photo-movie/45957110663/` 的 `ordered.mp4`、`motions.mp4`、方向截图、实际启动文件哈希和签名 ZIP 已回读。
- T-0503 位于 `codex/t-0503-movie-transitions`，App 与工作流 `0fd3464c02fbd49e586b443708b3c5d7eb030428`。证据 `artifacts/photo-movie/46025750258/` 的 `dissolve.mp4`、`captions.mp4`、`retry.mp4`、中文文字抽帧 PNG、实际启动文件哈希和签名 ZIP 已回读。
- T-0504 位于 `codex/t-0504-movie-music`，App 与工作流 `b88761e850c7ee7df566e81837ae980acc8cde9a`。证据 `artifacts/photo-movie/46037391531/` 的 `music.mp4`、`music-loop.mp4`、`windows-readback.txt`（440 Hz 淡入淡出、660 Hz 截取循环）、实际启动文件哈希和签名 ZIP 已回读。
- T-0505 位于 `codex/t-0505-movie-preview-export`，App 与工作流 `c876e615c94e982a74bae69b3a768082f5763e6b`。证据 `artifacts/photo-movie/46041981877/` 的原生预览与导出窗口截图、排序导出 1080p MP4 与抽帧 PNG、取消/坏音频/只读恢复回读、实际启动文件哈希和签名 ZIP 已回读。
- T-0506 位于 `codex/t-0506-movie-templates-flow`，App 与工作流 `91eebc3a9a86e3340aa2cc7ae07a11cd6aee58f1`（M5 收官）。证据 `artifacts/photo-movie/46045023363/` 的 8 套内置模板、4 首原创 M4A 配乐（1.00 MB）、820×560 原生截图、内置八音盒与中文片头 1080p MP4 抽帧回读、3.73 MB 签名 ZIP 与实际启动文件哈希已回读。
- T-0401 位于 `codex/t-0401-photo-editor-foundation`，App 与工作流 `81e9575861e3970a672b9e389a23a3ccf235825e`（Compositor 正式融合，最低系统 macOS 26.0 / arm64，`xcode-27`）。证据 `artifacts/photo-editor/46131867442/`（61 SwiftPM + 23 宿主 + 8 UI 全绿，8.63 MB 签名 ZIP、3 张 960×640 原生截图及离线纯净核对）已回读。
- T-0302 位于 `codex/t-0302-edited-photo-memories`，App 与工作流 `20986ce345349ec8b80922c153b5127b40ae6d44`（回忆时间线）。证据 `artifacts/photo-memories/46141649578/`（68 SwiftPM + 25 宿主 + 9 UI 全绿，8.77 MB 签名 ZIP、5 张 960×640 原生截图及实启 Mach-O 哈希一致）已回读。
- T-0402 位于 `codex/t-0402-photo-crop-orientation`，App 与工作流 `d876ffdc85b5bb164de85fa26d3e31845422fe32`（裁剪比例与四向无损旋转翻转）。证据 `artifacts/photo-crop/46152170414/`（68 SwiftPM + 27 宿主 + 10 UI 全绿，8.79 MB 签名 ZIP、2 张 960×640 原生截图及实启 Mach-O 哈希一致）已回读。
- T-0403 位于 `codex/t-0403-photo-basic-adjustments`，App 与工作流 `04dd2254e0dab6f4eb0cd957683856596a9ae77e`（基础调色 8 项全离线 Core Image + sRGB 曲线管线）。证据 `artifacts/photo-adjust/46157076329/`（68 SwiftPM + 29 宿主 + 11 UI 全绿，8.84 MB 签名 ZIP、2 张 960×640 原生截图及实启 Mach-O 哈希一致）已回读。
- T-0408 位于 `codex/t-0408-photo-export-share`，App 与工作流 `820a3f24bf678b395e756efbcafed0be4e5109bb`（原图分辨率 JPEG 品质/PNG 导出、原子防覆盖、Finder 定位与 `NSSharingServicePicker` 系统分享）。证据 `artifacts/photo-export/46159702660/`（68 SwiftPM + 30 宿主 + 12 UI 全绿，8.88 MB 签名 ZIP、2 张 960×640 原生截图及实启 Mach-O 哈希一致）已回读。
- T-0404 位于 `codex/t-0404-photo-lut-filters`，App 与工作流 `1da64ce2477f146b8e407a43bbafad533d55fab5`（12 套确定性原创 17³ `.cube` 3D LUT 滤镜预设、强度滑杆、原图对比与许可登记）。证据 `artifacts/photo-filters/46243127487/`（68 SwiftPM + 33 宿主 + 13 UI = 114/114 全绿，9.27 MB 签名 ZIP、12 份随包 `.cube` 逐文件 SHA-256、2 张 960×640 原生截图及实启 Mach-O 哈希一致）已回读。
- T-0405 位于 `codex/t-0405-photo-text-tool`，App 与工作流 `0929d6c6d84672d441fd25180a39046b8aa0882c`（非破坏中文文字工具：5 款本地离线 CoreText 字体、字号、8 色板、对齐/位置、描边与阴影特效及固定底部历史栏）。证据 `artifacts/photo-text/46252193109/`（68 SwiftPM + 35 宿主 + 14 UI = 117/117 全绿，9.37 MB 签名 ZIP、2 张 960×640 原生截图及实启 Mach-O 哈希一致）已回读。
- T-0406 位于 `codex/t-0406-photo-stickers`，App 与工作流 `62d955e6b60e0f3fb2869b6f393c2e3045219ed8`（12 枚确定性原创 256×256 透明 RGBA 生日贴纸包、缩放/旋转/不透明度/五向锚点与独立图层叠加及许可登记）。证据 `artifacts/photo-stickers/46255141124/`（68 SwiftPM + 37 宿主 + 15 UI = 120/120 全绿，9.51 MB 签名 ZIP、12 枚随包 PNG 逐文件 SHA-256、2 张 960×640 原生截图及实启 Mach-O 哈希一致）已回读。
- T-0407 位于 `codex/t-0407-photo-doodle-mosaic`，候选 `396b7fb7de3adc192c269fde86d9f4bf117c6dae`。证据 `artifacts/photo-paint/46283587219/`（68 SwiftPM + 38 宿主 + 16 UI = 122/122 全绿，9.54 MB 签名 ZIP、实启哈希一致、浅色马赛克面板及深色重启截图）已独立验视。
- T-0701 位于 `codex/t-0701-photo-background`，候选 `21096607fcdac0339a03b66514c8894cea53e325`。证据 `artifacts/photo-background/46286970069/`（68 SwiftPM + 39 宿主 + 17 UI = 124/124 全绿，9.59 MB 签名 ZIP、Vision 实际识别、浅深色截图及实启哈希一致）已独立验视。
- T-0703 位于 `codex/t-0703-photo-beauty`，候选 `972fb9929f644d1d98bee18548d35d6573fa2b02`。证据 `artifacts/photo-beauty/46293800550/`（68 SwiftPM + 41 宿主 + 18 UI = 127/127 全绿，9.61 MB 签名 ZIP、实启哈希一致、面部定位和无脸反馈、浅深色截图）已独立验视。
- T-0702 位于 `codex/t-0702-birthday-print-templates`，候选 `782b380243bed2c2a5233e71746a891b5ae167f7`。证据 `artifacts/photo-print/46297860729/`（70 SwiftPM + 42 宿主 + 19 UI = 131/131 全绿，9.66 MB 签名 ZIP、实启哈希和四套模板／许可字节一致、浅深截图）已独立验视。
