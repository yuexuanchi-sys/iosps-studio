# 许可与素材登记

当前 App 使用系统界面字体和 Swift、Apple SDK，安装包没有第三方捆绑素材。项目源码的公开许可由仓库维护者决定。内置素材的登记字段见 [视觉规范](../../docs/product/visual-style.md)。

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


## 修图离线算法

- RAW 显影使用 macOS Core Image 自带 RAW 解码器。相机滤镜的色阶、白平衡与饱和度查找表由 IOSPS 在本机按公式生成。曲线、混色、分级、细节和光学处理复用固定 MIT Compositor 源码。上游的 `CameraRawTables.bin` 与 `CameraRawShadows.bin` 来自对商业软件输出的拟合，未采用该二进制资源。
- 体积光沿用 MIT Compositor 光束和雾气渲染。相对深度由内置 Vision 前景轮廓、距离场、亮度与位置先验本地估计。找不到主体时仍可使用亮度和位置生成预览。应用不包含或下载 DepthMini 权重。
- 验收图为 `tools/make_compositor_batch_b1_fixtures.py` 生成的原创色块、分层与动图样本，资源仅进入测试包。用户照片、相机配置副本与外部权重均不在项目内。
