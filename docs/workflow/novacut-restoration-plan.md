# NovaCut 完整视频剪辑工作区恢复与易上手改造计划

2026-12-02 · 依据 [ADR-0007](../decisions/ADR-0007-open-source-editor-reuse.md)、D-13 与用户对「视频剪辑直接使用开源项目改造并适合新手上手」的审查要求。

## 一、现状问题与纠正路线

- **跑偏根因**：固定上游 MIT **NovaCut**（`722178133bc8d82592ddc093382511e3e8e591b2`）在 `src/ui/` 下原本就拥有一套完整的纯 Apple 原生框架（SwiftUI＋AppKit＋AVFoundation＋Core Image＋Speech＋Vision，无 FFmpeg 依赖）macOS 多轨视频剪辑工作区——包含可视化多轨时间轴（`VistaMontaje.swift`：`V1` 视频轨、`A1/A2` 音轨、字幕轨、时间码标尺与播放头拖拽）、媒体素材箱、节目／源监视器、属性检查器、混音台（`Mezclador.swift`）、字幕工作台（`Subtitulos.swift`／`PanelDeSubtitulos.swift`）、手机可变帧率自动转恒定帧率（`ConformadoVFR.swift`）及代理缓存（`Proxies.swift`）。但此前 [T-0602](../../tasks/T-0602-appmac-multi-clip-editor.md) 仅提取了 7 个后端文件，前端却手搓了一个没有时间轴轨道、要求用户手动输入 30fps 整数帧号（`0`、`30`、`15`）且直接报错拒绝手机 VFR 视频的极简表单 `VideoEditorView.swift`。
- **纠正路线（与修图 Compositor 完全一致）**：
  1. **直接复用完整开源工作区底座（`T-0608`）**：接回 NovaCut `src/ui/` 完整原生剪辑工作区、多轨时间轴、手机 VFR 自动兼容与代理缓存（剔除任何联网或外部命令行工具实验入口，严守 100% 离线与宽松许可边界），并将上游原有的**西班牙语界面一次性 100% 汉化为自然简体中文**。
  2. **接通核心剪辑、转场调色、配乐配音与字幕能力（`T-0603`–`T-0606`）**：全部在同一个可视化时间轴工作区内完成，并直接打通共享修图模块的 12 套原创 `.cube` LUT 滤镜与回忆短片的 4 首原创免版权配乐。
  3. **内部易上手特化改造与旧手搓代码彻底清理（`T-0609`）**：消除复杂专业术语与隐形快捷键门槛，提供顶部常用中文动作直达栏與一键横竖屏导出分享，**物理删除 `T-0602` 遗留的手搓表单 `VideoEditorView.swift` 及过时包装**，执行剪辑界面零西语／零英语残留终审。

## 二、既有代码取舍与删除清单

| 既有模块／文件 | 处置决定 | 说明 |
|---|---|---|
| `Sources/VideoEngine/NovaCut/`（7 个后端文件） | **扩展融合** | 按固定上游 `7221781` 补齐 `VistaMontaje.swift`、`PanelDeSubtitulos.swift`、`Subtitulos.swift`、`ConformadoVFR.swift`、`Proxies.swift`、`Reframe.swift` 等原生工作区源码并统一 Swift 6 并发适配 |
| `Apps/Mac/VideoEditorView.swift` & `VideoEditingSession.swift` | **在 T-0609 彻底删除替换** | 废除无时间轴的手输帧号表单与单轨列表包装，由完整中文化 NovaCut 派生剪辑工作区接管主窗口「剪辑」页 |
| `Sources/TimelineKit/` | **保留服务回忆短片（M5）** | 继续为已验收的一键回忆短片（`PhotoMovieRenderer` 节拍分配与镜头帧网格）提供纯逻辑支撑，不再强行限制多段视频剪辑工作区 |
| `Resources/LUTs/`（12 套 LUT）& `Resources/Music/`（4 首配乐） | **跨模块直接复用** | 剪辑检查器与音轨面板可直接一键套用内置原创滤镜与免版权背景音乐 |

## 三、批次化连续开发与集中验收安排（批次 B4，在 T-0430 收口后整批推进）

6 张剪辑任务卡合编为**批次 B4（视频剪辑整线批次）**：批次开工时将 `T-0608`、`T-0603`–`T-0606`、`T-0609` 一次性迁入 `tasks/`，**共用同一个批次工作树连续写完全部 6 张卡代码与 `AppMacTests` 宿主单测，并在 `T-0609` 物理删除旧 `VideoEditorView.swift` 后编写 1 套精简合并套件 `NovaCutWorkspaceUITests`，最后集中运行 1 次 `ci_mode=release_gate`（约 20–25 分钟）统一验收收口整个 M6 视频剪辑模块**（中途如需编译核验仅跑 `ci_mode=host_only` 约 4 分钟）。

| 切片 | 目标与核心改动 | 关键验收 |
|---|---|---|
| [T-0608](novacut-task-drafts/T-0608-novacut-full-workspace-chinese.md) **恢复完整 NovaCut 工作区、VFR 兼容与全中文化** | 接回素材箱、监视器、检查器与 `VistaMontaje` 可视化多轨时间轴；启用 `ConformadoVFR` 自动兼容手机可变帧率视频与 `Proxies` 缓存；将上游全部西班牙语界面 100% 改为简体中文。 | 导入多段含手机 VFR 的 MOV／MP4，可视化时间轴轨道、缩略条、播放头拖拽、工程保存／自动草稿恢复正常；界面零西班牙语／英语残留。 |
| [T-0603](novacut-task-drafts/T-0603-video-timeline-trim-splice-speed.md) **可视化时间轴裁切、多段拼接与变速定格** | 鼠标拖片段首尾裁切、播放头位置一键分割、拖拽换序波纹吸附拼接（告别手填帧号）；接入 0.25x–4x 常用倍速预设（0.5x／1.5x／2x）、变速过渡与定格帧。 | 实测多段拖拉裁切、分割删除自动拼接、0.5x 慢放与 2x 快放音画同步、定格帧插入、撤销重做及成片逐帧时长回读。 |
| [T-0604](novacut-task-drafts/T-0604-video-transitions-reframe-luts.md) **拼接转场、横竖屏适配与原创 LUT 共享** | 接通片段间转场（叠化、黑白场淡入淡出、推拉擦除等一键添加与时长调整）、16:9／9:16／1:1 画幅比例适配（`Reframe` 居中模糊背景）及 12 套原创 `.cube` LUT 调色。 | 两段拼接处套用不同转场并调时长，切换竖屏 9:16 与套用内置 LUT 后预览与导出 MP4 画面一致。 |
| [T-0605](novacut-task-drafts/T-0605-video-audio-bgm-voiceover.md) **多轨配乐、混音自动闪避与麦克风配音** | 基于 `A1/A2` 音轨与 `Mezclador`，支持一键添加 4 首内置免版权配乐或本地音频、原声与 BGM 独立音量、首尾淡入淡出、一键人声自动压低背景乐（闪避）与录音配音。 | 视频原声叠加内置 BGM，验证自动闪避包络、首尾淡入淡出、静音开关及离线录音轨道合成输出。 |
| [T-0606](novacut-task-drafts/T-0606-video-subtitles-titles.md) **可视化字幕轨、中文标题样式与 SRT 互导** | 接入 `Subtitulos` 与中文 `PanelDeSubtitulos`，支持时间轴字幕块拖拽、按播放头一键打轴、多款清晰中文字幕／片头花字预设及标准 SRT 导入导出。 | 新建多条中文字幕并套用样式预设，导入导出 UTF-8 SRT 往返一致，导出 MP4 烧录字幕清晰无乱码。 |
| [T-0609](novacut-task-drafts/T-0609-video-usability-cutover.md) **剪辑内部易上手特化、快捷导出与旧视图清理** | 整理顶部中文常用直达栏（导入、分割、删废片自动拼合、转场、配乐、字幕、一键高清导出／聊天轻量导出＋Finder 定位与分享）、底部动态中文提示条；**物理删除旧 `VideoEditorView.swift`**。 | 零经验 3 步完成多段剪辑拼接导出；旧帧号表单彻底移除；静态扫描与浅深色截图确认剪辑全界面 100% 简体中文无截断。 |
