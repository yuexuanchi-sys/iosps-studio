# 会话交接日志（HANDOFF）

> **新记录写在最上面**，只追加不修改。模板见 [docs/workflow/session-protocol.md §5](../docs/workflow/session-protocol.md)。
> 新会话只需要读**最上面一条**；需要追溯历史时再往下看。

---

## 2026-12-06 · 批次 B8 全端「拾光簿 · 光影典藏室」视觉重塑与动效升级收官（`T-0714`–`T-0717` 完成，`T-0710` 复核并保留手测态，仓库已恢复私有）

- **代码与云端门禁**：从 `codex/t-0711-studio-extensions`（`3390b98`）开出隔离工作树 `artifacts/worktrees/t-0714-shiguangbu-ui-redesign`（分支 `codex/t-0714-shiguangbu-ui-redesign`）。全仓纯原生 Swift 6 + SwiftUI 落地（零 WebView/JS/Electron，零新增外部库），精确代码提交 `917672f81c8cbe41c5ffa907850e303351ed8bfa` 通过完整 [`release_gate` 47652837523](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47652837523)（`22m57s`，macOS `27.0.1` / `Xcode 27.1` / `arm64`：**88 SwiftPM + 134 `AppMacTests` + 8 `AppMacUITests` 全绿**），并由同 SHA 补充验证 [`47647032247`](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47647032247)（`GiftExperienceUITests` 2/2 + `StudioExtensionsUITests` 1/2）与 [`47652879675`](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47652879675)（`testSyntheticT0104ImportReloadRestartAndAudioFallback` 1/1）补齐全部 12 组 UI 回归（合计 **234/234** 零失败）。所有产物落盘核验完毕后已立即执行 `gh repo edit yuexuanchi-sys/iosps-studio --visibility private` 并核验 `{"isPrivate":true,"nameWithOwner":"yuexuanchi-sys/iosps-studio","visibility":"PRIVATE"}`。
- **四卡核心交付**：
  1. **`T-0714` 全局设计底座、动效引擎与 Chrome 升级**：新增 `ShiguangbuMotion.swift`（4 套动力学弹簧、三档 `MotionLevel` 持久化与 Reduce Motion 联动、`AtelierSoundFeedback` 纯离线 44.1kHz PCM WAV 轻音合成与避让隔离）、`AtelierVisualKit.swift`（程序化宣纸/夜馆暗房微肌理、`KineticNumberText`、`SpineRibbonHeader`、`TactilePressButtonStyle`、`HoverTilt3DModifier`、`CopperShimmerPlaceholder`）、顶栏 `matchedGeometryEffect` 滑动暖铜胶囊与全局 `⌘K` 拾光目录检索浮层（`GlobalSearchPaletteView.swift`），以及护眼实时迷你预览卡/缩放标尺/动效轻音设置页（`AppSettingsView.swift`）和藏书票装帧可检索折叠关于页（`AboutLicensesView.swift`）。
  2. **`T-0715` 重做首页「拾光簿 · 光影典藏大厅」与 360° 拾光盒**：重做 `BirthdayGreetingView.swift`（可跳过/重播「启封光影」序幕、烫金书脊扉页卡、5 章节循环空间典藏带与停驻记忆，100% 保留 `T-0104`/`T-0304`/`T-0710` 交互与 ID）；新增纯原生 360° 可拆解拾光盒（`AtelierHomeState.swift`、`KeepsakeBox3DView.swift`），支持 360° 拖拽旋转、缩放、平移、一键重置、「澄澈玻璃 / 磨砂宣纸」双材质无损切换及 6 层记忆夹层扇形拆解/重组并可点击任意夹层直达全屏庆生、心愿墙、彩蛋或音频播放；升级全屏生日模式烛光扩散、多签 3D 翻卡彩蛋与双列暖纸心愿便签墙。
  3. **`T-0716` 作品回忆、回忆短片与素材库全量升级**：作品回忆（`PhotoMemoryStore`/`PhotoMemorySession`/`PhotoMemoryTimelineView`）新增「光影横卷」视图、等宽滚轮页码、Dock 式底部缩略带、本地收藏星标原子持久化（`favorites.json`）、实体抽出式暗房展台与立体相框空态；回忆短片（`PhotoMovieView`）升级暗房放映银幕框、机械时间码、色板胶片模板匣架、齿孔照片轨与流体光带进度条；素材库（`StudioAssetLibraryView`）升级磨砂典藏抽屉、双层滑动胶囊、全行零裁切分类栏、卡片微抬与在线 CC0 骨架屏/下载环。
  4. **`T-0717` 修图工坊与视频剪辑台暗房统一及终审**：统一 Compositor（`ToolRail`/`QuickStudioBar`/`ProjectTabs`/`AppSlider`/`LayersPanel`/`LUTFilterControls`/`WrongLayerBanner`/`ContentView`/`FloatingPanel`/`NewCanvasSheet`/`SmartSourcePane`）与 NovaCut（`NovaCutWorkspaceView`/`VistaMontaje`/`PanelDeSubtitulos`/`EditorState.isPlaybackActive`）暗房微透炭灰与高对比亮暖铜精工质感，新增拖动实时数值气泡与暖铜游标，严守中央画布、视频监视器、多轨时间轴拖拽命中与导出像素/分辨率 100% 中性零污染（宿主单测像素断言通过）。
- **交付包与截图证据**：
  - 安装包：`artifacts/shiguangbu-b8/47652837523/iosps-macos-build/IOSPS.app.zip`（`16,144,644` B，SHA-256 `38a3075911d5951d4ba1eb01b107f7e8d9430fa5e33776d567b9171c3a2826f8`，`arm64` / `minos 26.0` / `sdk 27.0` / `adhoc` CDHash `06c28ceb4f578628115e618b3b37f4266b799fb6` / 空权限 `{}` / 105 项归档含 28 份 `AssetPacks` 与 15 份 `Notices`，零 `content/private/`；实启 Mach-O 哈希 `b4c4da86cabf38a2f2f1f2f366ed96adf98a5ef5470d8b342ab4ce8f00d6ff7a` 与包内 `MacOS/IOSPS` 完全一致）。
  - 截图：`artifacts/shiguangbu-b8/47652837523/screenshots/`（共 67 张 PNG：4 张 `BirthdaySmokeSnapshot` + 26 张 B8 新界面原图 + 既有模块回归原图，全部 9 大新界面浅色/夜间护眼及 960×640 / 760×640 均已逐张目视审查）。
- **状态与下一步**：`T-0714`–`T-0717` 已验收关单；保留 `T-0710` 为 `in-progress` 待用户在真机或远程 Mac 上完成 AC3 手测，并在目标 Mac 上用「设置 → 从文件夹导入生日素材…」导入真实 `content/private/`。双工作区 `python tools/check_repo.py` 均为 0 error；`main` 分支未改动也未推送。

---

## 2026-12-06 · 批次 B7 四项扩展与 T-0104 实启验收收官（`T-0711`–`T-0713`、`T-0806` 完成，`T-0710` 复核并保留手测态，仓库已恢复私有）

- **代码与云端门禁**：从 `codex/polish-round-1`（`310b26f`）开出隔离工作树 `artifacts/worktrees/t-0711-studio-extensions`（分支 `codex/t-0711-studio-extensions`）。精确测试候选 `eb0a9f6d76fa9eadfa0d9032cd17b7244449701f` 通过完整 [`release_gate` 47634802348](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47634802348)（`24m12s`，macOS `27.0.1` Build `26A434` / `Xcode 27.1` / `arm64`）：**88 SwiftPM + 129 `AppMacTests` + 11 `AppMacUITests` = 228/228**，零失败零跳过。跑完并落盘制品后立即执行 `gh repo edit yuexuanchi-sys/iosps-studio --visibility private` 并核验 `{"isPrivate":true,"visibility":"PRIVATE"}`。
- **四项核心交付**：
  1. **`T-0711` 统一素材库、合规开源扩展、本机导入与模板复用**：接入 Fluent Emoji 3D（MIT，12 枚）、Noto Emoji 2D（Apache-2.0 / OFL-1.1，8 枚，随包保留两份原文）与 GTG Color Grading 电影 3D LUT（CC0-1.0，3 套 64³→17³ 重采样），全量登记至 `app/Resources/LICENSES.md` 与 `Notices/licenses.json`（13 项）；隔离记录 Pixabay/Pexels/Unsplash/Freesound/OpenMoji/Twemoji 许可缺口；依用户授权落地 [ADR-0008](../docs/decisions/ADR-0008-optional-online-cc0-catalog.md) 仅用户主动触发的 Openverse (`cc0,pdm`) 与 Wikimedia Commons CC0 免 Key 只读检索与本地 PNG 落盘；支持贴纸/LUT/版本化特效预设/模板与默认占位分享包导入导出及三模块跨重启应用。
  2. **`T-0712` 日/夜间护眼模式**：统一设置页提供「跟随系统」「日间」「夜间」与本地时间自动切换及跨重启持久化；仅调整界面 Chrome 令牌并保持 ≥4.5:1 对比度，宿主单测以 `AVAssetReader` 与像素哈希证实修图、回忆短片、视频剪辑导出及原素材字节 100% 不受影响。
  3. **`T-0713` 全局界面缩放与剪辑缩放统一**：统一 `85%–150%` 全局缩放与一键恢复 `100%`，移除 `NovaCutWorkspaceView` 顶层 `.scaleEffect` 并共享同一持久化键；验证与照片画布缩放、时间轴缩放及导出分辨率解耦，并完成 `960×640` / `760×640` 在 100% / 125% 下五主页面与设置页点击命中和自动重排验收。
  4. **`T-0806` / `T-0104` 核实与零终端导入**：三层查清只看到默认首页的根因（云测与旧包不含 `.gitignore` 私人目录；`47607275813` 旧包编于 `6a14fac` 前；拖入 `/Applications` 后同目录扫描无法命中下载目录），新增「设置 → 从文件夹导入生日素材…」与菜单「生日 → 从文件夹导入生日素材…」；云端以全合成资料完成导入、热重载、重启保留、多签彩蛋及定制语音/损坏回退全链验收。
- **交付包与截图证据**：
  - 安装包：`artifacts/studio-extensions-b7/47634802348/iosps-macos-build/IOSPS.app.zip`（`15,347,087` B，SHA-256 `ee0ff29f07488a4389f42b2c9b1ed493f34684c7fe6d33bffe710775eabdeba3`，`arm64` / `minos 26.0` / `adhoc` / 空权限 `{}` / 105 项含 24 份 `AssetPacks` 与 14 份 `Notices`，零 `content/private/`；实启 Mach-O 哈希 `e2af17d66683a955697124844f46248b2ee06af6d388fa4e6752f1feaaa24518`）。
  - 截图：`artifacts/studio-extensions-b7/47634802348/screenshots/`（86 张 PNG，已逐张目视复核 24 张关键界面原图，覆盖 `T-0710` AC1/AC2/AC4/AC5 与 B7 全部新界面）。
- **状态与下一步**：`T-0711`–`T-0713` 与 `T-0806` 已关单；保留 `T-0710` 为 `in-progress` 待用户真机/远程 Mac 手测 AC3，以及在目标 Mac 上用「设置 → 从文件夹导入生日素材…」导入真实本地 `content/private/` 完成 L4 体验。双工作区 `python tools/check_repo.py` 均为 0 error；`main` 分支未修改也未推送。

---

## 2026-12-05 · 统一五页界面并保留页面特色

- **界面**：沿 `codex/polish-round-1` 延续 T-0710。导航统一墨色与暖铜，生日页保留暖纸和庆生插画，作品回忆用低饱和纸灰和日期分组，短片以深灰放映框配纸面模板。修图与剪辑共享炭灰工具层和暖铜选中态，保留中性画布、监视器与时间轴轨道配色。「关于」沿用展册纸面。
- **核验**：Windows 静态核对导航、正文、主按钮与预览文字对比度，最低文字对比度 5.96:1。已核对 Codemagic schema、Bash 语法与两端仓库。现有 GiftExperience 两个原生场景补上五页窄窗验证，下一次 M2 自测将截图保留在临时 Mac 桌面的「拾光簿自测／界面截图」中。macOS 编译及逐张目视待验证。

---

## 2026-12-05 · 首轮 M2 自测反馈与首页润色

- **实测发现**：首次 M2 构建 `6b14fea12a25a1c71c7e7c03`（`8199322`）成功，用户通过 VNC 打开生日主页，反馈「连点爱心」泄露触发方法、首页内置音乐应默认自动播放，随后界面失联。截图显示工作流已经完成清理，原 VM 会话结束。App 崩溃或卡顿的先后与根因待下一轮复现。
- **本轮修改**：`codex/polish-round-1` 从交付分支 `baaebb1` 创建。小爱心移到卡片标题行，隐藏触发提示。首页八音盒默认自动播放，关闭状态保存在本机，离开主页仍停止，专属录音保留手动播放。Codemagic 配置先跑定向测试，构建后提供最多 20 分钟的交互时段。
- **验证与下一步**：Windows 完成仓库检查、工作流 schema 和 Bash 语法校验。用户需在 Codemagic 个人账户手动选择新分支，勾选 SSH/VNC，等日志提示「远程自测已准备好」后验证首页及各入口。若再次异常，先在临时 Mac 的「控制台」检查 App 报告。任务继续保持进行中。

---

## 2026-12-05 · 按用户要求取消云打包 47613886004 并将仓库改回 Private

- **操作与回读**：已取消云端 CI run `47613886004` 并终止本地监听任务；执行 `gh repo edit yuexuanchi-sys/iosps-studio --visibility private`，回读确认 `{"isPrivate":true,"nameWithOwner":"yuexuanchi-sys/iosps-studio","visibility":"PRIVATE"}`。
- **当前可用包与源码状态**：
  - 本地已验收且可直接安装的最终签名包仍为 `47607275813`（候选 `d4a686f`，位于 `artifacts/final-batch-b6/47607275813/iosps-macos-build/IOSPS.app.zip` 与 `artifacts/gift-delivery-ready/IOSPS.app.zip`，SHA-256 `b4425a2bda2d79cee1b1281b41fa86186749a7dd5c8875bae02e65b714350fe7`），配套 `安装私人祝福.command` 导入本机私人祝福；
  - 任务分支 `codex/t-0304-final-delivery` 上的提交 `6a14fac` 已包含「同目录 `content-private/` 自动导入 + 包内 `Contents/Resources/GiftContent/` 读取」代码及对应单测（因云打包已取消，待后续在本地 Mac 或下次打包时编入安装包，已从 `gift-delivery-ready/` 移除未匹配旧包的单文件封装脚本以防误用）。

---

## 2026-12-05 · 应用户自测润色需要，经零隐私审计将仓库临时切回 Public

- **背景与审计**：首版验收并恢复私有仓后，用户计划在 Mac 上自测「拾光簿」并进行后续润色修改，明确授权先将远端仓库切回公开以保留云端 macOS CI 构建能力。切回前已再次复核 `git ls-files content/private artifacts` 为空且全仓追踪文件零个人信息泄露。
- **回读结果**：`gh repo edit yuexuanchi-sys/iosps-studio --visibility public` → `{"isPrivate":false,"nameWithOwner":"yuexuanchi-sys/iosps-studio","visibility":"PUBLIC"}`。后续全部润色构建完成后须再次改回 `private`。

---

## 2026-12-05 · `T-0104` 本地素材确认关闭，首版全部 85 张有效任务卡圆满收官

- **关闭项**：`T-0104`（生日祝福与彩蛋素材收集）经用户确认本机 `content/private/` 目录结构与数量无误（清单 1 份、祝福文本 1 份、4 签彩蛋文本 1 份，音乐暂沿用内置原创八音盒旋律；零私人内容写入任何 Git 追踪文件，`git ls-files content/private` 与 `git status` 均为空）。
- **本地交付合集**：已在 `.gitignore` 忽略目录 `artifacts/gift-delivery-ready/` 整理好最终签名 `IOSPS.app.zip`（SHA-256 `b4425a2bda2d79cee1b1281b41fa86186749a7dd5c8875bae02e65b714350fe7`）、本地素材副本、Mac 一键安装私人祝福脚本 `安装私人祝福.command` 及安装/交付文档，便于用户拷到 Mac 上直接自测与交付。
- **全仓状态**：双工作区 `python tools/check_repo.py` 0 error（85 张有效卡全部 `done`，1 张历史 `dropped`），远端 `yuexuanchi-sys/iosps-studio` 为 `PRIVATE`。后续若用户自测后需要界面/文案/交互微调润色，请从 `codex/t-0304-final-delivery` 最新提交开出新工作树继续。

---

## 2026-12-05 · 批次 B6 最终交付收官（`T-0304`、`T-0803`–`T-0805` 完成，仓库恢复私有）

- **最终验收候选与门禁**　任务分支 `codex/t-0304-final-delivery`，精确候选 `d4a686f62e6e5883c560c75625ec00914e253092` 的最终精简 [`release_gate` 47607275813](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47607275813)（过滤器 `AppMacUITests/GiftExperienceUITests,AppMacUITests/BirthdayAudioUITests`，耗时 `21m07s`）全绿通过：**84 SwiftPM + 120 `AppMacTests` + 9 `AppMacUITests` = 213/213**，零失败零跳过。
- **核心交付**：
  1. **`T-0304` 离线语音祝福与内置八音盒播放器**：新增 `BirthdayAudioStatus` / `BirthdayAudioBar`（`DesignSystem`）与 `BirthdayAudioPlayer`（`AppMac`，`AVAudioFile` 同步解码校验 + `AVPlayer` 播放/暂停/重头播放/停止/自然结束复位），集成到 `BirthdayHomeSession`、`BirthdayGreetingView` 与 `BirthdayCelebrationPanel`/`BirthdayCelebrationView`。支持优先加载 `content/private/` 专属语音、缺失/损坏/符号链接逃逸时优雅回退至内置 CC0 `music-box.m4a` 并给出温和中文提示、完整保留文字祝福，切离生日主页立即自动停止避免与修图/剪辑/短片串音。新增宿主单测 `BirthdayAudioPlayerTests`（3 项）与原生 UI 测试 `BirthdayAudioUITests`。
  2. **`T-0803` 最终签名包离线全功能验收**：独立脚本 `artifacts/final-batch-b6/verify_b6_release.py` 退出码 0（报告 `artifacts/final-batch-b6/47607275813/windows-readback.json`）：
     - 最终 `IOSPS.app.zip`：`13,926,899` B，74 项归档零 `content/private/`，SHA-256 `b4425a2bda2d79cee1b1281b41fa86186749a7dd5c8875bae02e65b714350fe7`；
     - `Info.plist`：`CFBundleDisplayName == "拾光簿"`、`CFBundleName == "拾光簿"`、`CFBundleIconName == "AppIcon"`，包内含 `AppIcon.icns`、`Assets.car`、4 首 CC0 原创配乐与全部许可文本；
     - Mach-O：`arm64` / `minos 26.0` / `adhoc`（2,535 页逐页校验通过，SHA-256 `a00521d28340c2a147a104fc1a59dea8255d4297146b40dfb2ed3bba0670b826`），空权限 `{}`，无旧参数实启哈希一致；
     - 逐张目视验视内置八音盒播放、定制合成语音、损坏音频回退、浅深色主页、760×640 紧凑布局与浅深色全屏生日模式截图，全软件 100% 简体中文无截断无重叠。
  3. **`T-0804` 交付预案与安装说明定稿**：新建 `docs/workflow/gift-delivery-runbook.md`（三步本地装填私人祝福、交付前 5 分钟核对单与生日当天惊喜预案），更新 `content/README.md` 与 `docs/workflow/mac-install-guide.md`（填入最终 SHA-256 `b4425a2b...50fe7` 与实景首页／关于拾光簿截图）。
  4. **`T-0805` 恢复私有仓库**：在全部最终产物与日志下载归档完成后，执行 `gh repo edit yuexuanchi-sys/iosps-studio --visibility private --accept-visibility-change-consequences`，回读确认 `{"isPrivate":true,"nameWithOwner":"yuexuanchi-sys/iosps-studio","visibility":"PRIVATE"}`，并同步更新 `STATUS.md`（D-04）与 `docs/decisions/ADR-0004-build-pipeline.md`。
- **余留边界**：`T-0104` 保持 `blocked`（仅待用户按 `docs/workflow/gift-delivery-runbook.md` 在本机私下放入真实祝福、彩蛋与可选语音，绝不入库）。双工作区 `python tools/check_repo.py` 均为 0 error。

---

## 2026-12-05 · 批次 B5（M7 庆生氛围、全局导航统一与「拾光簿」命名图标四卡）验收收官

- **验收候选与门禁**　任务分支 `codex/t-0705-gift-experience`，精确候选 `4fc26c2ff45a673426606911eb8098e622a20663` 的精简 [`release_gate` 47569597437](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47569597437)（过滤器 `AppMacUITests/GiftExperienceUITests`，耗时 `19m07s`）全绿通过：**84 SwiftPM + 117 `AppMacTests` + 8 `AppMacUITests` = 209/209**，零失败零跳过。
- **核心交付与问题修复**：
  1. `91694da`：合批实现 `T-0705`（随时可开的沉浸式全屏生日模式、纯离线 SwiftUI `Canvas` 彩带/星光/烛光氛围及 Reduce Motion 静态版）、`T-0707`（首页四大中文直达卡、固定 5 项中文顶栏导航、物理删除 `MediaImportView.swift`、`WarmAlbumTheme` 暖色纸相册统一视觉）、`T-0708`（模块柔和切换、切页自动暂停播放、作品回忆多选批量流转至回忆短片/视频剪辑、导出短片一键送剪辑及快捷键隔离）与 `T-0709`（正式名称「拾光簿」、`tools/generate_app_icon.py` 原创高清 macOS `AppIcon` 与 CC0 许可登记、蜡烛吹灭许愿互动、多签悄悄话切换、离线心愿便签跨重启持久化）。
  2. `92856dc`：将 `EditorState.importURLs` 改为 `public`，`GiftExperienceSessionTests` 改为 `@testable import VideoEngine`，消除闭包捕获警告。
  3. `662689d`：将 `AppMac` 的 `GENERATE_INFOPLIST_FILE` 改为 `"NO"` 并在 `AppMac-Info.plist` 显式保留全部基础键与 `CFBundleName = 拾光簿`，避免 Xcode 打包时覆盖为 `IOSPS`；为顶栏 5 枚胶囊导航增加 `.fixedSize(horizontal: true, vertical: false)` 彻底消除「作品回忆」在 macOS 26 工具栏中的截断。
  4. `4fc26c2`：在 `CompositorWorkspaceCommands` 补回非修图页面的 `⌘W`「关闭窗口」兜底命令，并为「关于拾光簿」窗口禁用跨启动自动恢复。
- **独立回读与目视验收（`artifacts/gift-batch-b5/47569597437/`）**：
  - `verify_b5_release.py` 退出码 0，报告存档于 `windows-readback.json`。
  - Release `IOSPS.app.zip`：13,888,360 B，SHA-256 `818e1ce4a2492b5344e379d0a976d8e511d447d461a8aa6b246a3c37deba061f`，74 项归档零 `content/private/`；`Info.plist` 含 `CFBundleDisplayName = 拾光簿`、`CFBundleName = 拾光簿`、`CFBundleIconName = AppIcon`，包内含 `AppIcon.icns` 与 `Assets.car` 及 `iosps-original-app-icon` 许可；Mach-O 为 `arm64` / `minos 26.0` / `adhoc`（2,525 页逐页核验，SHA-256 `0491f60c9806880573a89213da02149551b34ca49cb95bb2e23b318cd5a69e50`），空权限 `{}`，无旧参数实启哈希一致。
  - 已逐张打开目视验视全部 16 张原图（浅/深色 960×640 主页、心愿便签、全屏欢庆与静态欢庆、修图、作品回忆、回忆短片、视频剪辑、关于拾光簿及深色 760×640 主页）：100% 简体中文、顶栏无截断、原创图标清晰、对比度自然。
  - `MediaImportView.swift` 确认已删，新增代码 `TODO`/`FIXME`/`fatalError` 清零，Git 树零 `content/private/` 追踪文件。
- **已关单与接续**　双工作区已同步关闭 `T-0705`、`T-0707`–`T-0709` 并通过 `python tools/check_repo.py` 0 error。下一步从已验收 B5 基线开出 B6 工作树，推进离线生日语音祝福播放器（`T-0304`）、交付预案（`T-0804`）、最终精简发布门禁（`T-0803`）及恢复私有仓库（`T-0805`）。

---

## 2026-12-05 · 批次 B4（M6 视频剪辑整线六卡）验收收官

- **验收候选与门禁**　任务分支 `codex/t-0608-novacut-full-workspace-chinese`，精确候选 `03b6738c8f79d3430e4b9025e9b9b13397c12bd6` 的精简 [`release_gate` 47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545)（过滤器 `AppMacUITests/NovaCutWorkspaceUITests`，耗时 `23m18s`）全绿通过：**80 SwiftPM + 113 `AppMacTests` + 8 `AppMacUITests` = 201/201**，零失败零跳过。
- **本轮根因修复（自 `0807139` 至 `03b6738`）**：
  1. `6a06852`：在 `EditorState.finishDraggingClip` 先按未截断目标起点计算中点再匹配落位片段，根治长片段拖到开头短片段被截断拦截的问题；放行 `.fileURL` 拖放落入工作区；底栏分享改用 `NSSharingServicePicker`（`ExportShareAnchor`）并统一样式；补宿主换序回归测试。
  2. `d6835dd`：新增 `hostWindowForSheet()` 并在 `presentFilePanel` 等待 `attachedSheet == nil` 后弹出 `NSSavePanel`，解决导出设置弹窗关闭竞态；修正访达拖放落点避免压到字幕编辑框。
  3. `8870e0c`：为程序与源监视器补全 `AVPlayerItem.didPlayToEndTimeNotification` 及 `timeControlStatus`/`rate` 双向状态监听、后台 VFR 转换完成后按原状态续播及 `ExportShareAnchor` 强持有，根治播到时间轴尽头按钮卡在「暂停预览」的根因，并补播放状态复位宿主单测。
  4. `03b6738`：恢复暗色 760×640 面板截图顺序与 `verify_release.py` 清单完全对齐，并校准播放结束单测断言。
- **独立回读与目视验收（`artifacts/novacut-batch-b4/47559820545/`）**：
  - `verify_release.py` 退出码 0，报告存档于 `windows-readback.json`。
  - Release `IOSPS.app.zip`：12,918,881 B，SHA-256 `9f4b5ac59a4b08e1d78f11869bdd8ec521abea0c4ed192f09b3aa03797b5021a`，71 项归档零 `content/private/`；Mach-O 为 `arm64` / `minos 26.0` / `adhoc`（2,453 页逐页哈希一致，SHA-256 `3c6fa62b97807278869b7553f07be478f8ed4b28b9f0ba4c5335ceff258f8cde`），空权限 `{}`，无旧参数实启路径与二进制哈希一致；`Info.plist` 含中文麦克风权限文案与 `editorcito` UTType，`Notices/licenses.json` 含 `novacut`。
  - 导出成片 `b4-native-export.mp4`：H.264 `1920×1080`、170 帧严格递增 PTS，AAC `48000 Hz`、272,320 samples（peak `0.9207`），SHA-256 `776fd37f5a76fb7d357c59275e2fa6ff11217313c8c6c8fb84e88c2787f6c7ee`。
  - 已逐张打开目视验视全部 13 张原图（`b4-workspace-{light,dark}-{960x640,760x640}`、`b4-transition-{light,dark}-960x640`、`b4-{speed,mix,subtitles}-light-960x640`、`b4-{speed,mix,subtitles}-dark-760x640`、`b4-exported-light-960x640`）：100% 简体中文、对比度清晰、无截断无重叠、竖屏模糊填充与字幕烧录渲染正常。
  - 旧 `VideoEditorView.swift`、`VideoEditingSession.swift`、`VideoEditorUITests.swift` 已物理删除，区分大小写静态扫描 `TODO`/`FIXME`/`fatalError` 清零。
- **已关单与接续**　双工作区已同步关闭 `T-0608`、`T-0603`、`T-0604`、`T-0605`、`T-0606`、`T-0609` 并通过 `python tools/check_repo.py` 0 error。接下来直接从 `03b6738` 后的已验收 B4 基线新建 B5 工作树，合批完成 `T-0705`、`T-0707`–`T-0709`。

---

## 2026-12-05 · B4 校准原生截图尺寸与可访问时间码

- **当前候选**　`0807139` 已推送。[发布门禁 47549932999](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47549932999) 在后台等待，过滤器为 `AppMacUITests/NovaCutWorkspaceUITests`。上个候选 [47549251809](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47549251809) 编译 Release 后因候选替换主动取消。
- **实证修订**　[47546786655](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47546786655) 的录像显示浅色用例继承了暗色用例的 760×640 窗口。两条测试现在分别校准并断言实际窗宽和窗高。原生无障碍树表明「时间刻度」是组元素，拖动时间改由已经验证暴露时间码的节目监视器静态文本读取。
- **已实测的相邻证据**　`bc46310` 通过 80 项 SwiftPM、112 项宿主和暗色原生 UI，失败附件中的六张暗色原图已验证。浅色原生用例已证实真实批量导入及播放，尚待完整分割、裁尾、换序、配乐、字幕、导出、分享及拖放链路。
- **接续**　继续等精确候选，只在通过签名归档、独立成片回读与全部原图验视后同步关闭 B4 六卡，再进入 B5。双工作区仓库检查实测零错误。

---

## 2026-12-05 · B4 暗色链路通过，修复浅色播放头拖动

- **当前候选**　`babfba9` 已推送。[发布门禁 47549251809](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47549251809) 在后台等待，过滤器为 `AppMacUITests/NovaCutWorkspaceUITests`。
- **上次门禁**　[47546786655](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47546786655) 通过 112 项宿主、SwiftPM 智能素材箱回归、arm64 Release 构建与暗色工作台用例。已逐张查看六张暗色截图，760 宽版本的素材信息和菜单截断已修复。失败全日志、原始附件及暗色验视记录位于 `artifacts/novacut-batch-b4/47546786655/`。
- **浅色根因**　录像证实原生批量导入和节目预览播放通过。测试第二次点播放按钮时上一轮已自然播放结束，触发重播，时间轴持续跟随滚动，分割时播放头已到素材边界。UI 用例现在等播放自然结束并重新适配时间轴，再验证真实拖动和音画分割。生产刻度拖动暂停预览并提交鼠标释放位置，宿主新增播放中拖动与分割选择的断言。
- **接续**　验收最终候选全部浅深色截图以及签名 ZIP 和成片。只有最新 SHA 门禁通过、产物独立回读与双工作区检查均齐备后才关闭 B4 六卡，再进 B5。

---

## 2026-12-05 · B4 按无障碍树定位原生列表，修复窄窗布局

- **当前候选**　`bc46310` 已推送。[发布门禁 47546786655](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47546786655) 使用 `ci_mode=release_gate` 和 `AppMacUITests/NovaCutWorkspaceUITests`，已开始后台等待。
- **上次门禁**　[47544482263](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47544482263) 通过 112 项宿主用例并成功编译 Release。暗色用例完成草稿恢复、工程重开及批量重连，已逐张查看该次五张暗色原图。两条 UI 最终均在查询原生列表项时失败。完整日志及原始失败附件位于 `artifacts/novacut-batch-b4/47544482263/`。
- **修复**　原生菜单树证实「列表」归属 `View Options`、标识为 `cmdViewAsList:`，测试按实际父控件定位。760 宽原图发现素材信息截断、更多菜单贴边，已将素材信息分行并收紧操作栏间距；同时合入智能素材箱和错误提示中文化。既有测试断言保留。
- **接续**　门禁结束后先核对精确 SHA。失败拉取完整证据并修复；成功独立校验 ZIP、成片及全部浅深色截图。B4 六卡仍待最终验收，B5 尚未开工。

---

## 2026-12-05 · B4 补齐旧工程素材箱汉化与筛选

- **门禁**　`6a3b880` 的 [47544482263](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47544482263) 已编译 arm64 Release，正在后台执行宿主与原生 UI。最新已实测通过的宿主候选为 `314ca4d`，112 项。
- **本地修订**　任务工作树有待提交的剪辑补丁。旧工程自动创建的素材箱沿用存盘键并本地化显示，超高清视频按真实帧尺寸筛选，系统文件访问和素材读取失败改为可操作的中文提示。新增素材筛选断言，修正 UI 测试依据「暂停预览」完整无障碍标签停止播放。修改已通过 `git diff --check` 与 Swift 语法扫描，运行结果待候选门禁。
- **接续**　等 47544482263，失败先归档全量日志和失败附件。将当次 UI 根因与现有本地修订合入同一候选再运行精简发布门禁。B4 全部 AC 及签名包、原生截图仍待最终验收，B5 尚未开工。

---

## 2026-12-05 · B4 修复原生文件选择与无障碍标识

- **当前候选**　`6a3b880` 已推送，正在后台等待精简 [发布门禁 47544482263](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47544482263)，过滤器为 `AppMacUITests/NovaCutWorkspaceUITests`。
- **宿主全绿**　`314ca4d` 的 [47543207301](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47543207301) 通过 112 项宿主测试，新增录音授权、无设备、采集、落轨和工程重开断言，以及推移、叠化、长度边界及预览与成片回读。完整日志在 `artifacts/novacut-batch-b4/47543207301/ci.log`。
- **上次门禁**　[47541888451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47541888451) 的 arm64 Release 构建通过，UI 两处失败。已下载全量失败日志及附件。真实录像确认已重开工程并报告两份素材离线。无障碍树表明根视图标识覆盖状态栏与导出按钮标识，已改为保留子控件的分组。原生文件面板在分栏模式下把待点文件移出屏幕，UI 现在使用原生列表选择。
- **接续**　最新候选通过后独立回读签名包和成片，逐张目视浅深色 960×640 及 760×640 截图，双工作区关闭 B4 六卡后进入 B5。首卡保持在制，双工作区 `check_repo.py` 都为 0 error。

---

## 2026-12-05 · B4 恢复旧麦克风授权入口兼容

- **候选**　`314ca4d` 已推送任务分支。[宿主预检 47543207301](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47543207301) 在后台等待。`ebc8f2e` 的 [发布门禁 47541888451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47541888451) 已编译 arm64 Release，原生 UI 仍在运行。
- **失败证据**　已下载 [47542571928](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47542571928) 的完整日志与失败附件至 `artifacts/novacut-batch-b4/47542571928/`。惟一编译错误是既有宿主录音拒绝测试用尾随闭包调用旧签名。恢复单参数入口并复用真实采集器，保留既有拒绝断言及新增注入测试。
- **接续**　对照两条实测结果统一修净剩余问题，再运行最终精简发布门禁。B4 六卡仍未验收关闭。

---

## 2026-12-05 · B4 补齐录音与倍速验收

- **最新候选**　`4f0900c` 已推送。[宿主预检 47542571928](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47542571928) 核对 Swift 6 宿主编译、录音保护与成片转换断言。`ebc8f2e` 的 [发布门禁 47541888451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47541888451) 继续提供原生文件面板修复后的 UI 结果。
- **任务卡复核**　录音路径新增可注入采集端，验证拒绝授权、无设备、录制停止、采样落轨和重开且无需硬件麦克风。倍速及定格使用同一 NovaCut 状态与一个可从顶部打开的中文面板。增强推移、叠化、过短裁减和导出转场逐帧对比。
- **接续**　首卡保持在制。收齐这两条 CI 的证据并修复发现的失败，再以最终 SHA 进行签名门禁与逐张截图验收。双工作区 `check_repo.py` 已实测 0 error。

---

## 2026-12-05 · B4 原生文件面板修复及发布门禁

- **基线**　任务工作树 `artifacts/worktrees/t-0608-novacut-full-workspace-chinese` 的候选 `ebc8f2e` 已推送任务分支。[发布门禁 47541888451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47541888451) 在后台等待。
- **宿主实测**　候选 `9fc4b8b` 的 [宿主预检 47411154990](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47411154990) 通过 111 项宿主测试，零失败零跳过，原容差内通过 LUT 预览与导出比对。实际节目缓冲为 sRGB，实际 MP4 回读为 Rec.709，两者均在显示色域中比较。
- **首次发布门禁**　[47412587429](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47412587429) 的 arm64 Release 构建通过，8 个原生 UI 用例中有两条剪辑用例在文件面板失败。完整日志和 `iosps-macos-test-failures` 位于 `artifacts/novacut-batch-b4/47412587429/`。录像显示进入导入目录后尚未选中任何素材。工程文件选择测试按静态文本查找，面板把文件行暴露为文本字段。
- **根治**　先点选批量导入文件列表，再全选；保存工程以稳定的 NovaCut 工程文件类型登记，重开走原生面板的具体文件路径。暗色原图还发现照片素材卡展示缩略像素与英文单位，现读取原始图片尺寸和字节数，并汉化素材及响度单位。新增原尺寸、大小和重开的宿主断言。两工作区仓库检查此前均为 0 error。
- **接续**　等精确候选发布门禁结束，独立校验签名 ZIP、成片和原始启动信息，逐张目视浅深色 960×640 与 760×640 图，再同步关闭 B4 六卡并进入 B5。

---

## 2026-12-04 · B4 保留 LUT 的 sRGB 传递函数至编码端

- **候选**　任务分支已推送 `9fc4b8b`，在后台等待 [host_only 47411154990](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47411154990)。
- **实测**　`31c4d4b` 的 [47409756055](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47409756055) 运行全部 111 个宿主用例。统一用原生样本缓冲回读 sRGB 后，仍有四条色差失败，排除简单的取帧 API 差异。日志和失败 MP4 已归档至 `artifacts/novacut-batch-b4/47409756055/`。
- **修订**　使用 LUT 同源的 sRGB 传递函数标记合成帧和编码输出。保留原容差，新增原生片段像素缓冲的 transfer 标记日志及失败时的两幅 PNG 对照。
- **接续**　按最新候选宿主结果继续修正，宿主全绿后才启动精简发布门禁与截图验收。

---

## 2026-12-04 · B4 统一预览和导出的显示像素回读

- **候选**　`31c4d4b` 已推送到任务分支并触发 [host_only 47409756055](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47409756055)。
- **实测**　`8352732` 的 [47408274086](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47408274086) 已运行 111 项宿主用例，剩 4 条颜色差断言。灰阶样本在两条读取路径下分别为 70 与 90，变速最后一帧的一通道差 21。完整日志和真实 MP4 位于 `artifacts/novacut-batch-b4/47408274086/`。
- **修订**　使用当前 AVPlayerItem 原生合成与成片各自的带色彩标记帧，按相同 sRGB 显示空间、确切时间戳和画幅逐像素对照。保留原有色差阈值，与旧取帧 API 的转场和 LUT 断言一起运行。
- **接续**　宿主通过后用最新 SHA 跑本批精简 `release_gate`。通过签名 ZIP、成片和全部浅深色原生截图验收后关闭六卡，再迁入 B5。

---

## 2026-12-04 · B4 转场与 LUT 效果通过，验证预览与导出色彩一致性

- **候选**　B4 分支已推送 `8352732`，[host_only 47408274086](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47408274086) 已取得 runner。
- **实测**　`588b66d` 的 [47406521571](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47406521571) 验证不可变原生指令在节目预览应用转场、LUT 和画幅。111 项宿主用例中，9 条剩余失败集中在两个预览与 MP4 的像素差断言。独立解码失败附件确认 MP4 是 BT.709，源媒体缺少显式色彩标记。完整日志与真实 MP4 附件在 `artifacts/novacut-batch-b4/47406521571/`。
- **修订**　节目预览和导出合成统一携带 BT.709 色彩标记，自定义合成按 sRGB 执行 LUT 并在同一目标色彩空间交付像素。保留已有像素容差。候选同时包含原生目录重连接续断言。
- **接续**　精确候选宿主通过后执行精简 B4 发布门禁，回读成片和签名归档并逐张验视原图，再关闭 B4 六卡及迁入 B5。

---

## 2026-12-04 · B4 宿主超时清除，检查节目预览转场与 LUT

- **候选**　任务分支已推送 `588b66d`，[host_only 47406521571](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47406521571) 已调度到 runner。
- **实测**　`f12b462` 的 [47404668375](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47404668375) 运行 111 个宿主测试用例，上一轮四处超时消除。真实混音、静音和均衡器成片、变速／定格逐帧 180 帧时钟与草稿重开均通过。6 条断言集中在一个转场和 LUT 用例，节目预览未得到导出中的效果。全部失败日志与附件在 `artifacts/novacut-batch-b4/47404668375/`。
- **修订**　自定义合成使用不可变的 AVFoundation 指令，显式登记源轨与动态采样，避免节目监视器把自定义效果区间当作直通帧。原生 UI 套件另补两份移动素材通过目录面板批量重连的断言。
- **接续**　完成宿主预检后运行精简 B4 发布门禁。通过并独立目视截图、回读成片和签名 ZIP 后同步关闭 B4，迁入 B5。

---

## 2026-12-04 · B4 离线字幕与工程恢复通过，修订波形解码调度

- **候选**　任务分支已推送 `f12b462`，在后台等待 [host_only 47404668375](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47404668375)。
- **实测**　`72ee238` 的 [47399789147](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47399789147) 通过 SwiftPM、真实 1080p 字幕逐帧烧录、损坏草稿回退与批量重连、原始像素照片重开。AppMac 有四组超时，日志与四份堆栈在 `artifacts/novacut-batch-b4/47399789147/`。
- **根因修订**　AVFoundation 的异步输出提供器仍会在 Swift 协作线程调用同步 `copyNextSampleBuffer`。预览波形解码改走单一独立串行派发队列，从源采样率和声道计算峰值，避免多个后台波形读取同时阻塞工程载入、VFR 和导出任务。新增有声源真实解码峰值断言。
- **接续**　核对新候选宿主结果，修好余项后运行 B4 `release_gate`，独立读回签名 Release、成片和所有浅深色原生截图。B4 六卡收口后迁入 B5。

---

## 2026-12-04 · B4 宿主堆栈落实媒体读回、离线字幕与工程恢复修订

- **基线**　任务分支已推送 `72ee238`，已触发 [host_only 47399789147](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47399789147)。源改动限定在 B4 工作树，下列状态文件同步至根工作区。
- **宿主故障证据**　`6097a39` 的 [47395748841](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47395748841) 完成 SwiftPM 和 Xcode 编译。AppMac 失败日志及全部附件在 `artifacts/novacut-batch-b4/47395748841/`。四个用例超时，另有重连照片恢复与逐帧时钟三组断言失败。堆栈显示重开与 VFR 缓存线程卡在 `AVAssetReaderTrackOutput.copyNextSampleBuffer`，字幕卡在 `CTFontCreateWithName` 触发系统字体下载。混音阶段日志表明停在工程重开完成之前。
- **修订**　按素材游标检查实际 PTS，异步读取波形和 VFR 带音轨原始样本。字幕和回忆短片只解析本机已安装字体。工程重开保留原始文件名和照片类型，恢复离线原图定格源。导出限定到工程帧范围，宿主按 180 张实际解码帧精确核对播放时钟，失败时保留 MP4。
- **接续**　取得 `72ee238` 宿主结果并修净余项后，再运行唯一 B4 精简 `release_gate`，以签名 ZIP、真实 MP4 和逐张原生截图验收关闭六卡，随后迁入 B5。

---

## 2026-12-04 · B4 混音导出停滞复现和限定诊断预检

- **基线**　任务分支 `codex/t-0608-novacut-full-workspace-chinese` 已推送 `6097a39`。[宿主预检 47395748841](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47395748841) 已调度至 Xcode runner。
- **已验证**　`027ea3e` 的 [47194117741](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47194117741) 通过 SwiftPM 和配乐许可用例。混音回读用例开始后输出 FigExport 状态并持续停滞，作业被取消。完整日志位于 `artifacts/novacut-batch-b4/47194117741/ci.log`，没有失败附件或 `--log-failed` 行。
- **修订**　导出告警改由可取消的异步原生窗口表单确认。宿主预检用 XCTest 单测试 120 秒超时收集诊断，在混音用例记录安装素材、重开、正式导出和 AAC 解码各边界。候选包含 MediaToolbox 读取真正音频样本和均衡器成片验证。
- **接续**　完整取得候选日志与失败附件，解决宿主问题后运行一次精简 B4 发布门禁。逐张验视浅深色原图并独立回读签名 Release 和成片，再关闭六卡并迁入 B5。

---

## 2026-12-03 · B4 取得宿主日志并定位混音用例停滞

- **新候选**　`027ea3e` 已推到 `codex/t-0608-novacut-full-workspace-chinese` 并触发 [host_only 47194117741](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47194117741)。
- **最近实测**　`118a225` 的 [47189313922](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47189313922) 通过 79 项 SwiftPM 测试和 Xcode Debug 编译。AppMac 步骤运行 20 分钟仍未退出，取消后获完整 `artifacts/novacut-batch-b4/47189313922/ci.log`。62 项 AppMac 宿主测试先通过；配乐许可文件缺少 SPDX 标识 `CC0-1.0`，随后混音成片用例开始后无结束记录。取消状态没有 `--log-failed` 行或失败附件。
- **修订**　保留原双许可并明确 SPDX 名称。混音测试改由正式 NovaCut 导出队列生成混音、静音两份真实 MP4，后台解码 AAC 并保留原音量、淡化与人声闪避阈值，取消超时导出并记录工作区状态。新候选同时包含 Finder 拖放、原生工程保存和重开、拖拽换序、逐帧读回、VFR 带 AAC 素材及浅深色补证断言。
- **本地后续**　`7196965` 在任务工作树合并声像与效果的音轨处理回调，从 MediaToolbox 读取真实源 PCM，传递有效帧数与结束标识，并让系统释放回调状态。增加真实 MP4 均衡器音轨回读，待新候选的 macOS 实测。
- **接续**　按新预检日志修复余下问题，通过后对最新 SHA 运行精简 `release_gate`。独立校验 ZIP、签名、成片并逐张验视截图，完成后再关闭 B4 六卡并迁入 B5。

---

## 2026-12-03 · B4 SwiftPM 步骤通过，AppMac 宿主测试运行中

- **新候选**　`118a225` 的 [host_only 47189313922](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47189313922) 已通过 SwiftPM 编译和测试。AppMac 宿主测试继续运行。
- **根因**　上一候选 `394a92f` 的 [47187997239](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47187997239) 剩一条 Swift 6 隔离诊断。工作区节目帧捕获改用 AVFoundation 回调，调用方继续持有可变视频合成对象，回调只返回图像与时间戳。完整失败日志位于 `artifacts/novacut-batch-b4/47187997239/failed.log`，编译阶段无失败附件。
- **新增待测断言**　B4 工作树补充了通过原生鼠标拖放换序及撤销重做、重新打开变速／定格工程、逐帧比对导出时钟和切点画面，以及深色转场面板截图。签名归档独立校验脚本以 B3 真实产物试验，成功校验全部 1973 个代码签名页。
- **接续**　等待 AppMac 宿主结果，拿到完整日志后解决全部失败。以最新候选运行 B4 发布门禁并独立回读成片、签名 ZIP 与浅深色原生截图后再勾选验收，B5 在 B4 验收后迁入。

---

## 2026-12-03 · B4 AVFoundation 隔离修订与新候选预检

- **最新候选**　`394a92f` 位于 `codex/t-0608-novacut-full-workspace-chinese`，已触发 [host_only 47187997239](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47187997239)。
- **前一次证据**　`b080d85` 的 [47185220912](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47185220912) 取得 runner 后在 SwiftPM 报 AVFoundation 引用跨 actor 的十项 Swift 6 诊断。完整失败日志已落于 `artifacts/novacut-batch-b4/47185220912/failed.log`，编译阶段无测试结果附件。本次保留调用方生命周期内的 AVFoundation 引用，后台分析和转换从可传递的路径及数值快照独立创建各自的 AVFoundation 对象，示波器只在后台任务内处理像素缓冲。
- **随候选验证**　照片由原始像素生成走原生定格轨道的离线缓存；补齐按原始文件名重连与双槽回退、麦克风拒绝、画幅和 LUT、真实成片与读写错误覆盖。源文件和内置素材路径均为本机。
- **接续**　以最新候选的 SwiftPM 和 AppMac 宿主运行结果为准，修复根因后触发一次精简 B4 `release_gate` 并核验产物和截图。能力索引见[剪辑能力矩阵](../docs/product/novacut-capability-matrix.md)。当前任务状态保持 T-0608 在制、其余五卡就绪。

---

## 2026-12-03 · B4 NovaCut 原生工作区实施与宿主预检

- **基线**　B3 收官提交 `84e27ed` 的应用与工作流源码和已验收候选 `2a45d87` 一致。重新查询 [B3 门禁 47117601267](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267) 为 `success`，复核签名 ZIP 的 SHA-256、arm64／macOS 26.0、归档实启 Mach-O 与 20 张截图文件。GitHub CLI 在本机以 `GODEBUG=http2client=0` 访问。
- **实施**　固定 MIT NovaCut `7221781` 的工作区与多轨时间轴已接入，剪辑入口移至原生工作区并删除旧帧号表单。合并候选包含 VFR 转换和代理、中文工作区、转场画幅与 LUT、混音和旁白、字幕与 SRT、原生导出及宿主和紧凑 UI 用例。B4 工作树仍有验收期修订。
- **CI 记录**　`52e1fab` 的 [47128694766](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47128694766) 发现后台音频分析跨域捕获 AVFoundation 可变对象，`d2b38bd` 修复后 [47183372869](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47183372869) 暴露同模块 `TimelineClip` 类型冲突，`4599441` 删除重复类型后 [47184232436](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47184232436) 暴露 VFR 时间戳读取的 actor 隔离冲突。三次均在 SwiftPM 编译中结束，无测试失败附件。完整日志位于 `artifacts/novacut-batch-b4/`。
- **接续**　`b080d85` 使用调用方隔离读取 VFR 时间戳，新增混合素材与原子导出用例。[宿主预检 47185220912](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47185220912) 正在验证。保持 T-0608 在制、其余五卡就绪，批次门禁及目视验收后再关闭任务与迁入 B5。

---

## 2026-12-03 · B3 五卡验收收官 M4 并迁入 B4（NovaCut 视频剪辑）

- **基线**　B3／M4 已验证代码 `2a45d87`（分支 `codex/t-0421-compositor-chinese-quick-workspace`）。精简 [`release_gate` 47117601267](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267)（`18m02s`）全绿通过 **74 SwiftPM + 98 `AppMacTests` + 8 `AppMacUITests` = 180/180**（零失败零跳过）。
- **本批交付与物理删旧**　完成 Compositor 全量 100% 简体中文化（含自定义衬线 `T` 图标 `TypeToolIcon`、6 组中文混合模式、图层底栏 2 字微标签与纯中文 `像素` 单位）、单排 `QuickStudioBar`（精简/专业模式与对比原图）、免修饰键显式控件（选区新建/加选/减选、仿制点画布取样、斜切扭曲开关、蒙版三态胶囊）、`WrongLayerBanner` 错层容错条、`QuickStartGuideSheet` 与 3 组离线互动示例；`AdjustmentKind.lutFilter` 原生 12 LUT 实时可回改调整层、6 套中文花字预设与 12 枚贴纸库；重写 `PhotoBackground`/`PhotoBeauty`/`PhotoPrintTemplate`/`PhotoCollage`（原生矢量/渐变底、剪贴画框保留完整原图、横向长图 `horizontalLong`、槽位换图与独立标签隔离）；`IOSPSApp.swift` 默认切至 `ProjectWorkspaceView` 并移除 `--compositor-workspace`，物理删除旧 `PhotoEditorView.swift`、`PhotoEditingSession.swift`、`PhotoCanvasView.swift`、`PhotoPaintTool.swift`，全部 13 组 `Photo*Tests` 与 `PhotoMemoryUITests` 迁移至 Compositor 原生接口。
- **门禁期关键修复**　（1）`bb0ce4e`：补全 `GridAppearance.Preset` 10 项枚举分支、对齐 `BuiltInPracticeSamples` `ImportedImage` 构造、消除新建花字图层嵌套 `beginEdit`；（2）`9590ac7`：拆分 `PhotoEditingSessionTests`/`PhotoMemorySessionTests` 的 `XCTAssertTrue(try await ...)` 并发报错；（3）`46eae88`：为 `CompositorAdjustmentsEffectsTests` 补齐 `.lutFilter` 夹具、对齐 `PhotoExportTests` 原子覆写与 `PhotoMemorySessionTests` 重启作用域、收紧 `QuickStudioBar` 960pt 单排全显；（4）`2a45d87`：根据 `47113088429` 提前预检的 13 张浅深色原图，统一 `Text(verbatim:)` 消除千位逗号与残余 `px`、修复深色模式下 `PhotoCollageSheet` 米白底板预览文字对比度、微调 `ToolRail` 间距使 640px 默认窗高下颜色重置/互换按钮零裁边。
- **独立证据**　`artifacts/compositor-batch-b3/47117601267/` 归档 Release `IOSPS.app.zip`（11,285,184 B，SHA-256 `3c53b634d1488766b9f6a6dec87757daef26b351945718317ff9cc46667ea4d4`）、`signature.txt`（adhoc / arm64 / minos 26.0 / 空权限 `{}`）、无 `--compositor-workspace` 实启 `launched-command.txt` 与 Mach-O 哈希 `f073ad3c1c291f306b7f26de931595bc98b260847343fac80012bbefe39fda14`、`windows-readback.json`、`visual-verified.json` 与已逐张目视核验的 20 张浅深色原图。同步更新 `docs/product/compositor-capability-matrix.md` 并将 `T-0421`–`T-0424` 与 `T-0430` 标为 `done`。
- **接续**　M4 修图整线圆满收官。批次 B4（M6 NovaCut 可视化多轨视频剪辑整线：`T-0608` 在制，`T-0603`–`T-0606` + `T-0609` 就绪）已迁入 `tasks/`，隔离工作树为 `artifacts/worktrees/t-0608-novacut-full-workspace-chinese`（分支 `codex/t-0608-novacut-full-workspace-chinese`，基于 B3 已验证提交建立）。请依 `docs/workflow/novacut-restoration-plan.md` 连续完成完整 NovaCut 原生工作区恢复、100% 汉化、VFR 兼容、裁切变速／转场 LUT／多轨混音配音／字幕轨与物理删除旧 `VideoEditorView`，最后运行 1 次精简 `ci_mode=release_gate` 收官 M6。

---

## 2026-12-03 · B2 五卡验收并迁入 B3

- **基线**　B2 已验证代码 `00f2af7e02ee30590e638d7a27f89b0c8a3fe5c0`（分支 `codex/t-0425-photo-paths-refine-alpha`）。[批次门禁 47097654704](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47097654704)（`12m04s`）全绿通过 **73 SwiftPM + 100 `AppMacTests` + 2 `CompositorBatchB2UITests`**（零失败零跳过）。
- **门禁期关键修复**　（1）`717c161`：多图文件夹导入取消 PSD 后切回已导入照片标签、暴露 `pen-path-canvas` 无障碍节点、缩短 960pt 钢笔状态栏提示、`BatchPhotoPanel` 改用 `NSOpenPanel`（`canChooseDirectories = true`）；（2）`00f2af7`：目视 `47094759810` 浅色原图发现 4 个弹窗因嵌套在 `editorChrome` 的 `.environment(\.colorScheme, .dark)` 内出现白底白字，统一将 `PhotoColorPanel`/`RefineSelectionSheet`/`SmartSourcePane` 升至 `ContentView.body` 单一 `.sheet(item:)`、引入 `hostColorScheme` 修复浅色 popover 外观，并改写 `BatchPhotoPanel` 摘要与跳过原因换行彻底消除截断。
- **独立证据**　`artifacts/compositor-batch-b2/47097654704/` 保存 `run.json`、UTF-8 `ci.log`、`windows-readback.json`、`visual-verified.json`、18 张 960×640 浅深色原生截图（已逐张目视核验通过）及 6,162 B 导出 PSD（SHA-256 `b8d9e21a1e3456112f667c55cd109d80935a272056de911f9691fa7c152a03a8`，含全部 7 项调整层块 `levl/curv/hue2/expA/blnc/blwh/nvrt`）。同步更新 `docs/product/compositor-capability-matrix.md` 并将 `T-0425`–`T-0429` 标为 `done`。
- **接续**　批次 B3 使用隔离工作树 `artifacts/worktrees/t-0421-compositor-chinese-quick-workspace` 与分支 `codex/t-0421-compositor-chinese-quick-workspace`。`T-0421` 在制，`T-0422`、`T-0423`、`T-0424`、`T-0430` 就绪。连续完成全量汉化清偿、内部易上手特化、礼物功能无损融合、默认修图切口与物理删旧后，集中运行 1 次精简 `ci_mode=release_gate` 收官 M4。

---

## 2026-12-03 · B1 五卡验收并迁入 B2

- **基线**　B1 已验证代码 `1366cbc6f347b5b51c0fece61caa6ce0657d5024`。[批次门禁 47061618444](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47061618444)通过全量宿主与 6 个原生界面用例。
- **独立证据**　`artifacts/compositor-batch-b1/47061618444/` 内含完整日志、16 张 960×640 原生浅深色截图、JPEG 的 ICC 与尺寸回读、逐图验视记录。T-0416 至 T-0420 同步标为完成。
- **接续**　批次 B2 使用 `artifacts/worktrees/t-0425-photo-paths-refine-alpha` 与 `codex/t-0425-photo-paths-refine-alpha`。T-0425 在制，T-0426 至 T-0429 就绪。按卡片顺序连续实现，集中运行批次门禁。

---

## 2026-12-02 · B1 门禁通过，附件回读发现两项交付缺陷

- **代码基线**　`codex/t-0416-compositor-adjustments-effects` 的 `1366cbc6f347b5b51c0fece61caa6ce0657d5024` 已推送。
- **门禁证据**　[整批门禁 47058902751](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47058902751)与 `8dd13b7eee145c4f8882c3ea7765514f8ec98121` 匹配，88 个 AppMac 宿主与全部 6 个 UI 用例通过，文件夹导入已走通。完整日志、原生截图与导出附件在 `artifacts/compositor-batch-b1/47058902751/`。
- **回读与修正**　聊天 JPEG 为 16×16、72 DPI，Exif 标记为 sRGB，缺 APP2 ICC 段。GIF 的 960×640 浅深色工作区截图中，工具栏缩放值遭右边缘截断。已补标准 ICC 段、宿主 JPEG 尺寸与 DPI 断言、变换栏空闲宽度和「更多」选项；体积光截图等待当前预览可用。
- **接续**　[整批复验 47061618444](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47061618444)运行中。回读最新 JPEG、逐张验视含变换栏和体积光的浅深色原图。满足门禁与独立验视后同步关闭 B1，再迁入 B2。五卡状态维持。

---

## 2026-12-02 · B1 第二次门禁回读与文件夹导入复验

- **代码基线**　`codex/t-0416-compositor-adjustments-effects` 的 `8dd13b7eee145c4f8882c3ea7765514f8ec98121` 已推送。
- **门禁证据**　[复验 47056627382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47056627382)对应 `247de2a`，88 个 AppMac 宿主、三个调色／滤镜用例与通道打包用例通过，两个 B1 端到端用例仍在原生文件面板因多选未建立而失败。全量日志及失败附件在 `artifacts/compositor-batch-b1/47056627382/`。
- **更改**　新增一次选择目录就能按名称排序打开多种照片的原生入口，沿用本地文件夹导入枚举。导入期间继续锁定工作区，显影与 PSD 确认面板可操作。补齐截图可见的变换工具栏、图层混合、新建画布和通道名中文显示。扩充失败附件归档，保留失败时已捕获的实窗图。
- **接续**　等待[整批复验 47058902751](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47058902751)。B1 五卡状态维持，待精确 SHA 门禁、真实截图与输出回读齐备后同步收口。

---

## 2026-12-02 · B1 回读界面失败证据并派发修正复验

- **代码基线**　`codex/t-0416-compositor-adjustments-effects` 的 `247de2a2f4f09f88921b9f713a106d7c38e2b574`。
- **门禁证据**　首次 [B1 批次门禁 46954983991](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46954983991)宿主全过，UI 因文件列表未获焦、容器辅助功能标识覆盖控件、原生保存面板被导出回执替代而失败。完整日志、运行信息、失败附件已保存在 `artifacts/compositor-batch-b1/46954983991/`。
- **修正与接续**　保留各控件原始标识，聚焦目标文件列表后全选，按原生保存按钮定位面板，等待显影和转换就绪。[整批复验 47056627382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47056627382)执行中，仍待逐张验视 960×640 浅深色截图并回读导出。T-0416 保持在制，T-0417 至 T-0420 保持就绪。

---

## 2026-12-02 · B1 宿主复验通过，集中门禁已派发

- **B1 实施进展**　候选 `e060157ff367d864cbaf88325b117d1a407df4b5` 的 [`host_only` 复验 46952808886](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46952808886)通过 88 个 AppMac 宿主用例。包含合成 DNG 原生方向与 16 位显影、相机滤镜与离线体积光重开、PSD／PSB 和画板、多格式导出与 GIF 撤销。[同 SHA 的 B1 批次门禁 46954983991](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46954983991)已派发，截图验视尚未完成。
- **证据**　失败样本和完整日志在 `artifacts/compositor-batch-b1/46949992771/`。修正后的结果与日志位于 `artifacts/compositor-batch-b1/46952808886/`。
- **接续**　监控 `46954983991`。下载该次 `iosps-macos-preflight`，逐张验视真实浅深色截图并核对导出产物，证据齐备后同步完成 B1 五卡并迁入 B2。

---

## 2026-12-02 · B1 回读 DNG 失败并提交修正候选

- **B1 实施进展**　`8b02c82` 的[首次宿主验证 46947416585](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46947416585)通过。`420433d` 的[宿主验证 46949992771](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46949992771)通过 86 个宿主用例，唯一失败为原合成 DNG 在 Core Image 中无法生成输出。完整日志与失败附件位于 `artifacts/compositor-batch-b1/46949992771/`。候选 `e060157ff367d864cbaf88325b117d1a407df4b5` 将 DNG 改为 RGB 预览目录加独立 RAW 子目录，导入上限以 RAW 原生尺寸为准，同时补齐格式矩阵与紧凑 UI 套件。[复验 46952808886](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46952808886)待结果，批次门禁与截图验视尚未完成。
- **接续**　继续监控该宿主复验。通过后按任务卡筛选运行 B1 的 `batch_gate`，依流程核对 Artifact 和 960×640 浅深截图。五卡保持原状态。

---

## 2026-12-02 · B1 继续实现 RAW、离线体积光、PSD 与多格式导出

- **B1 实施进展**　任务分支 `codex/t-0416-compositor-adjustments-effects` 的 `8b02c82` 已通过[本地调色算子的 macOS 宿主验证 46947416585](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46947416585)。`420433d` 接上可回改滤镜原图、PSD／PSB、GIF 与导出结果操作，[宿主验证 46949992771](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46949992771)待回读。合并原生 UI 套件为 `CompositorBatchB1UITests`。批次门禁及浅深色验视尚未完成。
- **接续**　保留 T-0416 在制、T-0417 至 T-0420 就绪。继续在指定 B1 工作树回收宿主结果、修正环境或代码问题，并对最终候选执行批次门禁、下载并逐张检查原生截图，再关闭五卡。

---

## 2026-12-02 · 全仓项目规划与架构文档地毯式核查修正及双工作区测试配置对齐

- **根工作区与批次工作树差异核实**　核查确认：12 个废弃旧修图 UI 测试文件（`Photo*UITests.swift`，共 2,220 行）已在活跃批次工作树 `artifacts/worktrees/t-0416-compositor-adjustments-effects`（提交 `2920e80`）彻底物理删除并通过云端 `run 46938910902` 实测；根工作区 `D:/IOSPS` 因停留在早期历史分支 `codex/t-0801-mac-release`（该旧分支下原本就只有 2 个基础 UI 测试，不含 `Photo*UITests`）且此前未同步 `.github/workflows/ci.yml`，因此在编辑器工作区变更列表中看起来改动文件较少。现已将精简三档 `.github/workflows/ci.yml` 同步覆盖至根工作区 `D:/IOSPS/.github/workflows/ci.yml`，保持双工作区完全一致。
- **全仓规划、章程、产品、架构与验收文档矛盾清零**　通读全仓全部规划、ADR、架构、交互与任务文件，逐一修复早期单轨／手搓简化页阶段遗留的 11 处矛盾与遗漏：
  1. [charter.md](../docs/charter.md)（升版 `v0.4`）：删除「不做：专业图层编辑、多轨时间轴」的历史冲突表述，明确 Compositor 全功能图层编辑 + NovaCut 可视化多轨时间轴 + 100% 汉化易上手 + 庆生礼物范围，并同步 D-07 云端 CI 验收基线。
  2. [ux-principles.md](../docs/product/ux-principles.md)：从「不做」表移除已过时的「多轨时间轴、关键帧、曲线变速、逐帧预览」，新增《视频剪辑怎样保留完整开源时间轴并真正好上手》专节。
  3. [prd.md](../docs/product/prd.md)（升版 `v1.3`）：修正阶段顺序（先底座恢复 B1 与 PS 核心补齐 B2，再内部易上手与礼物融合 B3），删除第 75 行「剪辑继续按现有单轨任务验收」残留句并对齐六大功能批次（B1–B6）。
  4. [ux-flows.md](../docs/product/ux-flows.md)：将 `#7 照片编辑器` 旧单层简化线框图替换为全中文 Compositor 多标签多图层工作区线框，将 `#11 多段视频剪辑` 旧帧号表单替换为全中文 NovaCut 可视化多轨时间轴工作区线框，补齐 `F-25` 主动全屏庆生与首页四大直达入口。
  5. [features.md](../docs/product/features.md)：为 `F-06`–`F-14`、`F-21`–`F-24` 补齐在完整 Compositor 工作区的融合迁移任务号（`T-0411`–`T-0424`）。
  6. [overview.md](../docs/architecture/overview.md)（升版 `v0.3`）与 [modules.md](../docs/architecture/modules.md)：将虚拟目录图更新为真实 `app/ImageEngine/Compositor`、`Adapter`、`Sources/VideoEngine/NovaCut`、`Tests/AppMacTests`、`AppMacUITests` 结构，明确标注旧 `PhotoEditorView`／`PhotoEditingSession`／`VideoEditorView`／`MediaImportView` 为待清理过渡件。
  7. [README.md](../README.md) 与 [docs/README.md](../docs/README.md)：同步 `macOS 26.0+ / arm64` 与双开源底座现状，在文档总索引补入 `compositor-capability-matrix.md`、`compositor-restoration-plan.md`、`novacut-restoration-plan.md`。
  8. [ADR-0002](../docs/decisions/ADR-0002-no-ffmpeg.md)、[ADR-0004](../docs/decisions/ADR-0004-build-pipeline.md)、[ADR-0005](../docs/decisions/ADR-0005-distribution.md)：追加 `2026-12-02` 修订记录，固化 NovaCut 纯 Apple 原生零 FFmpeg 边界、`xcode-27` 双层缓存＋三档极速 `ci_mode` 及 D-07 云端签名包验收。
  9. [session-protocol.md](../docs/workflow/session-protocol.md)、[conventions.md](../docs/workflow/conventions.md)、[verification.md](../docs/workflow/verification.md)：对齐批次连续编码（首卡 `in-progress` + 同批卡 `ready`）、双工作区同步、`xcode-27` 四张首屏变体快照与免代理推送约定。
  10. [mac-install-guide.md](../docs/workflow/mac-install-guide.md)、[mac-target-acceptance.md](../docs/workflow/mac-target-acceptance.md)、[T-0803](../tasks/T-0803-target-mac-acceptance.md)、[T-0805](../tasks/T-0805-restore-private-repository.md)：将安装与最终包系统下限统一改为 `macOS 26.0+`，为 `T-0803` 补齐 `T-0430, T-0609, T-0709, T-0304` 门禁依赖，并将 `T-0805` 状态由过早 `ready` 校准为 `blocked`（严防提前切回私有仓阻断免费 CI）。
  11. [T-0416](../tasks/T-0416-compositor-adjustments-effects.md)、[T-0430](../docs/workflow/compositor-task-drafts/T-0430-compositor-release-cutover.md)、[T-0609](../docs/workflow/novacut-task-drafts/T-0609-video-usability-cutover.md)：对齐 B1 末尾 `test_filter`，明确 `T-0430` 走精简 `release_gate` 并移除 `ci.yml` 的 `--compositor-workspace` 临时参数，明确 `T-0609` 同步删除 `VideoEditorUITests.swift`。
- **验证与下一步**　根工作区与 `t-0416` 工作树双边 `python tools/check_repo.py` 均为 `0 error(s), 0 warning(s)`，文档提交不重跑 `ci.yml` 从而完整保留热编译缓存。下一会话直接在 `artifacts/worktrees/t-0416-compositor-adjustments-effects` 连续编写 `T-0417`–`T-0420`，完成后跑 1 次 `ci_mode=batch_gate` 收口批次 B1。

---

## 2026-12-02 · 重构为「六大功能批次连续开发 + 批次末尾集中测试」并升级四档极速 CI

- **根因查实**　核查 `T-0416` 运行记录发现：候选 `47fc6cd` 本身在 [预检 46927919711](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46927919711) 仅用 **`9m48s`** 即全绿通过本卡宿主测试与原生中文 UI 用例；但随后 `run 46929469434` 因旧单切片规则要求每片跑全量打包，且旧卡文案显式要求跑 `PhotoFilterPresetUITests` 导致代理传入 `include_legacy_photo_ui=true`，把 12 套待删旧修图 UI 一并拉入串行跑了 36 个 GUI 用例，在最后 1 个未改动用例处触碰 55 分钟上限被取消。若沿用「25 张剩余切片每张单独跑 1 小时全量 CI」，累计纯等待将超过 35 小时。
- **制度与工作流重构（测试耗时压缩 80%+ 且质量不降）**　
  1. **任务切片按六大内聚功能批次连做、集中测试**：更新 [task-system.md](../docs/workflow/task-system.md)、[verification.md](../docs/workflow/verification.md)、[Compositor 恢复计划](../docs/workflow/compositor-restoration-plan.md)、[NovaCut 恢复计划](../docs/workflow/novacut-restoration-plan.md)、[BOARD.md](../tasks/BOARD.md)、[executor-prompt.md](../docs/workflow/executor-prompt.md) 及全部待办任务卡。保留原 `T-MMNN` 编号，将剩余任务编为 **批次 B1（`T-0416`–`T-0420` 修图底座收口，已全迁入 `tasks/`）→ 批次 B2（`T-0425`–`T-0429` PS 核心补齐）→ 批次 B3（`T-0421`–`T-0424`+`T-0430` 全量汉化易上手与删旧修图）→ 批次 B4（`T-0608`+`T-0603`–`T-0606`+`T-0609` NovaCut 完整时间轴与删旧表单）→ 批次 B5（`T-0705`+`T-0707`–`T-0709` 庆生导航与礼物互动）→ 批次 B6（`T-0104`+`T-0304`+`T-0803`–`T-0805` 最终交付）**。同一批次共用 1 个工作树一口气写完该批全部代码，像素／参数矩阵一律写入毫秒级 `AppMacTests`，每批次合并编写 1 套紧凑 UI 测试（2–3 个端到端方法），**严禁在子切片中途跑慢速 UI 或 Release 打包**。
  2. **彻底清除旧测试文件与旧开关，`.github/workflows/ci.yml` 收敛为三档精简极速 `ci_mode`**：当场**物理删除 12 个废弃旧修图 `Photo*UITests.swift`（共 2,220 行，候选 `2920e80` 经 [run 46938910902](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46938910902) 实测编译与全量宿主单测 `6m13s` 全绿并写妥 `v3` 缓存）**，移除 `include_legacy_photo_ui`、`workspace_preflight`、`full_regression` 等一切可能诱发全量慢测的开关，并逐卡清除了待办卡中所有「单卡全仓 UI／单卡签名包」旧措辞。现仅保留：`host_only`（仅跑 SwiftPM + 全量 `AppMacTests`，实测 **`5m19s`** [run 46935613796](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46935613796) 全绿）；`batch_gate`（默认，跑 SwiftPM + 全量 `AppMacTests` + 本批唯一紧凑 UI 套件，约 **10–12 分钟**）；`release_gate`（仅在 B3 `T-0430`、B4 `T-0609`、B5 `T-0709`、B6 `T-0803` 四次重大收官节点执行，含签名 Release ZIP 实启 + 全量 `AppMacTests` + 各模块单条冒烟 UI，约 **18–22 分钟**，绝不重跑历史中间切片旧 UI）。
- **接续入口**　当前处于**批次 B1**，工作树 `artifacts/worktrees/t-0416-compositor-adjustments-effects`（分支 `codex/t-0416-compositor-adjustments-effects`）。`T-0416` 代码已在 `47fc6cd` 就绪并通过 `46927919711`，**下一会话直接从 `T-0417` 起在同一工作树连续写完 `T-0417`、`T-0418`、`T-0419`、`T-0420`**，待四卡代码与测试全部写齐后，集中跑 **1 次 `ci_mode=batch_gate`** 统一收口 `T-0416`–`T-0420` 五张卡。

---

## 2026-12-02 · T-0416 中文调色与图层样式候选进入云端验收

- **任务**　[T-0416 调色、滤镜与图层效果](../tasks/T-0416-compositor-adjustments-effects.md) 保持在制。任务分支 `codex/t-0416-compositor-adjustments-effects`，隔离工作树 `artifacts/worktrees/t-0416-compositor-adjustments-effects`。
- **实现**　接回 Compositor 调色、滤镜和图层样式入口。基础调色保存为可回改调整层，调色面板提供中文场景预设、预览和复位。图层样式合并为单步撤销事务。候选增加了色差校正、扫描线方向、泛光阈值及样式、工程和短片的取证。
- **云端证据**　[46915923703](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46915923703) 复现 SwiftUI 菜单标识符问题。接入 AppKit 标识符后，[46918639732](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46918639732) 编译及 78 个宿主用例通过，色阶、曲线、色彩平衡菜单原生回归通过。深色回改用例命中恢复草稿，未能原地保存磁盘工程，完整 CI 日志及失败无障碍树见 `artifacts/compositor-adjustments-effects/46918639732/`。
- **接续**　候选 `50bc126ac6be7a93f609a0125bb04a2c2e1b01f0` 等待首次保存完成并从独立深色会话显式打开磁盘工程。跟进[定向候选 46922965851](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46922965851)（最新核对时在排队），同时回收正在运行的[矩阵预检 46921148236](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46921148236) 日志。精确候选的定向验证通过后触发最终全量。Windows 回读脚本位于 `artifacts/compositor-adjustments-effects/verify_t0416.py`。全部 AC 收口后领取 T-0417。

---

## 2026-12-02 · macOS CI 与 XCUITest 提速落地及云端实测验收

- **根因诊断**　剖析 [全量 run 46816835149](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46816835149)（`57m14s`）与 [预检 run 46826462593](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46826462593)（`12m39s`）逐秒日志，定位四大瓶颈：① SwiftPM、XcodeGen 与 Xcode `DerivedData` 零缓存且 `Debug` 沿用高开销全模块重编；② 33 个 XCUITest 占 `46m01s`（系统 `NSOpenPanel`／`NSSavePanel` 每次跨 XPC 导航长路径与三次扫描无障碍树点 `OKButton` 耗时约 `18–19.5s`，单个用例重复弹 4 次 `⇧⌘S` 另存弹窗，420+ 次 `waitForExistence` 即使控件已存在仍固定先睡 `1.02s`）；③ `ProjectTabs.swift` 在 `.common` RunLoop 空闲态以 10Hz 轮询拖拽剪贴板干扰 XCUITest 空闲检测；④ 每次全量运行重复跑 12 个未触碰且计划在 `T-0430` 删除的旧 `PhotoEditorView` 废弃 XCUITest（占 `15m00s`，而全部 77 项宿主集成测试仅需 `39s`）。
- **落地改动与实测证据**　在 `codex/t-0416-compositor-adjustments-effects`（`24df0e6`）完成 6 项无损提速：`actions/cache@v6.1.0`（Node 24 原生，`restore/save` 分离确保红灯诊断也保存缓存）缓存 `app/.build`、XcodeGen、`DerivedData`（含 `Build/Products/Debug` 与 `xcodegen generate --use-cache`，仅清理 `Release` 产物保证签名纯净）；`app/project.yml` 拆分 `Debug: singlefile`／`Release: wholemodule`；`ProjectTabs.swift` 改为未按键零轮询并为标签暴露 `modified`/`clean` 无障碍值；新增 `UITestFastHelpers.swift`（`fastExists`/`fastGone`、容器内短目录、回车键快速确认面板、`saveInPlace` `⌘S` 原地保存）；`ci.yml` 增加 `test_filter` 输入并在未改动旧修图文件时仅跳过 12 个废弃旧修图 UI 套件（73 SwiftPM + 77+ 宿主测试 + 全部活跃 UI 套件 100% 必跑）。经 [run 46882117969](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46882117969)（73 SwiftPM + 77 宿主 + 7 原生 UI 全绿）、[run 46886075826](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46886075826)（二级缓存填充全绿）、[run 46889110035](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46889110035)（双缓存 100% 命中全绿）实证：热缓存预检由 `12m39s` 降至 **`6m52s`**，`testNativeMosaicAndRetouchCommands` 降至 **`97.25s`**，全量回归预计缩短约 22–25 分钟。
- **接续**　唯一 WIP 仍为 [T-0416](../tasks/T-0416-compositor-adjustments-effects.md)，后续切片开发可直接通过 `gh workflow run ci.yml --ref <branch> -f workspace_preflight=true -f test_filter="AppMacTests,AppMacUITests/<Suite>"` 在 6–10 分钟内快速闭环，收口时跑 `workspace_preflight=false` 全量验收。

---

## 2026-12-02 · 全盘审查对齐：旧跑偏修图重构删除准则、NovaCut 完整剪辑工作区计划与礼物功能全景闭环

- **修图旧跑偏代码取舍与删除（M4）**　审查 `T-0401`–`T-0408`、`T-0701`–`T-0704` 源码后，在 [Compositor 恢复计划](../docs/workflow/compositor-restoration-plan.md) 与 `T-0416`、`T-0422`–`T-0424`、`T-0430` 明确立规：只保留 12 套 LUT、12 枚贴纸、4 套平面模板 JSON、离线字体白名单、五官保护遮罩与拼图纯几何算法及回忆草稿桥；**大胆重写并废除 `Active*Draft` 死锚点包装、`"IOSPS.Background.*"`／`"IOSPS.PrintDecoration.*"` 代码式英文图层名及 `cover()` 破坏性裁图 Hack**（改为保留完整原图＋原生蒙版构图框），并在 `T-0430` **物理删除 `PhotoEditorView.swift`（1,878 行）、`PhotoEditingSession.swift`（1,702 行）、`PhotoCanvasView.swift`、`PhotoPaintTool.swift`**，绝不为迁就旧自造轮子束缚开源底座。
- **视频剪辑跑偏纠正（M6）**　审查发现 `T-0602` 仅摘取 NovaCut 7 个后端文件而前端手搓了无时间轴、手填 30fps 帧数且拒绝手机 VFR 视频的 `VideoEditorView.swift`。已新建 [NovaCut 完整恢复与易上手改造计划](../docs/workflow/novacut-restoration-plan.md) 及 `T-0608`、`T-0603`–`T-0606`、`T-0609` 共 6 张详案卡：直接接回固定上游 NovaCut `src/ui/` 完整可视化多轨时间轴工作区、自动兼容手机 VFR、将原西班牙语界面 100% 汉化为简体中文、共享 12 套 LUT 与 4 首原创配乐，并在 `T-0609` 物理删除旧帧号表单。
- **生日礼物与全局导航补齐（M3／M7／M8）**　补齐 `T-0304`、`T-0705`、`T-0707`–`T-0709`、`T-0804` 共 6 张详案卡（至此全看板所有待办任务均有可点击完整详案），明确在 `T-0705` 补温暖彩带烛光全屏庆生动效，在 `T-0707` 增加首页四大中文功能直达入口并清理多余独立调试页 `MediaImportView`，在 `T-0709` 补吹蜡烛许愿／心愿便签互动与正式中文命名图标。
- **接续**　全部修订已同步根工作区与 `artifacts/worktrees/t-0416-compositor-adjustments-effects`。唯一 WIP 仍为 [T-0416](../tasks/T-0416-compositor-adjustments-effects.md)，按全中文弹窗＋中文调色起手预设＋`accessibilityIdentifier` 继续实施。

---

## 2026-12-01 · 审核重排 T-0412–T-0430：对齐 PS 先行、内部易上手特化与全界面 100% 简体中文

- **审核修正**　按用户审核要求全面重排并修订 [恢复计划](../docs/workflow/compositor-restoration-plan.md)、[看板](../tasks/BOARD.md)、[易用性原则](../docs/product/ux-principles.md)、[PRD](../docs/product/prd.md)、[功能清单](../docs/product/features.md)、[ADR-0007](../docs/decisions/ADR-0007-open-source-editor-reuse.md)、[能力矩阵](../docs/product/compositor-capability-matrix.md)及 `T-0412`–`T-0430` 共 19 张切片卡：
  1. **阶段顺序纠正**：先完成开源底座恢复（`T-0416`–`T-0420`）与 Photoshop 核心离线差距补齐（`T-0425`–`T-0429`），确保几乎完成全部 PS 功能后，再进入 `T-0421`–`T-0424` 开展全量汉化收口、编辑器内部易上手特化改造、轻量引导与礼物功能融合，最后由 `T-0430` 切换默认入口终审。
  2. **全界面 100% 简体中文硬门槛**：自当前在制 [T-0416](../tasks/T-0416-compositor-adjustments-effects.md) 起，每张切片恢复或新增的菜单、弹窗、工具栏与提示必须当场简体中文交付（`.comp` 存储字段保持英文兼容，自动化测试统一用 `accessibilityIdentifier` 定位）；`T-0410`–`T-0415` 遗留的内部英文视图与文字工具 `textformat` 图标错显「格式」统一登记并在 `T-0421` 清偿，`T-0430` 执行零英文残留终审。
  3. **内部易上手特化为主、轻量引导为辅**：明确重心是改造编辑器内部控件降低操作门槛（去暗语图标、24 种混合模式按效果中文分组、选区／仿制取样／自由扭曲／蒙版黑白灰提供免修饰键显式中文按钮、非像素层一键新建涂鸦层／切层、调色／RAW／导出内置中文场景起手预设联动滑杆），辅以底部动态中文下一步提示条与可选空态／帮助示例工程，不做打扰日常使用的繁琐强制教程。
- **接续**　唯一 WIP 仍为 [T-0416](../tasks/T-0416-compositor-adjustments-effects.md)（文档已同步至隔离工作树 `artifacts/worktrees/t-0416-compositor-adjustments-effects`）。接续实施 T-0416 时，须直接将调色／滤镜／图层效果菜单、页脚列表与全部弹窗（色阶、曲线、色相／饱和度、滤镜与效果面板）按简体中文＋`accessibilityIdentifier`＋基础调色中文起手预设实现并跑通 CI 验收。

---

## 2026-12-01 · T-0416 已复现原生调色菜单缺口

- **候选和状态**　`codex/t-0416-compositor-adjustments-effects` 的 `1bf7c3b885c85a77752d9a09ab79870dde410ef1` 已推送，[定向诊断 46826462593](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46826462593)已结束。73 SwiftPM、3 既有宿主和 2 既有原生 UI 通过。新增用例在 `CompositorAdjustmentsEffectsUITests.swift:42` 按预期复现「图像 → 色阶…」不存在。
- **证据**　`artifacts/compositor-adjustments-effects/46826462593/` 保存了 UTF-8 `ci.log`（第 4615 行）和 `run.json`。失败附件清单为空。固定上游菜单参考 `artifacts/compositor-adjustments-effects/upstream-CompositorApp-4a17b264.swift` 已归档，第 312 行起有图像、滤镜和图层命令。旧工程、LUT、短片回读见同目录 `baseline-readback.json`。
- **接续**　[T-0416](../tasks/T-0416-compositor-adjustments-effects.md) 保持 `in-progress`。现有隔离工作树承接，不重新领卡或重复派发诊断 SHA。先复用 `EditorSession.beginLevels()` 处理原生缺口，补全 CF 入口和端到端断言。随后推进共享基础调色、重开和短片回归，再对最终候选跑全量验收。当前未改生产 Swift 源码。任务卡、状态和交接进度已同步根工作区。

---

## 2026-12-01 · T-0416 原生菜单诊断运行中

- **候选**　`1bf7c3b885c85a77752d9a09ab79870dde410ef1`（`codex/t-0416-compositor-adjustments-effects`）的[定向诊断 46826462593](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46826462593)已核对精确 SHA。用真实修图入口操作选区并查找「图像 → 色阶」，等结果后下载原始日志与失败附件，证实缺口再接入上游命令。
- **基准**　`artifacts/compositor-adjustments-effects/verify_baselines.py` 与 `baseline-readback.json` 已回读两套旧工程、T-0403 两张 960×640 原始截图、T-0404 12 个 LUT 字节与旧短片 1080p/30fps 解码。
- **接续**　先跟踪 run 46826462593，核对失败位置。新功能、定向通过和全量验收均待验证。保持 [T-0416](../tasks/T-0416-compositor-adjustments-effects.md) 在制。

---

## 2026-12-01 · 领取 T-0416 调色、滤镜与图层效果

- **基线**　`codex/t-0416-compositor-adjustments-effects` 在 `artifacts/worktrees/t-0416-compositor-adjustments-effects`，基于 `0db96e005e9668b006701a0049d5f22408fdb22a`。T-0415 候选和全量验收见下条。
- **本卡**　[T-0416](../tasks/T-0416-compositor-adjustments-effects.md) 已领取，WIP = 1。AC1–AC3 各有入口、输入、断言与计划用例，CF-24/27/28 后置。已核对调整／滤镜／效果页脚入口，当前隔离分支仍为 T-0415 已验收基线。
- **接续**　先用原生入口测试确认派生菜单缺口，再接入上游控制和末次滤镜。复用 T-0403 sRGB 管线对照快捷与专业调整层预览、保存、撤销和重开，同时回归 T-0404 及短片入口。

---

## 2026-12-01 · T-0415 独立验收完成

- **候选和 CI**　分支 `codex/t-0415-compositor-paint-retouch-type`，候选 `bb0a052f9b7ffc54d4628e0e8c5f83e8a24c5853`。[全量 run 46816835149](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46816835149) 精确匹配，183/183（73 SwiftPM + 77 宿主 + 33 原生 UI），零失败、零跳过。已核对打包、签名和从解包路径实启。
- **独立回读**　`artifacts/compositor-paint-retouch-type/46816835149/` 中的完整 UTF-8 日志、原始附件和 `windows-readback.txt` 已归档。签名代码页、50 项封存资源、ZIP 和实启可执行文件哈希一致性、禁含物检查通过。AC1 马赛克笔迹有效、AC2 选区外及原件不变、AC3 .comp 清单及 320×220 全尺寸 sRGB 重开像素一致（含 15,482 个全透明像素）。五张浅深色 960×640 实窗图已打开检查，控件、目标提示与画布预览完整。文件名和哈希见 [T-0415](../tasks/T-0415-compositor-paint-retouch-type.md)。
- **接续**　T-0415、看板、状态与受影响的产品和架构文档均同步到根工作区。选区以外的既有操作和后续专项证据按能力矩阵记录。下一张为 [T-0416 调色、滤镜与图层效果](../tasks/T-0416-compositor-adjustments-effects.md)，从本任务收口提交新建 `codex/t-0416-compositor-adjustments-effects` 隔离工作树。实体笔压手感待有手写板时核验。

---

## 2026-12-01 · T-0415 布局复验通过，全量验收运行中

- **已核实**　[预检 46814086205](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46814086205) 通过，但截图仍显示仿制数值框收尾与 Fill 标签布局问题。已优化为紧凑采样菜单并固定形状标签宽度，补上与目标徽标间距和单行高度断言。新候选 `bb0a052f9b7ffc54d4628e0e8c5f83e8a24c5853` 的[预检 46815293161](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46815293161) 78/78（73 SwiftPM、3 宿主、2 原生 UI），Windows 回读与五张浅深色 960×640 截图预验通过。
- **正在验证**　同 SHA 的[全量 run 46816835149](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46816835149) 已启动，`workspace_preflight=false`。产物目录 `artifacts/compositor-paint-retouch-type/46816835149/`。T-0415 保持 `in-progress`。
- **接续**　全量完成后下载 `run.json`、`ci.log`、`iosps-macos-build` 并运行 `python artifacts/compositor-paint-retouch-type/verify_t0415.py artifacts/compositor-paint-retouch-type/46816835149 bb0a052f9b7ffc54d4628e0e8c5f83e8a24c5853`，打开本轮五张原生截图。全量 CI、Windows 回读及截图验收均通过后关闭 [T-0415](../tasks/T-0415-compositor-paint-retouch-type.md)，同步根工作区并领取 T-0416。

---

## 2026-12-01 · T-0415 独立回读和布局修正

- **已核实**　[预检 46741083311](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46741083311) 对 `a1695aeef7b61db00d2d405eeb4141fabab483e1` 通过 73 SwiftPM、3 宿主和 2 原生 UI。Windows 复核马赛克条纹对比、内容填充选区外像素和原件 SHA、.comp 渐变／矢量／多行文字清单和重开前后 320×220 RGBA（15,482 个全透明像素），原生 PNG 导出同为 sRGB 全尺寸。五张 960×640 原生截图已打开，确认上一候选存在笔刷和渐变工具栏局部裁切，以及描边参数压窄。
- **当前候选**　`88456e68a1f5333c2c7e31cde55aec83b382a9e5` 修正工具栏并为关键控件加入可见性与尺寸断言，同文档复制／粘贴的渐变元数据随图像复制，新增副本保存和重开断言。[预检 46814086205](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46814086205) 已匹配该 SHA 并开始运行。
- **接续**　验证本轮测试及五张截图，随后对同一候选派发全量 macOS CI。执行 `artifacts/compositor-paint-retouch-type/verify_t0415.py` 回读精确候选证据。全量、独立回读和最终截图通过后才关闭 [T-0415](../tasks/T-0415-compositor-paint-retouch-type.md)。

---

## 2026-12-01 · T-0415 定向预检与原生界面定位复验

- **已核实**　[run 46735698655](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46735698655) 通过 73 个 SwiftPM、3 个新增宿主用例与原生文字／形状／渐变保存重开用例。原生修复用例的失败附件显示内容感知填充实际已打开，XCTest 应按 `Dialog` 定位。
- **当前候选**　隔离分支 `codex/t-0415-compositor-paint-retouch-type` 的 `5f2cd93c920fbd9c765759c885bd19a2d7d2776c` 已推送。[run 46737928033](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46737928033) 在线查询已入队。日志、附件目录和 Windows 独立脚本在 `artifacts/compositor-paint-retouch-type/`。
- **接续**　继续跟踪候选，先复验原生修复、PNG 导出和扩充的宿主场景。若预检通过，核对其附件后派发同一候选的 `workspace_preflight=false` 全量运行。证据齐备前 [T-0415](../tasks/T-0415-compositor-paint-retouch-type.md) 保持在制。

---

## 2026-12-01 · 领取 T-0415 绘画、修复、形状与画布内排字

- **基线**　在线确认 T-0414 的全量 [run 46714901164](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46714901164) 与预检均为成功。隔离工作树 `artifacts/worktrees/t-0415-compositor-paint-retouch-type` 基于仅更新状态文档的收口提交 `7d1177f4e238e2d0617f08f7b3c790f84b6abb17`。
- **接续**　[T-0415](../tasks/T-0415-compositor-paint-retouch-type.md) 已领取。先以原生入口验证现有缺口，再补接马赛克与内容感知填充、字体查验和可回改渐变。AC 映射见任务卡。

---

## 2026-12-01 · T-0414 独立验收完成（按用户指令暂停于 T-0415 开工前）

- **已核实**　[T-0414](../tasks/T-0414-compositor-selections-masks.md) 已完成并独立验收。在 `CompositorWorkspaceCommands` 补齐「选择」菜单、前景/背景填充（保留输入框原生 `⌥Delete`/`⌘Delete` 行为）与清除选区像素、剪贴蒙版与图层蒙版子菜单、图像反相与拆分 RGBA 通道为图层及双语搜索/快捷键注册；新增工具栏固定编辑目标徽标 `EditTargetBadge` 与蒙版黑/50%灰/白直接绘填；修复组蒙版独立偏移渲染、上游 `SubjectRemoval.MaskCache` 仅存 `ObjectIdentifier` 引发的跨画布 ABA 指针复用漏洞、`ChannelPack` 过滤调整层与源层校验，以及 `ExportAsSheet` 在 Channel Pack 模式下 640pt 窗高底部裁切与 `Green`/`Alpha` 标签压塌问题。最终候选 `5d7c3ce6c2de8849c35fb8fb16ce109933a60135` 先过预检 [run 46711684284](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46711684284)，再于 [全量 run 46714901164](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46714901164) 178/178 全绿（73 SwiftPM + 74 AppMac 宿主 + 31 原生 UI，0 失败、0 跳过）。三张 960×640 原生截图（浅色/深色选区蒙版剪贴与 `compositor-channel-pack`）已全部亲自打开目视验过，AC1/AC2 `.comp` 重开合成图字节一致，AC3 64×48 直通 RGBA PNG 全部 3072/3072 像素（含 `alpha = 0` 下 RGB）逐像素匹配；签名 Release ZIP（10,632,846 字节，SHA-256 `6db145b51a92187da71c7d9fd8eb8d375ee8dc75cec476a1ab17c2bda0547842`）、arm64 / macOS 26.0 / ad-hoc 1762+3 页与 50 项资源封印 / 空权限 `{}` 及 `--compositor-workspace` 实启 Mach-O 哈希（`b5b3f060303638755e9aff6b12f60f2110c7565a0e557069bb01827716e9cce1`）完全一致。
- **证据**　`artifacts/compositor-selections/46714901164/` 下保留 UTF-8 `run.json`、`ci.log`、签名 ZIP、三张 960×640 截图、AC1/AC2/AC3 产物 PNG 及独立回读 `windows-readback.txt`（验视脚本 `artifacts/compositor-selections/verify_t0414.py`）；预检与前置诊断留档于 `46711684284/`、`46698336932/`、`46685506880/`、`46683486245/`、`46680974036/`。
- **接续**　按用户指令在 T-0414 收口后停止本会话，交由下一会话接续。下一步直接基于 `codex/t-0414-compositor-selections-masks` 最新收口提交创建隔离工作树 `artifacts/worktrees/t-0415-compositor-paint-retouch-type`（分支 `codex/t-0415-compositor-paint-retouch-type`），将 `docs/workflow/compositor-task-drafts/T-0415-compositor-paint-retouch-type.md` 沿原编号迁入 `tasks/` 并同步 `BOARD.md`、`STATUS.md`、`HANDOFF.md` 后推进 T-0415（绘画、修复、形状与画布内排字）。

---

## 2026-12-01 · T-0414 选区、蒙版与上游通道工具开工

- **当前唯一切片**　[T-0414](../tasks/T-0414-compositor-selections-masks.md) 已按原编号从详案迁入 `tasks/`，基于 T-0413 收口提交 `c39bced325b5d1812527bcbd98dfa22cad78a751` 建立隔离工作树 `artifacts/worktrees/t-0414-compositor-selections-masks`（分支 `codex/t-0414-compositor-selections-masks`）。
- **源码核查与第一步**　上游选区、魔棒、Vision 物体／主体选区、色彩范围、图层／组／剪贴蒙版与 `ChannelPack`／`SplitChannels` 核心引擎已就位。缺口定位清晰：（1）`CompositorWorkspaceCommands` 缺少「选择」菜单、前景／背景填充与清除选区像素、剪贴／图层蒙版菜单、图像反相与通道拆层命令及对应快捷键／搜索别名；（2）工具栏当前编辑目标仅在 `BrushControls` 滚动区尾端显示 `Mask` 易被滚出视野，且蒙版调色板缺少直接 50% 灰阶入口；（3）`ChannelPack.defaultSource` 未过滤调整层、缺失源层未校验，且 `ExportAsSheet` 的 Channel Pack 缺少导出前映射摘要与空通道／无可用源层提示。按计划补齐后编写宿主与原生 UI 回归并推进 macOS CI 验收。

---

## 2026-12-01 · T-0413 独立验收完成

- **已核实**　[T-0413](../tasks/T-0413-compositor-layers-transforms.md) 已完成。补齐 `CompositorWorkspaceCommands` 全部图层/图像/显示菜单命令、双语搜索别名及快捷键重绑注册；修复 `Crop.swift` 竖屏比例居中裁剪与重置/自定义比例校验；补齐 `CropControls` 的 `3:2`/`2:1`/`Reset` 入口与无障碍标识。候选 `d0e03788cd8b63b304cc34171f85cdebd788e865` 先过定向预检 [run 46663942392](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46663942392)，再于 [全量 run 46666318661](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46666318661) 一次性 172/172 通过（73 SwiftPM + 70 AppMac 宿主 + 29 原生 UI，零失败、零跳过）。全部 4 张 960×640 原生截图（浅色/深色图层面板、15° 编组精确变换、4:5 裁剪预览）已亲自打开验视，签名 Release ZIP（10,580,383 字节）、arm64 / macOS 26.0 / ad-hoc 1743 页与 50 项资源封印 / 空权限及 `--compositor-workspace` 实启 Mach-O 哈希一致。
- **证据**　`artifacts/compositor-layers/46666318661/` 下保留 UTF-8 `run.json`、`ci.log`、签名 ZIP、4 张截图、复合 PNG 及独立回读 `windows-readback.txt`（验视脚本 `artifacts/compositor-layers/verify_t0413.py`）；预检归档于 `46663942392/`。
- **接续**　从 T-0413 收口提交建立 `codex/t-0414-compositor-selections-masks` 隔离工作树，按原编号将 T-0414 详案迁入 `tasks/` 并推进选区、蒙版与上游通道工具恢复及回归验收。

---

## 2026-12-01 · T-0413 图层管理、非破坏变换与裁剪开工

- **当前唯一切片**　[T-0413](../tasks/T-0413-compositor-layers-transforms.md) 已按原编号从详案迁入 `tasks/`，基于 T-0412 收口提交 `c8e68957a01be852654a8bb049130b7b81d9af4f` 建立隔离工作树 `artifacts/worktrees/t-0413-compositor-layers-transforms`（分支 `codex/t-0413-compositor-layers-transforms`）。
- **源码核查与第一步**　上游 `LayersPanel`、`NativeLayerList`、`LayerAppearanceControls`、`BlendModePicker`、`TransformInspector`、`CropControls` 与底层引擎均已就位。接下来补齐 `CompositorWorkspaceCommands` 缺失的图层/图像/显示菜单与快捷键、修复 `Crop.swift` 的竖向比例越界并补齐 `CropControls` 的 `3:2`/`2:1` 预设与重置入口，再编写宿主与原生 UI 回归测试并推进 macOS CI 验证。

---

## 2026-12-01 · T-0412 独立验收完成

- **已核实**　[T-0412](../tasks/T-0412-compositor-commands-workspace.md) 已完成。修复 `.pasteboard` 遗漏「全选（`⌘A`）」与辅助窗口焦点剪贴板分流、补齐标尺/导航缩略图无障碍标识，并限定 `CompositorProjectCompatibilityUITests` 的「导出 PNG…」菜单查询。候选 `aa06c27b2fe4ee06e911b9090d457c01f6533e48` 的 [全量 run 46640066978](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46640066978) 156/156 通过（73 SwiftPM + 57 AppMac 宿主 + 26 原生 UI）。两张 960×640 浅深色原生截图已亲自打开验视，签名 Release ZIP（10,554,745 字节）、arm64 / macOS 26.0 / ad-hoc 签名 / 空权限及 `--compositor-workspace` 实启 Mach-O 哈希一致。
- **证据**　`artifacts/compositor-commands/46640066978/` 下保留 `run.json`、`ci.log`、签名 ZIP、两张截图及独立回读 `windows-readback.txt`；前置诊断留档于 `46623221052/`、`46628656526/`、`46630664070/`。
- **接续**　从 T-0412 收口提交建立 `codex/t-0413-compositor-layers-transforms` 隔离工作树，按原编号将 T-0413 详案迁入 `tasks/` 并推进图层管理、非破坏变换与裁剪回归。

---

## 2026-12-01 · T-0412 菜单、快捷键与工作区开工

- **当前唯一切片**　[T-0412](../tasks/T-0412-compositor-commands-workspace.md) 从已验收累计提交 `5eb2a9cdefc0dd5fb1797ffcbdd1b4ef085f182b` 建立 `artifacts/worktrees/t-0412-compositor-commands-workspace`。当前目录内卡片按原编号从详案迁入。
- **第一步**　沿产品正常修图入口核对活动窗口菜单、上游命令搜索和重绑注册、项目标签和焦点，以及 `.comp` 写入后的文件观察语义。每项对应原生 UI 或宿主的真实操作与证据，验收矩阵在卡内。

---

## 2026-12-01 · T-0411 独立验收完成

- **已核实**　[T-0411](../tasks/T-0411-compositor-project-compatibility.md) 已完成。产品 `6226254ef1e4fa9d4a5ef3263a566798f5bbeda2` 的 [全量 run 46607793667](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46607793667) 通过 148 项。两张原生截图、签名 ZIP 与实启 Mach-O 独立验收齐全。测试专用 `3b285167981d75dcadedd869b3edc4e925f46b32` 的 [run 46616728619](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46616728619) 补证坏版本／坏资源的原生错误恢复、取消另存和仅导出，8 个宿主及 1 个原生 UI 通过，产品及构建输入与签名候选保持一致。
- **证据**　`artifacts/compositor-compatibility/46607793667/` 下保留 `run.json`、`ci.log`、签名 ZIP 和两张截图，独立校验在 `windows-readback.txt`。
- **接续**　沿 T-0412 恢复菜单、命令和工作区。产品兼容保护保留为基线。

---

## 2026-11-30 · T-0411 从工作区验收候选开始

- **唯一切片**　[T-0411](../tasks/T-0411-compositor-project-compatibility.md) 工作树 `artifacts/worktrees/t-0411-compositor-project-compatibility`，从 T-0410 文档收口提交 `e8234d102f87727a78080ca94d6e5b61adb55f2a` 开工。
- **先验收后接线**　复用 T-0409 逐字节回读的两组 .comp。当前完整工作区写入由 `ProjectController` 调用 `ProjectStore`，旧 IOSPS 的回忆和双槽由 `PhotoEditingSession` 适配；本片通过同一上游文档把这些路径接通。

---

## 2026-11-30 · T-0410 派生工作区独立验收通过

- **已核实**　[T-0410](../tasks/T-0410-compositor-workspace.md) 的 `a604f309f43b80003b85e8b3b1bada7eec3031df` 在 [run 46457269255](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46457269255) 通过 139 项。已打开 960×640 浅色和 760×640 深色窗口，回读 ZIP 签名与带实验参数实启的 Mach-O。证据位于 `artifacts/compositor-workspace/46457269255/`。窄窗变换栏的横向参数发现性交由 T-0421。
- **接续**　[T-0411](../tasks/T-0411-compositor-project-compatibility.md) 从已验收累计候选开始，把同一文档保存、草稿和回忆串接，用 T-0409 两组工程副本做结构及像素对照。

---

## 2026-11-30 · T-0410 三项定向用例通过，完整验收运行中

- **已核实**　候选 `a604f309f43b80003b85e8b3b1bada7eec3031df` 的 [run 46454637374](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46454637374) 中一个宿主和两个原生 UI 用例通过。日志在 `artifacts/compositor-workspace/46454637374/ci.log`。
- **当前唯一切片**　[T-0410](../tasks/T-0410-compositor-workspace.md) 从同一 SHA 派发 [run 46457269255](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46457269255)，继续检查完整回归、浅色和窄窗深色截图、签名 ZIP 及实启命令。若成功则验视证据并领取 T-0411。

---

## 2026-11-30 · T-0410 无障碍和测试入口修复待复测

- **已核实**　负向 run 46386272484 在缺少新入口处按预期失败。实现 run 46387486718 通过 SwiftPM、Release 构建、44 项宿主和原有 20 项 UI。新测试中，导入尺寸已出现在 AX value，单标签名被上层组覆盖，另有深色启动时缺主窗口。日志及失败附件位于 `artifacts/compositor-workspace/46387486718/`。
- **当前候选**　`a604f309f43b80003b85e8b3b1bada7eec3031df`，[run 46454637374](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46454637374) 只复测三个新增宿主、UI 用例。通过后跑默认完整 CI，仍需独立验视两张实际原生截图及签名 Release 实启。下一张卡 [T-0411](../tasks/T-0411-compositor-project-compatibility.md) 等待本片验收。

---

## 2026-11-30 · T-0410 派生工作区候选进入完整回归

- **当前唯一切片**　[T-0410](../tasks/T-0410-compositor-workspace.md) 的隔离分支和工作树 `codex/t-0410-compositor-workspace`／`artifacts/worktrees/t-0410-compositor-workspace`。候选 `714e88833509bd506f0ab389643fec57802224f3` 已推送。实验启动参数 `--compositor-workspace` 从正常修图入口接入派生画布和图层、项目标签及活跃命令。
- **当前验证**　[完整 run 46387486718](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46387486718) 正在执行。先确认全量 SwiftPM、宿主、原生 UI，再下载浅色和窄窗深色截图、签名 ZIP 和实启命令。先前 [负向 run 46386272484](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46386272484) 使用测试提交 `442169e27088d253405b21b7c1dce03f75f6c702`，待回读入口失败日志。
- **后续**　T-0410 验收后接 [T-0411](../tasks/T-0411-compositor-project-compatibility.md)，使用 `artifacts/compositor-baseline/46384347540/` 两组旧工程副本检查结构、像素和保存恢复。

---

## 2026-11-30 · T-0410 正常入口回归已进入 macOS CI

- **当前唯一切片**　[T-0410](../tasks/T-0410-compositor-workspace.md) 从 T-0409 累计提交 `191f938f40d133b3b5fd0b1f87988a9b71d34079` 开工。工作树 `artifacts/worktrees/t-0410-compositor-workspace`。
- **当前验证**　入口负向候选 `442169e27088d253405b21b7c1dce03f75f6c702` 的 [run 46386272484](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46386272484) 已匹配 SHA，SwiftPM 步骤成功，正在构建 Release。预期从真实修图入口找不到新工作区控件，需从日志定位后接实现。浅深色及两文档历史测试由该卡接续。
- **基准**　T-0409 母样本与 Windows 回读保存在 `artifacts/compositor-baseline/46384347540/`，T-0411 继续使用样本副本。

---

## 2026-11-30 · T-0409 迁移基线已验证

- **交付**　[能力矩阵](../docs/product/compositor-capability-matrix.md) 固定 118 条入口与操作，记录快捷键、发行与离线依赖、PSD 和 Photoshop 核心差距。静态存在的入口仍由各责任卡验收。
- **证据**　[run 46384347540](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46384347540) 按原型和产品 SHA 生成两个 v22 工程包，保存重开和完整 PNG 像素对照通过。Windows 已独立回读图层结构、全部文件哈希并打开两张复合 PNG。证据在 `artifacts/compositor-baseline/46384347540/`。
- **接续**　从 T-0409 累积分支建立 [T-0410](../tasks/T-0410-compositor-workspace.md) 的隔离工作树。按矩阵 W-01、W-03、W-04 对照原型工作区入口与活跃会话，再接 macOS 宿主和 UI 验证。T-0411 用上述两组母样本的副本做兼容性验证。

---

## 2026-11-30 · T-0704 独立验收通过，T-0409 开工

- **T-0704**　候选 `61f36281e449691984189e52cfb186a225e8a771` 的 [run 46301911382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46301911382) 通过 136 项测试。已打开浅深色原生截图并回读签名 ZIP、空权限和实启文件哈希。日志、产物和回读在 `artifacts/photo-collage/46301911382/`，逐项证据见[任务卡](../tasks/T-0704-photo-collage.md)。
- **当前唯一切片**　[T-0409](../tasks/T-0409-compositor-upstream-inventory.md) 从同一已验收候选启动，隔离工作树为 `artifacts/worktrees/t-0409-compositor-upstream-inventory`。先盘点上游正常入口与状态，在同一切片生成两组迁移样本。

---

## 2026-11-29 · 修图恢复全部切片详案与新对话接续

- **新路线**　继续按完整 Compositor 派生编辑器实施。中文快捷区、专业命令和礼物功能共享一个工作区。固定上游功能逐项验收，旧工程、现有素材、业务动作和测试按[恢复计划](../docs/workflow/compositor-restoration-plan.md)迁移。
- **本轮交付**　T-0409–T-0430 共 22 张卡全部可从[看板](../tasks/BOARD.md)打开。前三张正式卡处于 `ready`，其余 19 张已写完整实施详案，随依赖满足迁入 `tasks/`。生效版本在 `D:/IOSPS` 根工作区，新对话先读根 `STATUS.md` 和本条交接。
- **接续**　唯一 WIP 为 [T-0704](../tasks/T-0704-photo-collage.md)。[run 46301911382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46301911382) 查询时 SwiftPM 与 Release 构建已通过，正在 AppMac 测试。验收或移交后立即进入 T-0409，以 T-0430 验收作为接续 T-0705 和剪辑增强的阶段门槛。

---

## 2026-11-29 · 完整 Compositor 编辑器恢复计划

- 用户明确 D-12 的修图目标为完整采用 Compositor 编辑器并保留原编辑功能，在同一工作区内改进中文操作、UI 和礼物特化。已同步[恢复计划](../docs/workflow/compositor-restoration-plan.md)、任务看板、PRD v1.2、功能清单、易用性原则、ADR 和模块卡。
- T-0704 保留唯一 WIP。候选 `61f36281e449691984189e52cfb186a225e8a771`，[run 46301911382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46301911382) 待独立验收，当前可回到已验收的 T-0702 `782b380243bed2c2a5233e71746a891b5ae167f7`。按恢复计划将拼图表层问题交接到 T-0424 时，保留旧提交和测试。
- 后续按 T-0409–T-0430 顺序执行。前三张任务卡已细化，先锁定上游能力矩阵，再接工作区与旧工程兼容。此前修图产物作为回归和资产来源，旧页面的清理由 T-0430 完成。此轮交付计划和仓库文档。

---

## 2026-11-29 · T-0702 海报贺卡验收完成，开始 T-0704 拼图

- **T-0702 done**：`codex/t-0702-birthday-print-templates` 候选 `782b380243bed2c2a5233e71746a891b5ae167f7`，[run 46297860729](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46297860729) 通过 131/131 项、零跳过。打开浅色中文祝福与深色恢复的原生截图，独立核对签名包、实际启动哈希和四套随包模板／许可。证据在 `artifacts/photo-print/46297860729/`。
- **当前唯一任务**：[T-0704](../tasks/T-0704-photo-collage.md)，`codex/t-0704-photo-collage` 位于 `artifacts/worktrees/t-0704-photo-collage`，基于已验收的 T-0702。当前画面与本地照片组成九宫格、自由布局或长图，保存后保留独立照片图层。
- **接续**：T-0704 → T-0705 → T-0603–T-0606 → T-0707–T-0709。私人素材与最终交付留到功能全部完成之后。

---

## 2026-11-29 · T-0703 美颜完成验收，开始 T-0702 海报和贺卡

- **T-0703 done**：首轮 `46290651353` 通过测试，人工截图验视发现美颜重复了旧调色按钮。独立接入美颜面板并加入 UI 回归断言后，[run 46293800550](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46293800550) 对候选 `972fb9929f644d1d98bee18548d35d6573fa2b02` 通过 127/127 项、零跳过。两张修正原生截图和签名包均已独立验视，证据在 `artifacts/photo-beauty/46293800550/`。
- **当前唯一任务**：[T-0702](../tasks/T-0702-birthday-print-templates.md)，`codex/t-0702-birthday-print-templates`，工作树 `artifacts/worktrees/t-0702-birthday-print-templates`。验收包含两套竖版海报、两套横版贺卡、可编辑中文文字和既有生日贴纸、保存重开、全尺寸导出及随包许可核验。
- **接续**：T-0702 后依次做 T-0704 拼图、T-0705 全屏生日模式，再推进剪辑增强和 P2。

---

## 2026-11-29 · T-0701 抠图换背景通过，T-0703 人像美颜进入云端回归

- **T-0701 done**：`codex/t-0701-photo-background` 候选 `21096607fcdac0339a03b66514c8894cea53e325`，[run 46286970069](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46286970069) 全绿。68 SwiftPM、39 宿主、17 UI 共 124 项，零失败零跳过。Vision 主体遮罩、背景替换预览、保存恢复及签名实启哈希均已核对。已打开两张原生截图，证据在 `artifacts/photo-background/46286970069/`。
- **当前唯一任务**：[T-0703](../tasks/T-0703-photo-beauty.md)，`codex/t-0703-photo-beauty`，工作树 `artifacts/worktrees/t-0703-photo-beauty`。候选 `0ad38385f4d05cb187a3b7b1e0f6e692c00b23ad` 通过 Vision 特征点定位脸部并复用 Compositor 滤镜管线。已推送并触发 [run 46290651353](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46290651353)。
- **接续**：等 T-0703 全绿后下载签名 ZIP、日志及 `beauty-panel-light`、`beauty-restored-dark`，运行独立验视并打开两张原生截图。全部通过后连续推进 T-0702、T-0704、T-0705，再推进剪辑增强和 P2。

---

## 2026-11-29 · M4 核心验收结束，开始 T-0701 一键抠图换背景

- **T-0406**：重新确认 [run 46255141124](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46255141124) 对应 `62d955e6b60e0f3fb2869b6f393c2e3045219ed8` 且成功。重新下载并核对 12 枚贴纸、签名包及 UTF-8 日志，打开浅色面板和深色成品截图，保持 `done`。证据在 `artifacts/photo-stickers/46255141124/`。
- **T-0407**：首轮 [46258143421](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46258143421) 的首笔拖拽失败。XCTest 的按压拖拽在 macOS 面向 Touch Bar，改用鼠标点击拖拽，并补齐底图橡皮擦与局部透明度证据。[run 46283587219](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46283587219) 验证候选 `396b7fb7de3adc192c269fde86d9f4bf117c6dae`，68 SwiftPM、38 宿主、16 UI 全通过，零跳过。`verify_t0407.py` 通过，已打开 `paint-panel-light` 与 `paint-applied-dark` 查看涂鸦与马赛克。产物及日志在 `artifacts/photo-paint/46283587219/`。任务已标 `done`。
- **当前唯一任务**：[T-0701](../tasks/T-0701-photo-background.md)，`codex/t-0701-photo-background` 位于 `artifacts/worktrees/t-0701-photo-background`。复用 Compositor 的 Vision 主体识别与图层遮罩，支持透明、纯色和本地照片背景。后续依次为 T-0703、T-0702、T-0704、T-0705，再推进剪辑增强与 P2。

---

## 2026-11-29 · M3 回忆时间线与 M4 修图核心 7 切片全部全绿收口（T-0401／T-0302／T-0402／T-0403／T-0408／T-0404／T-0405 done），T-0406 贴纸包云端 CI 运行中

- **7 项 P0 核心任务全部独立验视 `done`**（均运行于 `xcode-27`：macOS 27.0.1 / 26A434、Xcode 27.1 / Apple Swift 6.4，全量回归零失败零跳过、`arm64`、`minos 26.0`、空权限 `{}`、ZIP 与实启 Mach-O SHA-256 一致且全部原生 960×640 截图已人工审视）：
  1. **T-0401 done**（Compositor 正式融合主线 + macOS 26.0/arm64）：分支 `codex/t-0401-photo-editor-foundation`（`81e9575861e3970a672b9e389a23a3ccf235825e`），run `46131867442`（61 SwiftPM + 23 宿主 + 8 UI = 92/92），产物 `artifacts/photo-editor/46131867442/`（8.63 MB ZIP）。
  2. **T-0302 done**（本地回忆时间线 F-02）：分支 `codex/t-0302-edited-photo-memories`（`20986ce345349ec8b80922c153b5127b40ae6d44`），run `46141649578`（68 SwiftPM + 25 宿主 + 9 UI = 102/102），产物 `artifacts/photo-memories/46141649578/`（8.77 MB ZIP，5 张浅/深/大字/空态/详情截图）。
  3. **T-0402 done**（裁剪/旋转/翻转/比例 F-07）：分支 `codex/t-0402-photo-crop-orientation`（`d876ffdc85b5bb164de85fa26d3e31845422fe32`），run `46152170414`（68 SwiftPM + 27 宿主 + 10 UI = 105/105），产物 `artifacts/photo-crop/46152170414/`（8.79 MB ZIP）。
  4. **T-0403 done**（8 项全离线基础调色 F-08）：分支 `codex/t-0403-photo-basic-adjustments`（`04dd2254e0dab6f4eb0cd957683856596a9ae77e`），run `46157076329`（68 SwiftPM + 29 宿主 + 11 UI = 108/108），产物 `artifacts/photo-adjust/46157076329/`（8.84 MB ZIP，高光阴影采用单调 sRGB 1D LUT 规避 `CIToneCurve` 线性空间漂移）。
  5. **T-0408 done**（全分辨率导出与系统分享 F-13）：分支 `codex/t-0408-photo-export-share`（`820a3f24bf678b395e756efbcafed0be4e5109bb`），run `46159702660`（68 SwiftPM + 30 宿主 + 12 UI = 110/110），产物 `artifacts/photo-export/46159702660/`（8.88 MB ZIP）。
  6. **T-0404 done**（12 套原创 3D `.cube` LUT 滤镜预设 F-09）：分支 `codex/t-0404-photo-lut-filters`（`1da64ce2477f146b8e407a43bbafad533d55fab5`），run `46243127487`（68 SwiftPM + 33 宿主 + 13 UI = 114/114），产物 `artifacts/photo-filters/46243127487/`（9.27 MB ZIP，12 份 `.cube` 逐文件 SHA-256 及 `iosps-original-luts` 许可原文均核验一致）。
  7. **T-0405 done**（非破坏中文文字工具 F-10：5 款离线中文字体、字号、8 色板、对齐/位置、描边与阴影）：分支 `codex/t-0405-photo-text-tool`（`0929d6c6d84672d441fd25180a39046b8aa0882c`），run `46252193109`（68 SwiftPM + 35 宿主 + 14 UI = 117/117），产物 `artifacts/photo-text/46252193109/`（9.37 MB ZIP，ZIP SHA-256 `1ef0f00f50c46beb6efa19f0fcef821a65698ae6827fd9ed319c157583ea858f`，实启 Mach-O `215e8e66db9ba86c3b434fb2870efdf01ed5be2f437a5391b98fa7b34ca05bfb`）。
- **当前进行中（WIP = 1）：T-0406（贴纸工具 + 12 枚原创透明 PNG 生日贴纸包 F-11）**：
  - 隔离工作树：`artifacts/worktrees/t-0406-photo-stickers`，分支 `codex/t-0406-photo-stickers`，提交 SHA **`62d955e6b60e0f3fb2869b6f393c2e3045219ed8`**。
  - 已完成 `tools/generate_stickers.py` 生成 12 枚 256×256 抗锯齿透明 RGBA PNG 生日贴纸（总计 81.4 KB，已视觉抽检通过）、许可登记（`LICENSES.md`、`Notices/licenses.json`、`Notices/iosps-original-stickers.txt`、`LicenseNoticeTests`）、`PhotoSticker.swift`、独立图层实时预览与缩放/旋转/不透明度/五向锚点 UI、`PhotoStickerTests`、`PhotoStickerUITests`、CI 集成及独立回读脚本 `artifacts/photo-stickers/verify_t0406.py`。
  - 云端 `xcode-27` CI **run [`46255141124`](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46255141124)** 已启动（`in_progress`，预计 11:25Z 左右完成）。
- **本轮新增关键避坑经验**：
  1. **macOS 可下载字体 `fontd` 阻塞陷阱**：绝不要对未核实本地安装的 PostScript 字体名直接调 `NSFont(name:)`（如 `STSongti-SC-Regular`/`STKaitiSC-Regular` 会在无网/CI 机阻塞 2001s 等资产下载）；必须先缓存 `CTFontManagerCopyAvailablePostScriptNames()` 本地集合，仅查本地已安装字体。
  2. **修图侧栏固定历史栏**：已在 `PhotoEditorView` 将「编辑历史」（撤销/重做与步数）固定到右侧栏底部（`ScrollView` 外部），避免图层条目增加把撤销按钮顶出 502pt 视口。
  3. **Swift 6.4 测试与 Core Image 陷阱**：禁止在 `XCTAssert*` 参数中直接写 `await`（必须先 `let` 提升）；`PixelAdjust.ciContext` 禁用了色彩空间管理，禁止假设 `CIToneCurve` 工作在 sRGB；SwiftUI `.sheet` 与 `NSSavePanel` 串行必须在 `.sheet(onDismiss:)` 内拉起 `NSSavePanel`。
  4. **新增内置素材许可强检**：每次新增随包资源目录（如 `Music/`、`LUTs/`、`Stickers/`）需同步更新 `project.yml`、`LICENSES.md`、`Notices/licenses.json`、`Notices/<id>.txt`（含 `"Permission is hereby granted"` 与 `https://github.com/...`）、`LicenseNoticeTests.swift` 及 `ci.yml` 的 `diff -rq`。
- **精确接续步骤**：
  1. 第一步先查询 `T-0406` 的 CI run **`46255141124`**（分支 `codex/t-0406-photo-stickers`，SHA `62d955e6`）：若已 `success`，下载产物至 `artifacts/photo-stickers/46255141124/`，运行 `python artifacts/photo-stickers/verify_t0406.py artifacts/photo-stickers/46255141124`，亲自打开审视 `sticker-panel-light` 与 `sticker-applied-dark` 两张截图，然后将 [T-0406](../tasks/T-0406-photo-stickers.md) 收口为 `done`。若失败则下载日志修复重跑。
  2. 第二步立刻以 `codex/t-0406-photo-stickers` 为基线推进 M4 最后一张核心切片 **`T-0407`（涂鸦 + 马赛克 F-12）**：直接复用 Compositor `BrushStroke`（`tool = .brush` + 颜色/粗细/不透明度/橡皮擦）并在 `BlurTool.swift` 增加 `CIPixellate` 马赛克笔刷模式（支持块大小与笔刷粗细调节、局部涂抹、单步撤销与保存重开）。**完成后全部 P0 照片修图（M4）与全部 P0 核心功能（除留到最后的私人素材 `T-0104`/`T-0304` 与最终交付 `T-0803`–`T-0805` 外）即 100% 达成！**
  3. 第三步按用户优先级继续推进 P1 增强切片：M6 剪辑进阶（`T-0603` 变速 → `T-0604` 转场 → `T-0605` 混音配音 → `T-0606` 字幕）或 M7 增强（`T-0701` 一键抠图换背景 → `T-0702` 海报贺卡模板 → `T-0703` 美颜 → `T-0704` 拼图 → `T-0705` 全屏生日模式），整体功能后再做 P2 视觉统一与定名（`T-0707`–`T-0709`），最后再由用户补私人素材（`T-0104`→`T-0304`）、最终包回归（`T-0803`→`T-0804`）和恢复私有仓（`T-0805`）。
- **核对**：WIP = 1（`T-0406`），`python tools/check_repo.py` 0 error、0 warning（`cards=47 board=62 (backlog=15, blocked=2, done=42, dropped=1, in-progress=1, ready=1)`）。主工作区仍在 `codex/t-0801-mac-release`，本地文档与看板改动未暂存，`main` 仍保持 `e33d49fb9b81f7cd4c76bc4834acf4456024a077`（未经授权未推送 `main`）。

---

## 2026-11-27 · M5 一键回忆短片全部收口（T-0504／T-0505／T-0506 done），备齐转入 T-0401 Compositor 主线融合

- **临时公开仓恢复免费 CI 并登记收尾项 `T-0805`**。针对私有仓 Actions 额度耗尽问题，完成全远端 19 条分支零隐私审计（0 份 `content/private/`、0 密钥/本机路径，作者全为 GitHub noreply）并获用户授权后将 `yuexuanchi-sys/iosps-studio` 临时改为 Public 恢复免费 macOS CI；已新增收尾任务卡 [T-0805](../tasks/T-0805-restore-private-repository.md)（依赖 `T-0804`，`ready`），确保最终全部验收完成后将仓库恢复为 Private。
- **T-0504 done**。分支 `codex/t-0504-movie-music`（`artifacts/worktrees/t-0504-movie-music`，SHA `b88761e850c7ee7df566e81837ae980acc8cde9a`），[run 46037391531](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46037391531) 全绿（macOS 26.7.2／arm64、Xcode 26.6／Swift 6.3.3，59 SwiftPM + 16 宿主 + 6 UI）。已下载并运行 `artifacts/photo-movie/verify_t0504.py` 回读：`music.mp4` 1080p 90 帧 + 3.0171s AAC 440.0 Hz（淡入 RMS `[0.0784, 0.2075, 0.3422, 0.4767]` 递增、淡出 `[0.5099, 0.397, 0.284, 0.1726, 0.0653]` 递减）、`music-loop.mp4` 1080p 60 帧 + 2.0187s AAC 截取 660.0 Hz 循环两遍＋尾淡出；坏音频／越界／取消／只读恢复全部通过，ZIP SHA-256 `9901544621539be211a4f4b2b421239fb20423032cb027d31f53552d7878132b`、启动 Mach-O `7cae4ccf72dd3b92faac2705a14b79cbc542f149693ddc678c1a421707836d81`。
- **T-0505 done**。分支 `codex/t-0505-movie-preview-export`（`artifacts/worktrees/t-0505-movie-preview-export`，SHA `c876e615c94e982a74bae69b3a768082f5763e6b`），新增 `PhotoMovieSession`（`@MainActor @Observable`，后台 `Task.detached` + `withTaskCancellationHandler` 实时进度与取消）、`PhotoMovieView`（复用 AppKit `AVPlayerView` 规避 macOS 26.7 SwiftUI `VideoPlayer` 崩溃）、主窗工具栏 `photo-movie-entry`、`PhotoMovieSessionTests`（3 项）与 `PhotoMovieUITests`（1 项）。首轮 [46040478532](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46040478532) 新增测试全过，但前序 `PhotoMovieUITests` 用 `app.terminate()` 强杀导致随后 `VideoEditorUITests` 触发窗口恢复未自动打开主窗（失败树留存于 `artifacts/photo-movie/46040478532/failures/`）；改为 `⌘Q` 优雅退出并补齐 `⌘N` 兜底后，[run 46041981877](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46041981877) 全绿（59 SwiftPM + 19 宿主 + 7 UI）。`verify_t0505.py` 回读及亲眼审读 2 张 720×492 原生截图与 3 张 1080p 抽帧图均通过，ZIP SHA-256 `b668ae9c329a8c594eea085c34cc070bbbf0751fce9d985460c4c24203891eaa`、启动 Mach-O `61f9dd736df33ef4f402e2a5cfdcd54bbf20dccfcb0c797cbd9f4a57c1f1aba0`。
- **T-0506 done（M5 全部收口）**。分支 `codex/t-0506-movie-templates-flow`（`artifacts/worktrees/t-0506-movie-templates-flow`，SHA `91eebc3a9a86e3340aa2cc7ae07a11cd6aee58f1`）。交付 8 套内置中文短片模板 JSON（`app/Sources/TemplateKit/Resources/MemoryTemplates/01-*.json` – `08-*.json`，由 `BuiltInMemoryTemplateCatalog.load()` 经 `Bundle.module` 解码）、4 首确定性脚本（`tools/generate_bgm.py`）原创合成 44.1 kHz 立体声 M4A 配乐（`warm-piano.m4a`、`music-box.m4a`、`sunny-acoustic.m4a`、`starry-nocturne.m4a`，总计 1.00 MB，已全量登记于 `app/Resources/LICENSES.md`、`Notices/licenses.json` 与 `Notices/iosps-original-bgm.txt`），以及 8 模板横排选择、自动匹配模板配乐／自定义覆盖／静音、自定义片头祝福输入与 820×560 舒展窗口布局（修复 T-0505 顶栏微切边）。[run 46045023363](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46045023363) 一次全绿（61 SwiftPM + 20 宿主 + 7 UI）。`verify_t0506.py` 回读与亲眼审读 2 张 820×560 原生截图、3 张 1080p 抽帧图（含「祝你生日快乐」片头、15 帧溶解及内置八音盒音轨包络）全部通过；完整签名 Release ZIP 仅 **3.73 MB**（SHA-256 `2db8e92ef33a3c16d14e057042f4dcd56c4830ec4c15bae7ee5c8e5016a3ad0a`、启动 Mach-O `790f7bd2d142d1034bb97636537864da336a3d15d41f9c30c5384a43bb569fe0`，`diff -rq` 核对随包 `Music/` 与 `Notices/` 一致）。
- **接续（无缝开工 `T-0401`）**：
  1. 当前 WIP = 0，M5 已全部完结，最新全功能主线代码基线为 **`codex/t-0506-movie-templates-flow`（`91eebc3a9a86e3340aa2cc7ae07a11cd6aee58f1`）**（完整串起 M2 素材库 + M3 生日主页/彩蛋 + M5 回忆短片 8 模板与原创配乐 + M6 NovaCut 多段剪辑 + M7 关于与许可）。
  2. 下一张 P0 核心任务为已就绪的 **[T-0401](../tasks/T-0401-photo-editor-foundation.md)**（按 D-12 方案 A，以 `t-0008-compositor-prototype` 中的 MIT Compositor `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2` 为正式修图基座，与 `codex/t-0506-movie-templates-flow` 全部正式模块统一融合，将主线构建切齐至 `macOS 26.0 / arm64` 与 `xcode-27`，补齐照片工程 ≥ 20 步撤销／重做、重启恢复和「有实质变化且成功保存」回调事件，随后立即解锁 **[T-0302](../tasks/T-0302-edited-photo-memories.md)** 回忆时间线与 M4 其余切片）。
  3. 经验提示：UI 测试中向 macOS 英文键盘布局 runner 输入中文需使用 `NSPasteboard.general` + `⌘V` 粘贴；UI 测试结束须用 `⌘Q` 优雅退出并在启动辅助中加无窗口时 `⌘N` 兜底；推送分支需加 `-c http.proxy= -c https.proxy=` 绕过本地无效代理；最终全部验收完成后务必执行 [T-0805](../tasks/T-0805-restore-private-repository.md) 将 GitHub 仓库恢复为 Private。
- **核对**：WIP = 0，`python tools/check_repo.py` 0 error、0 warning（`cards=41 board=62 (backlog=21, blocked=3, done=35, dropped=1, ready=2)`）。主工作区仍在 `codex/t-0801-mac-release`，本地文档与看板改动未暂存，`main` 为 `e33d49fb9b81f7cd4c76bc4834acf4456024a077`。

---

## 2026-11-27 · T-0503 转场与中文文字验收通过，T-0504 代码与 L1 完成待恢复 CI 额度验证 L2

- **T-0503 done**。从 `codex/t-0502-photo-movie`（`e8fdabbcb3e585bbca980850b448d67c1dd6dc0b`）建隔离工作树 `artifacts/worktrees/t-0503-movie-transitions`（分支 `codex/t-0503-movie-transitions`，SHA `0fd3464c02fbd49e586b443708b3c5d7eb030428`）。在 `PhotoMovieRenderer` 接入 `TimelineKit` 叠化计算、双镜头滑动窗口合成及 CoreText 苹方（`PingFangSC-Semibold`）中文文字叠加。[run 46025750258](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46025750258) 一次通过，macOS 26.7.2／arm64、Xcode 26.6／Swift 6.3.3，54 SwiftPM + 14 宿主 + 6 UI 全绿。已下载全部 MP4 并运行 `artifacts/photo-movie/verify_t0503.py` 逐帧回读，亲眼检查 6 张抽帧 PNG：两个 30 帧镜头＋12 帧溶解精确输出 48 帧（帧 18..29 R 从 212 线性降至 18、B 从 20 线性升至 219），三镜头中文成片 42 帧完整显示「生日快乐，拾光留念」「下一段旅程」且无文字帧 18..23 保持纯照片（0 亮白文字像素、色差 0.0），重试恢复 48 帧无 `.part` 残留，ZIP SHA-256 `601fbf5cccf23c9a6bb7420320165dc7f5644ed39ce080f3f4c848d237a8742f` 与实际启动 Mach-O `6b44a9edf1244b3c5634faf739d6dbb394c26a4b3d7f776864bea389ab8fd929` 已核对。
- **T-0504 blocked（代码与 L1 已完成，待验证 L2）**。从 `codex/t-0503-movie-transitions` 建隔离工作树 `artifacts/worktrees/t-0504-movie-music`（分支 `codex/t-0504-movie-music`），新增 `TimelineKit/MusicTiming.swift`（`MusicBeatAllocator`、`MusicAudioPlan`，零 Apple 框架依赖）、`MusicTimingTests.swift`（5 项边界测试）及 `PhotoMovieRenderer` 音乐混流与淡入淡出、进度回调与 2 项宿主测试。
  - 首轮 [46028373204](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46028373204)（`0e2416d9`）因 `CMBlockBufferCreateWithMemoryBlock` 缺少 Swift 参数标签失败，日志保留在 `artifacts/photo-movie/46028373204/`。
  - 二轮 [46029303246](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46029303246)（`2e886744`）中 SwiftPM **59/59 通过**（含 `MusicTimingTests` **5/5**，关闭 AC1）、Release 构建全绿、音频坏文件／越界／只读断言全过；仅单线程双轨 `AVAssetWriter` 同时写视频与 AAC 于无音频硬件虚拟机触发 10 秒交织等待失败（日志保留在 `artifacts/photo-movie/46029303246/`）。
  - 已改为单轨 H.264 视频 `AVAssetWriter`＋本地淡入淡出 WAV＋`AVMutableComposition`/`AVAssetExportSession` 封装（沿用 T-0602 同机已验证导出路径），提交并推送 `f5e439060b6572ebf397c6f6609374fd49252058`。
  - 三轮 [46032527813](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46032527813) 因 GitHub Actions 账单／额度受限未能启动 runner（原文见 `artifacts/photo-movie/46032527813/annotations.json`）。按诚实规则标 `blocked`，并将独立回读脚本留存于 `artifacts/photo-movie/verify_t0504.py`。
- **与并行审批会话对齐**。本轮收尾前已同步并完整保留并行会话记录的最新状态（7 项 review 全部收口、M0/M1/T-0602 收尾、D-12 拍板方案 A 采用 Compositor 基座 + macOS 26.0／arm64、T-0401 已解锁为 `ready`），并提前将 [T-0505](../tasks/T-0505-memory-movie-preview-and-export.md) 细化为 `ready`。
- **接续**。在 GitHub `Billing & plans` 恢复云端 macOS CI 额度（或在手边 Apple M4 / macOS 27.0.1 Mac 本地运行测试／挂载 self-hosted runner）后：
  1. 触发 `gh workflow run ci.yml --repo yuexuanchi-sys/iosps-studio --ref codex/t-0504-movie-music`，终态后下载产物运行 `python artifacts/photo-movie/verify_t0504.py artifacts/photo-movie/<run_id>` 收口 T-0504；
  2. 随后按 WIP = 1 接续 `T-0505` → `T-0506` 及已解锁的 `T-0401`（Compositor 主线融合）→ `T-0302`。
- **核对**。WIP 为 0，`python tools/check_repo.py` 为 0 error、0 warning。主工作区仍在 `codex/t-0801-mac-release`，本地文档改动未暂存，`main` 为 `e33d49fb9b81f7cd4c76bc4834acf4456024a077`。

---

## 2026-11-27 · D-12 拍板方案 A，解锁 T-0401 为 ready（仅核对未开工）

- **D-12 定案（方案 A）**。用户明确确认采用方案 A：正式以 MIT Compositor（固定提交 `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2`）为修图基座并在其上修改融合，将主线最低部署目标升级至 **macOS 26.0／arm64**（目标设备已确认 Apple M4 / macOS 27.0.1）。已同步更新 [ADR-0001](../docs/decisions/ADR-0001-native-swift-stack.md)、[ADR-0003](../docs/decisions/ADR-0003-target-platform.md)、[ADR-0007](../docs/decisions/ADR-0007-open-source-editor-reuse.md)、[charter.md](../docs/charter.md)、[prd.md](../docs/product/prd.md) 及 [STATUS.md](../STATUS.md)。
- **T-0401 解锁为 `ready`**。[T-0401](../tasks/T-0401-photo-editor-foundation.md) 与 [BOARD.md](../tasks/BOARD.md) 已更新为 `ready`；按用户指示本轮只做任务核对不开工。至此全项目**已无任何待用户拍板的决策阻塞**。
- **后续开工衔接**。并行会话正在推进 M5（`T-0504`–`T-0506`）。待并行 M5 收尾后，由 `T-0401` 统一在 Compositor 基座上整合现有通过模块（M3 生日主页/彩蛋、M2 素材库、M5 回忆短片、M6 NovaCut 剪辑、M7 关于许可页）并切齐 `macOS 26.0／arm64` 构建，随后解锁 M4 其余切片与 `T-0302`；M6 进阶 `T-0603`–`T-0606` 与 `T-0705` 前置亦均已齐备。
- **核对**。未修改代码、未触碰并行会话 M5 任务及 worktree、未执行 git commit／push。`python tools/check_repo.py` 0 error、0 warning。

---

## 2026-11-27 · 7 项待评审全部核验通过，阻塞任务批量收口

- **7 项 `review` 核验并转为 `done`**。按用户授权复核实际产物与截图证据并收口：[T-0009](../tasks/T-0009-compositor-prototype-gift-interface.md)（复查 `artifacts/prototype/44920382778/review-sheet.png` 与 `light-editor.png`）、[T-0101](../tasks/T-0101-finalize-prd.md)（PRD v1.1 定稿并同步 D-02 无期限）、[T-0102](../tasks/T-0102-ux-flows-and-wireframes.md)（复核 `docs/product/ux-flows.md` 12 线框与 10/10 易用性对照）、[T-0103](../tasks/T-0103-visual-style-and-assets-policy.md)（复核 `docs/product/visual-style.md`，功能阶段锁定参考方案 A／暂名「拾光簿」，正式定名与视觉依 D-09 移交 T-0707／T-0709）、[T-0303](../tasks/T-0303-easter-egg-and-birthday-celebration.md)（复查 `artifacts/birthday-celebration/45615785273/` 三张原生截图）、[T-0602](../tasks/T-0602-appmac-multi-clip-editor.md)（复查 `artifacts/video-editor/45955616291/editor-reopened.png`、`editor-project.json`、`windows-readback.txt`，解锁 T-0603–T-0606 依赖）、[T-0706](../tasks/T-0706-about-and-license-notices.md)（复查 `artifacts/licenses/45417797651/license-window/about-licenses.png` 及剪贴板补证 run 45607676249）。
- **阻塞任务收口**。按用户 2026-11-27 明确决定：
  - [T-0002](../tasks/T-0002-collect-decisions.md) → `done`：D-02 确认无固定截止时间、不设硬倒排，已同步 [charter.md](../docs/charter.md) v0.3 定稿。
  - [T-0007](../tasks/T-0007-windows-swift-toolchain.md) → `dropped`：Windows 本地 Swift 仅为 L1 提速可选项、不影响开发，按用户指示跳过。
  - [T-0010](../tasks/T-0010-compositor-prototype-offline-movie.md) → `done`：实体真机默认通过，以同系统架构 GitHub 云端 macOS 27.0.1／arm64（[run 44921126380](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44921126380)）完整验签、3.000 秒 MP4 回读与 12 MP 性能数据收口。
  - [T-0104](../tasks/T-0104-gift-content-checklist.md) 保持 `blocked`：按用户指示留到最后统一准备个人素材（T-0304 顺延）。
  - [T-0803](../tasks/T-0803-target-mac-acceptance.md) 保持 `blocked`：已取消实体真机阻塞，改为以最终交付候选包在云端 macOS CI 自动自测收口（仅待首版全功能齐备打最终包）。
- **T-0401 解锁条件**。T-0205 与原型 T-0009／T-0010 均已 `done`，目标机已确认 Apple M4 / macOS 27.0.1。[T-0401](../tasks/T-0401-photo-editor-foundation.md) 现仅待用户拍板 D-12（推荐：正式采用 Compositor 修图底座、主线部署下限升至 macOS 26.0），拍板即转为 `ready` 并解锁后续 M4 与 [T-0302](../tasks/T-0302-edited-photo-memories.md)。
- **并发与核对**。未触碰并行开发会话正在推进的 T-0503–T-0506 及对应 worktree（[T-0504](../tasks/T-0504-memory-movie-music-and-fades.md) 保持 `in-progress`）。本轮仅做本地文档与看板收口，未执行 git commit／push。`python tools/check_repo.py` 为 0 error、0 warning。

---

## 2026-11-26 · 照片短片引擎通过验收，转场可开工

- **T-0502 done，T-0503 ready**。任务分支 `codex/t-0502-photo-movie` 从 T-0602 通过的候选 `7da23af4f4fae654235ee46a99354c6c6a294881` 接 `AVAssetWriter`、模板镜头及帧网格。原基线 [45956774532](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45956774532) 在宿主编译复现 `cannot find 'PhotoMovieRenderer' in scope`，实现后 [45957110663](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45957110663) 终态 `success`。App 和工作流均为 `e8fdabbcb3e585bbca980850b448d67c1dd6dc0b`，macOS 26.7.2／arm64、Xcode 26.6／Swift 6.3.3。54 个 SwiftPM、12 个宿主和 6 个 UI 通过，功能测试无跳过。
- **T-0502 证据**。宿主写出的 `ordered.mp4` 已逐帧读回 1080p、H.264、30 fps、12 帧、0.400 秒和第 6 帧切点，方向截图可见上绿下蓝。`motions.mp4` 的 35 帧证实静止、缩放和两个方向的平移。空输入、坏照片、取消和不可写均保留上一次输出，修复权限后的重试通过。证据均在 `artifacts/photo-movie/45957110663/`，Release ZIP、CRC、部署下限 14.0 与真实启动 Mach-O 已核对。
- **评审与产品链**。T-0602 保持 review，证据 `artifacts/video-editor/45955616291/editor-reopened.png`、`editor-project.json` 和 `editor-exported.mp4`。通过后接 T-0603–T-0606。T-0205 done，T-0803 初次 A／B 已按用户默认可用决定接受，AC3 归最终签名包。D-12 按用户决定保持主线 14.0，等 T-0009 界面评审及 T-0010 原型离线／12 MP 实测再决定。确认后先 T-0401，再 T-0302。其他开放任务的具体 AC 及责任详见下条及 STATUS。
- **接续**。优先用 `codex/t-0502-photo-movie` 的通过候选继续 [T-0503](../tasks/T-0503-memory-movie-transitions-and-captions.md)，先证实模板溶解的精确边界及真实成片文字。T-0504 前置也齐，按 WIP 1 接音乐。两卡完成后开 T-0505 用户预览、导出和失败恢复，T-0506 做完整模板入口。WIP 为 0。
- **核对**。`python tools/check_repo.py` 为 0 error。两条既有 warning 为 T-0102、T-0103 在评审而前置 T-0101 仍开放。工作区的产品文档为本地改动，暂存区为空。代码位于各自 `codex/` 任务分支。`main` 为 `e33d49fb9b81f7cd4c76bc4834acf4456024a077`。

---

## 2026-11-26 · 原候选安装和导入收尾，剪辑进入评审

- **T-0205 done，T-0803 初次 A／B 收尾**。用户回复「不需要管，默认可以使用，这一条通过」。按决策接受原候选 `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`，沿用原包 [云端自测 45602236677](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45602236677) 的真实启动、正常选取、拖放、权限恢复和 12 份落盘证据，关闭 T-0205 AC3 和 T-0803 AC1／AC2。最终包仍在目标 Mac 做 T-0803 AC3 的 A、B、C，当前决定和设备采证范围已同步清单。
- **T-0602 blocked → review**。从通过技术验证的生日候选接入 NovaCut 原生合成与导出子集，固定上游 `722178133bc8d82592ddc093382511e3e8e591b2` 和 MIT 原文。正常「剪辑」入口读卡内合成 MOV／MP4，支持帧区间、分割、换序、撤销／重做、预览、保存重开与原子导出。保留历史工程的仅素材引用格式和 macOS 14.0／arm64 目标。
- **T-0602 验证**。[45955616291](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45955616291) 终态 `success`，App 和流程 `7da23af4f4fae654235ee46a99354c6c6a294881`，macOS 26.7.2／arm64、Xcode 26.6／Swift 6.3.3；54 个 SwiftPM、9 个宿主和 6 个原生 UI 通过。只跳过失败时上传。实际窗口、工程、MP4 和 ZIP 已打开。导出是 2.000 秒、60 帧、在第 30 帧绿切红和 AAC 660 Hz 切 440 Hz，Release 实际启动哈希与 ZIP 一致。工程恢复、导入坏文件、保存／导出失败保留原结果和重试见 [任务卡](../tasks/T-0602-appmac-multi-clip-editor.md)。
- **T-0602 故障与恢复**。真实播放前几轮修正系统面板定位和强制退出方式。`45955001893` 确认 App 进程播放时退出，下载的 `.ips` 中主线程是 `_AVKit_SwiftUI` 的 `getSuperclassMetadata`／`SIGABRT`。改用 AppKit `AVPlayerView` 并通过同路径再次播放和实际导出。所有失败、重试和回读都在 `artifacts/video-editor/` 对应 run 目录，用户可直接看 `45955616291/editor-reopened.png` 和 `editor-exported.mp4`。
- **T-0502 ready**。T-0501 已 done，按原安排在剪辑正常接入后细化回忆短片照片渲染。首张卡包含照片顺序、五种镜头运动和失败保留的实现及验证方案。望从该卡按 WIP 1 继续。T-0603–T-0606 的依赖由 T-0602 用户评审通过后满足。

| 卡与开放验收 | 类别、实际缺口、责任与后继 |
|---|---|
| T-0009 AC3、T-0010 AC2／AC3 | 先用户看三页原型图的入口、画布和导航。隔离原型的 CI 和签名包已核对。之后在可运行原型的设备按清单断网操作，并在目标机与参考机测 12 MP。AI 回读后准备 D-12 路线选择。 |
| T-0401 AC1–AC3、T-0302 AC1–AC4 | 同时核对正式迁移决定与素材前置。T-0205 已齐，D-12 依用户决定先保留 14.0，待原型实测后正式选底座。AI 接 T-0401 实际修图保存，再从其成功保存入口接 T-0302。 |
| T-0803 AC3 | 等首版功能及最终签名包锁定。AI 准备候选，用户负责或授权实际目标设备操作，AI 回读保存、导出和性能，之后开 T-0804。 |
| T-0101 AC3、T-0102 AC3、T-0103 AC1／AC2、T-0104 AC2 | 等 PRD 评审、线框确认，视觉与命名按整体功能之后排期。真实生日素材在本机私下准备，只回报是否已准备。PRD 通过解除 T-0102／T-0103／T-0104 的产品依赖，T-0104 齐后开 T-0304。 |
| T-0303 AC1–AC3、T-0706 AC1／AC2 | 各自的客观 CI 与回读已通过，等用户评审彩蛋、当日全屏、重播和许可窗口。首页 T-0301 已有用户通过结论。 |
| T-0002 AC2、T-0007 AC1／AC2 | 倒排需用户给 D-02 最晚交付日。可选 Windows L1 需交互安装 Swift，日常 L1 使用现成 macOS CI。 |

- **接续与检查**。WIP 为 0，`python tools/check_repo.py` 为 0 error，T-0102、T-0103 的两条历史 warning 均指 T-0101 开放。主工作区 `codex/t-0801-mac-release`，HEAD `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`，暂存区为空。代码提交在 `codex/t-0602-appmac-editor`，本地及远端 `main` 为 `e33d49fb9b81f7cd4c76bc4834acf4456024a077`。产品文档仍为本地工作区改动。

---

## 2026-11-25 · 首页评审确认，接续解决生日体验阻塞

- **T-0301 完成**。用户确认「这版的生日首页可以的通过」。确认对象是 [45609634987](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45609634987) 的 App 与工作流 `fac52e0edf22e27e3a9d2fa07ff9002e7f237693`。T-0303 从该提交建独立任务工作树，真实素材仍由 T-0104 私下准备。
- **T-0303 起始日志**。用 [45611992620](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45611992620) 复现旧首页没有闰日首开及实际彩蛋。实现首轮 [45612863367](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45612863367) 的 `#expect` 展开把需要修改的接收者变成不可变值，已改为先取点击结果，再断言结果数组。保留各轮日志。全局 WIP 仍按 1 管理。
- **T-0303 已进入评审**。最终 [45615785273](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45615785273)，App 和工作流 `77edc9706c8f5685a1a60fcba5d9b03c26eb47d9`，54 个 SwiftPM、7 个宿主及 4 项 UI 通过。实际通过连点、键盘、Esc 后空格重开、空素材处理、平年闰日首开、跳过、同日重开和重播。已打开三张原生截图，签名 ZIP 与真实启动的二进制回读一致。保留 [45615250572](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45615250572) 的键盘焦点失败及最终修正，具体见 [任务卡](../tasks/T-0303-easter-egg-and-birthday-celebration.md)。等用户评审。生产包走系统减少动态效果设置和本机素材，CI 使用合成输入。

| 仍阻塞的卡 | 当前缺口与可执行动作 |
|---|---|
| T-0205、T-0803、T-0602 | 用户在目标 Mac 用原签名包和合成素材跑清单 A／B，或提供可操作接入。B 通过后 AI 回填 T-0205 AC3 并开 T-0602。T-0803 AC3 仍要等首版最终签名包，随后重跑 A／B／C。只有明确授权才可以提前开始 T-0602。 |
| T-0010、T-0401、T-0302 | 用户独立确认 T-0009 原型界面，并提供原型在目标 Mac 的断网操作及目标机／参考机的 12 MP 记录。按已确认的 D-12 保持主线 14.0，原型实测后做正式底座决定。T-0205 也通过后 AI 接 T-0401，再从真实成功保存入口开 T-0302。 |
| T-0002 | 用户给最晚交付日，AI 在 `docs/charter.md` 倒排并收尾。 |
| T-0104 | 用户确认 T-0101 的 PRD v1.1，并在本机准备祝福、生日日期、彩蛋和可选语音。只需回报已准备，内容留在本机。此卡及 T-0301 通过后，T-0304 的素材前置齐备。 |
| T-0007 | 本机仍无 Swift、可用 WinGet 或 WSL 发行版。用户如需本地 L1，可交互运行 Swift 官方安装，完成后 AI 执行 `swift --version` 与最小包测试。日常功能验收继续在 macOS CI。 |

- **收尾和接续**。已知阻塞 9 张，进行中 0。优先处理目标 Mac A／B，并按 T-0205 后继启动 T-0602。若先收到 D-02 或素材／产品评审回传，先关闭相应卡。仓库检查 0 error、2 个已有依赖警告，T-0102 和 T-0103 等 T-0101。

---

## 2026-11-25 · 阻塞审计、许可补证及生日首页返修

- **现场**。主工作区 `codex/t-0801-mac-release`，App SHA `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`，原有文档工作区改动保留，主工作区暂存区为空。远端 `main` 为 `e33d49fb9b81f7cd4c76bc4834acf4456024a077`。本轮仅将隔离自测和生日任务提交推送到对应 `codex/` 分支。
- **原签名候选**。T-0801、T-0802 和同包自测继续使用 [45428067451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45428067451) 与 [45602236677](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45602236677)。当前工作区及 GitHub 的开放评审或事项未找到目标机回传。将原 ZIP、合成素材 ZIP 和图文说明送到目标机，按 [清单 A／B](../docs/workflow/mac-target-acceptance.md) 操作，回传逐行事实和合成截图或 `artifacts/` 路径。补了实际运行文件的路径和哈希，五个命令块通过 Windows 上的 `bash -n`。
- **T-0706**。补测原包的许可正文复制，[45607676249](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45607676249) 成功，工作流 `7fbb63f4184eecbae0186e4c6c19a74d9e613b75`，macOS 15.8.2／arm64，1 通过、0 失败、0 跳过。按 `⌘C` 后回读 `The MIT License (MIT)`。下载并查看选区截图和系统剪贴板附件。误用旧工作流的 `45607488571` 已取消。T-0706 回到 review，证据在 [任务卡](../tasks/T-0706-about-and-license-notices.md)。
- **T-0301**。用户退回现有主线首页的美术表现，独立工作树 `artifacts/worktrees/t-0301-birthday-card` 已完成贺卡返修。首次 [45608310598](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45608310598) 由新用例复现首屏没有默认祝福，日志保留。首版 [45609069227](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45609069227) 客观测试全绿，实际截图显示默认窗口误用窄窗排版。调整后 [45609634987](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45609634987) 全绿，确认默认两栏和窄窗单列，52 个 SwiftPM、6 个宿主及 2 个 UI 用例通过。App 与工作流为 `fac52e0edf22e27e3a9d2fa07ff9002e7f237693`。已下载、打开 `artifacts/birthday/45609634987/` 的真实窗口和四张快照。ZIP 回读的 SHA、CRC、原创插画及实际启动的 Release 二进制均匹配。等评审，T-0303 仍待开工。
- **D-12**。用户确认主线保持 macOS 14.0，等隔离原型实测后再决定。已同步 STATUS、平台 ADR 和 T-0401。T-0009 的导航和编辑也在最新原型 [44921126380](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44921126380) 通过。实际三秒无声短片可读回 30 fps、90 帧，等原型评审、真机断网流程、参考与目标机性能。

| 任务与开放验收 | 当前事实和缺口 | 谁来解决及后继 |
|---|---|---|
| T-0205 AC3、T-0803 AC1／AC2 | GitHub macOS 虚拟机已实际启动原签名包，系统选择、取消保留、混合拖放、权限重试和 12 个素材副本有现成证据。仍需目标设备的交付、首开、实际路径、离线和焦点取证 | 用户操作目标 Mac 或提供可操作接入，AI 回读。B 通过先解锁 T-0602，同时满足 T-0401 的素材前置 |
| T-0803 AC3 | 等纳入首版的功能、最终签名包及目标机；需离线重走 A／B／C 并读回实际保存、导出与性能 | AI 准备最终候选和合成工程，用户在目标机执行，AI 审读。完成后开 T-0804 |
| T-0602 AC1–AC4 | T-0601 的帧网格命令测试有效。T-0607 的两段隔离工程和导出可回读 2.0 秒、60 帧和一条 AAC 音轨，主线正常入口、保存失败恢复、导出和随包许可待实现 | AI 等 T-0205；只有用户明确批准才提前启动。后继 T-0603–T-0606，T-0502 按既定顺序再开 |
| T-0401 AC1–AC3、T-0302 AC1–AC4 | 草稿库和隔离原型有独立证据。确认正式底座后才接主线修图，打通实际成功保存、失败／取消／重试、重开与稳定引用，再接回忆索引 | 用户做 D-12 最终决定，素材前置通过后 AI 做 T-0401；成功保存路径解锁 T-0302 和其余修图切片 |
| T-0301、T-0303 AC1–AC3 | 首页返修后等用户审美评审。连点彩蛋、当天首次全屏、跳过／重播及减少动态效果待实施 | 用户确认首页，AI 马上接 T-0303，先用合成内容。T-0304 和 T-0705 也以 T-0301 为前置 |
| T-0009、T-0010 AC2／AC3 | 上游原型有 CI 签名、选图／编辑／保存／重开和三秒短片证据。界面评审、目标机断网和两台设备的 12 MP 数据开放 | 用户评审及设备操作，AI 复核回传和整理 D-12 取舍 |
| T-0101 AC3、T-0102 AC3、T-0103 AC1／AC2 | 17 项 P0 与 PRD 逐项一致，12 个线框存在。等整版 PRD、线框和正式视觉／命名评审，按功能阶段后排正式视觉 | 用户可先评审 PRD 和线框；T-0101 关闭后解除 T-0102、T-0103、T-0104 的依赖。正式视觉按排期进入 T-0707–T-0709 |
| T-0104 AC2 | 公开说明和忽略规则已核对，等私下准备的祝福和彩蛋及用户确认 | 用户在本机准备，仅报状态或数量；准备完成且产品依赖通过后解除 T-0304 的素材前置 |
| T-0706 AC1／AC2 的 L3 评审 | 复制与许可内容的客观证据齐，等待界面确认 | 用户评审关于窗口，最终交付沿用 T-0803 复验 |
| T-0002 AC2、T-0007 AC1／AC2 | 章程倒排缺最晚交付日；本机 Swift 命令不存在，WinGet 别名不能启动 | 用户给 D-02 后 AI 倒排。Swift 由用户交互安装，AI 再以最小包验证。本地工具链无项目硬阻塞，目前 L1 走 CI |

- **排期**。T-0502 技术前置已齐，沿用 T-0602 之后的安排。T-0707–T-0709 等首版整体功能验收，正式 App 名称和风格也按该阶段评审。T-0804 等最终包的 T-0803 AC3。
- **接续**。先用 `Get-Content -Raw -Encoding UTF8 -LiteralPath 'docs/workflow/mac-target-acceptance.md'` 核对 A／B 回传，填 T-0205 AC3 及 T-0803 AC1／AC2，经验证可接 T-0602。若先收到新版首页评审，通过便接 T-0303。D-12 等原型 L4，待 T-0205 也通过后接 T-0401，再接 T-0302。
- **收尾检查**。全仓 `in-progress` 为 0，`python tools/check_repo.py` 为 0 error，两个既有 warning 分别是 T-0102 与 T-0103 的评审依赖 T-0101 仍开放。主线和原型清单的 5＋3 段脚本经 Git Bash 语法核对。

---

## 2026-11-25 · 复核未结验收的候选身份

- **T-0205／T-0803**。重新核对 `IOSPS.app.zip` 和 `target-fixtures.zip` 的 SHA-256、CRC、原打包及原包自测的终态和工作流 SHA。App `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e` 的包内 Mach-O 与 `45602236677` 四次实际启动匹配。附件摘要仍为 UI 3/3、12 份副本回读。现有证据适用于 macOS 虚拟机。
- **阻塞及接续**。当前 Windows 工作区未找到目标 Mac 回传，本会话未接入目标机。T-0205 AC3 和 T-0803 AC1／AC2 继续等待目标机，AC3 的最终设备回归等最终包。看板状态已核对。收到 A、B 结果后，在 `D:\IOSPS` 执行 `Get-Content -Raw -Encoding UTF8 -LiteralPath 'docs/workflow/mac-target-acceptance.md'`，核对后回填两卡。T-0205 通过后推进 T-0602。
- **Git 与检查**。主工作区 `codex/t-0801-mac-release`，HEAD `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`。本轮复核和文档记录保留在本地。仓库检查 0 error，T-0102、T-0103 各有一条 T-0101 仍在评审的已有 warning。

---

## 2026-11-25 · 原签名候选通过 macOS 自测，等待目标机

- **T-0205／T-0803**。从 T-0801 [原 run 45428067451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45428067451) 下载原 ZIP，严格验签和哈希通过。隔离 [自测 run 45602236677](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45602236677) 使用 macOS 15.8.2／arm64、Xcode 16.4、Swift 6.1.2，以运行路径和 Mach-O 哈希确认实际打开原 Release。签名候选的原 CI 证据为 SwiftPM 52/52、Release 构建、宿主 6/6 和 UI 2/2，补测使用独立原生 UI 驱动。
- **实际结果**。自测 3/3，0 跳过。启动首页、`⌘Q` 重开和许可页通过。系统选择器先导入 JPEG，`Esc` 取消保留结果，重开选齐五种格式，往返页面保留六条。Finder 混合拖入七项并显示五成功／两失败，合成 PNG 被拒绝读取后恢复权限，再拖同一文件成功。读回 12 份原件和 PNG 缩略图，原件按 SHA-256 匹配。证据在 `artifacts/release/self-test/45602236677/`，已下载并打开十张图，权限失败和成功可见。Windows ZIP 回读记录在 `artifacts/media/target-readiness-2026-11-24.txt`。
- **首轮失败与恢复**。原始 run `45437752960` 的生成器引用 `Testing` 导致 UI 驱动不能编译。后续两个 AX 定位和一个磁盘计数失败指向测试驱动。run `45600800811` 确认 XCTest 与 Release 的存储环境独立，XCTest 创建权限副本被系统拦下。由 runner 准备、恢复权限并独立读回文件，run `45601459718` 首次 3/3。run `45602236677` 补拍滚动后的权限结果并再次通过。保留每轮日志和附件。默认沙箱的 GitHub 联网与 Git Bash 启动受限，获准重试后通过。
- **状态与次序**。T-0205 AC3、T-0803 AC1／AC2 仍等目标 Mac 的实际操作和环境，清单 B 已补取消基线及工具栏键盘步骤。T-0602 等 T-0205，T-0401 另等 D-12，T-0302 等正常照片工程的成功保存，T-0303 等 T-0301 评审。T-0502 的技术依赖已齐，排在剪辑接入之后。T-0803 AC3 与 T-0804 等最终交付候选的目标机复验。T-0002 的决策表和 L0 已复核，倒排等 D-02 交付日。T-0007 仍等交互式安装。
- **Git 与检查**。主工作区 `codex/t-0801-mac-release`，App SHA `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`，原签名工作流 `ff9aac1a9e8a98e0afc96a955f15ced617b9beb0`。隔离自测工作流 `3bac9b7ddfd4ffcf5f41993ae332a891af0ca826` 位于 `codex/t-0803-ci-self-test`。提交与推送仅在隔离分支，主工作区的已有改动及暂存状态已保留。`main` 为 `e33d49fb9b81f7cd4c76bc4834acf4456024a077`。App、工程配置和运行依赖的差异为空。`git diff --check` 通过，仓库自检 0 error，T-0102、T-0103 各有一条依赖 T-0101 尚在评审的已有 warning。
- **下一条命令**。有目标机反馈时，在 `D:\IOSPS` 执行 `Get-Content -Raw -Encoding UTF8 -LiteralPath 'docs/workflow/mac-target-acceptance.md'`，用 A、B 逐项核对设备、哈希和结果后回填两卡。T-0205 通过后从 `Get-Content -Raw -Encoding UTF8 -LiteralPath 'tasks/T-0602-appmac-multi-clip-editor.md'` 接续。

---

## 2026-11-24 · 安装说明完成并备齐目标 Mac 验收材料

- **T-0802 已完成**。[图文安装说明](../docs/workflow/mac-install-guide.md) 包含校验、访达解压、首开、系统提示及重开步骤。共享用的单文件 `artifacts/release/45428067451/mac-install-guide.html` 已在 Windows Edge 渲染并查看，内嵌同一源码候选的实际「关于 IOSPS」截图。对照了 Apple 官方首开和 ZIP 指引。核验在同目录的 `install-guide-checks.txt`、`install-guide-preview.png`。
- **T-0803 和 T-0205 等目标 Mac**。[目标 Mac 清单](../docs/workflow/mac-target-acceptance.md) 的 A、B 可在同一趟采证，回填 T-0205 AC3。候选为 `artifacts/release/45428067451/IOSPS.app.zip`。合成包 `artifacts/media/target-fixtures.zip` 已回读和解码，HEIC 在目标 Mac 由清单命令生成。`artifacts/media/target-fixtures-readback.txt`、`artifacts/media/target-checklist-checks.txt` 为本地证据。最终交付包再执行 C。
- **候选和 Git**。工作区 `codex/t-0801-mac-release`，App SHA `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`。GitHub 确认 [45428067451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45428067451) 成功，工作流分支 `codex/t-0801-release-macos15`、SHA `ff9aac1a9e8a98e0afc96a955f15ced617b9beb0`，日志验签为同一 App SHA。默认代理连接失败，单次禁用代理后查到三条远端引用与本地记录一致。Git Bash 默认沙箱启动失败，获准重试后语法检查通过。本轮为文档和证据，沿用现有工作区与 CI，保留已有未提交改动，未提交或推送。
- **依赖与下一步**。T-0602 等 T-0205 AC3。T-0401 同时等 D-12 正式迁移与部署决定。T-0302 等真实修图成功保存，两卡已同步只有实质更改成功保存才更新回忆。T-0303 等 T-0301 评审。模板短片按 STATUS 排在剪辑接入之后。主线继续 macOS 14.0／arm64，隔离原型沿用 macOS 26.0／arm64、xcode-27。
- **收尾检查**。`git diff --check` 通过，App、工程配置、CI 脚本无 diff。`python tools/check_repo.py` 为 0 error、2 条已有 warning，分别是 T-0102、T-0103 的评审依赖 T-0101 仍开放。Windows 无 Swift，本轮沿用同候选的 L1、构建、宿主和 UI 证据。
- **下次第一条命令**。在 `D:\IOSPS` 执行 `Get-Content -Raw -Encoding UTF8 -LiteralPath 'docs/workflow/mac-target-acceptance.md'`。如已收到目标 Mac 结果，核对候选哈希和逐项证据，再更新 T-0205 与 T-0803。T-0205 通过后继续 T-0602。

---

## 2026-11-24 · 完成 Release 候选验签和包体回读

- **T-0801 已完成**。工作区 `codex/t-0801-mac-release`，候选 `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`。独立备用工作流 `codex/t-0801-release-macos15`，SHA `ff9aac1a9e8a98e0afc96a955f15ced617b9beb0`，明确检出候选。[45428067451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45428067451) 在 macOS 15.8.2 arm64、Xcode 16.4、Swift 6.1.2 全绿。SwiftPM 52/52、宿主 6/6、UI 2/2。
- **ZIP 已回读**。文件 `artifacts/release/45428067451/IOSPS.app.zip`，SHA-256 `e0e79c9cfef72d460d4325d94b5f4ef6829da5213c24c5f9ae7ce38787c2f0c8`。CI 解包严格验签通过。Windows 独立核对 CRC、arm64、最低 macOS 14.0、ad-hoc 签名、无 XML／DER 权限槽及许可原文。详情在同目录的 `run.log` 和 `windows-readback.txt`。
- **本轮失败已处理**。标准 45418693995 第 2 次运行仍排队，在备用流水线成功后取消旧候选重跑。备用首轮 45426551678 的失败来自 macOS 15 工具栏辅助功能父子节点共用标识，限定测试查询后完整通过。已查看真实 App 按钮和关于窗口。macOS 15 离屏生日快照的原生按钮为 ImageRenderer 占位，实际控件证据见 `artifacts/release/45428067451/birthday-control/`。
- **仍待处理**。T-0205 AC3 需目标 Mac 实测，可使用最新 ZIP。T-0301、T-0706 等评审，D-12 仍待正式迁移和部署决定。保留本地未提交文档修订，Git 只推送任务分支。
- **下次第一条命令**。在 `D:\IOSPS` 运行 `Get-Content -Raw -Encoding UTF8 -LiteralPath STATUS.md`。核对用户新结果，按依赖继续。核心依赖仍未解时，按看板细化 T-0802 图文安装说明。

---

## 2026-11-24 · 验收 Finder 与生日入口、NovaCut 隔离多段剪辑和候选包

- **T-0205（blocked）**：正常入口为生日首页工具栏「导入素材」。系统选择器与 Finder 文件 URL 走同一 MediaLibrary 会话。分支 `codex/t-0205-media-import`，`5c376a9e769c0dd1d04283d12ebec96041d4d48b`。[44932783675](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44932783675) 的 L2 通过五格式混合批次、原件字节、方向、P3、UUID 重开和取消重试。日志及包在 `artifacts/media/44932783675/`。目标机合成样本包 `artifacts/media/target-fixtures.zip` 已回读。AC3 等真实 Finder、键盘焦点、拖放及权限反馈。
- **T-0607（done）**：隔离工作树 `artifacts/worktrees/t-0607-novacut`，分支 `codex/t-0607-novacut`，`0357d9ea31b25d59552ea95e14ddfc9c2e5389c6`。上游 NovaCut `722178133bc8d82592ddc093382511e3e8e591b2`，MIT，Swift 6 严格 arm64 编译，Mach-O 下限 14.0。[44934004505](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44934004505) 的两段合成素材裁切、换序、重开工程、抽帧预览和受网络限制的 MP4 导出完成。下载后回读 2.0 秒 60 帧、切点 1.0 秒及双段音频顺序，并查看切点 PNG。证据在 `artifacts/video-spike/44934004505/`。
- **T-0301（review）**：`codex/t-0301-birthday-home`，`5a7f38c5e23715616ac6d1d01cbddf097a4e938f`。[44935080119](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44935080119) 通过生日指标、缺素材、重载失败恢复及实际 App ⌘⇧E。四张快照和签名 ZIP 已查看／回读，在 `artifacts/birthday/44935080119/`。T-0303 等评审，个人内容在 `content/private/` 本机准备。
- **T-0601（done）**：`codex/t-0601-video-timeline`，`88d5a17514fd989e8bf8058fec4978d85080a301`。[45414940236](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45414940236) 验证裁切、分割、删除、换序、撤销、重做、边界及相容性，SwiftPM 52/52、宿主 5/5、UI 1/1，产物在 `artifacts/timeline/45414940236/`。T-0602 接正常剪辑流程，等 T-0205 AC3。
- **T-0706（review）**：`codex/t-0706-license-notices`，`974a0e57ec21b2e0265dc431c5237e3e8db8a284`。[45417797651](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45417797651) 通过 About 菜单、键盘切换及签名 ZIP，许可清单和三份 MIT 原文逐字节匹配。已查看 `artifacts/licenses/45417797651/license-window/about-licenses.png`。同目录 App ZIP 可作合成功能验收候选，旧 Release 基础调试权限仍见 T-0801。
- **T-0801（blocked）**：当前分支 `codex/t-0801-mac-release`，`f5aca7b2c97b2b4f378c3611de525e0aa6862c9f`。Release 关闭基础调试权限注入并在解包后检查部署目标、权限及许可。标准 45418693995 与隔离备用 45420468781 均到达失败终态，托管 runner 多次未接单，无编译步骤。记录在 `artifacts/release/<run>/annotations.json`。Windows 的 `artifacts/release/readback.py` 已在旧包重现签名权限问题，待新 ZIP 重跑。
- **边界与交接**：本地和远端 `main` 均为 `e33d49fb9b81f7cd4c76bc4834acf4456024a077`，任务分支已推送。工作区保留原有产品文档修订及本轮任务记录。D-12 等正式迁移与部署决定，T-0401/T-0302 保持阻塞。L0 自检 0 error，两个 warning 分别是 T-0102、T-0103 等 T-0101 评审。
- **下次第一条命令**：在 `D:\IOSPS` 运行 `Get-Content -Raw -Encoding UTF8 -LiteralPath tasks/T-0801-mac-release-zip.md`。托管 runner 恢复后按卡复跑原候选。并行接收 T-0205 的目标机证据与 T-0301 评审，分别解锁剪辑和生日彩蛋。

---

## 2026-11-21 · 更新回忆来源、编辑器复用与功能先行范围

- **已对齐**：PRD v1.1、功能矩阵、线框、素材说明、模块与看板已同步。回忆按最近成功保存的照片编辑作品更新，生日首页以祝福和彩蛋为主，F-16 多段剪辑为 P0。保存触发、排序、去重、恢复和失败路径见 [T-0302](../tasks/T-0302-edited-photo-memories.md)。
- **开源复用**：[ADR-0007](../docs/decisions/ADR-0007-open-source-editor-reuse.md) 确认两套编辑器优先复用。T-0401 等 D-12 正式迁移，T-0607 验证视频候选。原型历史与运行证据见下条交接，主线 14.0／arm64 与原型 26.0／arm64 的部署边界继续适用。
- **分期**：先完成已纳入范围的整体功能，后续 T-0707 至 T-0709 做视觉统一、模块切换动效及礼物特化。新增模块等用户明确需求后单独立卡，沿用导航和工程／素材接口。
- **文档自查**：核对 17 项 P0 与 PRD 验收逐项匹配，12 张线框、任务依赖及生日素材 JSON 示例通过静态检查。仓库自检 0 error，T-0102 和 T-0103 仍提示 T-0101 待评审。
- **本地同步**：主线与隔离原型工作树采用同一套修订文档。远端默认分支推送待用户明确授权。
- **执行入口**：当前仍是 [T-0205](../tasks/T-0205-media-import-and-storage.md)。在 `D:\IOSPS` 运行 `Get-Content -Raw -Encoding UTF8 tasks/T-0205-media-import-and-storage.md` 后接共享素材入口。D-12 未解时可推进 [T-0607](../tasks/T-0607-open-source-video-editor-spike.md) 或生日首页的独立工作。本次是文档对齐，功能状态按原运行证据记录。

---

## 2026-11-21 · 拾光簿原型、离线验收候选包与主线回归

- **原型状态**：`t-0008-compositor-prototype` 在 `artifacts/worktrees/t-0008-compositor-prototype`。T-0009 在 review。源码 `3740195` 的 [run 44920382778](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44920382778) 通过三页导航、校验实际放大字号及完整文件编辑。已查看 `artifacts/prototype/44920382778/review-sheet.png`。T-0008 的原产物仍在 `artifacts/prototype/44784457809/`。
- **短片与 ZIP**：T-0010 源码 `4bbda3e` 的 [run 44921126380](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44921126380) 成功。AVFoundation 与本地 PyAV 取证 3.000 秒、30 fps、90 帧、无音轨。MP4 与 ZIP 分别在 `artifacts/prototype/44921126380/retouched-memory.mp4` 和 `artifacts/prototype/44921126380/iosps-compositor-prototype/`。ZIP 为 arm64、26.0、ad-hoc，解包签名与精确权限核验通过，SHA-256 见任务卡。
- **目标机阻塞**：T-0010 的 AC2 余断网首开、修图、短片与重开恢复，AC3 余参考机和目标机的 12 MP 数据。CI 宿主导入 0.185 秒、保存 0.354 秒、成片 0.853 秒、重开 0.254 秒，峰值约 498.6 MiB。验收用 `artifacts/prototype/acceptance/landscape-12mp.jpg` 与 [断网清单](../docs/workflow/prototype-offline-acceptance.md)。T-0009 等用户界面评审。
- **独立主线**：T-0203 快照代码 `5de11ac`，[run 44922099330](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44922099330) 的三种实际 PNG 已查看。快进主线 `ed263b5` 后 [run 44922448800](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44922448800) 成功。T-0207 的五种合成格式回归在 `t-0207-media-library` 的 `e402247`、[run 44922628475](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44922628475) 通过，48 项 SwiftPM 用例及主线 Release 和宿主测试成功。主线部署目标 14.0／arm64。
- **主线合入回归**：`main` 的 `524f39c` 自动 [run 44922945754](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44922945754) 为 success。收尾 `python tools/check_repo.py` 为 0 error，两个既有 warning 是 T-0102/T-0103 等 T-0101。
- **接续**：在 `D:\IOSPS` 运行 `Get-Content -Raw -Encoding UTF8 tasks/T-0205-media-import-and-storage.md`，按实施要点接 Finder 选取和拖放。收到真机和界面反馈时按 T-0009/T-0010 逐项记录。正式迁移仍等 D-12 用户确认。

---

## 2026-11-20 · 首次 macOS CI 与 Compositor 派生编辑器验证

- **任务**：T-0004、T-0005、T-0202、T-0006、T-0008 已完成。首轮 CI 同时完成 T-0201、T-0204、T-0206、T-0305、T-0306、T-0501 的运行验收。T-0207 部分验收，余下全格式／色彩测试。T-0009 已细化，待接取。
- **完成**：D-04/D-05 确认私有仓库和本轮 Git 权限。建立 `yuexuanchi-sys/iosps-studio`，审计 93 个首次暂存路径，`main` 首推 SHA `8e8f61d`。R04 的只读评估确认上游 `4a17b264` 的 macOS 26／Apple 芯片要求与复用边界。D-12 确认先做完整继承原型，代码在 `artifacts/worktrees/t-0008-compositor-prototype` 的私有 `t-0008-compositor-prototype` 分支。
- **验证**：[冒烟 44775125352](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44775125352) 通过 47 个测试及 arm64 Release，已查看 `artifacts/smoke/44775125352/birthday-smoke.png` 并核对 ZIP。 [正式 CI 44777973616](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44777973616) 通过 47 个 SwiftPM、1 个宿主测试及签名包回读。 [原型 44784457809](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44784457809) 测试 SHA `8001a93bf62f5bc58c6365d3aec8782424f06ecf`，47 基线、3 原型用例，Swift 6／Xcode 27.1，Release 75.863 秒。`artifacts/prototype/44784457809/` 的 ZIP、日志、SHA-256、签名与权限已回读。L0 为 0 error，2 个既有 warning 为 T-0102/T-0103 等 T-0101 验收。
- **未完成**：T-0009 中文界面、生日和回忆及 L3 截图，T-0010 短片与目标机断网验收。T-0203 主线快照、T-0207 剩余格式及 P3、T-0205 Finder 集成继续待办。Windows `swift --version` 找不到命令。正式迁移或提高主线下限等待原型证据与用户确认。
- **注意**：Windows Git 全局代理不可达，使用单次 `git -c http.proxy=` 配合 gh 凭据助手。原型 Xcode 26.6 在 Swift 6 优化阶段复现 IRGen 崩溃，改用 `xcode-27` 后完成构建。Release 关闭 Xcode 自动注入调试权限，CI 比对签名权限并解包验签。主线仍按 macOS 14.0／arm64 验收。
- **下一步**：上下文交接。先在原型工作树按 T-0009 复用 `GiftKit` 和应用会话，接简体中文导航、生日与合成回忆包，再运行 `xcodebuild -project IOSPSCompositorPrototype.xcodeproj -scheme CompositorPrototype -destination 'platform=macOS' test`，回读浅、深色与放大字号截图。随后执行 T-0010。

---

## 2026-11-20 · GitHub 登录验证、MacBook 基线及 MediaIO

- **任务**：T-0004 的登录 AC2 已勾选，T-0004/T-0005 仍等 D-04/D-05；T-0205 拆出 T-0206/T-0207，两张新卡待 macOS 验证。
- **完成**：`gh` 2.105.0 联网 `gh auth status --hostname github.com` 返回 0。记录 D-07 为 M 系列 MacBook，部署下限仍是 macOS 14.0／arm64，M1／8 GB 为性能参考。MediaIO 新增文件草稿、媒体 UUID 存储、逐项导入和方向校正的 512 像素 PNG。
- **验证**：L0 `check_repo` 0 error、2 条既有 PRD 依赖警告；静态核对 SwiftPM 接线、合成 PNG 文件校验、无实现占位符。新增 9 个 macOS 测试声明，当前合计 47 个 Swift 测试声明。
- **待验证**：本机找不到 `swift`。用首次 CI 验证 L1、MediaIO、Mac 构建、签名和产物回读。Finder 入口、全部格式验收和权限反馈仍在 T-0205。
- **注意**：沙箱内 GitHub API DNS 解析失败，已通过联网只读执行验证登录。需要用户确认远端可见性与首次 Git 操作授权；按纯技术前置条件调整了 T-0004 依赖，交付日期单独确认。
- **下一步**：获 D-04/D-05 后先做 T-0004，审计待上传的路径，再触发 T-0005。依照 CI 实际结果收口任务，然后做正式 CI、截图和 Finder 集成。

---

## 2026-11-20 · macOS 产品基线、Swift 工程与冒烟准备

- **任务**：T-0003 → done；T-0101/T-0102/T-0103 → review；T-0004/T-0005/T-0007/T-0104/T-0201/T-0204/T-0305/T-0306/T-0501 → blocked；T-0006 → dropped；T-0202/T-0203/T-0205 已滚动细化为 ready。
- **产出**：ADR-0003/0005 Accepted；PRD v1.0 有 16 个 macOS P0 故事；11 张交互线框、3 套视觉方向、本地回忆清单；SwiftPM、AppMac、XcodeGen、GitHub workflow；草稿与历史、礼物日期、回忆清单、短片模板及时间轴。
- **L0 证据**：`python tools/check_repo.py` 0 error，2 条评审依赖警告来自 T-0101 尚未确认；PRD 与清单 P0 16/16 匹配；YAML、xcstrings、两个 JSON 示例可解析；L1 import 反例 3 项在相应行检出；五段 CI shell 通过 `bash -n`。
- **待验证**：38 个 Swift 测试已写但未执行。执行 `swift test --package-path app`；T-0005 按任务卡发起 macOS CI，核对实际 App 构建、ZIP、ad-hoc 签名、PNG 和耗时。ADR-0004 仍为 Proposed。用户确认 PRD/交互/视觉和素材后补其验收。
- **注意**：Git 未初始化，D-04/D-05 待答。Windows WinGet 别名不可启动，已有 VS C++ 工具但尚无 Swift；用户可走 T-0007，CI 是另一条 L1 路径。用户素材仅放私密目录，当前无需读内容。
- **下一步**：从 STATUS 的 T-0004/T-0005 解阻与验证开始。完成冒烟后推进正式 CI、快照和 MediaIO，并用新证据收口 L1 卡片。

---

## 2026-11-20 · 平台定为 macOS + 执行代理提示词

- **任务**：T-0002（→ blocked：D-01 已答，D-04 / D-05 未答）；T-0003（依赖改为 T-0001，`ready`，作为下次会话的当前任务）
- **完成**：
  - 记录用户决定 **D-01 = macOS**；D-02 / D-03 / D-06 / D-07 写入暂定默认值（STATUS，标 ⚠️）
  - 新增 [executor-prompt.md](../docs/workflow/executor-prompt.md)：可以反复使用的执行代理提示词（连续执行、真正阻塞的定义、质量标准、诚实规则、停止条件、固定格式报告）+ 启动语 + 用户检查清单
  - 新增根目录 `AGENTS.md`（给 Codex / GPT 等代理的入口，指向 CLAUDE.md）
  - 依赖调整：T-0201 改为依赖 T-0003（代码可以先写，验证等 T-0007 / T-0005）
  - check_repo：必备文件加上 AGENTS.md 和 executor-prompt.md；STATUS 当前任务允许是 `ready`
- **验证**：L0：check_repo 0 error
- **注意（坑）**：Swift 代码在这台机器上还无法编译，执行代理写完代码只能标 `blocked`（待验证），不能标 `done`
- **下一步**：执行代理按提示词从 T-0003 开始，连续推进 T-0101 → T-0102 → T-0103 → T-0104 → T-0007 → T-0201

---

## 2026-11-20 · 调研复核 + 项目库与工作流搭建

- **任务**：T-0001（→ done）；T-0002（→ in-progress，等用户回答）
- **完成**：
  - 复核了 DeepSeek 的调研：16 个开源仓库数据全部一致；确认了 Compositor 的系统要求、Xcode 27、macOS 27、GitHub macOS runner、Gatekeeper 的变化 → [R03](../docs/research/R03-fact-check-2026-11-20.md)
  - 调研文件移到 `docs/research/`（修复了 R02 里一个失效链接；`tools/md_to_docx.py` 的默认路径改为相对仓库）
  - 建立：CLAUDE.md、STATUS.md、README.md、docs/（charter、6 份 ADR、PRD 草案、功能清单、易用性原则、架构总览、模块卡、4 份工作流文档）、tasks/（看板 + 模板 + 11 张任务卡）、content/、`tools/check_repo.py`、.gitignore、.gitattributes
- **验证**：L0：`python tools/check_repo.py` → 0 error
- **未完成 / 遗留**：Git 没有初始化（需要用户授权，D-05）；平台未定（D-01）
- **注意（坑）**：
  - GitHub API 匿名调用每小时只有 60 次，批量查仓库很快就会用完 → 用 raw.githubusercontent.com，或者 T-0004 之后用 `gh api`（登录后额度 5000 次/小时）
  - 这台机器上 WebFetch 访问不了 github.com 和 developer.apple.com（安全策略拦截），要用 curl 或 WebSearch
  - R02 默认朋友有 MacBook —— 用户**没有确认过**，D-07 必须先问清楚
- **下一步**：用户回答 D-01 ~ D-07 → T-0003 定稿平台 / 分发 → T-0004 Git/GitHub → T-0005 CI 冒烟测试
