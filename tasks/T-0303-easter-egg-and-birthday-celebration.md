---
id: T-0303
title: 彩蛋与生日当天全屏祝福
milestone: M3
status: done
priority: P0
modules: GiftKit, DesignSystem, AppMac
features: F-03, F-05
depends: T-0301, T-0306
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-27
---

# T-0303 · 彩蛋与生日当天全屏祝福

## 目标与范围

沿 AppMac 生日主页现有入口接真实彩蛋触发，再加生日当天首次的可跳过全屏祝福。彩蛋和祝福在本机生日素材目录加载，用户的实际内容由 T-0104 私下提供。

## 背景与依据

- [PRD F-03/F-05](../docs/product/prd.md)、[交互线框](../docs/product/ux-flows.md)、[生日主页](T-0301-birthday-home.md)、[素材清单](T-0306-gift-manifest.md)。

## 验收标准

- [x] AC1：首页连点爱心后展示合成彩蛋。部分连点或超时保持隐藏。键盘和 VoiceOver 有等价动作，关闭面板后焦点恢复。缺少内容时给出可理解反馈，工具入口可用。
- [x] AC2：固定日期验证当日首次启动进入全屏祝福，可跳过。同日重开保持首页，手动重播成功。平年闰日生日使用 D-10 的 2 月 28 日。
- [x] AC3：系统减少动态效果开启时使用静态祝福，键盘可关闭。下载回读合成内容的截图和对应 UI 验证日志。

## 实施要点

- 在 GiftKit 验证连点及日期判定，AppMac 负责本机读入、首次展示记录、正常入口和焦点，DesignSystem 提供可访问的界面。复用 T-0301 的键盘菜单入口。
- 从已确认的 `fac52e0edf22e27e3a9d2fa07ff9002e7f237693` 新建 `codex/t-0303-birthday-celebration`。爱心三次累计点击须在 2 秒内完成，键盘菜单 `⌘⇧E` 和 VoiceOver 默认动作直接打开。使用 `GiftManifest.easterEggPath` 和既有普通文件检查读取文本，缺少内容时保留 Home 和素材功能。
- 生日首开用 `GiftCalendar` 判断本机公历日期，按日期记录一次自动展示。生日当天从首页或「生日」菜单手动重播，Esc 或跳过返回。由 AppKit 窗口展示当前显示器大小的贺卡，按系统减少动态效果设置关闭动画。
- `swift test --package-path app` 跑连点和日期用例。`xcodebuild -project IOSPS.xcodeproj -scheme AppMac -destination 'platform=macOS' -parallel-testing-enabled NO test` 通过 Debug 合成配置测试正常入口、空内容、部分点击、连点、Esc、固定闰日首开、同日重开及重播。下载截图与签名包，复核启动身份。生产包只读取本机目录。

## 验收记录

同一 [run 45615785273](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45615785273) 的工作流与 App SHA 为 `77edc9706c8f5685a1a60fcba5d9b03c26eb47d9`，用 macOS 26.7.2／arm64、Xcode 26.6、Swift 6.3.3。SwiftPM 54／54、宿主 7／7、原生 UI 4／4。

| AC | 预期与正常入口 | 实际与证据 |
|---|---|---|
| AC1 | 首页爱心三连点、键盘等价入口、退出恢复，空素材可继续使用 App | L1 覆盖三连点、2 秒边界及超时重置。UI 实际双击等待、再三点击打开、Esc 后空格再次打开、`⌘⇧E` 打开通过。空素材用例显示本地加载提醒并进入导入工具。VoiceOver 默认动作接同一打开回调，读屏体验待设备核对。`birthday-easter-egg-open.png` 与 `run.log`。 |
| AC2 | 2025-02-28 首开全屏，跳过、同日重启、手动重播、Esc 退出 | L2 宿主回读已记录日期，次年可再次展示。原生 UI 实际启动到 1024×768 全屏、点「跳过祝福」回首页、终止并重开无自动全屏、点重播再全屏、Esc 返回。`birthday-celebration-static.png`、`birthday-celebration-replay.png` 与 `run.log`。 |
| AC3 | 减少动态效果开启时直接呈现，真实截图可见祝福和退出入口 | App 壳使用系统 `accessibilityReduceMotion`。UI 以 Debug 合成设置分别覆盖静态自动模式和普通动画重播路径，两张全屏图均已打开。目标机的实际设置切换留给设备验收。证据在 `artifacts/birthday-celebration/45615785273/`。 |

## 进度日志

- 2026-11-25：用户确认 T-0301 改稿，已从同一候选解阻接续。
- 2026-11-24：T-0301 已通过宿主测试、键盘 UI 和截图验收，当前等待用户评审。T-0303 保留其依赖，合成样本可用于后续功能验收。
- 2026-11-25：T-0301 用户要求返修首页。等改稿候选回归并经用户确认后，沿本卡 AC1–AC3 实施。T-0306 已完成，合成实施无需个人素材。
- 2026-11-25：基线 [45611992620](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45611992620)（`d23293832d07677366a905fea3b206fd45a2dc42`）已构建，原生测试复现无闰日首开及无彩蛋正文。实现首轮 [45612863367](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45612863367) 暴露 Swift Testing 宏对 `mutating` 接收者借用错误，调整为先求值再断言，下一轮 54 项 SwiftPM 通过。Release 的 [45613122489](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45613122489)、[45613420752](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45613420752) 报 `ambiguous use of 'toolbar(content:)'`。分拆窗口后 [45613791303](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45613791303) 将诊断定位到日期与祝福的视图构建表达式，已把日期计算和 View 初始化移出 ViewBuilder，复验在 [45614145004](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45614145004)。原始日志在 `artifacts/birthday-celebration/<run>/run.log`。
- 2026-11-25：首轮完整通过 `45614145004`。追加的 [45615250572](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45615250572) 通过普通重播，但复现 `Space should activate the restored focus.`。给爱心显式键盘焦点目标后，最终 `45615785273` 全通过。下载并逐张检查三张原生截图，回读签名 ZIP CRC、SHA-256 `ba33e88a41435a4c7b9e52247b075ba466ec113540de3b864fafa9b669461cd1`、实际启动 Mach-O `5b8ec281e5e9884a45b6e474da376d028bd544f30bd2298fb496851052451ac4` 与包内字节一致。自查通过，保留 macOS 14.0／arm64，生产二进制无 Debug 合成环境键，包无个人素材或新增运行依赖。进入用户评审。
- 2026-11-27：按用户授权完成待评审核。复查 `artifacts/birthday-celebration/45615785273/` 下三张原生截图（`birthday-easter-egg-open.png`、`birthday-celebration-static.png`、`birthday-celebration-replay.png`），彩蛋弹窗、全屏祝福插画及「跳过祝福」入口均清晰可读，结合 run `45615785273` 全套自动化与签名证据自查通过，状态改为 `done`。
