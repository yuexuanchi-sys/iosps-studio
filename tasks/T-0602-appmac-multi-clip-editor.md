---
id: T-0602
title: AppMac 多段剪辑、保存恢复与导出
milestone: M6
status: done
priority: P0
modules: VideoEngine, AppMac, TimelineKit, MediaIO, BirthdayCore
features: F-16
depends: T-0205, T-0601, T-0607
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-27
---

# T-0602 · AppMac 多段剪辑、保存恢复与导出

## 目标与范围

在 AppMac 正常「剪辑」入口复用已验证的 NovaCut 原生核心，让合成 MOV 和 MP4 能从共享素材导入、裁切或分割、换序、预览、保存重开和离线导出。将变速、转场、混音／配音和字幕留在后续 F-17–F-20 卡。

## 背景与依据

- [PRD F-16](../docs/product/prd.md)、[T-0607 NovaCut 隔离证据](T-0607-open-source-video-editor-spike.md)、[T-0601 时间轴命令](T-0601-video-timeline-edit-commands.md)、[T-0205 素材入口](T-0205-media-import-and-storage.md)、[ADR-0007](../docs/decisions/ADR-0007-open-source-editor-reuse.md)。

## 验收标准

- [x] AC1：正常入口导入两段 MOV／MP4，使用库副本和已有剪辑命令完成裁切、分割、换序和撤销／重做。素材选择取消、缺失或坏文件逐项可恢复。核对源文件不变。证据见验收记录。
- [x] AC2：同一剪辑能正常播放预览，并保存、关闭、重开工程。旧仅含素材引用的工程可以继续打开。无权限、写入失败或取消保留上一次成功版本。证据见验收记录。
- [x] AC3：通过正常 App 入口导出离线 MP4。进度、取消、失败和重试可操作；失败不覆盖先前成功文件。下载文件回读画面次序、剪辑点、时长和音轨。证据见验收记录。
- [x] AC4：主线 AppMac macOS 14.0／arm64 用 Swift 6 严格并发构建。随包附采用的 NovaCut 版本与 MIT 声明，不随包引入其 Windows 或联网实现。证据见验收记录。

## 实施要点

- T-0205 按用户验收决定关闭，T-0601 与 T-0607 的运行证据齐备。T-0607 已给出固定源码 SHA、审核过的子集与兼容补丁。适配从该 SHA 重现并登记许可。
- `BirthdayCore` 存稳定工程 ID、素材 ID 及帧区间，`TimelineKit` 执行编辑和历史，`MediaIO` 核对原件和原子保存，`VideoEngine` 将帧区间转换为第三方合成，`AppMac` 组装剪辑和导出流程。
- 开工前按影响文件和验收标准补具体命令。继续用 MOV／MP4 合成源及帧和音轨回读，增加 App 正常入口、错误与恢复的宿主和 UI 集成测试。
- 首版沿用 30 fps 整数时间轴，验证固定帧率 MOV／MP4。变量帧率文件逐项报出转换提示；导出和工程保存均使用本机位置，本机素材引用保留稳定 ID。

## 验收记录

候选 App 与工作流均为 `7da23af4f4fae654235ee46a99354c6c6a294881`。[run 45955616291](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45955616291) 为 `success`，macOS 26.7.2／arm64、Xcode 26.6／Swift 6.3.3。54 个 SwiftPM、9 个宿主、6 个 UI 通过，功能用例无跳过；只有失败时运行的证据收集和上传被跳过。产物已下载至 `artifacts/video-editor/45955616291/`。

| AC | 正常入口及实际结果 | 层级、命令和产物 |
|---|---|---|
| AC1 | 工具栏「剪辑」→ 系统面板选两个片段。有效 MOV／MP4、坏文件、选取取消后保留已有片段、裁切、换序、撤销和重做由 UI 断言。宿主混合批次处理坏文件和缺失文件，逐一核对库副本与源文件字节；分割和删除通过 | L1/L2/L3，`swift test --package-path app`，`xcodebuild -project IOSPS.xcodeproj -scheme AppMac -configuration Debug -destination 'platform=macOS' test`。`run.log` 中 `VideoEditingSessionTests`、`VideoEditorUITests` |
| AC2 | 「保存工程」→ 系统面板写入本机 JSON；第二次取消后字节一致。`⌘Q` 退出并重新启动，走「打开工程」及「播放预览」，恢复 B 的 30–60 帧和 A 的 0–30 帧。宿主恢复旧工程，损坏工程保留已有会话，目录不可写保留已存文件，播放时间实际前进 | L2/L3，同一 run。`editor-project.json`、`editor-reopened.png` 已打开，实际可见两个帧区间、画面和播放控件 |
| AC3 | 「导出 MP4」→ 系统保存面板实际写出并显示成功。宿主验证按钮同一取消入口、权限错误和随后重试，先前成片字节保留。完整文件逐帧解码为 30 fps、60 帧、2.000 秒；第 30 帧切绿转红，AAC 音轨 660 Hz 转 440 Hz | L2/L3，同一 run，`editor-exported.mp4` 和 `windows-readback.txt`。初次交付的真断网操作归 T-0803 AC3 |
| AC4 | Swift 6 严格并发 Release、ZIP 签名和解包启动通过。Mach-O 与 Info.plist 的最低系统为 14.0。归档与实际启动的二进制哈希一致，内含固定 NovaCut MIT，测试合成素材和测试启动入口未进入 Release | L0/L2，`xcodebuild … -configuration Release … build`、`codesign --verify --deep --strict`、`lipo`、`vtool`。ZIP SHA-256 `d5df7fcf2716406e5054673ea2d483b483de74a9aadabc3e360310f7fa3727f8`，实际启动 Mach-O `a137835411db77176562eb6b17b026f0baa086e581c94a8713988be8b777ae42`，见 `launched-executable.txt` |

L3 用户评审开放。窗口仍按功能切片交付，整套界面的视觉统一由 T-0707 负责。macOS 14.0 为编译与签名包的部署目标，本次实际运行于 macOS 26.7.2。

## 进度日志

- 2026-11-24：隔离评估已通过；保留 T-0205 与 T-0601 门槛。
- 2026-11-25：复核 T-0601 和 T-0607 已完成。T-0205 的原包云端自测通过，AC3 仍等目标 Mac 的 Finder、键盘焦点和权限实测。收到并核对目标证据后，本卡先补齐四项验收命令和影响文件，再接正常剪辑入口。
- 2026-11-25：用户接受当前目标机默认可用，T-0205 已完成。本卡从已回归的生日候选建任务分支，接 NovaCut 的审核子集。设计为本机素材副本和帧区间、列表编辑和预览、按用户选择位置原子保存工程及导出 MP4。使用 SwiftPM、AppMac 宿主及 UI 用例，再回读产物顺序、切点、时长和音轨。
- 2026-11-26：入口基线 [45617887953](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45617887953) 复现工具栏缺剪辑。首轮实现 [45619133248](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45619133248) 在 SwiftPM 定位到 NovaCut 需要 `Int64` 帧索引，以及读取 PTS 的 `AVAssetTrack` 跨隔离错误。转换帧类型，把素材探测及读取留在主隔离域并分段让出执行后，[45952253265](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45952253265) 已通过包构建与 arm64 Release，宿主与原生流程继续验证。失败日志在 `artifacts/video-editor/<run>/run.log`。
- 2026-11-26：读取 [45952253265](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45952253265) 终态 `success`，App 和工作流均为 `571fa8b726c5506ccd951c348076b7466122cbfa`。54 个 SwiftPM、9 个宿主、5 个 UI 通过。新增宿主覆盖 MOV／MP4 与坏文件、缺失文件混合处理，源文件不变，裁切、分割、换序及撤销重做，旧工程重开，损坏工程不替换当前内容，保存失败保留原文件，导出取消及失败保留上次成片，重试得到可读的单视频轨与单音轨。
- 2026-11-26：完整 UI 首轮 [45952632147](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45952632147)（`e46da1eedaf7c0eb1f12033b8b4e77872f0e9373`）在系统选择文件时由 XCTest 报 `Unable to find hit point for ScrollView`。已通过正常剪辑入口、面板打开及取消。主机的文件选择列超出命中范围，测试随后改用系统面板键盘选择。适配器也限制 QuickTime 外部引用，按同一新候选 [45953216442](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45953216442) 复验。
- 2026-11-26：[45953216442](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45953216442)（`4a970c014762d6ab3fffb38731f2dbff38d0aa6d`）的包、Release 构建及宿主用例通过。原生选择面板的键盘下选后焦点仍在容器目录，`OKButton` 被系统禁用。复用原型已有验证的系统面板完整文件路径选择，正常 UI 逐一走有效 MOV、MP4 及坏文件，混合批次保留宿主覆盖。候选 [45953699874](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45953699874)（`813f47c0da7b3fec140c6eb1e0f4f5483691cf24`）执行重试。
- 2026-11-26：复核 [45953699874](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45953699874)，正常入口已验证系统选择取消、导入两段、坏文件反馈而原片段保留、裁切、换序、撤销／重做、系统保存以及取消后前一版字节不变。XCTest 强制关闭再启动后没有找到主页标签，停在工程重开前。改为正常 `⌘Q` 并确认进程退出，复用系统窗口恢复或菜单新建窗口后走正常打开工程入口。[45954264397](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45954264397)（`9baed5d3105540496cd6c09192e8b9bb8d7272ea`）执行重试。
- 2026-11-26：[45954264397](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45954264397) 的工具栏入口用例通过，原生系统面板重新选工程并恢复两个片段和顺序，正常 `⌘Q` 已生效。播放后 XCTest 先报告 `Unable to monitor event loop`，随后未取得 `video-player`。为识别 App 退出或原生视图标识缺失，加入播放时间的宿主断言、前台进程断言及失败时的崩溃报告和 `.xcresult` 附件收集，重试 [45955001893](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45955001893)（`04bfe223fb3b3cc52fe150b72bfdc252c6a74252`）。
- 2026-11-26：[45955001893](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45955001893) 的 AppMac 宿主用例确认播放时间前进，原生 UI 按播放后进程退出。下载并回读 `artifacts/video-editor/45955001893/IOSPS-2026-11-27-065941.ips`，主线程 `EXC_CRASH / SIGABRT`，`_AVKit_SwiftUI` 初始化视图类型时触发 `getSuperclassMetadata` 错误。将剪辑预览改为 AppKit `AVPlayerView`，仍用同一实际合成和 `AVPlayer`。重试 [45955616291](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45955616291)（`7da23af4f4fae654235ee46a99354c6c6a294881`）。
- 2026-11-26：最终重试终态通过。回读原生窗口、工程、逐帧成片、ZIP 和真实启动文件，转为 review。自查通过，剪辑、素材、保存与许可边界及相关文档已同步，待用户评审与最终设备验收。
- 2026-11-27：按用户授权完成待评审核。复查 `artifacts/video-editor/45955616291/` 下的 `editor-reopened.png`、`editor-project.json` 与 `windows-readback.txt`，中文剪辑界面、AVPlayerView 播放条、双片段帧区间恢复、2.000 秒／60 帧 MP4 与 AAC 音轨切点及随包 NovaCut MIT 许可均核验无误。自查通过，状态改为 `done`（已解锁 M6 后续卡 T-0603–T-0606 依赖）。
- 2026-12-02：全仓开源复用与易用性审计对齐记录（维持本卡历史 `done` 证据）：本卡仅接入了 NovaCut 底层合成导出子集，前端手搓了无可视化时间轴、需手填 30fps 帧号数字且拒绝手机可变帧率（VFR）视频的极简表单 `VideoEditorView.swift`，偏离了「直接使用开源项目完整改造并适合新手上手」的要求。现已制定 [NovaCut 完整剪辑工作区恢复与易上手改造计划](../docs/workflow/novacut-restoration-plan.md)，通过 `T-0608 → T-0603–T-0606 → T-0609` 直接接回固定上游 NovaCut `src/ui/` 完整可视化多轨时间轴工作区、100% 改为简体中文、完成新手顺手特化，并在 `T-0609` 物理删除旧手搓 `VideoEditorView.swift`。
