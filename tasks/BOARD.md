# 任务看板（BOARD）

> 任务状态的**索引**。状态必须和任务卡 front matter 一致（`python tools/check_repo.py` 会检查）。
> 状态：`backlog` 待进入执行窗口（可有计划详案）· `ready` 即将开工 · `in-progress` 进行中（最多 1 个）· `blocked` 卡住 · `review` 待用户验收 · `done` 完成 · `dropped` 放弃。
> 规则详见 [docs/workflow/task-system.md](../docs/workflow/task-system.md)。功能次序以 [PRD v1.2](../docs/product/prd.md) 和 [STATUS](../STATUS.md) 为准。优先收口完整 Compositor 工作区及修图特化，再完成既有功能。整体功能验收后进入全 App 视觉、模块动效和礼物个性化。

## M0 决策与环境

| ID | 标题 | 状态 | 优先级 | 模块 | 依赖 | 功能 |
|---|---|---|---|---|---|---|
| [T-0001](T-0001-research-review-and-repo-setup.md) | 调研复核与项目库搭建 | done | P0 | docs | none | — |
| [T-0002](T-0002-collect-decisions.md) | 关键决策收集（D-01 ~ D-07） | done | P0 | docs | T-0001 | — |
| [T-0003](T-0003-finalize-platform-and-distribution.md) | 平台与分发 ADR 定稿 | done | P0 | docs | T-0001 | — |
| [T-0004](T-0004-git-and-github-setup.md) | Git 初始化 + GitHub 仓库 + gh CLI | done | P0 | infra | T-0001 | — |
| [T-0005](T-0005-ci-smoke-test.md) | CI 冒烟测试：云端 macOS 构建出最小 App | done | P0 | infra | T-0003, T-0004 | — |
| [T-0006](T-0006-compositor-reuse-spike.md) | Compositor 修图底座只读预评估 | done | P0 | docs | T-0003, T-0005 | F-07, F-08, F-13, F-14, F-21 |
| [T-0007](T-0007-windows-swift-toolchain.md) | Windows 本地 Swift 工具链（L1 本地测试） | dropped | P1 | infra | none | — |
| [T-0008](T-0008-compositor-integrated-prototype.md) | Compositor 派生编辑器构建与回归 | done | P0 | AppMac, GiftKit, MediaIO, VideoEngine | T-0006, T-0202 | F-01, F-02, F-07, F-08, F-13, F-14, F-15 |
| [T-0009](T-0009-compositor-prototype-gift-interface.md) | Compositor 原型中文编辑、生日和回忆 | done | P0 | AppMac, DesignSystem, GiftKit, MediaIO | T-0008 | F-01, F-02, F-07, F-08, F-13, F-14 |
| [T-0010](T-0010-compositor-prototype-offline-movie.md) | Compositor 原型短片和离线真机验收 | done | P0 | AppMac, MediaIO, TemplateKit, TimelineKit, VideoEngine | T-0009, T-0501 | F-13, F-15 |

## M1 产品定义

| ID | 标题 | 状态 | 优先级 | 模块 | 依赖 | 功能 |
|---|---|---|---|---|---|---|
| [T-0101](T-0101-finalize-prd.md) | PRD 定稿 | done | P0 | docs | T-0003 | 全部 |
| [T-0102](T-0102-ux-flows-and-wireframes.md) | 交互流程与线框图 | done | P0 | docs | T-0101 | 全部 |
| [T-0103](T-0103-visual-style-and-assets-policy.md) | 视觉风格、命名图标、素材规范 | done | P0 | DesignSystem, Assets | T-0101 | F-26 |
| [T-0104](T-0104-gift-content-checklist.md) | 生日祝福与彩蛋素材收集 | done | P0 | GiftKit | T-0101 | F-01, F-03, F-04, F-05 |

## M2 工程骨架与 CI

| ID | 标题 | 状态 | 优先级 | 模块 | 依赖 | 功能 |
|---|---|---|---|---|---|---|
| [T-0201](T-0201-mac-project-scaffold.md) | 多模块工程骨架（Package.swift + XcodeGen project.yml + Mac 祝福首屏 + L1 import 检查） | done | P0 | 全部 | T-0003 | — |
| [T-0202](T-0202-mac-ci-pipeline.md) | CI 正式流水线：swift test + xcodebuild test + 打包产物 | done | P0 | infra | T-0201 | — |
| [T-0203](T-0203-mac-snapshot-pipeline.md) | 截图验证管线（快照测试 → artifact → 本地下载查看） | done | P0 | DesignSystem, infra | T-0202 | — |
| [T-0204](T-0204-birthday-core-projects-and-history.md) | BirthdayCore：工程模型 + 命令 / 撤销栈 + 草稿协议 | done | P0 | BirthdayCore | T-0201 | F-14 |
| [T-0205](T-0205-media-import-and-storage.md) | MediaIO：Finder 选图、拖入与权限验收 | done | P0 | AppMac, MediaIO | T-0201, T-0207 | F-06 |
| [T-0206](T-0206-file-draft-store.md) | MediaIO：草稿原子替换与恢复 | done | P0 | MediaIO | T-0204 | F-14 |
| [T-0207](T-0207-local-media-library.md) | MediaIO：本地素材库与缩略图 | done | P0 | MediaIO | T-0201 | F-06 |

## M3 礼物体验

| ID | 标题 | 状态 | 优先级 | 模块 | 依赖 | 功能 |
|---|---|---|---|---|---|---|
| [T-0301](T-0301-birthday-home.md) | 生日主页祝福与彩蛋入口 | done | P0 | GiftKit, DesignSystem, AppMac | T-0203, T-0305 | F-01 |
| [T-0302](T-0302-edited-photo-memories.md) | 回忆时间线：已保存照片作品与工程重开 | done | P0 | BirthdayCore, MediaIO, AppMac | T-0401 | F-02 |
| [T-0303](T-0303-easter-egg-and-birthday-celebration.md) | 彩蛋 + 生日当天全屏祝福动画 | done | P0 | GiftKit, DesignSystem, AppMac | T-0301, T-0306 | F-03, F-05 |
| [T-0304](T-0304-birthday-voice-and-song.md) | 生日歌与语音祝福离线播放 | done | P0 | GiftKit, DesignSystem, AppMac, Assets | T-0301, T-0306 | F-04 |

| [T-0305](T-0305-gift-calendar.md) | GiftKit 公历生日、倒计时与相识自然日 | done | P0 | GiftKit | T-0201 | F-01, F-05 |
| [T-0306](T-0306-gift-manifest.md) | GiftKit 回忆包清单校验与排序 | done | P0 | GiftKit | T-0201, T-0305 | F-02, F-03, F-04 |

## M4 照片编辑

D-12 方案 A 以完整 Compositor 派生编辑器为修图工作区，macOS 26.0／arm64 起。2026-12-02 按用户要求全面升级为**「功能批次连续编码 + 批次末尾集中测试」**（彻底取消每张子切片单独跑 1 小时全量 CI 的冗余耗时）：
- **批次 B1（修图底座收口批次：`T-0416`–`T-0420`，共 5 卡，已全部迁入 `tasks/`）**：在同一工作树连续写完 5 卡（`T-0416` 已在 `47fc6cd` 就绪），在 `T-0420` 末尾集中跑 **1 次 `ci_mode=batch_gate`（约 10–14 分钟）** 同步收口五张卡。
- **批次 B2（PS 核心补齐批次：`T-0425`–`T-0429`，共 5 卡）**：共用 1 个工作树连续写完 5 卡，在 `T-0429` 末尾集中跑 **1 次 `ci_mode=batch_gate`（约 10–14 分钟）** 同步收口五张卡。
- **批次 B3（全量汉化、内部易上手改造、礼物融合与默认入口切换清理批次：`T-0421`–`T-0424` + `T-0430`，共 5 卡）**：共用 1 个工作树连续写完并物理删除旧 `PhotoEditorView`（注：12 套废弃旧 `Photo*UITests` 已于 2026-12-02 提前物理删除），在 `T-0430` 末尾集中跑 **1 次精简 `ci_mode=release_gate`（约 18–22 分钟）** 终审收官整个 M4 修图模块。

详案与验收矩阵见 [完整编辑器恢复计划](../docs/workflow/compositor-restoration-plan.md)。

| ID | 标题 | 状态 | 优先级 | 模块 | 依赖 | 功能 |
|---|---|---|---|---|---|---|
| [T-0401](T-0401-photo-editor-foundation.md) | 照片编辑底座接入、工程保存与恢复 | done | P0 | ImageEngine, BirthdayCore, MediaIO, AppMac | T-0204, T-0205, T-0206 | F-14 |
| [T-0402](T-0402-photo-crop-and-orientation.md) | 裁剪 / 旋转 / 翻转 / 比例 | done | P0 | ImageEngine, AppMac | T-0401 | F-07 |
| [T-0403](T-0403-photo-basic-adjustments.md) | 基础调整（亮度、对比度、饱和度等 8 项） | done | P0 | ImageEngine, AppMac | T-0401 | F-08 |
| [T-0404](T-0404-photo-lut-filters.md) | 滤镜预设（LUT 生成 + 12 个预设） | done | P0 | ImageEngine, Assets, AppMac | T-0403 | F-09 |
| [T-0405](T-0405-photo-text-tool.md) | 文字工具 | done | P0 | ImageEngine, DesignSystem, AppMac | T-0401 | F-10 |
| [T-0406](T-0406-photo-stickers.md) | 贴纸工具 + 生日贴纸包 | done | P0 | ImageEngine, Assets, AppMac | T-0405 | F-11 |
| [T-0407](T-0407-photo-doodle-mosaic.md) | 涂鸦 + 马赛克 | done | P0 | ImageEngine, AppMac | T-0401 | F-12 |
| [T-0408](T-0408-photo-export-and-share.md) | 原图分辨率导出 + 保存 / 分享 | done | P0 | ImageEngine, MediaIO, AppMac | T-0401 | F-13 |
| [T-0409](T-0409-compositor-upstream-inventory.md) | 固定 Compositor 上游能力与迁移基线 | done | P0 | ImageEngine, AppMac, docs | T-0008, T-0401 | F-31, F-33 |
| [T-0410](T-0410-compositor-workspace.md) | 从修图入口恢复 Compositor 编辑工作区 | done | P0 | ImageEngine, AppMac | T-0409 | F-31 |
| [T-0411](T-0411-compositor-project-compatibility.md) | 保留旧修图工程、草稿和回忆连接 | done | P0 | ImageEngine, AppMac, MediaIO, BirthdayCore | T-0410, T-0302 | F-02, F-14, F-31 |
| [T-0412](T-0412-compositor-commands-workspace.md) | 菜单、命令、快捷键、标签与工作区 | done | P0 | ImageEngine, AppMac | T-0411 | F-31 |
| [T-0413](T-0413-compositor-layers-transforms.md) | 图层管理、非破坏变换与裁剪 | done | P0 | ImageEngine, AppMac | T-0412, T-0402 | F-07, F-31 |
| [T-0414](T-0414-compositor-selections-masks.md) | 选区、蒙版与上游通道工具 | done | P0 | ImageEngine, AppMac | T-0413 | F-31 |
| [T-0415](T-0415-compositor-paint-retouch-type.md) | 绘画、修复、形状与画布内排字 | done | P0 | ImageEngine, AppMac | T-0414, T-0405, T-0407 | F-10, F-12, F-31 |
| [T-0416](T-0416-compositor-adjustments-effects.md) | 调色、滤镜与图层效果（批次 B1 首卡，代码已就绪） | done | P0 | ImageEngine, AppMac | T-0415, T-0403, T-0404 | F-08, F-31 |
| [T-0417](T-0417-compositor-raw-offline.md) | RAW 显影、相机调整及离线色表核对（批次 B1） | done | P0 | ImageEngine, AppMac, Assets | T-0416 | F-31 |
| [T-0418](T-0418-compositor-volumetric-light-offline.md) | 体积光与离线深度模型（批次 B1） | done | P0 | ImageEngine, AppMac, Assets | T-0416 | F-31 |
| [T-0419](T-0419-compositor-psd-upstream.md) | 上游 PSD／PSB 工作流及转换提示（批次 B1） | done | P0 | ImageEngine, AppMac, MediaIO | T-0411 | F-31, F-33 |
| [T-0420](T-0420-compositor-formats-share.md) | 上游格式、全尺寸导出与分享（批次 B1 集中测试收口） | done | P0 | ImageEngine, AppMac, MediaIO | T-0411, T-0408 | F-13, F-31 |
| [T-0425](T-0425-photo-paths-refine-alpha.md) | 精细路径、选区与 Alpha 通道补齐 | done | P0 | ImageEngine, AppMac | T-0414, T-0420 | F-33 |
| [T-0426](T-0426-photo-editable-source-filters.md) | 智能对象式非破坏工作流 | done | P0 | ImageEngine, AppMac, MediaIO | T-0416, T-0420 | F-33 |
| [T-0427](T-0427-photo-psd-editable-roundtrip.md) | PSD 往返兼容补齐 | done | P0 | ImageEngine, AppMac, MediaIO | T-0416, T-0419 | F-33 |
| [T-0428](T-0428-photo-color-proof-output.md) | 专业色彩与输出 | done | P0 | ImageEngine, AppMac, MediaIO | T-0416, T-0420 | F-33 |
| [T-0429](T-0429-photo-batch-and-coverage.md) | 批处理与 Photoshop 核心剩余项 | done | P0 | ImageEngine, AppMac, MediaIO | T-0417, T-0418, T-0425, T-0426, T-0427, T-0428 | F-33 |
| [T-0421](T-0421-compositor-chinese-quick-workspace.md) | 编辑器全量中文化、内部易上手改造与轻量引导 | done | P0 | AppMac, DesignSystem, ImageEngine | T-0417, T-0418, T-0420, T-0425, T-0426, T-0427, T-0428, T-0429 | F-32 |
| [T-0422](T-0422-compositor-lut-type-stickers.md) | 迁移原创 LUT、中文文字与礼物贴纸 | done | P0 | ImageEngine, AppMac, Assets | T-0421, T-0404, T-0405, T-0406 | F-09, F-10, F-11, F-32 |
| [T-0423](T-0423-compositor-background-beauty.md) | 迁移一键抠图换背景和美颜 | done | P1 | ImageEngine, AppMac | T-0421, T-0701, T-0703 | F-21, F-23, F-32 |
| [T-0424](T-0424-compositor-templates-collage.md) | 迁移生日模板、贺卡和拼图 | done | P1 | TemplateKit, ImageEngine, AppMac, Assets | T-0422, T-0702 | F-22, F-24, F-32 |
| [T-0430](T-0430-compositor-release-cutover.md) | 恢复版整体验收、全中文易用性终审及旧实现清理 | done | P0 | ImageEngine, AppMac, MediaIO, infra | T-0417, T-0418, T-0421, T-0423, T-0424, T-0425, T-0426, T-0427, T-0428, T-0429 | F-31, F-32, F-33 |

## M5 一键回忆短片

M5 一键回忆短片全部 6 张切片（T-0501–T-0506）均已验收通过：8 套内置中文模板、4 首原创许可合成配乐、转场文字、音画淡入淡出及 App 预览导出全流程闭环。

| ID | 标题 | 状态 | 优先级 | 模块 | 依赖 | 功能 |
|---|---|---|---|---|---|---|
| [T-0501](T-0501-memory-templates-and-timeline.md) | 短片模板格式（TemplateKit）+ 时间轴模型（TimelineKit） | done | P0 | TemplateKit, TimelineKit | T-0204 | F-15 |
| [T-0502](T-0502-photo-movie-renderer.md) | 照片转视频渲染器（Ken Burns，AVAssetWriter） | done | P0 | VideoEngine | T-0501 | F-15 |
| [T-0503](T-0503-memory-movie-transitions-and-captions.md) | 转场 + 文字叠加 | done | P0 | VideoEngine | T-0502 | F-15 |
| [T-0504](T-0504-memory-movie-music-and-fades.md) | 音乐：时长 / 节拍分配、淡入淡出 | done | P0 | TimelineKit, VideoEngine | T-0502 | F-15 |
| [T-0505](T-0505-memory-movie-preview-and-export.md) | 预览 + 导出（进度、取消、失败恢复） | done | P0 | VideoEngine, App | T-0503, T-0504 | F-15 |
| [T-0506](T-0506-memory-movie-templates-and-flow.md) | 8 个模板内容 + 短片界面流程 | done | P0 | Assets, App | T-0505 | F-15 |

## M6 视频剪辑

D-13 确认优先直接采用开源视频剪辑底座改造。以下 6 张待办卡（`T-0608`、`T-0603`–`T-0606`、`T-0609`）合编为**批次 B4（视频剪辑整线批次）**：在批次 B3（`T-0430`）收官后一次性迁入 `tasks/`，共用 1 个工作树连续完成完整 NovaCut 可视化多轨时间轴恢复、100% 汉化、VFR 兼容、全部剪辑混音字幕能力及删除旧手填帧号表单，在 `T-0609` 末尾集中跑 **1 次 `ci_mode=release_gate`（约 20–25 分钟）** 统一收口。详案见 [NovaCut 完整剪辑恢复与易上手改造计划](../docs/workflow/novacut-restoration-plan.md)。

| ID | 标题 | 状态 | 优先级 | 模块 | 依赖 | 功能 |
|---|---|---|---|---|---|---|
| [T-0607](T-0607-open-source-video-editor-spike.md) | 开源多段视频剪辑底座评估与隔离验收 | done | P0 | VideoEngine, TimelineKit, MediaIO, AppMac | T-0003, T-0202, T-0501 | F-16 |
| [T-0601](T-0601-video-timeline-edit-commands.md) | 剪辑时间轴模型与命令（分割 / 删除 / 排序） | done | P0 | TimelineKit | T-0501 | F-16 |
| [T-0602](T-0602-appmac-multi-clip-editor.md) | 接入底座与多段导入、裁切、预览、恢复及导出 | done | P0 | VideoEngine, AppMac | T-0205, T-0601, T-0607 | F-16 |
| [T-0608](T-0608-novacut-full-workspace-chinese.md) | 恢复完整 NovaCut 原生剪辑工作区、手机 VFR 兼容与全中文化 | done | P0 | VideoEngine, AppMac, MediaIO | T-0430, T-0602, T-0607 | F-16 |
| [T-0603](T-0603-video-timeline-trim-splice-speed.md) | 可视化时间轴直观裁切、多段拼接与变速定格 | done | P0 | VideoEngine, AppMac | T-0608 | F-16, F-17 |
| [T-0604](T-0604-video-transitions-reframe-luts.md) | 拼接转场、横竖屏比例适配与原创 LUT 滤镜共享 | done | P1 | VideoEngine, ImageEngine, Assets, AppMac | T-0603, T-0404 | F-18 |
| [T-0605](T-0605-video-audio-bgm-voiceover.md) | 多轨背景音乐、原声混音闪避与麦克风配音 | done | P1 | VideoEngine, Assets, AppMac | T-0603, T-0506 | F-19 |
| [T-0606](T-0606-video-subtitles-titles.md) | 可视化字幕轨、中文花字标题与 SRT 导入导出 | done | P1 | VideoEngine, DesignSystem, AppMac | T-0603, T-0405 | F-20 |
| [T-0609](T-0609-video-usability-cutover.md) | 剪辑内部易上手特化、快捷导出分享及旧手搓视图清理 | done | P0 | VideoEngine, AppMac, DesignSystem, MediaIO | T-0604, T-0605, T-0606 | F-16, F-17, F-18, F-19, F-20 |

## M7 增强功能

待办 4 张卡（`T-0705`、`T-0707`–`T-0709`）合编为**批次 B5（庆生氛围、全局导航统一与礼物小功能批次）**：在批次 B4（`T-0609`）收官后一次性迁入 `tasks/`，共用 1 个工作树连续写完并在 `T-0709` 末尾集中跑 **1 次 `ci_mode=release_gate`（约 20 分钟）** 统一收口。随后转入最终**批次 B6（`T-0104` → `T-0304` → `T-0803`–`T-0805`）**。

| ID | 标题 | 状态 | 优先级 | 模块 | 依赖 | 功能 |
|---|---|---|---|---|---|---|
| [T-0701](T-0701-photo-background.md) | 一键抠图 + 换背景（Vision） | done | P1 | ImageEngine, AppMac | T-0401 | F-21 |
| [T-0702](T-0702-birthday-print-templates.md) | 生日海报 / 贺卡模板 | done | P1 | TemplateKit, ImageEngine, AppMac, Assets | T-0405, T-0406 | F-22 |
| [T-0703](T-0703-photo-beauty.md) | 美颜（磨皮 / 美白） | done | P1 | ImageEngine, AppMac | T-0403 | F-23 |
| [T-0704](T-0704-photo-collage.md) | 拼图候选的独立验收与迁移交接 | done | P1 | TemplateKit, ImageEngine, AppMac | T-0401 | F-24 |
| [T-0705](T-0705-mac-fullscreen-birthday-mode.md) | Mac 全屏生日模式与温暖欢庆动效 | done | P1 | AppMac, DesignSystem, GiftKit | T-0301, T-0303, T-0430 | F-25, F-05 |
| [T-0706](T-0706-about-and-license-notices.md) | 开源许可 / 素材致谢页 | done | P0 | AppMac, Assets | T-0201 | F-26 |
| [T-0707](T-0707-visual-unification-and-navigation.md) | 整体功能验收后的全局导航优化、调试页清理与视觉统一 | done | P2 | DesignSystem, AppMac | T-0302, T-0430, T-0506, T-0609, T-0705 | F-01, F-02, F-15, F-16, F-32 |
| [T-0708](T-0708-module-transitions-and-handoff.md) | 模块切换过渡动画、跨模块联动与焦点连贯 | done | P2 | DesignSystem, AppMac | T-0707 | F-02, F-15, F-16, F-32 |
| [T-0709](T-0709-gift-personalization-and-branding.md) | 礼物专属小功能、纪念互动与正式命名图标终审 | done | P2 | GiftKit, DesignSystem, AppMac, Assets | T-0303, T-0708 | F-01, F-03, F-27 |
| [T-0710](T-0710-birthday-home-polish.md) | 首轮界面统一与首页润色 | review | P1 | DesignSystem, AppMac, VideoEngine, infra | T-0303, T-0304, T-0707, T-0709 | F-01, F-02, F-03, F-04, F-15, F-16 |
| [T-0711](T-0711-asset-library-import-templates.md) | 统一素材库、合规开源素材扩展、本机导入与跨模块模板复用 | done | P1 | TemplateKit, MediaIO, ImageEngine, VideoEngine, AppMac, Assets | T-0422, T-0424, T-0506, T-0609, T-0706 | F-34 |
| [T-0712](T-0712-day-night-eye-care-settings.md) | 日间与夜间护眼模式设置及色彩像素隔离 | done | P1 | DesignSystem, AppMac | T-0707 | F-35 |
| [T-0713](T-0713-global-interface-scaling.md) | 全局界面缩放、剪辑缩放统一与两档窗口适配 | done | P1 | DesignSystem, VideoEngine, AppMac | T-0707, T-0609 | F-36 |
| [T-0714](T-0714-atelier-design-system-and-chrome.md) | 「拾光簿」光影典藏室设计底座、动效引擎、全局检索与设置/关于页升级 | done | P1 | DesignSystem, AppMac | T-0707, T-0712, T-0713 | F-01, F-26, F-35, F-36 |
| [T-0715](T-0715-home-atelier-hall-and-3d-keepsake-box.md) | 重做首页「拾光簿 · 光影典藏大厅」、360° 可拆解拾光盒及庆生/彩蛋/便签动效 | done | P1 | DesignSystem, AppMac | T-0714, T-0705, T-0709, T-0304 | F-01, F-03, F-04, F-05, F-25, F-27 |
| [T-0716](T-0716-memories-movie-asset-library-upgrade.md) | 作品回忆立体展册、回忆短片暗房放映室与素材库抽屉全面升级 | done | P1 | DesignSystem, MediaIO, AppMac | T-0714, T-0302, T-0506, T-0711 | F-02, F-15, F-34 |
| [T-0717](T-0717-editors-darkroom-unification-and-release.md) | 修图工坊与视频剪辑台暗房质感统一、流畅弹出动效与全量云端 release_gate 终审 | done | P1 | ImageEngine, VideoEngine, AppMac, infra | T-0714, T-0715, T-0716, T-0430, T-0609, T-0806 | F-07, F-08, F-16, F-31, F-32, F-35, F-36 |
| [T-0718](T-0718-optical-stage-core-v2-and-adr.md) | 离线 3D 光学引擎 stage-core V2、ADR-0009 与 MIT 许可合规登记 | in-progress | P1 | DesignSystem, AppMac, Assets, docs | T-0714, T-0715 | F-26, F-37 |
| [T-0719](T-0719-memories-lightbox-archive-linkage.md) | 作品回忆「制成拾光盒」离线持久化与首页 3D 典藏/档案介绍页/检索/360° 联动 | ready | P1 | BirthdayCore, MediaIO, DesignSystem, AppMac | T-0718 | F-02, F-37 |
| [T-0720](T-0720-home-music-qqmusic-and-rituals.md) | 主页原生音乐可靠播放、切歌/导入/自动播放/按需 QQ 音乐与庆生三仪式精修 | ready | P1 | DesignSystem, AppMac | T-0718 | F-01, F-03, F-04, F-05, F-25, F-27, F-38 |
| [T-0721](T-0721-v2-modules-redesign-and-release.md) | 全端 10 大模块深度美学重构、集中单测与云端 batch_gate/release_gate 终审 | ready | P1 | DesignSystem, ImageEngine, VideoEngine, AppMac, infra | T-0718, T-0719, T-0720 | F-07, F-08, F-15, F-16, F-26, F-34, F-35, F-36, F-37, F-38 |

## M8 打包分发与交付

T-0803 实体真机已按用户 2026-11-27 决定默认通过，不再卡实体设备；AC3 等首版功能齐备并生成最终交付包后，在云端 macOS CI 跑全功能自测收口。见 [T-0803 记录](T-0803-target-mac-acceptance.md)。

| ID | 标题 | 状态 | 优先级 | 模块 | 依赖 | 功能 |
|---|---|---|---|---|---|---|
| [T-0801](T-0801-mac-release-zip.md) | Mac 签名与打包（ZIP，可选公证） | done | P0 | infra | T-0003, T-0202 | — |
| [T-0802](T-0802-mac-install-guide.md) | 图文安装说明 | done | P0 | docs | T-0801 | — |
| [T-0803](T-0803-target-mac-acceptance.md) | 目标设备验收（L4 清单） | done | P0 | 全部 | T-0801, T-0802, T-0430, T-0609, T-0709, T-0304 | — |
| [T-0804](T-0804-gift-delivery-runbook.md) | 礼物交付校验与生日当天惊喜预案 | done | P0 | docs, infra | T-0803 | F-01, F-03, F-04, F-05 |
| [T-0805](T-0805-restore-private-repository.md) | 最终验收完成后将 GitHub 仓库恢复为私有 | done | P0 | infra | T-0804 | — |
| [T-0806](T-0806-gift-content-verification-and-cloud-release.md) | T-0104 私人素材加载链路核实、合成实启复验与云端发布交付 | done | P0 | GiftKit, AppMac, infra, docs | T-0104, T-0304, T-0711, T-0712, T-0713 | F-01, F-03, F-04, F-05, F-34, F-35, F-36 |
