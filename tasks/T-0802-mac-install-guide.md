---
id: T-0802
title: Mac 图文安装说明
milestone: M8
status: done
priority: P0
modules: docs
features: none
depends: T-0801
verify: L0,L3
owner: AI
updated: 2026-11-24
---

# T-0802 · Mac 图文安装说明

## 目标与范围

让收到 `IOSPS.app.zip` 的朋友能核对包、通过访达安装，从「应用程序」打开和重开，并在遇到常见提示时判断下一步。

## 背景与依据

- [T-0801 签名候选](T-0801-mac-release-zip.md)、[ADR-0003 平台](../docs/decisions/ADR-0003-target-platform.md)、[ADR-0005 分发](../docs/decisions/ADR-0005-distribution.md)、[PRD 安装基线](../docs/product/prd.md#5-质量基线)。
- [Apple 安全打开 App 指引](https://support.apple.com/zh-cn/102445)、[Apple 解压 ZIP 指引](https://support.apple.com/guide/mac-help/zip-and-unzip-files-and-folders-on-mac-mchlp2528/mac)。

## 验收标准

- [x] AC1：图文说明覆盖系统和芯片检查、可信来源及 SHA-256、解压、移到「应用程序」、首开与重开。候选文件名和摘要与实际下载包一致。
- [x] AC2：结合 Apple 官方流程，给出仅针对单个 App 的首开步骤，以及哈希不符、损坏、无法验证开发者、缺少「仍要打开」及同名旧版时的处理。
- [x] AC3：说明用实际 App 截图标明打开后的识别步骤。截图来自相同源码候选，路径可解析，图中文案与正常菜单入口吻合。随包说明可作为单个 HTML 离线查看。

## 实施要点

- 假设：继续采用 D-03 的免费 M-0。给朋友看的说明与用于记录真机结果的清单各自可打开。首次安装和离线运行的 L4 由 T-0803 执行。
- 影响 `docs/workflow/mac-install-guide.md`、`docs/workflow/images/iosps-about.png`、文档索引、分发 ADR，以及 STATUS、BOARD 和 HANDOFF。
- AC1：`Get-FileHash -Algorithm SHA256 -LiteralPath 'artifacts/release/45428067451/IOSPS.app.zip'`、`python -m zipfile -t artifacts/release/45428067451/IOSPS.app.zip`、`python artifacts/release/readback.py artifacts/release/45428067451/IOSPS.app.zip`。预期文件与说明中 SHA-256 一致，CRC、arm64、macOS 下限和签名标记符合 T-0801。检查双击 ZIP、安装位置和重开按实际步骤排序。
- AC2：逐项对照本卡所引 Apple 支持页面与 ADR-0005，再执行 `python tools/check_repo.py`。预期步骤含首次尝试打开后的「隐私与安全性」入口及单 App 确认，异常情况有处理路径，L0 为 0 error。
- AC3：打开下载的 `license-window/about-licenses.png` 与说明随附图，比较两图 SHA-256，查看同 run UI 附件清单，再与 `app/Apps/Mac/IOSPSApp.swift` 菜单核对。用 Windows 上的 `markdown_it` 从同一说明导出 HTML，内嵌原图并回读。预期截图清楚显示「关于 IOSPS」「许可与致谢」，HTML 不依赖相邻的文件。

## 验收记录

| AC | 预期 | 实际结果 | 环境 | 命令或 run ID＋SHA | 证据路径 |
|---|---|---|---|---|---|
| AC1 | 文档与包体、系统要求及 SHA-256 一致 | ZIP 235275 字节，SHA-256 与说明及随包摘要相同，CRC 通过。Mach-O arm64、最低 14.0、ad-hoc 签名，无 XML／DER 权限槽，原文许可齐全。CI 解包严格验签通过 | Windows 11 本地，macOS 15.8.2 arm64 CI | `Get-FileHash -Algorithm SHA256`、`python -m zipfile -t`、`python artifacts/release/readback.py artifacts/release/45428067451/IOSPS.app.zip`；[45428067451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45428067451)，App `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`，工作流 `ff9aac1a9e8a98e0afc96a955f15ced617b9beb0` | [图文说明](../docs/workflow/mac-install-guide.md)，`artifacts/release/45428067451/` 下 `install-guide-checks.txt`、`run.log`、`build-target.txt` |
| AC2 | 首开与异常分支有明确操作，与 Apple 指引及 ADR 一致 | 对照官方中文流程及解压指引。说明包含单 App 确认、无法覆盖时联系发送者或管理员、损坏和哈希不符时停止。L0 0 error、2 条已有评审依赖 warning | Windows 11，Apple 支持页面 | `python tools/check_repo.py`、`git diff --check`，候选 `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e` | 同一说明及其中的官方步骤链接 |
| AC3 | 同源真实截图可识别，HTML 可离线打开 | 实际 App UI 附件与说明内图精确相同，620×460 PNG。打开原图和 Windows Edge 渲染截图，确认说明标题、正文、校验值与插图完整可读。HTML 回读证实 PNG 内嵌且正文无外部资源请求 | 同 run 的 macOS UI 测试、Windows 11／Edge | 45428067451 和同一 App、工作流 SHA；`markdown_it`、HTML 解析与 Edge `--headless=new --screenshot` | `artifacts/release/45428067451/` 下 `license-window/manifest.json`、`install-guide-checks.txt`、`mac-install-guide.html`、`install-guide-preview.png` |

## 进度日志

- 2026-11-24：从看板细化，复用 T-0801 已验签和回读的候选。
- 2026-11-24：自查通过。文档及单文件版本已回读和打开。只复用本项目 UI 的合成证据，保留原有许可信息，无新增运行依赖。索引与 ADR 已同步。首开、权限提示和离线体验转给 T-0803 在目标 Mac 验证。
