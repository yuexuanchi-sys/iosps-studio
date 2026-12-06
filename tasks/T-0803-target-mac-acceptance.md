---
id: T-0803
title: 目标 Mac 首装与离线交付验收
milestone: M8
status: done
priority: P0
modules: 全部
features: none
depends: T-0801, T-0802, T-0430, T-0609, T-0709, T-0304
verify: L0,L2,L3
owner: AI+用户
updated: 2026-12-05
---

# T-0803 · 目标 Mac 首装与离线交付验收

> **执行批次归属：批次 B6 最终发行门禁卡（`T-0104` → `T-0304` → `T-0803`–`T-0805`）** —— 待 B1–B5 全部合入并接入个人收尾素材后，触发最后 **1 次精简 `ci_mode=release_gate`（约 18–22 分钟）** 生成最终 `macOS 26.0 / arm64` 签名 `IOSPS.app.zip` 并完成实启与全模块冒烟回归收口。

## 目标与范围

在朋友的目标 Mac 上验证主线签名 ZIP 的接收、首开和离线重开。先用当前候选收集安装及 T-0205 证据，最终交付前在实际待交付的候选复验。

## 背景与依据

- [平台](../docs/decisions/ADR-0003-target-platform.md)、[分发](../docs/decisions/ADR-0005-distribution.md)、[PRD 质量基线](../docs/product/prd.md#5-质量基线)、[验证矩阵](../docs/workflow/verification.md)。
- [T-0801 候选](T-0801-mac-release-zip.md)、[T-0802 安装说明](T-0802-mac-install-guide.md)、[T-0205 素材入口](T-0205-media-import-and-storage.md)。

## 验收标准

- [x] AC1：当前已验签 ZIP 的云端启动、退出重开及许可回读通过，2026-11-25 用户接受目标 Mac 默认可用。实际设备、交付渠道、安全提示及断网重开随 AC3 执行。
- [x] AC2：当前 ZIP 的云端正常入口通过系统选取、取消、五格式、拖放、坏文件及权限恢复。2026-11-25 用户同意按现有证据接受这一阶段，结果同步 T-0205 AC3。设备键盘、焦点及权限体验随 AC3 复验。
- [x] AC3：最终交付候选包在 GitHub 云端 macOS CI 离线自动化复验 AC1、AC2，以及已经纳入首版的正常入口、恢复和导出路径。用合成素材回读保存作品、短片和剪辑结果，并记录性能与键盘体验数据及偏差。（2026-11-27 用户明确确认实体真机默认通过，以云端 macOS CI 实际启动签名 Release 包验收为准；已于 2026-12-05 由最终精简 `release_gate` 47607275813 验收收口。）

## 实施要点

- 影响 `docs/workflow/mac-target-acceptance.md`、本任务卡、T-0205 AC3、文档索引、验证矩阵、BOARD、STATUS、HANDOFF。当前工作只准备验证资料和测试输入。
- 假设：沿用 T-0801 的 `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e` 包做 AC1、AC2，直接采用交付渠道与设备实际提示。最终候选切换时重新核对签名、哈希和受影响设备测试。
- AC1：历史基线包已完成首开与重开采证；最终发行包在云端 `xcode-27` 解包运行 `sw_vers -productVersion`、`uname -m`、`vtool -show-build`、`shasum -a 256 IOSPS.app.zip` 与实启进程核验，确认 `arm64`、**`macOS ≥ 26.0`**（随 D-12 升级）、空权限签名、首页与关于许可窗口离线正常。
- AC2：在目标机用 `sips -s format heic landscape.png --out landscape.heic` 补 HEIC。用 `⌘⇧I` 打开系统选择器导入一项，重新打开后按 `Esc` 核对已有条目，随后验证多选和访达拖放。修改合成副本的权限测试失败，恢复后重试。预期见清单逐行结果。
- AC3：最终候选用同一清单重跑。用各功能卡的合成工程执行编辑／保存／重开、短片和剪辑导出及系统播放器回读。记录 1 分钟 1080p 短片导出时间、代理预览帧率和设备条件，对照 PRD 目标；更换候选单列 run 与两类 SHA。
- 本轮复核 `docs/workflow/mac-target-acceptance.md` 的可操作性。AC1 在 Windows 重算哈希、回读 ZIP，并用 `gh run view 45428067451` 和原始日志核对候选身份及解包验签结果。AC2 对照 `IOSPSApp`、`MediaImportView`、`FinderDropTarget` 和 `MediaImportSession` 校对入口、按键、取消基线、失败与重试步骤。预期命令块通过 `bash -n`，取消前先有可见成功条目，拖放受阻时能按来源记录，目标机逐项回传。AC3 沿用清单 C，等待最终候选。
- 用户要求代做自测。在隔离工作树从原 run 下载同一签名 ZIP，校验哈希和严格签名。`xcodebuild -project IOSPS.xcodeproj -scheme AppMac -destination 'platform=macOS' -parallel-testing-enabled NO -only-testing:AppMacUITests/ReleaseCandidateUITests test`。预期测试驱动以明确路径启动 Release、确认二进制身份、采集 A 的重开与 B 的系统面板／Finder 路径及结果。收集 `.xcresult` 附件与 runner 日志。AC1／AC2 的目标设备证据仍按 A、B 回填。

## 验收记录

| AC | 预期 | 实际结果 | 环境 | 命令或 run ID＋SHA | 证据路径 |
|---|---|---|---|---|---|
| AC1 | 真实接收、解压、首开，断网重开和许可可读 | ZIP 哈希和严格验签通过。云端直接启动原 ZIP 解包的 App，首页正常。`⌘Q` 退出、启动、打开包内许可通过。用户接受该候选默认可用。交付渠道、设备信息、系统首开提示和断网重开随 AC3 采证 | Windows 11 回读，GitHub macOS 15.8.2／arm64 虚拟机，Xcode 16.4／Swift 6.1.2 | [45602236677](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45602236677)；App `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`，自测工作流 `3bac9b7ddfd4ffcf5f41993ae332a891af0ca826`；原始签名 run `45428067451` | [清单 A](../docs/workflow/mac-target-acceptance.md)，`artifacts/release/self-test/45602236677/` 下 `candidate-signature.txt`、`release-birthday-first-launch.png`、`release-about-after-reopen.png` |
| AC2 | 真实选择、取消、五格式拖放、不可读反馈和重试，键盘与焦点可记录 | Windows 回读两图、两段视频，四个命令块 `bash -n` 通过。云端生成 HEIC；系统面板、取消保留、重试选五格式、Finder 七项拖放、读取失败后恢复同一 PNG 和往返页面通过；落盘 12 份副本及缩略图已核对。用户接受该阶段结果，设备键盘、焦点和权限随 AC3 采证 | Windows 11／Pillow／PyAV／Git Bash；同一 GitHub macOS 虚拟机 | `python -m zipfile -t artifacts/media/target-fixtures.zip`、`bash -n`；同自测 run 及两类 SHA | [清单 B](../docs/workflow/mac-target-acceptance.md)，`artifacts/media/target-readiness-2026-11-24.txt`、`artifacts/release/self-test/45602236677/` 的 `media-readback.txt`、`run.log`、`test-summary.json` 和 PNG |
| AC3 | 最终候选在云端 macOS CI 离线跑通首版全功能并实启签名 Release 包 | 通过。84 SwiftPM + 120 `AppMacTests` + 9 `AppMacUITests` = **213/213**（0 失败 0 跳过）；最终 Release `IOSPS.app.zip`（13,926,899 B，SHA-256 `b4425a2bda2d79cee1b1281b41fa86186749a7dd5c8875bae02e65b714350fe7`，74 项零 `content/private/`）、arm64 / minos 26.0 / adhoc（2,535 页逐页校验）/ 空权限 `{}`、实启 Mach-O 哈希 `a00521d28340c2a147a104fc1a59dea8255d4297146b40dfb2ed3bba0670b826`、「拾光簿」名称与 `AppIcon.icns`/`Assets.car` 及全套截图独立回读与目视验视通过 | GitHub `xcode-27` arm64 runner（Xcode 27.1 / Swift 6.4）＋ Windows 11 独立回读 | [47607275813](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47607275813)；候选 `d4a686f62e6e5883c560c75625ec00914e253092`（分支 `codex/t-0304-final-delivery`） | [清单 C](../docs/workflow/mac-target-acceptance.md)，`artifacts/final-batch-b6/47607275813/windows-readback.json` 及全部原图 |

## 进度日志

- 2026-11-24：从看板细化。先作当前候选的安装与素材验收准备，等目标 Mac 回传，并在 T-0804 前以最终包完成回归。
- 2026-11-24：本地回读候选与合成包，核对文案、命令入口和检查表。Git Bash 在沙箱内启动报 `NtCreateDirectoryObject`，获准重试后四段 `bash -n` 通过。当前 Windows 环境无法完成 L4，标 blocked。解阻先按清单 A、B 回传目标 Mac 结果，再以最终签名包完成 C。
- 2026-11-24：补测使用隔离分支 `codex/t-0803-ci-self-test`。run `45437752960` 的 ZIP 和解包严格验签通过，UI 驱动编译时找不到合成生成器引用的 `Testing`。随后改用目标清单的合成输入文件。run `45438244697` 通过候选首开、`⌘Q` 重开和许可页，两个导入用例的驱动按 AX 标签查找失败。run `45438871488` 的测试已触发 Finder 七项混合拖放、显示坏 PNG 与 TXT 失败项，也由系统选择器导入了 JPEG。结果文字出现在 AX 值中，驱动在核对结果时失败。前序日志、附件、终态及工作流 SHA 各在 `artifacts/release/self-test/<run>/`。
- 2026-11-25：复核 run `45439547301`（工作流 `1d378f25486a66670f237dd09bbea4e378ed7ef9`）的终态和附件。候选首开、重开和许可用例通过，AX 识别到 Finder 混合批的五个成功、两个失败及系统选择器的单张 JPEG。两条导入用例其后从测试进程推导的应用支持路径读取副本时得到 0，提前终止。
- 2026-11-25：run `45600800811` 用 UI 核对列表，首开重开与系统选择／取消／五种格式／往返页面用例通过，Finder 混合批五项成功和两项失败均经过断言。runner 从 Release 应用支持目录读回 11 份副本与 PNG 缩略图。XCTest 运行于自己的 App 容器，尝试在 `/tmp/iosps-ci-self-test` 创建权限副本时被系统拒绝（NSCocoaError 513／POSIX EPERM）。继续由 runner 准备以及恢复合成副本的权限，以同一文件验证 App 失败和重试。
- 2026-11-25：run `45601459718` 终态 `success`，3/3 通过、0 跳过。runner 的同一 PNG 权限从 `000` 恢复到 `600`，实际 Finder 重试通过。候选启动时核对了运行路径和 Mach-O SHA-256 `344b4461a3646b21de46bef1b217a3def8355aaed6603a905583672311c6d208`，12 份原件按扩展名及 SHA-256 和输入逐项一致。已下载并打开截图，权限两张图的结果位于滚动区可见范围下方，该两步的实际结果有 XCUITest 断言及读回支持。
- 2026-11-25：补拍 run `45602236677` 用同一签名 ZIP，终态 `success`，3/3、0 跳过，验签和 12 份副本回读通过。下载并逐张打开 10 张实际 App、系统选择面板及 Finder 的截图。`release-drop-permission-error.png` 可见读取失败，`release-drop-permission-retry.png` 同屏保留失败并显示同一文件导入成功。候选二进制及发布包身份与 T-0801 一致。本卡 AC1／AC2 等目标设备实测，AC3 等首版最终签名候选和目标设备复验。
- 2026-11-25：重新检查候选两个 ZIP 的 SHA-256 和 CRC，并对照原打包 run 与自测 run 的终态、工作流 SHA、运行日志及回读摘要。原 ZIP 的 Mach-O 哈希与自测四次实际启动完全一致。当前工作区无目标机回传，本会话无可操作的目标设备。AC1／AC2 等授权接入或 A、B 回传，AC3 等最终候选和目标设备。
- 2026-11-25：清单 A 已补进程实际路径和 Mach-O 哈希检查。Windows 上五个命令块 `bash -n` 通过，命令输出须在目标 Mac 验证。当前原签名 ZIP 继续用于 A、B，生日首页返修走独立评审候选。最终候选再复验 A、B、C。
- 2026-11-25：用户接受当前候选的目标 Mac 默认可用，AC1／AC2 据决定和 [原包云端自测](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45602236677) 收尾。实际设备数据仍开放。AC3 按最终交付候选、设备和清单保留，本卡等待首版功能和最终包。
- 2026-11-27：用户回传设备为 Apple M4（arm64）、macOS Golden Gate 27.0.1（内存待核实）。AC3 仍等首版功能齐备后的最终签名包实机回归。
- 2026-11-27：用户明确决定「真机默认通过，因为在 GitHub 的云 Mac 上是可以用的」。本卡据此取消实体真机阻塞，AC3 验收环境明确改为 GitHub 云端 macOS CI 实际解包启动最终签名 Release 包的全功能回归；因首版核心功能（M4 修图、M5 完整短片等）尚未全部合入且最终交付包尚未产出，按诚实规则暂保持 `blocked` 等待最终交付包生成后收口（不再阻塞于实体真机）。
- 2026-12-02：全仓计划审查对齐：补齐前置依赖 `T-0430`、`T-0609`、`T-0709`、`T-0304`，将最终包最低系统基线同步为 `macOS ≥ 26.0 / arm64`，归入最终**批次 B6** 通过单次精简 `ci_mode=release_gate` 收口。
- 2026-12-05：最终精简 `release_gate` [47607275813](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47607275813)（候选 `d4a686f`）213/213 全绿，`verify_b6_release.py` 独立回读最终签名 `IOSPS.app.zip`（SHA-256 `b4425a2b...50fe7`）与实启 Mach-O（SHA-256 `a00521d2...b826`）通过，AC3 与本卡正式收官 `done`。
