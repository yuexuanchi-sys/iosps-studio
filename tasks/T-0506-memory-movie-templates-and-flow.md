---
id: T-0506
title: 8 套内置短片模板内容、许可配乐与完整短片流程
milestone: M5
status: done
priority: P0
modules: TemplateKit, Assets, AppMac
features: F-15, F-26
depends: T-0505
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-27
---

# T-0506 · 8 套内置短片模板内容、许可配乐与完整短片流程

## 目标与范围

按 [PRD F-15](../docs/product/prd.md) 与 [模板格式](../docs/product/memory-template-format.md) 交付 8 套风格各异的内置中文回忆短片模板 JSON（`app/Resources/MemoryTemplates/`）与对应的项目原创合成许可配乐音频（`app/Resources/Music/`，在 `app/Resources/LICENSES.md` 与 `Notices/licenses.json` 完整登记），并在 `AppMac` 打通「选图排序 → 8 模板滚动卡片切换（自动加载模板内置配乐或支持用户自定义配乐覆盖、自定义片头/镜头字幕可选编辑） → 原地预览 → 1080p 导出」完整三步短片流程，完成 M5 全部功能闭环。

## 背景与依据

- [PRD F-15 / F-26](../docs/product/prd.md)、[模板格式 v1](../docs/product/memory-template-format.md)、[视觉与素材规范](../docs/product/visual-style.md)、[交互线框 §9–10](../docs/product/ux-flows.md)、[T-0505](T-0505-memory-movie-preview-and-export.md)、[T-0706](T-0706-about-and-license-notices.md)。

## 验收标准

- [x] AC1：提供 8 套符合 `MemoryTemplate` v1 规范的内置 JSON 模板（ID 唯一、中文名清晰、涵盖全部 5 种运镜、溶解与切点、中文默认文案及内置 `music` 引用），并通过 `TemplateKit` L1 单测全量解码与校验，无非法时长或重叠。证据见验收记录（[run 46045023363](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46045023363)，`MemoryTemplateTests` 6/6、SwiftPM 61/61 通过）。
- [x] AC2：提供 4–8 段由本项目确定性脚本原创合成的立体声旋律配乐（含清晰乐句与包络，零第三方版权风险），随 App 打包且全部登记在 `app/Resources/LICENSES.md`、`app/Resources/Notices/licenses.json` 与对应声明文本中，可在「关于 IOSPS → 许可与致谢」离线查看，总增量体积小（目标 ≤ 2 MB）。证据见验收记录（4 首 M4A 共 1.00 MB，Release 包 3.73 MB，`LicenseNoticeTests` 5 项许可通过且 `diff -rq app/Resources/Music` 一致）。
- [x] AC3：在 `AppMac` 回忆短片页可从 8 套模板中任意切换，切换模板保留已选照片与排序并自动匹配该模板的内置配乐（用户亦可覆盖为自定义本机音频或设为静音）；经原生 UI 测试切换多套内置模板、原地预览并导出 1080p MP4，下载回读验证画面、中文文字与内置配乐音轨真实存在，截图无截断或布局错乱。证据见验收记录（`artifacts/photo-movie/46045023363/windows-readback.txt`、2 张 820×560 原生截图与 3 张 1080p 抽帧图）。

## 实施要点

- 假设：为保证 100% 离线、零版权瑕疵且安装体积紧凑（遵循 [visual-style.md](../docs/product/visual-style.md) 自制原创素材规范），内置配乐使用本项目确定性 Python 音频合成脚本（留存于 `tools/generate_bgm.py`）生成 4 段风格各异的温暖原创和声器乐旋律（`warm-piano.m4a`／`.wav` 等，优先用 macOS 原生或 22.05/44.1 kHz 紧凑编码控制包体积，具体格式以 44.1 kHz 或原生 `AVAssetReader` 实测为准），8 套模板按情绪配对对应配乐与起始帧区间；在 `LICENSES.md` 和 `Notices/licenses.json` 按规范登记项目原创说明、生成脚本路径与各文件 SHA-256。
- 8 套内置模板规划：
  1. `warm-keepsake`「暖光留念」（推荐）— 慢推拉 + 12 帧柔和溶解，温暖钢琴风，适合日常与生日合照
  2. `birthday-candle`「烛光许愿」— 舒缓拉远 + 15 帧溶解，八音盒旋律，适合庆生与切蛋糕时刻
  3. `sunny-journey`「晴日漫游」— 轻快左右平移 + 8 帧溶解，明快拨弦节奏，适合旅行风景
  4. `film-diary`「胶片日记」— 静止与慢推交替 + 切点/短溶解，怀旧慢拍，适合复古生活照
  5. `starry-night`「星夜私语」— 悠长慢推 + 18 帧溶解，空灵夜曲，适合夜景与独白文案
  6. `bloom-season`「花开四季」— 缩放与平移交替 + 12 帧溶解，清新弦乐，适合春夏踏青与花草
  7. `polaroid-notes`「拍立得笔记」— 紧凑节奏 + 切点切换，活泼律动，适合多图快闪回忆
  8. `years-together`「岁岁相伴」— 沉稳全景推拉 + 15 帧溶解，抒情主旋律，适合年度回顾
- 在 `TemplateKit` 提供轻量目录加载 helper（或 `AppMac` 通过 `Bundle.main` 加载随包 `MemoryTemplates/*.json` 与 `Music/*`），单测同步验证 8 份 JSON 文件全部可解码且引用的每个 `music.assetID` 均在随包音频目录中存在。
- 顺带收口 T-0505 截图审查发现的 macOS 26 透明标题栏顶部内边距细节（留足安全区呼吸空间，使「回忆短片」标题与右上操作按钮在 720×480 默认窗口内完整无裁切）。

## 验收记录

| AC | 预期及实测事实 | 层级与证据 |
|---|---|---|
| AC1 | `app/Sources/TemplateKit/Resources/MemoryTemplates/01-*.json` – `08-*.json` 随 `TemplateKit` 打包，由 `BuiltInMemoryTemplateCatalog.load()`（零 Apple 框架依赖）解码。[run 46045023363](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46045023363)（`91eebc3a9a86e3340aa2cc7ae07a11cd6aee58f1`）在 macOS 26.7.2／arm64、Xcode 26.6／Swift 6.3.3 上全绿：SwiftPM 61/61（49 XCTest + 12 Swift Testing），`MemoryTemplateTests` 6/6 证实 8 套模板唯一 ID、覆盖全部 5 种运镜、均配对内置音乐且 `withOpeningCaption` 仅替换首镜头文案 | L0 / L1，`artifacts/photo-movie/46045023363-run.log` |
| AC2 | `tools/generate_bgm.py` 生成 4 首 16 秒 44.1 kHz 立体声 AAC 原创配乐（`warm-piano.m4a` 255.2 KB、`music-box.m4a` 255.4 KB、`sunny-acoustic.m4a` 257.2 KB、`starry-nocturne.m4a` 254.1 KB，合计 1.00 MB），已全量登记于 `app/Resources/LICENSES.md`、`app/Resources/Notices/licenses.json` 与 `iosps-original-bgm.txt`。同 run `LicenseNoticeTests` 验证全部 5 项许可离线解析、`LicenseNoticeUITests` 窗口通过；Release 包 `IOSPS.app.zip` 仅 3.73 MB（3,913,975 字节），`diff -rq app/Resources/Music` 与 `Notices` 字节完全一致 | L0 / L2 / L3，`artifacts/photo-movie/46045023363-run.log`、`app/Resources/LICENSES.md` |
| AC3 | 同 run `AppMacTests` 20/20（含 `PhotoMovieSessionTests` 4/4，验证 8 套模板全部解析到真实随包 `.m4a` 且时长充足、自动切换配乐／自定义覆盖／静音／恢复）与 `AppMacUITests` 7/7 全绿。`verify_t0506.py` 回读：`bundled_candle` 与 `ui_exported` 均为 1920×1080、78 帧、1 条 AAC 44100 Hz 立体声（2.6224s、中段 RMS `0.1599`、头淡入 `0.0403`、尾淡出 `0.0148`），排序后蓝→红 15 帧溶解。亲眼审读 2 张 820×560 原生截图（顶部标题与按钮留白完整无裁切、8 模板横排卡片选中清晰、自动显示「模板配乐 · 晶莹八音盒」、片头「祝你生日快乐」）及 3 张 1080p 抽帧图。ZIP SHA-256 `2db8e92ef33a3c16d14e057042f4dcd56c4830ec4c15bae7ee5c8e5016a3ad0a` 核对一致，实际启动 Mach-O `790f7bd2d142d1034bb97636537864da336a3d15d41f9c30c5384a43bb569fe0`、`minos 14.0`、`valid on disk` | L2 / L3，`artifacts/photo-movie/46045023363/windows-readback.txt`、`artifacts/photo-movie/46045023363/photo-movie-ui/ui/1BB07BC8-05B7-45D1-BB51-AF22127767E7.png`、`EF55EC23-DA15-4A21-A623-B7222EA1A953.png` |

## 进度日志

- 2026-11-27：在 T-0505 提交验证期间按滚动细化规则提前细化为 `ready`，待 T-0505 通过后立即从 `codex/t-0505-movie-preview-export` 建隔离工作树开工。
- 2026-11-27：T-0505 通过全量验收后正式开工，建隔离工作树 `artifacts/worktrees/t-0506-movie-templates-flow`。完成 4 首原创和声合成配乐（`tools/generate_bgm.py` → `app/Resources/Music/*.m4a`，总计约 1.00 MB）、8 套内置中文模板 JSON（`TemplateKit` `Bundle.module` 加载 + L1 单测）、`LICENSES.md` 与 `Notices/licenses.json`／`iosps-original-bgm.txt` 完整许可登记，以及 `AppMac` 8 模板横排卡片、自动匹配内置配乐／自定义覆盖／静音、片头祝福自填与窗口布局优化，提交推送 `91eebc3` 触发公开仓 macOS CI [run 46045023363](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46045023363)。
- 2026-11-27：[run 46045023363](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46045023363)（`91eebc3a9a86e3340aa2cc7ae07a11cd6aee58f1`）一次全绿通过（61 SwiftPM + 20 宿主 + 7 UI）。已下载并运行 `verify_t0506.py` 回读两段内置配乐成片、3.73 MB 签名 ZIP 与实际启动 Mach-O 哈希，亲眼审读 2 张 820×560 原生截图及 3 张 1080p 抽帧图；搜索 `TODO|FIXME|fatalError` 为 0 命中，L1 零 Apple 导入，许可与文档全部同步，自查通过。标 `done`（M5 全部收口）。
