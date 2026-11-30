---
id: T-0301
title: 主线生日主页祝福与彩蛋入口
milestone: M3
status: done
priority: P0
modules: GiftKit, DesignSystem, AppMac
features: F-01
depends: T-0203, T-0305
verify: L0,L2,L3
owner: AI+用户
updated: 2026-11-25
---

# T-0301 · 主线生日主页祝福与彩蛋入口

## 目标

在主线 AppMac 的正常启动页显示祝福，并给 T-0303 提供可访问的彩蛋入口。日期信息作为有数据时的补充，保留 macOS 14.0。

## 背景与依据

- [产品需求](../docs/product/prd.md)、[易用性原则](../docs/product/ux-principles.md)、[生日日期逻辑](T-0305-gift-calendar.md)、[快照验证](T-0203-mac-snapshot-pipeline.md)。
- [隔离原型界面](T-0009-compositor-prototype-gift-interface.md) 提供三种外观的运行证据。

## 验收标准

- [x] AC1：从 AppMac 正常启动，GiftKit 计算日期、倒计时、年龄和相识自然日。合成测试覆盖生日当天、缺失日期和 2 月 29 日。
- [x] AC2：主线 CI 输出浅色、深色和放大字号 PNG，下载后核对文字、缩放和键盘可达性。2026-11-25 用户确认改稿通过。
- [x] AC3：正常启动直接展示文字祝福，彩蛋入口支持键盘焦点。缺少个人内容时以合成数据验收，工具模块仍可进入。彩蛋内容和触发逻辑由 T-0303 验收。2026-11-25 改稿客观复验见下表。

## 实施要点

- AppMac 注入本地生日祝福与可选日期，DesignSystem 接收渲染所需值。实际祝福由 T-0104 提供。T-0302 的作品时间线独立生成。
- 在 `app/Apps/Mac/` 接入口，在 DesignSystem 更新生日页与快照，在 AppMac 宿主测试固定日期。预期 `swift test --package-path app` 和 AppMac scheme 测试零失败，三种尺寸与样式的 PNG 可回读。
- 假设：已安装 App 从自己的 Application Support 下的 `content/private/` 读取本地 v1 清单。文件和子目录须为常规本地路径，素材校验失败时保留会话中上次成功版本，可从「生日」菜单重试。无素材时显示通用祝福。
- AC1：`swift test --package-path app`、`xcodebuild -project IOSPS.xcodeproj -scheme AppMac -destination 'platform=macOS' -parallel-testing-enabled NO test`。预期合成清单正确计算闰日生日、倒计时、相识天数，缺字段隐藏，错误清单重试后恢复。
- AC2：复用 `BirthdaySmokeSnapshot --variants` 生成三个合成状态，预期文案和指标完整、深浅配色及 44pt 放大标题可读。下载三张图，并结合 AppMac UI 键盘用例核对。
- AC3：AppMac UI 测试从正常启动检查祝福和可聚焦按钮，使用 ⌘⇧E 激活彩蛋入口，关闭提示后打开共享素材页。实际彩蛋触发和内容归 T-0303。
- 2026-11-25 评审改稿：在现有暖色纸相册参考内制作首页贺卡，使用静态生日主视觉与清晰的祝福和操作区域。复用原生日配置、日期逻辑和可访问彩蛋按钮。默认窗口、浅色、深色、放大字号与长祝福都须回读。改稿另建候选，现有 T-0803 A／B 包继续按既定身份采证。
- 改稿步骤：从 `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e` 建独立任务分支。先在 `BirthdayHomeUITests` 增加正常启动的祝福和全窗口截图断言。`BirthdayGreetingView` 与该模块的资源目录承载贺卡排版和原创插画，使用可读的常规控件和滚动降级。常规 macOS CI 验证宿主和快捷键回归，快照生成器补窄窗及长文案检查，下载实际窗口和签名包回读。美术评审针对这份新证据。

## 验收记录

| AC | 预期 | 实际结果 | 环境 | 命令或 run ID＋SHA | 证据路径 |
|---|---|---|---|---|---|
| AC1 | 合成祝福和公历指标可读；缺字段隐藏，失败保留上一版 | 闰日平年 2 月 28 日计为生日，年龄 25，相识 1 天。前一天倒计时为 1。覆盖无配置、非法文件路径、有效重载 | macOS 26 arm64，Swift 6.3.3 | [44935080119](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44935080119)，`5a7f38c5e23715616ac6d1d01cbddf097a4e938f`，SwiftPM 48/48，宿主 5/5 | `artifacts/birthday/44935080119/run.log`，`BirthdayHomeSessionTests` |
| AC2 | 三种生日快照清晰，文字完整，键盘能进入彩蛋入口 | 已查看 1280×800 的三种快照及 720×480 冒烟图。标题放大、深浅外观、祝福、日期及按钮均可辨读 | 同一 macOS CI；Windows 逐图回读 | 同 run 和 SHA，`swift run --package-path app BirthdaySmokeSnapshot --variants <目录>`；键盘证据见 AC3 | `artifacts/birthday/44935080119/snapshots/` 与 `birthday-smoke.png` |
| AC3 | 正常启动显示通用首页，彩蛋入口可由键盘打开并可返回工具 | XCUITest 从 App 启动找到首页及可用按钮，注入 ⌘⇧E 打开提示，关闭后打开素材页。目标机 Tab 焦点外观可随设备验收补录 | 同一 macOS CI，实际 AppMac UI | 同 run 和 SHA，`xcodebuild -project IOSPS.xcodeproj -scheme AppMac -destination 'platform=macOS' -parallel-testing-enabled NO test`，UI 1/1 | 同日志，`testAppStartsOnBirthdayHomeAndKeyboardOpensEasterEggEntry`；已下载签名 ZIP |
| 改稿 AC1 | 日期和原祝福配置继续通过，缺配置显示本地化通用祝福 | SwiftPM 52/52、宿主 6/6；实际启动出现标题及正文祝福 | macOS 26.7.2／arm64，Xcode 26.6、Swift 6.3.3 | [45609634987](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45609634987)，App 与工作流均为 `fac52e0edf22e27e3a9d2fa07ff9002e7f237693` | `artifacts/birthday/45609634987/run.log`、`birthday-home.png` |
| 改稿 AC2 | 贺卡插图、完整祝福、大字号和深色，窄窗可阅读 | 默认 720×480 实际窗口采用左右排版。三种 1280×800 快照均清晰，430×720 窄窗改为上下排版，长祝福全文及按钮可见。客观检查完成，等待用户审美评审 | 同 macOS runner 和 Windows 逐图审读 | 同 run 与 SHA，`swift run --package-path app BirthdaySmokeSnapshot --variants <目录>` | 同目录 `birthday-home.png` 和 `snapshots/` 下的 `birthday-light.png`、`birthday-dark.png`、`birthday-large.png`、`birthday-narrow.png` |
| 改稿 AC3 | 真实启动可见祝福，快捷键打开彩蛋入口，关闭后可到工具；签名评审 ZIP 可启动 | Debug XCUITest 的祝福、可操作按钮、`⌘⇧E`、关闭提示并进入素材通过，UI 2/2，0 跳过。另将签名 ZIP 解包执行 `open -n`，`lsof` 和哈希确认实际运行同一 Release 二进制。目标机键盘焦点按 L4 清单补 | 同 macOS runner 的 Debug UI 和独立签名 Release，Windows 包体回读 | 同 run 与 SHA，`xcodebuild … -parallel-testing-enabled NO test`；Release Mach-O `035513c3df2b6f59b5dbf37cce53f8e90376dedc3b1b3957d76ec64427f0e405` | 同目录 `birthday-control/manifest.json`、`run.log`、`launched-executable.txt`、`IOSPS.app.zip` |

## 进度日志

- 2026-11-25：用户回复「这版的生日首页可以的通过」，对应 [45609634987](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45609634987) 的 `fac52e0edf22e27e3a9d2fa07ff9002e7f237693`。AC1–AC3 的原证据仍有效，本卡完成，T-0303 从该候选接续。
- 2026-11-21：从看板细化，等待 T-0203 快照基础。
- 2026-11-21：T-0203 快照已验收。首页优先展示祝福和彩蛋入口，日期类测试继续保留。
- 2026-11-21：`codex/t-0301-birthday-home` 接正常 App 入口。run 44934554161 的 UI 测试按键后未找到提示，改用 macOS 菜单快捷键及有标识的弹窗。run 44934804682 的键盘用例通过，快照差异检查失败；视图改为尺寸合适时直接渲染，长祝福保留滚动。run 44935080119 终态 success。
- 2026-11-24：下载、检视快照和回读 ZIP 完成，SHA-256 `403cd34dd8af3886d8927845e9167f8761c0d828079d189214571bebfcc4c56d`。自查通过，无新增第三方软件或随包私人素材，进入用户评审。个人彩蛋内容、连点触发和生日当天全屏由 T-0303 负责。
- 2026-11-24：macOS 15.8.2 的 CI 回归通过真实 App 首屏与键盘交互，已查看 `artifacts/release/45428067451/birthday-control/birthday-egg-control.png`。同环境离屏 PNG 的原生按钮是 ImageRenderer 占位，使用真实截图评估控件。浅色、深色和放大版的先前评审截图继续见原 run。
- 2026-11-25：用户认为当前首页的美术表现不足，只有生日标题和彩蛋入口。原候选 AC1–AC3 的客观记录继续可查，视觉评审已退回。改稿候选须补 AC2／AC3 的实际截图与入口回归，再提交评审，评审通过后解锁 T-0303。
- 2026-11-25：从原签名候选建立 `codex/t-0301-birthday-card`。基线 [45608310598](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45608310598)，SHA `d3220c9a9ff5dec4fd2cc6be0d7ec0ef5413b252`，成功构建后在正常 App 启动报 `The birthday card must show a wish even when personal content is missing.`。首版 [45609069227](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45609069227) 客观通过，审读实际窗口时发现 720 pt 进了紧凑布局。约束宽布局的理想文案宽度后，复验 [45609634987](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45609634987) 确认默认并排、窄窗堆叠。下载打开 5 张图，核对 Release ZIP 的 CRC、签名构建证据、插画字节和实际启动的哈希。评审 ZIP SHA-256 `428feb86b1071f6ba860c98e713b708d95f9bf40623df2d5eff6c8f666ae09ec`。自查通过。评审只使用虚构素材，资源来源已在任务分支 `app/Resources/LICENSES.md` 登记，无新增运行依赖或系统下限变化。
