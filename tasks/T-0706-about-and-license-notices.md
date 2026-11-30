---
id: T-0706
title: 关于及开源许可致谢
milestone: M7
status: done
priority: P0
modules: AppMac, Assets
features: F-26
depends: T-0201
verify: L0,L2,L3
owner: AI
updated: 2026-11-27
---

# T-0706 · 关于及开源许可致谢

## 目标与范围

在 AppMac 标准菜单下提供「关于 IOSPS」窗口，离线显示本次构建所用项目的来源、许可原文和版权声明。

## 背景与依据

- [PRD F-26](../docs/product/prd.md)、[许可登记](../app/Resources/LICENSES.md)、[验证矩阵](../docs/workflow/verification.md)。

## 验收标准

- [x] AC1：从正常 App 菜单打开关于窗口，键盘可以选择条目，许可原文可阅读和复制。
- [x] AC2：当前依赖、来源、版本和许可准确。CI 回读签名包内登记及原文，无隐私文件或外部运行时依赖混入。

## 实施要点

- 假设：目前分发包使用 Apple 系统框架，感谢页也列出三项经固定版本的打包工具。保留其上游原文，清楚标识用途和是否随包运行。
- 在 `app/Apps/Mac/` 接标准菜单和窗口，在 `app/Resources/Notices/` 放登记及文本，`app/project.yml` 接资源。应用使用相同本地资料进行显示和宿主验证。
- AC1：AppMac scheme UI 测试启动应用，从菜单打开关于，键盘换条目并验证可取得文本。AC2：核查上游固定版本、`xcodebuild ... test`、回读 CI 签名 ZIP 对照登记和原文字节。
- AC1 补证：从 T-0801 原 ZIP 启动已签名 Release，核对进程路径和 Mach-O 哈希，打开关于窗口、用键盘切换到第二项、选取正文并按 `⌘C`。用 `NSPasteboard` 回读预期许可文本，同时保存选区截图。使用隔离自测工作流的 `license_copy_only` 模式，沿用同一候选已有的其余证据。

## 验收记录

| AC | 预期 | 实际结果 | 环境 | 命令或 run ID＋SHA | 证据路径 |
|---|---|---|---|---|---|
| AC1 | 正常应用菜单、键盘换项、可选中的完整许可原文 | UI 从「关于 IOSPS」打开窗口，方向键和回车选第二项，辅助功能读取到对应版权。截图已查看，包含版本、MIT、来源入口及可滚动原文 | macOS CI arm64 | [45417797651](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45417797651)，`974a0e57ec21b2e0265dc431c5237e3e8db8a284`，`xcodebuild … test` | `artifacts/licenses/45417797651/license-window/about-licenses.png` 和同目录级 `run.log` |
| AC1 补证 | 选中随包许可正文并用 `⌘C` 复制 | 原签名 Release 的 About 菜单及键盘换项通过，选取第二项正文的 MIT 标题。剪贴板计数变化，回读 `The MIT License (MIT)`，1/1 通过，0 跳过 | macOS 15.8.2／arm64 虚拟机、Xcode 16.4、Swift 6.1.2 | [45607676249](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45607676249)，工作流 `7fbb63f4184eecbae0186e4c6c19a74d9e613b75`，App `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`。`xcodebuild` 只跑 `ReleaseCandidateUITests/testCopiesDisplayedLicenseText` | `artifacts/licenses/45607676249/` 的 `run.log`、`test-summary.json` 及 `attachments/` 的选区 PNG 和剪贴板 TXT |
| AC2 | 三项固定来源和许可文字确实随签名包可离线读取 | 宿主能从主包读取全部条目，ZIP 校验值及完整性通过，Windows 回读清单和三份许可与版本库逐字节一致。仅打包含公开来源的文本 | 同一 macOS CI；Windows ZIP 回读 | 同 run 与 SHA，`LicenseNoticeTests`、`Get-FileHash`、Python `zipfile` | 同一 CI 证据目录的 `IOSPS.app.zip`，包内 `Contents/Resources/Notices/` |

## 进度日志

- 2026-11-24：从看板细化。主线剪辑和修图等待外部前置时独立实现此入口。
- 2026-11-24：宿主资源验证通过后，定位 UI 证据的两个问题：原生菜单用其界面名称定位；可选许可正文由辅助功能 `value` 公开，原生选项变更后等待文本刷新。失败日志为 45416121494、45416738430、45417222805。修正后 45417797651 全流程成功。自查通过，无新增运行依赖。
- 2026-11-25：原测试覆盖 AX 读取，追加真实选区、`⌘C` 和系统剪贴板回读。首次派发 `45607488571` 落到旧工作流 SHA `3bac9b7ddfd4ffcf5f41993ae332a891af0ca826`，已取消并核对终态。核对远端引用后专项 `45607676249` 通过。实际启动 Mach-O SHA-256 为 `344b4461a3646b21de46bef1b217a3def8355aaed6603a905583672311c6d208`。已打开选区图和剪贴板 TXT，自查通过，回到用户评审。
- 2026-11-27：按用户授权完成待评审核。复查 `artifacts/licenses/45417797651/license-window/about-licenses.png` 及剪贴板补证 run `45607676249`，关于窗口中文排版、组件切换、许可原文展示与 `⌘C` 复制回读均完整通过。自查通过，状态改为 `done`。
