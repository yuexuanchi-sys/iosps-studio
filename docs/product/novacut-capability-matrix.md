# NovaCut 剪辑能力矩阵

2026-12-03 · 批次 B4，固定 MIT 上游 `722178133bc8d82592ddc093382511e3e8e591b2`，部署目标为 macOS 26.0／arm64。

| 任务 | 能力 | 代码路径 | 验收用例与证据 |
|---|---|---|---|
| T-0608 | 素材箱、节目／源监视器、原生多轨；手机可变帧率缓存、可选代理 | `NovaCutWorkspaceView.swift`、`VistaMontaje.swift`、`ConformadoVFR.swift`、`Proxies.swift` | 宿主测试检查帧时钟与缓存回读。合并 UI 套件设定为同时导入固定、可变帧率与照片。待候选实测。 |
| T-0608 | 原生工程、旧帧范围工程迁移、自动草稿双槽、缺失素材重连 | `Proyecto.swift`、`EditorState.swift`、`Revinculacion.swift` | `NovaCutWorkspaceTests` 覆盖旧工程、损坏草稿回退、可读素材搬移和重连。待候选实测。 |
| T-0603 | 播放头分割、拖边裁切、拖拽换序、波纹删除、撤销重做、0.25–4 倍变速和定格 | `VistaMontaje.swift`、`Timeline.swift`、`EditorState.swift`、`Composicion.swift` | 宿主测试核对音画联动、变速时长、定格取样点、工程和原子导出。合并 UI 套件覆盖分割和连贯撤销。待候选实测。 |
| T-0604 | 拼接转场、横竖方画幅和模糊填充／充满裁切、12 套共享滤镜 | `Composicion.swift`、`Reframe.swift`、`LUTs.swift` | `NovaCutWorkspaceTests` 核对竖屏、转场帧、滤镜与成片。浅深色转场与属性截图待验收。 |
| T-0605 | 附带 4 首配乐、本地音频、静音、淡化、原声与配乐混音、人声闪避和本地麦克风 | `EditorState.swift`、`Mezclador.swift`、`Composicion.swift` | `NovaCutAudioTests` 解码音频和核对许可证与权限定文。宿主测试注入拒绝授权源。浅深色混音面板截图待验收。 |
| T-0606 | 可视化字幕轨、滑动时间与中文字幕样式、SRT 导入导出和同源烧录 | `PanelDeSubtitulos.swift`、`Subtitulos.swift`、`VistaMontaje.swift`、`Composicion.swift` | `NovaCutSubtitleTests` 核对 UTF-8／BOM 往返、错误回滚、逐帧像素与工程。浅深色字幕面板截图待验收。 |
| T-0609 | 常用中文操作、回忆与短片送剪辑、签名导出和分享 | `NovaCutWorkspaceView.swift`、`IOSPSApp.swift`、`Exportacion.swift` | 紧凑套件 `NovaCutWorkspaceUITests` 两个用例，按批次运行 `release_gate`，待回读 ZIP、MP4 和浅深色原图。 |

剪辑实现位于 `app/Sources/VideoEngine/NovaCut/`。SwiftPM 的 `TimelineKit` 仍承载回忆短片。新版剪辑使用 NovaCut 序列和本机媒体引用，历史 IOSPS JSON 工程沿旧媒体 ID 和 30 帧／秒区间迁入。固定上游和随包资源见 [许可登记](../../app/Resources/LICENSES.md)。
