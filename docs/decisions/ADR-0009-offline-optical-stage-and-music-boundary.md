# ADR-0009：离线 3D 光学典藏画布（路线 A）与按需官方 QQ 音乐播放边界

- 状态：Accepted
- 日期：2026-12-06
- 关联：T-0718、T-0719、T-0720、T-0721 / F-37、F-38 / [ADR-0001](ADR-0001-native-swift-stack.md)、[ADR-0008](ADR-0008-optional-online-cc0-catalog.md)

## 背景

在 B8 全端前端视觉重塑之后，用户审阅了原生界面与阶段 1 本地三维光学原型，明确提出两项正式版升级诉求：

1. **顶级 3D 光学质感与统一模型联动**：首页需要达到开源 MIT 项目 `LBEILC/RhineLabUI` 的真实物理磨砂透射、共享 MRT 深度 SSAO（`SharedDepthAO`）、抽出景深散景（`SharedDepthBokeh`）、按列+按行双向流畅拖拽与强波动物理，且大厅波浪、抽出档案介绍页与 360° 六层真联动拆解必须共享**完全一致的高精度程序化「拾光盒」模型**并直接展示作品回忆封面。macOS 原生 `RealityKit` 不开放全屏背景折射采样缓冲，难以在不大幅拖长无 Mac 盲调周期的前提下复现同级光学透射与共享深度 SSAO/Bokeh。
2. **主页音乐可靠性与多来源扩展**：默认仅播放预设生日歌且确保循环稳定出声，允许用户自由切换主页歌曲、本机导入音频、控制启动自动播放开关，并在用户主动选择时能够登录 QQ 音乐并播放 QQ 音乐歌曲。

同时，必须继续严守项目核心底线：修图/视频剪辑 100% 原生 Swift + Core Image / Metal / AVFoundation（[ADR-0001](ADR-0001-native-swift-stack.md)）、默认零自动联网与零隐私上传（[ADR-0008](ADR-0008-optional-online-cc0-catalog.md)）、零额外权限（Release `entitlements == {}`）、严禁使用非 MIT/非宽松许可素材或逆向抓流。

## 决策

### 1. 路线 A：离线 `WKWebView` 仅作 3D 光学舞台 + 100% 原生 SwiftUI 社论 HUD

1. **严格职责边界**：
   - 离线 `WKWebView` + `WKURLSchemeHandler`（自定义协议 `shiguangbu-stage://`）**仅**用于承载生日首页「光学典藏大厅」与同体「360° 六层拾光盒」的 WebGL2 光学渲染画布（打包于 `app/Resources/StageCore/`）。
   - 全部中文排字、档案介绍页、检索栏、导航、快捷键、护眼模式、全局界面缩放、无障碍标识与音频播控均由上层 **100% 原生 SwiftUI** 渲染与托管；修图工坊（Compositor）与视频剪辑台（NovaCut）继续 100% 纯原生，严禁渗入 Web 技术。
2. **纯离线内存直出与显存自动休眠**：
   - `shiguangbu-stage://` 直接从应用包 `Contents/Resources/StageCore/` 与经 `PhotoMemoryStore` 校验的本机作品回忆缩略图路径读取字节流，拒绝任何路径穿越（`..` / 符号链接逃逸），零本地端口、零自动联网、零额外权限。
   - 离开生日首页进入修图/剪辑/回忆/短片，或开启「静态护眼」时，立即调用 `setSuspended(true)` 停止渲染循环并释放阴影/渲染列表 GPU 资源；支持在设置页切换画质档位与一键释放 GPU。
   - 通过 `DesignSystem` 的 `stageBackdrop` 槽位实现纯 SwiftUI 矢量精装静帧回退，确保 `BirthdaySmokeSnapshot`（`ImageRenderer`）与静态护眼模式零退化。
3. **开源许可与原创模型隔离红线**：
   - 复用 `LBEILC/RhineLabUI`（MIT `Copyright (c) 2026 LBEILC`，含 PR #15 `PacificSauryMan` 优化）的 TypeScript/Three.js 光学管线、共享深度 SSAO/Bokeh、磨砂透射着色器与 2D 拖拽波动物理，以及 `mrdoob/three.js`（MIT），并在 `app/Resources/Notices/licenses.json`、`Notices/rhinelab-ui.txt`、`Notices/threejs.txt`、`app/Resources/LICENSES.md` 与 `LicenseNoticeTests` 完整登记。
   - **彻底剥离**原仓库中排除在 MIT 之外的全部《明日方舟》相关元素（`.glb` 双环模型、商标、商业字体、`.ogg` 音效），以 100% 原创程序化六层「拾光盒」实体几何与动态照片封面图集取代；WebGL 舞台全程静音，所有音频由原生 `AVFoundation` 统一接管。

### 2. 主页音乐增强与按需官方 QQ 音乐网页会话

1. **原生离线音乐为主**：
   - 默认仅配置内置生日歌（`music-box.m4a`）并自动平滑循环播放（保留专属语音祝福的单次手动播放与损坏回退契约）。
   - 支持用户切换内置多首 CC0 曲目、导入本机音频（`.m4a`/`.mp3`/`.wav`/`.aac`/`.flac`，原子拷贝至本机 `HomeMusic/` 持久化）与持久化「启动时自动播放」开关。
2. **用户主动触发的官方 QQ 音乐会话（严禁逆向与自动联网）**：
   - 遵循 [ADR-0008](ADR-0008-optional-online-cc0-catalog.md) 的主动触发原则：应用启动与正常离线使用时**绝不**自动连接任何 QQ 音乐域名。
   - 仅当用户主动点击主页音乐控制中的「连上 QQ 音乐」按钮时，弹出独立的官方网页播放器面板加载 `https://y.qq.com`（使用系统标准 `WKWebView` 与 `WKWebsiteDataStore.default()` 持久化官方登录态），不逆向接口、不抓取或绕过 DRM 音频流、不上传任何本机照片或私人祝福。
   - 严格实行音频互斥避让：开启/播放 QQ 音乐面板时自动暂停本机 `AVFoundation` 生日歌；切回本机音乐或离开主页关闭面板时清晰释放状态，避免双音串音。

## 备选方案

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| 纯 SwiftUI + 手写多通道 Metal (`MTKView`) | 无 WebContent 进程 | 无本地 Mac 条件下手写 2-Pass 折射+MRT SSAO+Bokeh 调优周期翻倍且难达 `RhineLabUI` 质感 | 否决（保留纯 SwiftUI 静帧回退） |
| 路线 A：离线 `WKWebView` 仅作 3D 舞台 + 原生 SwiftUI HUD | 直接继承 MIT 光学与物理管线，Windows 本地可实时调试验证，修图/剪辑休眠零干扰 | 需维护 `WKURLSchemeHandler` 离线封装与 `xcode-27` WebGL2 冒烟 | **采用** |
| 逆向 QQ 音乐非官方接口抓流 | 可自绘原生列表 | 违反条款、存在 DRM 与接口失效风险、违背合规红线 | 严禁 |
| 用户按需弹出官方 `https://y.qq.com` `WKWebView` 播放器 | 100% 官方登录与合法播放、零自动联网、零隐私外传 | 需用户主动打开并登录 | **采用** |

## 后果

- `app/Resources/StageCore/` 仅增加约 700 KB 离线构建产物，不引入任何字体、音频或 `.glb` 大文件，Release 包仍保持空权限 `{}` 与零 `content/private/`。
- 云端 CI（`xcode-27`）将先经 `batch_gate` 实测 `WKWebView` 离线渲染与全量单测，再经 `release_gate` 实拍终审。

## 修订记录

- 2026-12-06：按用户拍板路线 A 与正式版音乐/QQ 音乐需求定稿为 Accepted。
