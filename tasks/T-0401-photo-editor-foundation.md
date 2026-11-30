---
id: T-0401
title: 照片编辑底座接入、工程保存与恢复
milestone: M4
status: done
priority: P0
modules: ImageEngine, BirthdayCore, MediaIO, AppMac
features: F-14
depends: T-0204, T-0205, T-0206
verify: L0,L2,L3
owner: AI+用户
updated: 2026-11-28
---

# T-0401 · 照片编辑底座接入、工程保存与恢复

## 目标与范围

按 [ADR-0007](../docs/decisions/ADR-0007-open-source-editor-reuse.md) 接入经验证并获准迁移的编辑器。用正常入口跑通选图、预览、已有编辑能力、保存与重开，并为 [T-0302](T-0302-edited-photo-memories.md) 提供成功保存的工程引用。其余修图能力沿 T-0402 至 T-0408 交付。

## 背景与依据

- [D-12](../STATUS.md)、[T-0008 派生构建](T-0008-compositor-integrated-prototype.md)、[T-0009 完整编辑流程](T-0009-compositor-prototype-gift-interface.md)、[PRD F-14](../docs/product/prd.md)、[模块边界](../docs/architecture/modules.md)。

## 验收标准

- [x] AC1：获得 D-12 的正式接入与部署确认。记录采用底座、固定版本、许可登记、主线最低系统和实际 CI 编译目标。已固定接入 MIT Compositor `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2`（版权 `Copyright (c) 2026 Wonder Assembly LLC`）至 `app/ImageEngine/Compositor/`，与 NovaCut 及 4 首原创配乐共同登记于 `app/Resources/LICENSES.md`、`app/Resources/Notices/licenses.json` 与 `app/Resources/Notices/compositor.txt`（`LicenseNoticeTests` 实证）；主线最低系统升级至 `macOS 26.0 / arm64`，CI 在 `xcode-27`（macOS 27.0.1 / Xcode 27.1 / Swift 6.4）[run 46131867442](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46131867442)（分支 `codex/t-0401-photo-editor-foundation`，SHA `81e9575861e3970a672b9e389a23a3ccf235825e`）全绿通过，独立脚本 `artifacts/photo-editor/verify_t0401.py` 核对 8.63 MB 签名 ZIP（SHA-256 `01a2dffbcd831418c6b96ab3c098a7f3b45a4208d5953822ce497da475226e17`）、`LSMinimumSystemVersion=26.0`、`minos 26.0`、`arm64`、空 Release entitlements `{}`、无 Sparkle／未核实 `.bin`／`DepthMini.mlmodelc` 及实际启动 Mach-O 哈希 `35208547a7a43c9b946179897d8b25d2f011b01a879bc86970775fbe36b39b3a` 一致。
- [x] AC2：从正常入口打开照片、进行编辑、保存工程并重启重开。编辑会话可跨模块保留，恢复最近有效草稿。验证至少 20 次可撤销提交、重做和新操作后的重做清空。[run 46131867442](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46131867442) 中 `PhotoEditingSessionTests`（3/3，含 25 步可撤销提交、22 步撤销、5 步重做、新编辑清空重做、EXIF 方向、双槽草稿恢复及主槽损坏回退备份槽）与 `PhotoEditorUITests`（1/1，主窗工具栏 `photo-editor-entry` 选图→2:1 裁剪→90° 旋转→撤销/重做→切回生日主页再返回保留会话→保存工程→未保存旋转后 `⌘Q` 退出→深色重启自动恢复草稿→重开 `.comp` 工程且原图只读）全部通过；已亲眼审视 3 张 960×640 原生截图（`artifacts/photo-editor/46131867442/photo-editor/`）。既有 61 项 SwiftPM、20 项宿主与 7 项 UI 全绿无回退、0 跳过。
- [x] AC3：上游工程格式留在适配边界，主线 App 能取得稳定工程标识与可重开的本地引用。成功保存有实质变化的照片工程时通知回忆登记。无实质变化的重复保存、失败、取消、草稿自动保存和单独导出均不通知。T-0302 单独验收时间线。`app/ImageEngine/Adapter/`（`PhotoProjectAdapter.swift`、`PhotoEditingSession.swift`、`PhotoCanvasView.swift`）完全隔离 `.comp` 与 `ProjectStore`，`AppMac` 仅使用 `PhotoProjectReference`（`ProjectID` + 本地 URL）与 `PhotoProjectSavedEvent`；`PhotoEditingSessionTests.testSubstantiveSaveCallbackMatrixAndReadOnlyFailureProtection` 完整验证全部 11 组通知／不通知场景与同目录暂存原子替换（只读失败保留原工程完整并可重试），为 `T-0302` 提供稳定回调契约。

## 实施要点

- 2026-11-27 用户已确认 D-12 采用**方案 A**：以 MIT Compositor（固定提交 `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2`，继承已验收原型 `t-0008-compositor-prototype` `ec71c69`）为正式基座并在其上修改融合，主线最低部署目标升级为 **macOS 26.0／arm64**（编译工具沿用 `xcode-27`）。
- **融合策略**：
  1. 以已通过全部 M2/M3/M5/M6/M7 回归的 `codex/t-0506-movie-templates-flow`（`91eebc3a9a86e3340aa2cc7ae07a11cd6aee58f1`）为基线，建立隔离工作树 `artifacts/worktrees/t-0401-photo-editor-foundation` 与分支 `codex/t-0401-photo-editor-foundation`。
  2. 将已验证的 Compositor 编辑核心（`Document/`、`IO/`、`Rendering/`、`UI/` 与 `Compositor-Bridging-Header.h`）迁入 `app/ImageEngine/Compositor/`，剔除原型壳（`CompositorApp.swift`、`ContentView.swift`、`Gift/`、`CompositorApplicationDelegate.swift`、`ProjectTabs.swift`、`ProjectWindowBridge.swift` 与 `ProjectController.exportGiftMovie`），保持离线纯净（无 Sparkle、无网络权限、无 DepthMini 下载、无 `CameraRawTables.bin` / `CameraRawShadows.bin`）。
  3. 在 `app/ImageEngine/Adapter/` 封装适配边界：`PhotoProjectReference`（`ProjectID` + 本地 `.comp` URL）、`PhotoProjectSavedEvent`（含稳定标识、时间、尺寸与扁平预览 PNG）、`PhotoContentFingerprint`（归一化清单 + 像素 SHA-256 指纹以精确判定实质变化）、`PhotoDraftRecoveryStore`（原子双槽草稿落盘与损坏回退恢复）与 `PhotoEditingSession`（`@MainActor @Observable`，向上暴露纯中文修图会话、≥ 100 步历史、保存/另存/重开、独立导出及回忆登记回调；`.comp` 与 `ProjectStore` 严守适配边界内）。
  4. 升级 `app/project.yml` 至 `macOS 26.0 / arm64`，将 Compositor 所需编译参数（`SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`、`SWIFT_COMPILATION_MODE: singlefile`、`SWIFT_APPROACHABLE_CONCURRENCY: YES`、`SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY: YES`、`SWIFT_OBJC_BRIDGING_HEADER`）仅作用于 `AppMac` 目标；为既有 `LicenseNotice` 与 `AppendVideos` 显式标注 `nonisolated`，保持 `Package.swift`（L1/L2）独立无污染；新增 `app/Config/AppMac-Info.plist` 注册 `.comp` 文件包 UTI（保持 `PRODUCT_NAME: IOSPS` 与空 Release entitlements `{}`）。
  5. 许可登记：将 `compositor-license.txt` 写入 `app/Resources/Notices/compositor.txt`，更新 `app/Resources/Notices/licenses.json`、`app/Resources/LICENSES.md` 与 `LicenseNoticeTests`，与 NovaCut 及 4 首原创配乐共同随包分发。
  6. CI 升级：`.github/workflows/ci.yml` 切至 `runs-on: xcode-27`，校验 `LSMinimumSystemVersion == 26.0`、`minos 26.0`、`arm64`、空 entitlements、无 Sparkle／未核实二进制残留、随包许可一致及实际启动签名 Release 二进制哈希一致。
- **回归保护范围**：
  - 既有 61 项 SwiftPM 单测（BirthdayCore / GiftKit / TemplateKit / TimelineKit / MediaIO）、20 项 AppMac 宿主测试、7 项原生 UI 测试（生日主页、彩蛋/闰日庆祝、素材库、8 模板回忆短片、NovaCut 多段剪辑、关于与许可）全部保留且 0 跳过；主窗口保持 `IOSPS` 标题与原工具栏标识、保留 `⌘⇧E` 彩蛋快捷键与无弹窗 `⌘Q` 退出（仅静默刷盘待写草稿）。
- **T-0401 专属验证设计**：
  - 宿主测试 `PhotoEditingSessionTests`：验证合成 JPEG/PNG 导入与原件字节只读；≥ 25 步可撤销提交、逐步撤销（≥ 20 步）、重做回放与新编辑清空重做；`.comp` 保存与重开恢复像素尺寸与稳定 `ProjectID`；`PhotoDraftRecoveryStore` 自动草稿恢复及主槽损坏回退至最近有效草稿；实质变化回调矩阵（首次编辑保存触发、无编辑保存/重复无变化保存/撤销回原态保存/只读失败/取消/自动草稿/独立 PNG&JPEG 导出均不触发、再次实质编辑保存复用原 ID 触发、另存为新工程分配新 ID 触发）。
  - 原生 UI 测试 `PhotoEditorUITests`：从主窗口工具栏 `photo-editor-entry` 进入「修图」，验证浅色与深色原生窗口截图、选图→裁剪→旋转→调色→撤销/重做→跨模块切换保留会话→保存 `.comp`→`⌘Q` 优雅退出重启恢复草稿并重开 `.comp`、导出不污染原件，全流程 `⌘Q` 退出与 `⌘N` 兜底。

## 进度日志

- 2026-11-21：按用户开源复用方向细化。T-0008/T-0009 已有隔离原型证据，正式接入等待 D-12 和 T-0205。
- 2026-11-24：对齐 T-0302 的实质变化和成功保存门槛。接入合同已补，等待 D-12 和 T-0205。
- 2026-11-25：用户确认主线维持 macOS 14.0，等 T-0010 隔离原型实测后再决定 D-12 正式迁移和最低版本。AC1 等正式决定及接入取证，AC2／AC3 尚待接入。T-0205 AC3 仍是独立前置，成功保存入口再解锁 T-0302。
- 2026-11-25：T-0205 以原包云端自测和用户的通过结论关闭。素材前置已满足，本卡继续等待 D-12 的正式底座决定。
- 2026-11-27：T-0009 与 T-0010 均已收口为 `done`，目标设备已确认 Apple M4 / macOS 27.0.1（满足 Compositor 的 macOS 26.0+ 条件）。本卡全部技术与原型前置均已清零，仅待用户在 D-12 正式拍板修图底座方案与主线部署下限，确认后即可立即改为 `ready` 开工。
- 2026-11-27：用户正式拍板 D-12 采用**方案 A**（以 Compositor 为正式基座在其上修改融合，主线升级至 macOS 26.0／arm64），同步 ADR-0001／0003／0007、PRD 与章程。本卡解锁为 `ready`（本轮按用户指示只做核对不开工；开工时先与并行 M5 会话收尾对齐后统一整合）。
- 2026-11-28：从 `codex/t-0506-movie-templates-flow`（`91eebc3a9a`）创建隔离工作树 `artifacts/worktrees/t-0401-photo-editor-foundation`（分支 `codex/t-0401-photo-editor-foundation`），完整迁入 MIT Compositor `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2` 编辑内核，构建 `ImageEngine/Adapter`、`PhotoEditorView`、MIT 许可登记及 `macOS 26.0 / arm64` + `xcode-27` CI。
  - 首轮 [46120613178](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46120613178)（`2ed91134`）：61 项 SwiftPM 与全部新增代码零错，补回被剔除 `ContentView.swift` 中的 3 处控件辅助项至 `ControlHelpers.swift`（日志见 `artifacts/photo-editor/46120613178/failed.log`）。
  - 二轮 [46121660899](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46121660899)（`a82fff8c`）：定位唯一 1 行 `nonisolated static var projectContentType` 隔离冲突，并提前改写测试闭包为 `@MainActor` 引用盒子（日志见 `artifacts/photo-editor/46121660899/failed.log`）。
  - 三轮 [46130036703](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46130036703)（`930f1f29`）：Release 全绿、61 SwiftPM + 22/23 宿主 + 8/8 原生 UI 全绿；唯 `testSubstantiveSaveCallbackMatrixAndReadOnlyFailureProtection` 捕获上游 `ProjectStore.save` 对已存在 `.comp` 目录包在只读父目录直接调用 `FileWrapper.write(.atomic)` 会先破坏旧包的真实缺陷（日志见 `artifacts/photo-editor/46130036703/failed.log`）。改为同目录 `.staging` 完整落盘后经 `FileManager.replaceItemAt`／`moveItem` 原子替换。
  - 四轮 [46131867442](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46131867442)（`81e9575861e3970a672b9e389a23a3ccf235825e`）：**全绿通过**（macOS 27.0.1 / Xcode 27.1 / Swift 6.4，61 SwiftPM + 23 宿主 + 8 UI，0 失败 0 跳过）。产物下载至 `artifacts/photo-editor/46131867442/`，`verify_t0401.py` 回读报告留存于 `windows-readback.txt`，亲眼审读 3 张 960×640 原生截图无视觉缺陷。自查通过：AC1–AC3 逐条有实证，无 TODO/FIXME/fatalError 占位符，L1 模块零 Apple 框架依赖，Compositor 与 NovaCut MIT 许可已登记随包，`python tools/check_repo.py` 为 0 error，状态改为 `done`。
