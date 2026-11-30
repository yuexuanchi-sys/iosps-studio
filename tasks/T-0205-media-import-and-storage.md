---
id: T-0205
title: MediaIO 导入与缩略图
milestone: M2
status: done
priority: P0
modules: AppMac, MediaIO
features: F-06
depends: T-0201, T-0207
verify: L0,L2
owner: AI
updated: 2026-11-25
---

# T-0205 · MediaIO 导入与缩略图

## 目标
把 Finder 选择或拖放的媒体变成本地库引用，提供可显示的缩略图。草稿存储单独在 [T-0206](T-0206-file-draft-store.md) 验收。

## 背景与依据
- [PRD F-06 与 F-14](../docs/product/prd.md)、[模块卡](../docs/architecture/modules.md)、[T-0204](T-0204-birthday-core-projects-and-history.md)。

## 范围
接入 macOS 文件选择和拖入，利用 [T-0207](T-0207-local-media-library.md) 的素材库和缩略图。在同一批次处理中反馈逐项结果；用全部目标格式验证端到端导入。

## 验收标准
- [x] AC1：常见 JPEG/PNG/HEIC/MOV/MP4 加载成功，混合批次逐项报告结果，源媒体保持只读。
- [x] AC2：CI 固定样本验证照片方向／色彩和视频缩略图；原 AC2 的草稿原子替换和解码失败测试见 T-0206 的 AC2/AC3。
- [x] AC3：当前候选完成 Finder 选取、拖放和权限反馈的云端原包验证。2026-11-25 用户接受目标 Mac 默认可用，以该证据关闭当前卡。实际目标机回归归最终交付 T-0803 AC3。

## 实施要点

- AppMac 正常启动仍打开生日主页，从工具栏进入共享素材页。系统文件选择和 Finder 文件 URL 拖放进入同一 `MediaLibrary.importFiles` 调用链。采用系统 Application Support 目录。返回首页后保留当前会话结果，磁盘媒体继续用现有 UUID 寻址。
- 文件：`app/Apps/Mac/`（入口、会话、素材页、文案）、`app/project.yml`（链接 MediaIO）、`app/Tests/AppMacTests/` 与 `app/Tests/MediaIOTests/`（宿主用例及共享合成样本）。
- AC1：`xcodebuild -project IOSPS.xcodeproj -scheme AppMac -configuration Debug -destination 'platform=macOS' -parallel-testing-enabled NO test`。预期混合批次保持输入顺序，五种有效文件各自发布，坏文件、不可读和不支持文件逐项反馈，源与副本回读字节一致。补测空输入、取消、重试与 UUID 重开。
- AC2：`swift test --package-path app --filter MediaLibraryTests` 和上述宿主用例。预期 PNG 横向 512×256，JPEG、HEIC、MOV、MP4 正向 256×512，均有 Display P3 profile。
- AC3：在目标 Mac 从主窗口工具栏进入「导入素材」，先通过系统选择器导入一项合成素材，再按 `⌘⇧I` 打开选择器并按 `Esc`。预期保留原条目的文案和缩略图，重新打开后能多选导入五种格式。通过 [清单 B](../docs/workflow/mac-target-acceptance.md) 保存混合拖放、读取失败与重试、页面往返和焦点证据，附机型、系统版本及候选身份。
- 受用户补测请求，在 `codex/t-0803-ci-self-test` 的 `app/Tests/AppMacUITests/`、`app/Tests/ReleaseCandidateFixtures/` 和 `.github/workflows/ci.yml` 运行实包 UI 自测。XCUITest 从 T-0801 原 ZIP 解包路径进入生日页、素材页、系统选择器及 Finder，校验实际运行的 Release 文件和列表结果。runner 单独回读合成素材副本。验收参考 T-0803 的 `xcodebuild` 命令、附件和原始日志。
- 素材导入入口供两套编辑器共享。导入结果属于本地素材库，回忆登记由照片工程的成功保存触发，见 [T-0302](T-0302-edited-photo-memories.md)。

## 验收记录

| AC | 预期 | 实际结果 | 环境 | 命令或 run ID＋SHA | 证据路径 |
|---|---|---|---|---|---|
| AC1 | 五格式有效项保留，错误逐项报告，原件不变 | 5 成功、3 逐项失败；原件与副本字节一致，支持 UUID 重开；取消及重试通过 | macOS CI arm64 | [44932783675](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44932783675)，`5c376a9e769c0dd1d04283d12ebec96041d4d48b`，AppMac host 3/3 | `artifacts/media/44932783675/run.log`，`testMixedMediaBatchPublishesReadableCopiesAndOrientedThumbnails`、`testCancellationKeepsPriorResultsAndAllowsRetry` |
| AC2 | 方向、尺寸和 Display P3 正确，视频可取预览帧 | 五张合成缩略图回读通过。PNG 512×256，其余 256×512，均有 Display P3 | macOS CI arm64 | 同 run 和 SHA，`swift test --package-path app` 48/48，AppMac host 3/3 | 同日志，`supportedFormatsPublishOrientedDisplayP3Thumbnails` 及混合批次宿主用例 |
| AC3 | 原生系统选择、Finder 多文件拖放、权限失败及恢复，键盘可达 | 同一签名 ZIP 的云端真实 App 通过文件选择、`Esc` 保留结果、五格式重试、混合拖放 5 成功／2 失败和 `chmod 000` 读取失败后恢复同一文件。云端用鼠标进出工具栏，选择和取消使用键盘快捷键。目标机的这些操作、焦点与系统权限提示待记录 | GitHub macOS 15.8.2／arm64 虚拟机，Xcode 16.4；目标 M 系列 Mac 待测 | [45602236677](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45602236677)，App `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`，工作流 `3bac9b7ddfd4ffcf5f41993ae332a891af0ca826`。目标机执行[清单 B](../docs/workflow/mac-target-acceptance.md) | `artifacts/release/self-test/45602236677/` 的 `run.log`、`test-summary.json`、`media-readback.txt` 和 PNG；待补设备信息、结果及合成截图 |

## 进度日志
- 2026-11-20：从看板滚动细化。
- 2026-11-20：将草稿文件持久化及其原验收要求移到 T-0206，先验证 Foundation 文件行为，T-0205 保留媒体导入、缩略图和真机验收。
- 2026-11-20：素材库、逐项结果和缩略图实现拆成 T-0207。本卡保留全部格式的集成验收和 Finder 入口。
- 2026-11-21：PRD v1.1 保留本卡为当前任务，明确素材库与已保存作品时间线的边界。
- 2026-11-21：任务分支 `codex/t-0205-media-import` 已接入正常 App 入口。首次 run 44932602041 的宿主用例因错误数组被推断为 `[Any]` 编译失败，显式类型修正后 run 44932783675 全绿。ZIP 解包和签名由 CI 校验，Windows 本地回读 ZIP，SHA-256 为 `0fde59f6b1764160ff5d0296f57a960b405c54ca662b5e9548f9235fe9252016`。已查看四张生日回归图。L4 待目标机，标 blocked。
- 2026-11-21：为目标机准备了 `artifacts/media/target-fixtures/` 的合成 JPEG、PNG、MOV、MP4、坏 PNG 与不支持格式。目标 Mac 可用 `sips -s format heic landscape.png --out landscape.heic` 补一个 HEIC 样本。精确 HEIC 方向由本卡的合成宿主用例覆盖。
- 2026-11-24：把六份合成文件打包到 `artifacts/media/target-fixtures.zip` 并回读通过。目标机选择及拖放时核对成功／失败逐项反馈、取消后列表及返回首页的状态。记录测试候选 SHA、机型和系统版本。
- 2026-11-24：目标机验收可使用 T-0801 的新包 `artifacts/release/45428067451/IOSPS.app.zip`，候选 `52a41a8b14fda7ea614e3c64b0ae9f1c7c84396e`。CI 回归已通过，本卡 AC3 仍需目标 Mac 的实际操作。
- 2026-11-24：当前 ZIP、合成包和权限用例已整理到[目标 Mac 清单 B](../docs/workflow/mac-target-acceptance.md)。再次回读 ZIP，并解码素材包的两张有效图片和两段视频。当前环境为 Windows，尚无目标 Mac 的 Finder、键盘及权限证据，AC3 继续 blocked。
- 2026-11-25：核实 release 自测日志、附件与磁盘读回。Finder 选择导入一张后取消保留一条，多选成功后共六条，往返页面仍为六条。拖入七项后保留五种有效文件与两条独立失败，拒绝读取时增添失败条目，恢复权限并再次拖同一 PNG 后导入成功。测试合计发布 12 份原件和 PNG 预览，原件内容与合成输入一致。AC3 仍等目标 Mac，T-0602 继续等待本卡。
- 2026-11-25：接续复核两个 ZIP 的 SHA-256 和 CRC、原包内 Mach-O 与云端实际启动哈希。证据仍对应同一候选和 macOS 虚拟机。本轮未收到目标设备清单 B 结果，AC3 继续等待 L4。
- 2026-11-25：确认现有 B 用例仍可用原签名包完成。A 已补运行进程实际路径及哈希采证和最小回传说明。AC3 等设备回传。目标机 B 通过后解锁 T-0602，并满足 T-0401 的素材前置。
- 2026-11-25：用户明确确认当前目标 Mac 事项「默认可以使用，这一条通过」。按该验收决定以同签名候选云端自测 [45602236677](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45602236677) 关闭 AC3。实际环境仍是 macOS 虚拟机。本卡通过，T-0602 解锁，T-0401 的素材前置满足，最终候选仍按 T-0803 AC3 回归。
