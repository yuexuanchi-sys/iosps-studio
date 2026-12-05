---
id: T-0608
title: 恢复完整 NovaCut 原生剪辑工作区、手机 VFR 兼容与全中文化
milestone: M6
status: done
priority: P0
modules: VideoEngine, AppMac, MediaIO
features: F-16
depends: T-0430, T-0602, T-0607
verify: L0,L2,L3
owner: AI
updated: 2026-12-05
---

# T-0608 · 恢复完整 NovaCut 原生剪辑工作区、手机 VFR 兼容与全中文化

> **执行批次归属：批次 B4（`T-0608` + `T-0603`–`T-0606` + `T-0609` NovaCut 视频剪辑整线批次）** —— 开工时将六张剪辑卡一并迁入 `tasks/`，共用同一工作树一气呵成完成开源 NovaCut 多轨时间轴恢复、100% 汉化、VFR 兼容、裁切变速、转场 LUT、混音配音、字幕轨及旧 `VideoEditorView` 删除，**不在子切片中途单独跑慢速 CI**，于 `T-0609` 集中运行 **1 次 `ci_mode=release_gate`** 统一收口整个 M6 剪辑模块。

## 目标

直接接回固定上游 MIT NovaCut（`722178133bc8d82592ddc093382511e3e8e591b2`）的完整原生 macOS 剪辑工作区（可视化多轨时间轴、素材箱、监视器、检查器、代理缓存与手机可变帧率自动转换），**将上游原本的西班牙语界面 100% 汉化为自然简体中文**，取代跑偏期无时间轴的手搓表单。

## 对应源码

固定上游 `src/ui/App.swift`、`VistaMontaje.swift`、`Proyecto.swift`、`ConformadoVFR.swift`、`Proxies.swift`、`Revinculacion.swift`、`CentroDeComandos.swift`，仓库 `app/Sources/VideoEngine/NovaCut/`、`app/Apps/Mac/`、`app/Apps/Mac/Localizable.xcstrings`、`app/Resources/LICENSES.md`。

## 实施顺序

1. 对照固定上游 `7221781` 迁入 NovaCut 原生 SwiftUI＋AppKit 剪辑工作区视图与状态管理（媒体素材箱、源／节目预览监视器、`VistaMontaje` 多轨时间轴 `V1/A1/A2`、右侧属性检查器与命令搜索），剔除任何外部命令行（如 FFmpeg／Whisper 安装脚本）或联网依赖，保持纯离线 Apple 系统框架与 Swift 6 严格并发编译。
2. 接通上游 `ConformadoVFR.swift` 与 `Proxies.swift`：当用户导入 iPhone 等手机拍摄的可变帧率（VFR）视频时，后台自动转换为缓存的恒定帧率媒体供顺畅剪辑（不再像旧版那样报错拒绝导入），导出时走高质量源管线。接入工程保存、打开、丢失素材一键重定位及双槽草稿自动恢复。
3. **一次性完成全工作区 100% 简体中文汉化**：将上游所有西班牙语标题、按钮、轨道标识、菜单、空状态与错误提示（如 `Deshacer / Rehacer / Abrir / Guardar / Importar / Medios / Programa / Sin clip` 等）全部替换为地道易懂的简体中文，所有交互控件配置稳定 `accessibilityIdentifier`。

## 验收标准

- [x] AC1　从主导航进入剪辑工作区，通过 Finder 选择与拖放导入多段视频（含固定帧率与手机可变帧率 VFR 样本），验证素材箱、节目预览监视器、播放头拖动、`V1/A1/A2` 可视化多轨时间轴正常显示与播放。
- [x] AC2　保存工程、退出重启自动恢复草稿、手动重开工程及素材移位后批量重连均通过宿主与原生 UI 验证，源视频文件只读不变。
- [x] AC3　静态扫描与本批次合并 UI 套件的 960×640 浅深色截图核验：剪辑工作区所有面板、按钮与提示均为自然简体中文，零西班牙语／英语文案残留（签名 Release 实启统一在批次末尾 `T-0609` 执行一次）。

## 验证与交接

依 [NovaCut 恢复计划](../docs/workflow/novacut-restoration-plan.md) 归入**批次 B4**连续实施：完成本卡工作区接入与全中文化后**直接继续编码 `T-0603`–`T-0606` 与 `T-0609`**，由 `T-0609` 单次 `ci_mode=release_gate` 集中验证收口。

- 2026-12-03：已接入固定 MIT NovaCut 工作区并切换默认「剪辑」入口。最新 B4 候选 `027ea3e` 已触发 [宿主预检 47194117741](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47194117741)，包含手机 VFR 与 AAC 同源回读、Finder 拖放和工程重开的增强断言。逐项验收待对应候选的批次门禁。
- 2026-12-04：`027ea3e` 通过 SwiftPM 和 AppMac 配乐许可测试，在混音导出用例停滞。新候选 `6097a39` 的 [宿主预检 47395748841](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47395748841) 正在获取分阶段测试证据。
- 2026-12-04：宿主日志确认重开卡在 AVFoundation 素材时间戳读取。候选 `72ee238` 改为素材游标和异步样本读取，并修复重开时的照片类型和原始文件名恢复。[宿主预检 47399789147](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47399789147) 已触发。
- 2026-12-05　`9fc4b8b` 的宿主预检通过。首次发布门禁的两条失败均涉及原生文件面板。修复候选 `ebc8f2e` 在 [发布门禁 47541888451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47541888451) 验证，本卡保持在制。
- 2026-12-05　`314ca4d` 的 [宿主预检](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47543207301) 112 项全绿。[47541888451](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47541888451) 录像确认工程重开与素材离线提示。修复无障碍分组和原生列表选择的 `6a3b880` 由 [发布门禁 47544482263](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47544482263) 验证。
- 2026-12-05　[47544482263](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47544482263) 的原生 UI 已重开工程和批量重连。并入原生文件列表及窄窗布局修复的 `bc46310` 由 [发布门禁 47546786655](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47546786655) 验证。
- 2026-12-05　[47546786655](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47546786655) 通过暗色原生用例，浅色已实测批量导入和节目播放。修复刻度拖动的 `babfba9` 在 [发布门禁 47549251809](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47549251809) 验证。
- 2026-12-05　**已验收关闭（批次 B4 收官）**：最终候选 `03b6738c8f79d3430e4b9025e9b9b13397c12bd6` 通过精简 [`release_gate` 47559820545](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47559820545)（**80 SwiftPM + 113 `AppMacTests` + 8 `AppMacUITests` = 201/201**，零失败零跳过）。已由 `verify_release.py` 独立校验签名 ZIP（12,918,881 B，SHA-256 `9f4b5ac59a4b08e1d78f11869bdd8ec521abea0c4ed192f09b3aa03797b5021a`）、arm64／minos 26.0／adhoc（2,453 页逐页核验）／空权限 `{}`、无旧参数实启、1080p 导出 MP4 音画，并逐张目视验视全部 13 张浅深色 960×640／760×640 截图，确认 100% 简体中文无截断无重叠。证据位于 `artifacts/novacut-batch-b4/47559820545/`。
