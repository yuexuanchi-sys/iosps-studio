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
updated: 2026-12-01
---

# T-0417 · RAW 显影、相机调整及离线色表核对

## 目标

保存上游 RAW 显影与 Camera Raw 风格专业调色能力，证明资源和运算可合法离线交付；**将 RAW 显影界面与 Camera Raw 十组调参面板 100% 简体中文化，并提供直观的中文显影场景起手预设**，让没有专业显影经验的用户也能一键获得自然色彩再按需微调。

## 对应源码

`app/ImageEngine/Compositor/UI/RawDevelopSheet.swift`、`UI/CameraRawControls.swift`、`UI/CameraRawColorControls.swift`、`UI/CameraRawDetailOpticsControls.swift`、`UI/CameraRawGeometryCalibrationControls.swift`、`UI/CameraRawSlider.swift`、`IO/RawImporter.swift`、`Document/CameraRaw.swift`、`Document/CameraRawTables.swift`、`Document/CameraRawShadows.swift`、`app/Apps/Mac/Localizable.xcstrings`。

## 实施顺序

1. 为每份色表核对具体字节的来源、授权条款和编译打包路径。来源不清时对照上游输出，优先以可审计、允许再分发的材料或合法系统依赖实现离线等效。
2. 恢复 RAW 打开后的显影步骤，以及光线、颜色、效果、曲线、混色器、色彩分级、细节、光学、几何和校准十组面板；**将全部面板分组名、滑杆标签、白平衡预设、直方图提示、分区重置、确认／取消按钮及坏文件报错完整改为简体中文**（测试使用 `accessibilityIdentifier` 定位，禁止依赖英文文案）。
3. 在显影面板顶部内置直观中文起手式预设（如「相机标准／人像柔和／风景通透／暗光提亮降噪」），点击后实时更新画面并驱动对应滑杆位置，方便用户直观理解与微调。选择来源清楚的 RAW 测试样本与色彩卡，固定配置文件、参数和基准读数，新增资源按项目许可证及随包校验流程登记。

## 验收标准

- [ ] AC1　断网全新启动，从 Finder 打开 RAW，在全简体中文显影面板及 Camera Raw 滤镜中验证起手预设、方向、位深、白平衡、曲线、饱和度、降噪和镜头修正；各分区可独立重置，验证坏文件中文提示和取消恢复。
- [ ] AC2　另存 `.comp` 后重开，参数与中文面板显示一致，再全尺寸导出。审读可复现色卡对照及等效资源哈希，按归档的容差比较输出和源素材，浅深色原生截图确认十组中文面板无英文残留与文字截断。
- [ ] AC3　独立核对发行包资源、许可和行为，确认首次运行没有网络取件。再分发权或效果等效尚未证明的条目继续留在覆盖矩阵，登记阻塞和相关证据。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
