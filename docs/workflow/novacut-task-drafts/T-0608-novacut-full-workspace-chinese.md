---
id: T-0608
title: 恢复完整 NovaCut 原生剪辑工作区、手机 VFR 兼容与全中文化
milestone: M6
status: backlog
priority: P0
modules: VideoEngine, AppMac, MediaIO
features: F-16
depends: T-0430, T-0602, T-0607
verify: L0,L2,L3
owner: AI
updated: 2026-12-02
---

# T-0608 · 恢复完整 NovaCut 原生剪辑工作区、手机 VFR 兼容与全中文化

## 目标

直接接回固定上游 MIT NovaCut（`722178133bc8d82592ddc093382511e3e8e591b2`）的完整原生 macOS 剪辑工作区（可视化多轨时间轴、素材箱、监视器、检查器、代理缓存与手机可变帧率自动转换），**将上游原本的西班牙语界面 100% 汉化为自然简体中文**，取代跑偏期无时间轴的手搓表单。

## 对应源码

固定上游 `src/ui/App.swift`、`VistaMontaje.swift`、`Proyecto.swift`、`ConformadoVFR.swift`、`Proxies.swift`、`Revinculacion.swift`、`CentroDeComandos.swift`，仓库 `app/Sources/VideoEngine/NovaCut/`、`app/Apps/Mac/`、`app/Apps/Mac/Localizable.xcstrings`、`app/Resources/LICENSES.md`。

## 实施顺序

1. 对照固定上游 `7221781` 迁入 NovaCut 原生 SwiftUI＋AppKit 剪辑工作区视图与状态管理（媒体素材箱、源／节目预览监视器、`VistaMontaje` 多轨时间轴 `V1/A1/A2`、右侧属性检查器与命令搜索），剔除任何外部命令行（如 FFmpeg／Whisper 安装脚本）或联网依赖，保持纯离线 Apple 系统框架与 Swift 6 严格并发编译。
2. 接通上游 `ConformadoVFR.swift` 与 `Proxies.swift`：当用户导入 iPhone 等手机拍摄的可变帧率（VFR）视频时，后台自动转换为缓存的恒定帧率媒体供顺畅剪辑（不再像旧版那样报错拒绝导入），导出时走高质量源管线。接入工程保存、打开、丢失素材一键重定位及双槽草稿自动恢复。
3. **一次性完成全工作区 100% 简体中文汉化**：将上游所有西班牙语标题、按钮、轨道标识、菜单、空状态与错误提示（如 `Deshacer / Rehacer / Abrir / Guardar / Importar / Medios / Programa / Sin clip` 等）全部替换为地道易懂的简体中文，所有交互控件配置稳定 `accessibilityIdentifier`。

## 验收标准

- [ ] AC1　从主导航进入剪辑工作区，通过 Finder 选择与拖放导入多段视频（含固定帧率与手机可变帧率 VFR 样本），验证素材箱、节目预览监视器、播放头拖动、`V1/A1/A2` 可视化多轨时间轴正常显示与播放。
- [ ] AC2　保存工程、退出重启自动恢复草稿、手动重开工程及素材移位后批量重连均通过宿主与原生 UI 验证，源视频文件只读不变。
- [ ] AC3　静态扫描与 960×640 浅深色实窗截图核验：剪辑工作区所有面板、按钮与提示均为自然简体中文，零西班牙语／英语文案残留，签名 Release 离线实启通过。

## 验证与交接

依 [NovaCut 恢复计划](../novacut-restoration-plan.md) 在隔离任务分支运行本地仓库检查和 macOS CI。待依赖进入执行窗口后迁入 `tasks/`，保持原编号执行。
