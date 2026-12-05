# NovaCut 剪辑能力矩阵

2026-12-05 · 批次 B4 **已验收收官**，固定 MIT 上游 `722178133bc8d82592ddc093382511e3e8e591b2`，部署目标为 macOS 26.0／arm64。

最终候选 `03b6738c8f79d3430e4b9025e9b9b13397c12bd6`（分支 `codex/t-0608-novacut-full-workspace-chinese`）通过精简 [发布门禁 47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545)（`23m18s`，**80 SwiftPM + 113 `AppMacTests` + 8 `AppMacUITests` = 201/201**，零失败零跳过）。已由 `artifacts/novacut-batch-b4/verify_release.py` 独立回读签名 Release ZIP（12,918,881 B，SHA-256 `9f4b5ac59a4b08e1d78f11869bdd8ec521abea0c4ed192f09b3aa03797b5021a`）、arm64／minos 26.0／adhoc 2,453 页签名／空权限 `{}`、无旧参数实启 Mach-O 哈希 `3c6fa62b97807278869b7553f07be478f8ed4b28b9f0ba4c5335ceff258f8cde`、实际导出 `1920×1080` MP4 音画，并逐张目视验视全部 13 张浅深色 960×640／760×640 原图，证据归档于 `artifacts/novacut-batch-b4/47559820545/`。

| 任务 | 能力 | 代码路径 | 验收用例与证据 |
|---|---|---|---|
| T-0608 | 素材箱、节目／源监视器、原生多轨；手机可变帧率缓存、可选代理 | `NovaCutWorkspaceView.swift`、`VistaMontaje.swift`、`ConformadoVFR.swift`、`Proxies.swift` | [47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545) 实测手机 VFR 与 AAC 回读、原生多选导入、播放结束复位及访达拖放，浅深色 960×640／760×640 工作区原图已逐张目视通过。 |
| T-0608 | 原生工程、旧帧范围工程迁移、自动草稿双槽、缺失素材重连 | `Proyecto.swift`、`EditorState.swift`、`Revinculacion.swift` | [47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545) 通过损坏草稿回退、退出重启自动恢复、手动重开工程、素材移位批量重连与旧工程迁移，源素材只读未变。 |
| T-0603 | 播放头分割、拖边裁切、拖拽换序、波纹删除、撤销重做、0.25–4 倍变速和定格 | `VistaMontaje.swift`、`Timeline.swift`、`EditorState.swift`、`Composicion.swift` | [47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545) 宿主与合并 UI 实测拖动播放头、分割、删废片、拖尾裁切、长短片段拖拽换序、0.5x/2x 变速定格、播放结束复位及真实 MP4 逐帧时钟回读；`b4-speed-light-960x640`、`b4-speed-dark-760x640` 已目视通过。 |
| T-0604 | 拼接转场、横竖方画幅和模糊填充／充满裁切、12 套共享滤镜 | `Composicion.swift`、`Reframe.swift`、`LUTs.swift` | [47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545) `NovaCutWorkspaceTests` 与 UI 套件实测横竖屏混剪模糊填充、叠化／黑场／白场／推移转场、过短裁减保护与 12 套随包原创 LUT 预览导出同色；`b4-transition-light-960x640`、`b4-transition-dark-960x640` 已目视通过。 |
| T-0605 | 附带 4 首配乐、本地音频、静音、淡化、原声与配乐混音、人声闪避和本地麦克风 | `EditorState.swift`、`Mezclador.swift`、`Composicion.swift` | [47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545) `NovaCutAudioTests` 与 UI 实测 4 首内置原创 M4A 配乐、静音／淡化／人声闪避 AAC 频谱与包络、注入麦克风落轨与权限拒绝保护、`Info.plist` 权限说明与随包许可；`b4-mix-light-960x640`、`b4-mix-dark-760x640` 已目视通过。 |
| T-0606 | 可视化字幕轨、滑动时间与中文字幕样式、SRT 导入导出和同源烧录 | `PanelDeSubtitulos.swift`、`Subtitulos.swift`、`VistaMontaje.swift`、`Composicion.swift` | [47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545) 实测中文多行字幕编辑（`把这一天留下来`）、样式预设、SRT 往返与非法时间戳报错、保存重开及 1080p 导出同源烧录；`b4-subtitles-light-960x640`、`b4-subtitles-dark-760x640` 已目视通过。 |
| T-0609 | 常用中文操作、回忆与短片送剪辑、签名导出、分享、访达定位及旧表单清理 | `NovaCutWorkspaceView.swift`、`IOSPSApp.swift`、`Exportacion.swift` | [47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545) 旧 `VideoEditorView.swift`／`VideoEditingSession.swift`／`VideoEditorUITests.swift` 已物理删除，静态扫描零占位零外文残留；独立校验 ZIP、无参数实启、1080p H.264（170 帧）/ AAC（48kHz，peak `0.9207`）成片及 `b4-exported-light-960x640`、分享菜单与访达定位全部通过。 |

剪辑实现位于 `app/Sources/VideoEngine/NovaCut/`。SwiftPM 的 `TimelineKit` 仍承载回忆短片。新版剪辑使用 NovaCut 序列和本机媒体引用，历史 IOSPS JSON 工程沿旧媒体 ID 和 30 帧／秒区间迁入。固定上游和随包资源见 [许可登记](../../app/Resources/LICENSES.md)。
