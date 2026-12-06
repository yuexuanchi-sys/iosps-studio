# 主线 App 目标 Mac 验收

拿到候选后，先在目标 Mac 做安装和素材导入。两组结果可一次回传，素材结果用于 [T-0205 AC3](../../tasks/T-0205-media-import-and-storage.md)。最终交付时用实际交付包复验。

2026-11-25 用户接受早期原签名候选默认可用，T-0205 AC3、T-0803 AC1／AC2 依原包云端证据收尾。2026-11-27 用户进一步确认目标机为 Apple M4／macOS 27.0.1 且实体真机默认通过（D-07），主线最低部署目标随 D-12 升级为 **macOS 26.0（`arm64`）**。待批次 B1–B5 全部合入并接入收尾素材后，最终交付包在批次 B6（[T-0803](../../tasks/T-0803-target-mac-acceptance.md)）通过云端 `xcode-27` `ci_mode=release_gate` 离线完成 C 节全功能回归（A、B 下方历史哈希与独立「导入素材」工具栏记录保留为阶段性取证档案；`T-0707` 收束后最终包统一从首页四大直达入口与各编辑器内部导入验证）。

## 准备候选和素材

| 文件 | 本次使用的文件和 SHA-256 |
|---|---|
| `IOSPS.app.zip` | `artifacts/release/45428067451/IOSPS.app.zip`。`e0e79c9cfef72d460d4325d94b5f4ef6829da5213c24c5f9ae7ce38787c2f0c8` |
| ZIP 内及实际启动的 `IOSPS` | `Contents/MacOS/IOSPS`。`344b4461a3646b21de46bef1b217a3def8355aaed6603a905583672311c6d208` |
| `target-fixtures.zip` | `artifacts/media/target-fixtures.zip`。`a6be58b906d1d7a3a5a6d965f194625d196819cfd204e1bd08f25f0d56e16ae5` |

App 源码 `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`，工作流 `ff9aac1a9e8a98e0afc96a955f15ced617b9beb0`。更新候选时从对应 [T-0801](../../tasks/T-0801-mac-release-zip.md) 验签记录取得 ZIP、校验值及两类 SHA。 [本次 CI run 45428067451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45428067451)

从预计用于交付的渠道接收 App ZIP，保留系统对下载包的正常处理。首次尝试打开前记录同版本是否已经打开过。若已有授权，保留它并记录本次结果为重开，另取未建立例外的正常账户做首开核对。

## A. 首次安装、断网重开（T-0803 AC1）

在终端切换到 ZIP 所在目录，运行下列命令。内存、机型和芯片从苹果菜单 →「关于本机」抄录。

```sh
sw_vers -productVersion
uname -m
shasum -a 256 IOSPS.app.zip target-fixtures.zip
```

| 步骤 | 预期 | 实际结果及证据 |
|---|---|---|
| 确认设备和哈希 | Apple 芯片、`arm64`、最终发行包 macOS ≥ 26.0（历史阶段候选为 14.0），校验值与对应候选记录一致 | |
| 用访达解压 App ZIP，拖到「应用程序」，双击打开 | 出现生日首页。记录系统提示原文。遇到开发者验证提示时照[图文安装说明](mac-install-guide.md)操作，并记录「仍要打开」是否出现 | |
| 首页打开后核对运行中的 App 文件 | 用下方命令记录进程使用的可执行文件路径及 SHA-256，与上表对照。若路径或哈希不同，记录实际输出，再确认是否打开了同名版本 | |
| 退出并断网，从「应用程序」重新打开 | 按 `⌘Q` 退出，关闭 Wi-Fi，断开其它活动网络连接，再打开 App。生日首页出现 | |
| 断网查看关于窗口 | 「IOSPS」→「关于 IOSPS」显示「许可与致谢」，可在列表中切换并阅读随包许可 | |

保持首页打开，从「终端」运行下列命令。第一条只输出候选可执行文件所在路径，第二条核对该路径上的文件。若将 App 安装到用户的「应用程序」文件夹，路径改为 `$HOME/Applications/IOSPS.app/Contents/MacOS/IOSPS`。

```sh
iosps_executable='/Applications/IOSPS.app/Contents/MacOS/IOSPS'
lsof -a -c IOSPS -d txt -Fn | grep -Fx "n$iosps_executable"
shasum -a 256 "$iosps_executable"
```

## B. 键盘、访达拖放与权限（T-0205 AC3、T-0803 AC2）

解压合成素材 ZIP。在终端切换到 `target-fixtures` 文件夹，生成测试用 HEIC，记录实际输出。

```sh
sips -s format heic landscape.png --out landscape.heic
sips -g format landscape.heic
```

使用 A 中已打开的候选。记录系统「键盘导航」或「全键盘控制」的设置，按需开启并在测试后恢复原设置。若 Tab 未移入工具栏，可用 `Control-F5` 或 `Fn-Control-F5` 把焦点移到窗口工具栏，按需在系统键盘快捷键中启用该动作。记录实际用到的按键和可见焦点。 [Apple 键盘导航指引](https://support.apple.com/zh-cn/guide/mac-help/mchlc06d1059/27/mac/27) · [Apple Mac 键盘快捷键](https://support.apple.com/zh-cn/102650)

| 步骤 | 预期 | 实际结果及证据 |
|---|---|---|
| 从生日页聚焦并进入工具栏「导入素材」 | 有可见焦点。可用键盘进入，显示素材页及「从 Finder 选择…」 | |
| `⌘⇧I` 打开系统选择器，先选 `portrait.jpg` | 列表新增一条「照片已导入」及缩略图。记下取消前的条目和总数 | |
| 再按 `⌘⇧I` 打开选择器，按 `Esc`，核对列表后按 `⌘⇧I` | 选择器关闭，取消前的条目、缩略图和总数保持一致。选择器随后可重新打开，继续下一行的多选 | |
| 在系统选择器多选 `portrait.jpg`、`landscape.png`、`landscape.heic`、`source-a.mov`、`source-b.mp4` 并确认 | 五条新增结果有缩略图，并各自显示照片或视频已导入 | |
| 在访达多选同五个有效文件，连同 `broken.png`、`notes.txt` 拖进虚线区 | 拖入区给出反馈。五个有效条目及两个失败条目各自显示。坏 PNG 提示无法解码，TXT 提示格式不支持 | |
| 拖入下方不可读副本，恢复权限后重试同一文件 | App 收到文件后给出读取或权限反馈，恢复后新增导入成功，有效条目保留。分别记录 App 的反馈和系统提示。若 Finder 或系统在 App 收到文件前拦下拖放，记下拦截位置与提示，App 的失败反馈留待验证 | |
| 用键盘返回生日页并重新进入素材页 | 记录焦点落点与能否继续导航，已导入结果仍在当前会话列表，选择器仍能打开 | |

权限用例只操作由合成 PNG 新建的副本。在 `target-fixtures` 文件夹的终端执行以下命令。

```sh
permission_fixture_dir=$(mktemp -d -t iosps-permission) &&
  cp landscape.png "$permission_fixture_dir/denied.png" &&
  chmod 000 "$permission_fixture_dir/denied.png" &&
  open "$permission_fixture_dir"
```

从打开的访达窗口拖入该副本。记录失败后，在同一个终端恢复该副本的权限，再拖一次。测试中途停止时也可运行恢复命令。

```sh
chmod 600 "${permission_fixture_dir:?}/denied.png"
```

## C. 最终交付候选（T-0803 AC3，2026-12-05 已验收）

最终交付包已按 2026-11-27 用户决议（D-07 实体真机默认通过，以云端 `xcode-27` 实际解包启动签名 Release 包验收为准）于 [run 47607275813](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47607275813)（分支 `codex/t-0304-final-delivery`，精确候选 `d4a686f62e6e5883c560c75625ec00914e253092`）完成全功能离线回归验收（**84 SwiftPM + 120 `AppMacTests` + 9 `AppMacUITests` = 213/213**，零失败零跳过）。

| 核验项 | 最终交付包实证结果（`artifacts/final-batch-b6/47607275813/`） |
|---|---|
| `IOSPS.app.zip` | `13,926,899` B，74 项归档零 `content/private/`，SHA-256 `b4425a2bda2d79cee1b1281b41fa86186749a7dd5c8875bae02e65b714350fe7` |
| `IOSPS` Mach-O & 签名 | `arm64` / `minos 26.0` / `adhoc`（2,535 页逐页校验通过），空权限 `{}`，SHA-256 `a00521d28340c2a147a104fc1a59dea8255d4297146b40dfb2ed3bba0670b826`，实启路径与二进制哈希一致 |
| 正式命名与图标 | `CFBundleDisplayName == "拾光簿"`、`CFBundleName == "拾光簿"`、`AppIcon.icns` + `Assets.car` 随包齐全 |
| 生日首页与语音祝福 | 内置八音盒与合成专属 `.m4a` 播放/暂停/重播、切页立即自动停止、损坏音频温和提示回退、全屏生日模式（含减弱动态效果静态版）、蜡烛许愿、多签彩蛋与离线心愿便签全部实测通过 |
| 修图／回忆／短片／剪辑 | 四大中文入口与固定顶栏导航、全中文 Compositor 多图层与保存回忆、作品回忆多选批量送入回忆短片、导出 1080p MP4 送入全中文 NovaCut 时间轴及「关于拾光簿」全部实测通过，并逐张目视验视全部截图 |

| 入口 | 目标机核对 |
|---|---|
| 生日首页与庆生小功能 | 四大中文直达入口（回忆、修图、回忆短片、视频剪辑）、文字与语音祝福、隐藏彩蛋、主动全屏欢庆模式及吹蜡烛许愿便签均正常可达，全界面零未汉化英文／西语残留 |
| 修图（Compositor）／回忆 | 默认进入全中文 Compositor 工作区（无实验启动参数、旧简化页已移除），验证免修饰键按钮、中文场景预设、多图层蒙版／PSD 往返、礼物贴纸海报拼图美颜抠图；实质保存 `.comp` 后回忆倒序更新并可重开继续编辑 |
| 视频剪辑（NovaCut） | 默认进入全中文 NovaCut 可视化多轨时间轴工作区（旧帧号表单已移除），导入含手机 VFR 的合成 MOV/MP4，验证裁切分割、倍速、转场、共享 LUT、配乐混音自动闪避、中文字幕轨及导出 MP4 音画回读 |
| 回忆短片 | 选合成媒体（含从回忆一键送入）与 8 套内置中文模板，原地预览并导出 1080p MP4，核对片头中文字幕、溶解转场、原创配乐淡入淡出及导出耗时 |
| 其它已纳入功能 | 依据 [首版功能清单](../product/features.md) 和相应任务卡，从正常入口检验，注明设备上的实际结果与偏差 |

## 回传记录

把 A、B 的表格复制到一份文本，逐行填通过、失败或待测。最终候选再填 C。每条附实际行为、命令或操作、错误原文和合成截图文件名。设备记录包含日期、机型／芯片／内存、macOS、交付渠道、网络状态、ZIP 与运行文件的哈希。App 和工作流 SHA 从本清单或该次候选记录抄录。可在会话中粘贴结果，也可把文本和合成截图放进工作区的 `artifacts/`，并给出路径。截图只保留测试窗口，设备序列号、账户与个人素材留在本机。
