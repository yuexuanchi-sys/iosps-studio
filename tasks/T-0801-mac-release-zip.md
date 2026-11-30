---
id: T-0801
title: 主线 Mac 签名与 ZIP 交付
milestone: M8
status: done
priority: P0
modules: infra
depends: T-0003, T-0202
verify: L0,L2
owner: AI
updated: 2026-11-24
---

# T-0801 · 主线 Mac 签名与 ZIP 交付

## 目标

在主线 macOS 14.0／arm64 交付链上核对每份候选 ZIP 的完整性、签名与许可。

## 背景与依据

- [分发决定](../docs/decisions/ADR-0005-distribution.md)、[主线 CI](T-0202-mac-ci-pipeline.md)、[验证矩阵](../docs/workflow/verification.md)。
- [隔离原型离线验收](T-0010-compositor-prototype-offline-movie.md) 的签名及解包检查可供复用。

## 验收标准

- [x] AC1：主线 CI 压缩实际 arm64 Release App，核对 macOS 14.0、ad-hoc 签名、精确权限、完整许可和 SHA-256。
- [x] AC2：下载候选 ZIP 后重算 SHA-256 并检查包体，CI 在解包后运行 `codesign --verify --deep --strict`。任务卡记录 SHA、run 与产物路径。

## 实施要点

- 假设：D-03 继续采用 M-0。CI 重用 T-0202 的 macOS runner 和包产物，增加部署版本与权限断言。首开、安全提示和目标机体验由 T-0802、T-0803 验收。
- 影响 `.github/workflows/ci.yml`、主线 App 签名设置和许可文档。预期主线 `xcodebuild … -configuration Release build`、解包签名和 SHA-256 比对均成功。
- AC1：对任务分支执行常规 `ci.yml`。Release 明确关闭 Xcode 基础权限注入，Debug 继续支持宿主测试。解包后用 `vtool -show-build`、`lipo -archs` 和 Info.plist 校验 14.0／arm64，以 `codesign -d --entitlements -` 校验权限为空，再以 `diff -rq` 对照包内许可和仓库版本。
- AC2：下载同 SHA 的候选 ZIP，运行 `Get-FileHash -Algorithm SHA256`、`python -m zipfile -t` 并复读 Mach-O、许可清单和原文。预期包内身份、最低系统与原文均匹配，CI 解包严格验签通过。

## 验收记录

| AC | 预期 | 实际结果 | 环境 | 命令或 run ID＋SHA | 证据路径 |
|---|---|---|---|---|---|
| AC1 | 本轮源码编译并发布 14.0／arm64 ad-hoc ZIP，权限为空、许可齐全 | 由常规验证流水线的隔离 runner 版本固定检出最终候选，SwiftPM 52/52、宿主 6/6、UI 2/2。Release 解包后通过严格验签，Mach-O 下限 14.0，签名权限为空，包内许可与源码相同 | GitHub `macos-15` arm64；macOS 15.8.2、Xcode 16.4、Swift 6.1.2 | [45428067451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45428067451)，候选 `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`，工作流 `ff9aac1a9e8a98e0afc96a955f15ced617b9beb0` | `artifacts/release/45428067451/` 的 `run.log`、`build-target.txt`、`signed-entitlements.txt` |
| AC2 | 最新候选 ZIP 下载后 SHA、CRC、包内权限与 CI 解包验签均通过 | ZIP 235275 字节，SHA-256 `e0e79c9cfef72d460d4325d94b5f4ef6829da5213c24c5f9ae7ce38787c2f0c8`。Windows 独立确认 ZIP CRC、应用 ID、arm64、最低系统、ad-hoc 标记、无 XML／DER 权限槽及四个许可文件原样存在 | Windows 本地回读与同一 macOS CI | 同 run 与候选 SHA，`python artifacts/release/readback.py artifacts/release/45428067451/IOSPS.app.zip` | 同目录 `IOSPS.app.zip`、`IOSPS.app.zip.sha256`、`windows-readback.txt` |

## 进度日志

- 2026-11-21：从看板细化，保留原分发门槛。
- 2026-11-24：预检候选 45414940236 的 Mach-O。arm64、最低系统 14.0 和 ad-hoc 标记正确，XML 与 DER 签名区仍有调试权限，XML `com.apple.security.get-task-allow = true`。沿用隔离原型的 Release 权限处理方式核验。
- 2026-11-24：`codex/t-0801-mac-release` 的 `f5aca7b2c97b2b4f378c3611de525e0aa6862c9f` 仅在 Release 关闭基础权限注入，并增加解包后部署、权限及许可检查。常规 [45418693995](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45418693995) 因托管 runner 多次未接单而失败，构建未启动，注解在 `artifacts/release/45418693995/annotations.json`。隔离备用 `codex/t-0801-release-xcode27`（工作流 SHA `80e94416b534564b71eea37a64162503f73b4565`）固定检出同一候选，run [45420468781](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45420468781)。
- 2026-11-24：备用运行到达相同失败终态，GitHub 注解确认未分配托管 runner。YAML、打包脚本语法与仓库检查通过；L2 权限复验和 ZIP 回读保留，任务标 blocked。
- 2026-11-24：标准运行 45418693995 第 2 次排队。改用隔离 `macos-15`，run 45426551678 在 Release 构建和宿主测试后定位到工具栏按钮的 AX 父子节点共用标识。限定测试查询到主窗口工具栏，保留点击后出现 Finder 选择入口的断言。run 45427207559 全绿并回读签名包，随后取消仍排队的旧候选重跑。状态和证据已落盘。
- 2026-11-24：最终 run 45428067451 通过，补采真实 App 的生日按钮与关于窗口并查看。macOS 15 离屏生日快照中系统按钮位置出现 ImageRenderer 占位，真实控件截图和交互通过。自查通过，无新增运行依赖。本卡两项验收完成，真机首开在后续卡验收。
- 2026-11-24：接续复核了终态、实际 checkout SHA、解包验签、两个 ZIP 的哈希和回读。重新打开生日按钮及随包许可的真实 App 截图。Windows 回读证据补充在 `artifacts/media/target-readiness-2026-11-24.txt`。原签名候选用于 T-0803 的隔离 CI 自测及目标 Mac 采证。
