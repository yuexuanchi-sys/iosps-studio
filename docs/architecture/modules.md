# 模块卡（Module Catalog）

> 每个模块一张卡。动某个模块之前先读它的卡；接口或状态变了要同步更新这里。
> **状态**：`planned`（只有设计）→ `scaffolded`（已接入工程，具备首批可调用实现）→ `active`（开发中）→ `stable`（功能完整、测试覆盖）。
> **验证层级** L0–L4 见 [verification.md](../workflow/verification.md)。

## L1 纯逻辑层（禁止 import Apple 专有框架）

### BirthdayCore
- **状态**：active（工程模型与命令历史经首次 CI 验证）
- **职责**：通用基础 —— 工程文件模型（`Project`、`PhotoEditDocument`、`VideoProject`）、命令模式 + 撤销 / 重做栈、草稿自动保存协议、ID / 时间工具。
- **对外接口**：`Project` v1 封装照片或视频草稿，`MediaID` 引用本地库；`EditCommand<State>` 在值语义状态上执行，`UndoStack<State>` 保留 20 步；`DraftStore` 为 Sendable 异步协议，磁盘存储由 MediaIO 实现；`PhotoMemoryEntry`、`PhotoMemoryDayGroup` 与 `PhotoMemoryTimeline`（schema v1）提供按最近成功保存时间倒序、按稳定 `ProjectID` 幂等去重、同时间戳稳定排序及本机时区按日分组（L1 `PhotoMemoryTimelineTests` 5/5 通过）。
- **依赖**：无。
- **验证**：L1 单测（Windows / CI）。
- **任务**：T-0204、T-0302

### TemplateKit
- **状态**：stable（短片模板 v1 与 8 套内置中文模板目录经 CI 验证）
- **职责**：模板 JSON 的格式定义、解析、校验与内置模板目录 —— 8 套内置回忆短片模板（每一幕的时长、转场、Ken Burns 运镜、中文默认文字、滤镜、音乐段落）、海报 / 贺卡模板、拼图模板；布局计算（输出纯几何数据）。
- **依赖**：BirthdayCore。
- **接口**：`MemoryTemplate` 按 v1 解码、循环镜头、约束过渡区间、支持 `withOpeningCaption` 自定义片头并保存音乐资源引用；`BuiltInMemoryTemplateCatalog.load()` 从 `Bundle.module` 解码全部 8 套内置模板。字段和示例见 [短片模板 v1](../product/memory-template-format.md)。
- **验证**：L0（JSON 结构）+ L1 单测（含 `StudioAssetFormatsTests`）。
- **任务**：T-0501、T-0506、T-0702、T-0704、T-0711
- **平面模板**：T-0702 的 `BirthdayPrintTemplateCatalog` 校验四套原创布局的归一化照片、文字和贴纸区域及颜色。AppMac 随包加载 JSON，ImageEngine 生成独立图层并保留标题和祝福的固定文本框。
- **扩展素材与跨模块模板格式（T-0711）**：`StudioAssetFormats.swift` 定义 `schemaVersion: 1` 的版本化特效预设（`.iosps-fx.json`）、修图/短片/剪辑自定义模板（`.iosps-template.json`）及默认仅含媒体占位槽的可分享模板包（`.iosps-pack`）编解码与边界校验，保持零 Apple 框架依赖。

### TimelineKit
- **状态**：stable（30 fps 整数帧网格与音乐节拍分配模型经 CI 验证，专职服务 M5 回忆短片；M6 多轨视频剪辑直接采用 `VideoEngine/NovaCut` 多轨时间轴模型）
- **职责**：回忆短片帧网格与音乐节拍时间计算 —— 片段区间、转场重叠、总时长、按音乐时长 / BPM 节拍给照片分配时长，以及基础单轨命令历史（供 L1 纯逻辑验证与短片渲染使用）。
- **依赖**：BirthdayCore。
- **接口**：`TimelineClip` 保存源区间，`Timeline` 校验切点／叠化并生成起始帧及总时长；帧率和时长上限由 BirthdayCore 的 `VideoTiming` 提供。`TimelineEditCommand` 复用 BirthdayCore 撤销栈，执行裁切、分割、删除和换序。`MusicBeatAllocator` 与 `MusicAudioPlan` 提供按音乐时长／BPM 节拍分配镜头帧数、叠化安全钳制、截取校验、循环偏移与淡入淡出线性包络（L1 经 CI 5/5 通过）。
- **验证**：L1 单测（时间计算必须有充分的边界测试）。
- **任务**：T-0501、T-0504、T-0601 ~ T-0603

### GiftKit
- **状态**：active（日期计算和 v1 素材清单解析经首次 CI 验证）
- **职责**：首页祝福素材和生日逻辑，含日期计算及彩蛋触发。生日素材沿用 v1 清单，作品时间线由 BirthdayCore、MediaIO 和 AppMac 组装。
- **依赖**：跨平台 Foundation；目前无需链接 BirthdayCore。
- **接口**：`LocalDay` 与 `GiftCalendar.metrics(on:birthday:metOn:)` 处理公历自然日和闰日周年；`GiftManifest` 解析 v1 回忆包、排序事件并限制相对路径。文件系统验证由导入层完成。
- **彩蛋**：`EasterEggTrigger` 使用单调时钟记录短时点击序列。AppMac 将通过的连点、键盘命令及辅助功能动作接到同一隐私面板。
- **验证**：L1 单测（日期计算覆盖时区、闰年 2 月 29 日）。
- **任务**：T-0301 ~ T-0306

## L2 引擎层（Apple 框架，CI 上验证）

### ImageEngine
- **状态**：active（T-0401 在任务候选完成 MIT Compositor `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2` 内核接入与 macOS 26.0／arm64 `xcode-27` 验收。完整编辑工作区恢复待 T-0409–T-0430 验收）
- **职责**：封装获准的开源修图底座（`app/ImageEngine/Compositor/`），通过 `app/ImageEngine/Adapter/`（`PhotoProjectReference`、`PhotoProjectSavedEvent`、`PhotoContentFingerprint`、`PhotoDraftRecoveryStore`、`PhotoCropAspect`、`PhotoBasicAdjustments`、`PhotoFilterPreset`、`PhotoTextStyle`、`PhotoSticker`、`PhotoExportOptions`、`PhotoExportReceipt`、`PhotoEditingSession`、`PhotoCanvasView`）实现画布预览、≥ 100 步历史、9 种内置与自定义比例裁剪及四向无损旋转翻转（T-0402）、8 项全离线基础调色与原图对比（T-0403）、12 套原创 17³ `.cube` 3D LUT 滤镜预设与强度融合（T-0404）、非破坏离线中文字体与描边/阴影文字图层（T-0405）、12 枚原创透明 PNG 生日贴纸包与独立图层叠加（T-0406）、同目录暂存原子 `.comp` 工程保存与恢复、双槽自动草稿恢复、全像素 JPEG 品质／无损 PNG 导出与 Finder/原生系统分享（T-0408）及后续修图工具。上游 `.comp` 工程格式与编辑事务严守适配边界，仅在有实质编辑变化且成功保存时向 `AppMac` 发射回忆登记事件。
- **依赖**：BirthdayCore、TemplateKit；Core Image、Metal、Vision、CoreText。
- **笔刷**：T-0407 由 `PhotoPaintConfiguration` 映射 Compositor 涂鸦和橡皮擦模式。马赛克用离线 `CIPixellate` 复用局部笔刷采样与瓦片提交；目标为底图像素层，每笔为单一编辑事务，笔迹随 `.comp` 和全分辨率导出保留。 T-0415 将马赛克接入派生工作区的模糊工具采样，工具目标遵循活跃图层与蒙版。像素马赛克拒绝直接修改文字或蒙版，命令搜索的快捷马赛克从文字层定位到基底像素层。
- **修复、形状与排字**：T-0415 的内容感知填充入口交给上游滤镜会话，沿用选区、取消和单步应用。空白像素层上的无选区渐变由 `LayerGradientStyle` 保存归一化端点并使用同一渲染路径生成预览资源，`ProjectStore` 保留 .comp 中的渐变参数。形状和文字仍走原生图层记录。`InstalledPhotoFonts` 为文字、字体列表和原适配器共用本机字体检查，缺字型回退时保存请求名称。见 [T-0415](../../tasks/T-0415-compositor-paint-retouch-type.md)。
- **一键抠图**：T-0701 复用 `SubjectRemoval` 获取离线 Vision 前景遮罩，`PhotoBackground` 以独立底部图层保留预设色或本地照片，透明背景仅使用主体遮罩。预览在原画布，提交复用一项工程历史，`.comp` 和全分辨率导出沿既有路径渲染。
- **人像美颜**：T-0703 的 `PhotoBeautySettings` 使用本地 Vision 面部特征点生成软遮罩，在 Compositor 滤镜会话中复用代理预览、原图对比、单步提交与全尺寸渲染。磨皮和提亮分别调节，眼眉、嘴唇及未覆盖区域保持。
- **验证**：L2（CI 单测：用固定测试图渲染，比对像素或哈希）+ L3（截图）。
- **恢复与去包袱设计**：Compositor 的工作区、文档会话和 `ProjectStore` 持有唯一修图状态；跑偏期（`T-0401`–`T-0408`、`T-0701`–`T-0704`）只保留原创资产（12 套 LUT、12 枚贴纸、4 套平面模板）、离线字体校验、五官遮罩与拼图纯几何算法，其余平行旧视图（`PhotoEditorView`）、平行状态机（`PhotoEditingSession`）、`IOSPS.*` 英文硬编码图层名与破坏性裁图包装均按 [Compositor 恢复计划](../workflow/compositor-restoration-plan.md) 重构并在 T-0430 物理删除。快捷区与完整工具共享同一文档、渲染和历史。
- **工程与草稿**：T-0411 通过同一 `ProjectController` 保存事务持有工程身份和成功写入版本。实质保存向回忆发送事件，另存后编辑会话与撤销栈采用新 ID。派生工作区的 `CompositorWorkspaceRecovery` 复用双槽为每个标签写入草稿和备用顺序索引。恢复会核对链接工程的完整内容，冲突时保留草稿和磁盘工程并要求另存。已验收历史工程、基准像素及真实回忆重开，见 [T-0411](../../tasks/T-0411-compositor-project-compatibility.md)。
- **命令、工作区与文件观察**：T-0412 通过 `CompositorWorkspaceCommands` 将上游双语命令搜索、可重绑快捷键（仅暴露已接线菜单项并持久化）、剪贴板与全选按窗口/文本焦点分流、标尺/参考线/网格/吸附/导航缩略图与 `CanvasOnlyPresentation` 全屏恢复接入活跃场景；`ProjectWatcher` 与全资产强摘要区分自身保存、清洁外部复载与未保存冲突，冲突重载前将恢复副本先落盘至双槽草稿。见 [T-0412](../../tasks/T-0412-compositor-commands-workspace.md)。
- **任务**：T-0401–T-0430、T-0701–T-0704

### VideoEngine
- **状态**：active（T-0602 任务分支已接入 NovaCut 原生核心，双素材保存恢复和导出经过 macOS 宿主测试）
- **职责**：模板短片渲染及多段剪辑适配。将素材引用与帧网格交给经验证的剪辑底座，保留预览、工程恢复、导出进度与取消路径。正式接入遵循 ADR-0007。
- **依赖**：BirthdayCore、TimelineKit、TemplateKit、ImageEngine（共用滤镜）；AVFoundation、Core Image。
- **验证**：L2（CI 上导出短视频，检查时长、分辨率、帧数，抽帧截图）。
- **任务**：T-0502 ~ T-0505、T-0602 ~ T-0609
- **剪辑**：T-0602 先行验证了 `VideoMontage` 底层合成与 MP4 原子导出；后续 `T-0608 → T-0603–T-0606 → T-0609` 按 [NovaCut 恢复计划](../workflow/novacut-restoration-plan.md) 直接迁入固定上游 `src/ui/` 完整可视化多轨时间轴工作区（`VistaMontaje`、`Mezclador`、`Subtitulos`、`ConformadoVFR` 自动兼容手机可变帧率视频与 `Proxies` 缓存），100% 汉化原西班牙语界面并在 T-0609 删除旧手输帧号视图 `VideoEditorView`。`TimelineKit` 继续稳定服务回忆短片（M5）。
- **模板照片渲染**：T-0502–T-0504 的 `PhotoMovieRenderer` 用 `TemplateKit` 镜头和 `TimelineKit` 帧网格（含 `MusicBeatAllocator`／`MusicAudioPlan`），输出按正确方向呈现、支持 12 帧交叉溶解转场、CoreText 苹方中文文字叠加、44.1 kHz 立体声 AAC 截取／循环／线性淡入淡出及实时进度回调的 1080p 照片短片。单轨视频 `AVAssetWriter` 与淡入淡出 WAV 经 `AVMutableComposition`/`AVAssetExportSession` 封装后原子发布，镜头运动、溶解边界、文字进出与音轨包络均按实际解码流审读。
- **隔离原型**：T-0010 以 TemplateKit 解析静帧模板，通过 TimelineKit 的 30 fps 帧网格渲染一段引用 MediaIO `MediaID` 的无声 H.264。AppMac 负责将现有照片工程导出为原像素 PNG 并登记，本例只在原型分支验收。

### MediaIO
- **状态**：active（磁盘草稿、素材发布，以及 JPEG、PNG、HEIC、MOV、MP4 的方向、Display P3 与尺寸经 CI 验证。T-0205 的系统选择和拖放以原签名包云端证据及用户确认验收，设备权限归最终交付复验）
- **职责**：素材导入导出和权限 —— macOS 文件选择与拖拽、可选照片图库入口、保存到文件、缩略图生成、EXIF 方向和色彩空间规范化、`DraftStore` 的文件实现。**唯一允许出现 `#if os()` 的 L2 模块**。
- **接口**：`FileDraftStore(directory:)` 用 actor 串行化草稿操作，按项目 UUID 原子替换完整 JSON。App 将其放在应用数据目录并共享同一个实例。
- **接口**：`MediaLibrary(directory:)` 保留源文件副本，用 `MediaID` 恢复引用。导入成功时发布最多 512 像素的 Display P3 PNG 和原件，失败时逐项反馈。
- **接口**：`PhotoMemoryStore(directory:library:)` 将修图成功保存的已编辑 PNG 发布进 `MediaLibrary` 并以同目录暂存原子写入 `timeline.json`，只读失败时保护旧索引并支持幂等重试；`resolve(_:)` 逐项检查工程可读性与预览图完整性，独立隔离丢失工程、权限撤回与损坏缩略图（`PhotoMemoryStoreTests` 2/2 通过）。
- **依赖**：BirthdayCore；Foundation、ImageIO、CoreGraphics、AVFoundation、UniformTypeIdentifiers。
- **验证**：L2 + L4（权限弹窗只能在真机上验证）。
- **任务**：T-0205、T-0206、T-0207、T-0302、T-0408

## L3 界面层

### DesignSystem
- **状态**：active（首屏基础组件、暖色纸相册令牌、护眼外观与全局缩放环境经 CI 验收）
- **职责**：共享的 SwiftUI 组件 —— 主题（颜色、字体、圆角）、日/夜间护眼模式与本地时间计划（`AppDisplayPreferences`：`EyeCareMode` / `EyeCareSchedule`）、全局界面缩放（`85%–150%` 与一键恢复 `100%`，与媒体像素和画布/时间轴缩放严格解耦）、按钮、滑杆、底部工具栏、空状态、进度视图、生日动效（烟花、彩带）。
- **依赖**：SwiftUI；生日页接收 GiftKit 日期指标。
- **验证**：L2/L3 单测与快照截图。
- **任务**：T-0103（规范）、各功能 UI 任务、T-0707（视觉细节）、T-0708（模块动效）、T-0712（护眼设置）、T-0713（全局界面缩放）

### AppMac / AppiOS（平台壳）
- **状态**：AppMac active（arm64 Release 经 CI 构建）；AppiOS 延后，见 [ADR-0003](../decisions/ADR-0003-target-platform.md)。
- **职责**：App 入口、模块导航、各页面组装、Mac 菜单与快捷键。维护已打开的编辑会话，收到适配层明确的照片保存成功事件才更新回忆。新增模块可用同一导航与媒体／工程接口注册入口。
- **依赖**：所有下层模块。
- **素材入口**：过渡期 `MediaImportView` 验证了系统文件选择与 Finder 拖放写入 `MediaLibrary`；在 `T-0707` 中收拢独立调试「导入素材」工具栏页，改为首页四大中文直达入口与修图／短片／剪辑内部直接导入。
- **回忆入口**：T-0302／T-0411 从主导航 `memories-entry` 进入本地回忆时间线（`PhotoMemorySession` + `PhotoMemoryTimelineView`），由 `CompositorProjectPersistence`（及过渡期 `PhotoEditingSession`，于 T-0430 删除）在 `.comp` 有实质编辑且成功保存时串行发布作品；提供空态「去修图」、按日分组倒序卡片、详情上下张/`Esc` 返回、点击「继续编辑」直接在完整 Compositor 工作区重开原 `.comp` 工程以及「做短片」一键交接至 `PhotoMovieSession`（`T-0708` 进一步打通送入剪辑）。
- **派生修图工作区入口**：`ProjectWorkspaceView` 承载完整中文化 Compositor 多标签修图工作区，每个窗口持有独立 `ProjectWorkspace` 并绑定全局中文菜单命令；在批次 B1–B3 收官卡 `T-0430` 正式切换为默认「修图」入口，移除 `--compositor-workspace` 临时参数并物理删除过渡期旧 `PhotoEditorView`／`PhotoEditingSession`（12 套废弃旧 `Photo*UITests` 已于 2026-12-02 提前物理删除）。
- **礼物修图资产入口**：12 套原创 LUT（T-0404）、5 款离线中文字体花字（T-0405）、12 枚原创生日贴纸（T-0406）、离线抠图换背景（T-0701）、4 套生日平面模板（T-0702）、五官软遮罩人像美颜（T-0703）与多图拼图（T-0704）在批次 B3（`T-0422`–`T-0424`）全量无损迁入完整 Compositor 工作区原生图层体系。
- **剪辑入口**：批次 B4（`T-0608 → T-0603–T-0606 → T-0609`）将主导航「剪辑」直接切入 100% 汉化的完整 NovaCut 可视化多轨时间轴工作区，支持手机 VFR 自动兼容、变速转场、共享 LUT、多轨混音闪避、录音配音与可视化字幕，并在 `T-0609` 物理删除 `T-0602` 过渡期手填帧号视图 `VideoEditorView`。
- **短片入口**：T-0505／T-0506 从主窗口工具栏 `photo-movie-entry` 进入回忆短片页，`PhotoMovieSession` 加载 8 套内置模板与随包原创 M4A 配乐（支持模板默认配乐、自定义音频覆盖、静音及自定义片头祝福），复用 `MediaLibrary` 与 `PhotoMovieRenderer`，通过 AppKit `AVPlayerView` 原地预览并支持后台进度导出、取消、坏音频与只读失败恢复；离开页面自动暂停且保留会话状态。
- **生日与许可**：首屏从本机 v1 清单读取祝福及彩蛋，支持在「设置」或「生日」菜单通过零终端文件夹选择原子导入 `content-private` 并即时热重载（`T-0806`）。生日当天的首次全屏按公历 `LocalDay` 存本机偏好，用户可在同日重播。系统减少动态效果开启时直接显示静态内容。「关于拾光簿」读取随包 13 项许可登记及原文。
- **统一素材库、模板复用与设置（T-0711–T-0713）**：`StudioAssetLibrary` / `StudioAssetLibraryView` 聚合内置素材、Fluent 3D（MIT）、Noto 2D（Apache-2.0 / OFL-1.1）、GTG 电影 LUT（CC0-1.0）、本机导入（SHA-256 去重与失效引用隔离）以及遵循 [ADR-0008](../decisions/ADR-0008-optional-online-cc0-catalog.md) 的仅用户主动触发只读在线 CC0 检索（`OnlineCC0AssetCatalog`：Openverse CC0/PDM + Wikimedia Commons CC0）；支持在修图、回忆短片与视频剪辑内直接应用、保存自定义模板与导出默认占位分享包。`AppSettingsView` 集中承载日/夜间护眼模式、全局界面缩放（与 `NovaCutWorkspaceView` 共用同一持久化键）与本机生日素材导入。
- **验证**：L2 构建 + L3 UI 测试截图 + L4 真机验收。
- **任务**：T-0201、T-03xx、T-0705–T-0713、T-08xx
- **隔离原型**：T-0009 的 SwiftUI 礼物界面调用 GiftKit、Compositor 画布和工程控制器。App 持有工作区，生日和回忆页面切换时保留编辑会话。照片工程由 Compositor 的 `.comp` 文件包管理。

## 资源：Assets
- **状态**：active（已纳入生日首页原创插画、8 套内置短片模板 JSON、4 首确定性脚本原创合成 M4A 配乐、12 套确定性原创 17³ `.cube` 3D LUT、12 枚原创 256×256 透明 PNG 生日贴纸、原创高清应用图标以及 `AssetPacks` 第三方宽松许可包：12 枚 Fluent Emoji 3D MIT、8 枚 Noto Emoji 2D Apache-2.0/OFL-1.1、3 套 GTG CC0-1.0 `.cube` LUT，共 13 份许可原文均在 `Notices/licenses.json` 登记并通过单测核对）
- **职责**：内置 LUT、贴纸、字体、音乐、模板 JSON 与 `AssetPacks`；`app/Resources/LICENSES.md` 与 `app/Resources/Notices/licenses.json` 登记每一项素材的来源和许可证（F-26 的数据来源）。
- **规则**：没有登记许可证的素材不许放进来。
- **任务**：T-0103、T-0404、T-0406、T-0506、T-0706、T-0711
