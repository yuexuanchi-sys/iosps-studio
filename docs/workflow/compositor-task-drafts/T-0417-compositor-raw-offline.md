---
id: T-0417
title: RAW 显影、相机调整及离线色表核对
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac, Assets
features: F-31
depends: T-0416
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0417 · RAW 显影、相机调整及离线色表核对

## 目标

保存上游 RAW 显影与 Camera Raw 风格专业调色能力，并证明资源和运算可离线交付。

## 对应源码

`app/ImageEngine/Compositor/UI/RawDevelopSheet.swift`、`IO/RawImporter.swift`、`Document/CameraRaw.swift`、`Document/CameraRawTables.swift`、`Document/CameraRawShadows.swift`、对应色彩／镜头与几何代码。

## 实施顺序

1. 为每份色表核对具体字节的来源、授权条款和编译打包路径。来源不清时对照上游输出，优先以可审计、允许再分发的材料或合法依赖实现离线等效。
2. 恢复 RAW 打开后的显影步骤，以及光线、颜色、曲线、细节、光学和几何面板。共享上游预览、提交和各区重置。
3. 选择来源清楚的 RAW 测试样本与色彩卡，固定配置文件、参数和基准读数。新增资源照项目许可证及随包校验流程登记。

## 验收标准

- [ ] AC1　断网全新启动，从 Finder 打开 RAW，显影后核对方向、位深、白平衡、曲线、饱和度和镜头修正。对应选项可重置，验证坏文件和取消。
- [ ] AC2　另存 `.comp` 后重开，再全尺寸导出。审读可复现色卡对照及等效资源哈希，按归档的容差比较输出和源素材。
- [ ] AC3　独立核对发行包资源、许可和行为，确认首次运行没有网络取件。再分发权或效果等效尚未证明的条目继续留在覆盖矩阵，登记阻塞和相关证据。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
