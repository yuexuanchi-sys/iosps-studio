# 许可与素材登记

当前 App 使用系统界面字体、Swift 与 Apple SDK，随包收录的所有原创及第三方宽松许可素材包（Fluent Emoji MIT、Noto Emoji Apache-2.0 / OFL-1.1、GTG Color Grading CC0-1.0）均逐项登记了固定版本、上游来源、SHA-256 与完整许可原文。项目源码的公开许可由仓库维护者决定。内置素材的登记字段见 [视觉规范](../../docs/product/visual-style.md)。

「关于拾光簿」可离线查看开源组件与工具的固定版本、上游来源、版权和许可原文。随包资源在 [Notices](Notices/licenses.json)，用于致谢。

| 项目 | 用途 | 来源与许可 | 是否随 App 分发 |
|---|---|---|---|
| XcodeGen | 将 project.yml 生成 Xcode 工程 | [XcodeGen 2.48.0](https://github.com/yonaskolb/XcodeGen/releases/tag/2.48.0) · [MIT](https://github.com/yonaskolb/XcodeGen/blob/2.48.0/LICENSE) | 否 |
| actions/checkout v6.0.2 | CI 自动检出 | [MIT](https://github.com/actions/checkout/blob/de0fac2e4500dabe0009e67214ff5f5447ce83dd/LICENSE) | 否 |
| actions/upload-artifact v6.0.0 | CI 上传 ZIP 与截图 | [MIT](https://github.com/actions/upload-artifact/blob/b7c566a772e6b6bfb58ed0dc250532a479d7789f/LICENSE) | 否 |
| NovaCut `722178133bc8d82592ddc093382511e3e8e591b2` | F-16–F-20 的 macOS 原生工作区、时间轴、媒体缓存、合成与导出 | [固定源码](https://github.com/JesusMonjeGonzalez/NovaCut/tree/722178133bc8d82592ddc093382511e3e8e591b2) · [MIT 原文](Notices/novacut.txt)。使用 Apple 系统框架适配 Swift 6、离线媒体处理和简体中文交互 | 是 |
| Compositor `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2` | M4 照片编辑画布、历史、工程存储与像素渲染底座 | [固定源码](https://github.com/robbietilton/Compositor/tree/4a17b264a93b6da5fa5ff81357e6194ef9ad61a2) · [MIT 原文](Notices/compositor.txt)（Copyright (c) 2026 Wonder Assembly LLC）。保留离线画布与渲染内核，移除 Sparkle 更新器、联网权限、在线模型下载及未核实二进制色表，通过适配层封装工程格式与回调 | 是 |
| [生日贺卡蛋糕插画](../Sources/DesignSystem/Resources/birthday-card-art.png) | F-01 生日首页插图 | 2026-11-25 用 OpenAI 图像生成工具为 IOSPS 生成的项目素材，无外部参考图。原文件随项目使用，SHA-256 `9abbd644ad8dd97bd4acbc05d44af42e73bafd4e59b918ea7aac4e862eefb345` | 是 |
| IOSPS 8 套内置回忆短片模板 JSON（`app/Sources/TemplateKit/Resources/MemoryTemplates/01-*.json` – `08-*.json`） | F-15 内置短片模板 | 2026-11-27 IOSPS 项目原创 JSON 模板，CC0-1.0 / MIT，见 [许可说明](Notices/iosps-original-bgm.txt) | 是 |
| `warm-piano.m4a`（`app/Resources/Music/warm-piano.m4a`） | F-15 短片内置配乐（温暖钢琴） | 2026-11-27 由项目确定性音频脚本 `tools/generate_bgm.py` 原创和声合成，无外部采样；CC0-1.0 / MIT，SHA-256 `04adfbb2741285e95570508fb4dca75418911ad19fcb924a6ca499c5ede1491e` | 是 |
| `music-box.m4a`（`app/Resources/Music/music-box.m4a`） | F-15 短片内置配乐（晶莹八音盒） | 2026-11-27 由项目确定性音频脚本 `tools/generate_bgm.py` 原创和声合成，无外部采样；CC0-1.0 / MIT，SHA-256 `60bf485ab56941198cfb6770e702c497f0c88f31fa17a153210422dfdb349202` | 是 |
| `sunny-acoustic.m4a`（`app/Resources/Music/sunny-acoustic.m4a`） | F-15 短片内置配乐（晴日拨弦） | 2026-11-27 由项目确定性音频脚本 `tools/generate_bgm.py` 原创和声合成，无外部采样；CC0-1.0 / MIT，SHA-256 `2b8f27b038b9cb61764926db6d4c36c93793069d54d818e63d6c679028e1d3db` | 是 |
| `starry-nocturne.m4a`（`app/Resources/Music/starry-nocturne.m4a`） | F-15 短片内置配乐（星夜独白） | 2026-11-27 由项目确定性音频脚本 `tools/generate_bgm.py` 原创和声合成，无外部采样；CC0-1.0 / MIT，SHA-256 `9a49a6fa250b5194ebe32822fc6c8747431642156f0185e62144ed2aef023a73` | 是 |
| IOSPS 12 套原创 3D `.cube` LUT（`app/Resources/LUTs/*.cube`：`warm-paper`、`birthday-candle`、`sunny-afternoon`、`sakura-pastel`、`kodak-gold`、`fuji-fresh`、`sunset-glow`、`vintage-fade`、`nordic-cool`、`forest-mood`、`classic-bw`、`warm-sepia`） | F-09 修图内置 12 套滤镜预设 | 2026-11-29 由项目确定性脚本 `tools/generate_luts.py` 以纯数学 sRGB 映射原创生成，无任何第三方色表；CC0-1.0 / MIT，完整 12 份 SHA-256 清单见 [许可说明](Notices/iosps-original-luts.txt) | 是 |
| IOSPS 12 枚原创透明 PNG 生日贴纸包（`app/Resources/Stickers/*.png`：`birthday-cake`、`candle-glow`、`party-balloons`、`gift-box`、`golden-crown`、`warm-heart`、`star-sparkle`、`party-hat`、`cupcake`、`confetti-burst`、`flower-blossom`、`birthday-badge`） | F-11 修图内置生日贴纸包 | 2026-11-29 由项目确定性脚本 `tools/generate_stickers.py` 以纯数学 SDF 抗锯齿算法原创合成，无任何第三方素材；CC0-1.0 / MIT，完整 12 枚 SHA-256 清单见 [许可说明](Notices/iosps-original-stickers.txt) | 是 |
| IOSPS 两套生日海报和两套生日贺卡布局（`app/Resources/PrintTemplates/birthday-print-templates.json`） | F-22 平面模板 | 2026-11-29 IOSPS 项目原创布局、颜色与文字样例，复用已登记贴纸与系统字体。CC0-1.0 / MIT，见 [许可与哈希](Notices/iosps-original-print-templates.txt) | 是 |
| 拾光簿原创 macOS 应用图标（`app/Resources/Assets.xcassets/AppIcon.appiconset/`） | F-26 / T-0709 正式应用图标 | 2026-12-05 由项目确定性脚本 `tools/generate_app_icon.py` 原创合成（2048×2048 超采样至全套 macOS 图标规格），零外部素材；CC0-1.0 / MIT，主图 `icon_512x512@2x.png` SHA-256 `b8761389c36571b14668417e7ccd0765186c91f5b14767f5d0e74015a0295e2e`，完整清单见 [许可与哈希](Notices/iosps-original-app-icon.txt) | 是 |
| Microsoft Fluent Emoji 3D 贴纸精选（12 枚，`app/Resources/AssetPacks/fluentui-emoji/*.png`） | F-34 / T-0711 统一素材库贴纸扩展 | [固定源码 1ffb34c](https://github.com/microsoft/fluentui-emoji/tree/1ffb34c752ecf5d402f04cfb4b392c77f57c54bc) · [MIT 原文与哈希](Notices/fluentui-emoji.txt)（Copyright (c) Microsoft Corporation）。原样离线随包分发，不含微软商标与品牌徽标，再分发保留版权声明与 MIT 许可原文 | 是 |
| Google Noto Emoji 2D 512px 贴纸精选（8 枚，`app/Resources/AssetPacks/noto-emoji/*.png`） | F-34 / T-0711 统一素材库贴纸扩展 | [固定源码 99701e0](https://github.com/googlefonts/noto-emoji/tree/99701e07d3d1fe1bdbcdb14964547f0fd592966f) · [Apache-2.0 / OFL-1.1 原文与哈希](Notices/noto-emoji.txt)。上游 README 将图像资源（`2D/png/`）归属 Apache-2.0，固定提交根 `LICENSE` 为 SIL OFL 1.1；两份宽松许可原文均已随包保留，原样离线随包分发 | 是 |
| GTG Color Grading 电影 3D LUT（3 套，`app/Resources/AssetPacks/gtg-color-grading/*.cube`） | F-34 / T-0711 统一素材库跨模块 LUT 扩展（修图 / 回忆短片 / 视频剪辑） | [固定源码 62fe12d](https://github.com/darkyboys/gtg-color-grading/tree/62fe12d95099b6ce4b0e495e80a13b3f85e23017) · [CC0-1.0 原文与哈希](Notices/gtg-color-grading.txt)。上游 64³ 公有领域 CC0-1.0 `.cube` 经 `tools/fetch_open_assets.py` 确定性三线性重采样为 17³ 适配 macOS `CIColorCube` 与离线包体积，登记上游与输出双 SHA-256 | 是 |
| LBEILC/RhineLabUI `12cc5e4013acb9408f753ff71de6b8492299b7c8`（含 PR #15 `PacificSauryMan` 优化） | F-37 / T-0718 离线 3D 光学典藏大厅空间物理、共享 MRT 深度 SSAO/Bokeh 与磨砂透射着色器算法（`app/Resources/StageCore/stage-core.js`） | [固定源码 12cc5e4](https://github.com/LBEILC/RhineLabUI/tree/12cc5e4013acb9408f753ff71de6b8492299b7c8) · [MIT 原文](Notices/rhinelab-ui.txt)（Copyright (c) 2026 LBEILC）。彻底剥离全部非 MIT 资产（`.glb`、商标、商业字体、`.ogg`），以 100% 原创程序化六层拾光盒几何取代 | 是 |
| Three.js `r174` (`0.174.0`) | F-37 / T-0718 离线 WebGL2 光学渲染内核（打包于 `app/Resources/StageCore/stage-core.js`） | [r174](https://github.com/mrdoob/three.js/tree/r174) · [MIT 原文](Notices/threejs.txt)（Copyright © 2010-2025 three.js authors）。经 `WKURLSchemeHandler` 纯离线内存直出，零端口零联网 | 是 |

## 已核查但保持隔离的外部素材来源（不随包分发、不接入未授权接口）

| 来源 | 核查日期 | 许可 / 条款缺口与隔离原因 |
|---|---|---|
| Pixabay API | 2026-12-05 | 需开发者 API Key；自定义 Pixabay Content License 禁止独立再分发素材库及 24 小时外热链缓存冲突，且非标准宽松开源许可（MIT/BSD/Apache-2.0/CC0）。 |
| Pexels API | 2026-12-05 | 需申请 API Key；自定义 Pexels License 禁止以独立素材包形式再分发或构建近似素材库，需强制站内署名回链。 |
| Unsplash API | 2026-12-05 | 需注册开发者应用并获取 Access Key；API 条款强制热链 CDN URL 且限制离线本地自托管，与离线桌面礼物模式冲突。 |
| Freesound API | 2026-12-05 | 需 API Key / OAuth；素材混杂 CC-BY / CC-BY-NC（含非商用限制），且 API 条款限制缓存与批量再分发。 |
| OpenMoji | 2026-12-05 | 图像采用 CC BY-SA 4.0（相同方式共享条款），不符合本仓宽松许可（MIT / BSD / Apache-2.0 / OFL / CC0）红线。 |
| Twemoji | 2026-12-05 | 图像采用 CC-BY 4.0（需署名），本仓优先选用更清晰的 MIT（Fluent Emoji）与 Apache-2.0（Noto Emoji）开源贴纸。 |
| Openverse API (`api.openverse.org/v1/`) | 2026-12-06 | 已依据 [ADR-0008](../../docs/decisions/ADR-0008-optional-online-cc0-catalog.md) 接入为**仅由用户主动触发**的免 Key 只读检索源；强制 `license=cc0,pdm` 与单页 ≤ 20，并在客户端二次过滤仅保留 CC0 / PDM，下载后本地 PNG 离线复用；应用不随包预打包其远程素材。 |
| Wikimedia Commons API (`commons.wikimedia.org/w/api.php`) | 2026-12-06 | 已依据 [ADR-0008](../../docs/decisions/ADR-0008-optional-online-cc0-catalog.md) 接入为**仅由用户主动触发**的免 Key 只读检索源；携带合规 `User-Agent`，并在客户端逐条核验 `extmetadata.LicenseShortName` 仅放行 CC0 / Public domain，严格剔除 CC BY-SA / CC BY；下载后本地 PNG 离线复用。 |


## 修图离线算法

- RAW 显影使用 macOS Core Image 自带 RAW 解码器。相机滤镜的色阶、白平衡与饱和度查找表由 IOSPS 在本机按公式生成。曲线、混色、分级、细节和光学处理复用固定 MIT Compositor 源码。上游的 `CameraRawTables.bin` 与 `CameraRawShadows.bin` 来自对商业软件输出的拟合，未采用该二进制资源。
- 体积光沿用 MIT Compositor 光束和雾气渲染。相对深度由内置 Vision 前景轮廓、距离场、亮度与位置先验本地估计。找不到主体时仍可使用亮度和位置生成预览。应用不包含或下载 DepthMini 权重。
- 验收图为 `tools/make_compositor_batch_b1_fixtures.py` 生成的原创色块、分层与动图样本，资源仅进入测试包。用户照片、相机配置副本与外部权重均不在项目内。
