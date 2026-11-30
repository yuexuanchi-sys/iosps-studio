---
id: T-0416
title: 调色、滤镜与图层效果
milestone: M4
status: backlog
priority: P0
modules: ImageEngine, AppMac
features: F-08, F-31
depends: T-0415, T-0403, T-0404
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0416 · 调色、滤镜与图层效果

## 目标

恢复所有已登记的上游调整、滤镜和图层效果，并归并新手快速调色与专业调色逻辑。

## 对应源码

`app/ImageEngine/Compositor/UI/FilterSheet.swift`、`Document/Filters.swift`、`Document/AdjustmentEditing.swift`、`Document/Curves.swift`、`app/ImageEngine/Adapter/PhotoBasicAdjustments.swift`、`PhotoFilterPreset.swift`、短片 LUT 调用点。

## 实施顺序

1. 按矩阵恢复原调整图层、滤镜层和图层效果入口，保留选择范围、预览、取消、重做及重复上次滤镜。RAW 与体积光验收由 T-0417、T-0418 承接。
2. 逐个映射 T-0403 的八项快捷控制，先使用上游调整。没有等价操作的参数只补单一算子，依据旧样本保留 sRGB 高光阴影预期。
3. 核对保存过的旧参数、原图对比和滤镜结果。保证 T-0404 现有公共接口和短片产物可回归，重复实现通过迁移验证后才清理。

## 验收标准

- [ ] AC1　上游矩阵中本片所有调色、效果和滤镜有入口与测试证据。用色阶、曲线、色彩平衡、模糊及图层描边样例验证遮罩、选区限制、重新调整和撤销。
- [ ] AC2　T-0403 八项分别预览、重置和应用；对比标准 sRGB 灰阶与高光样本、旧工程的合成图和参数。记录必要的像素容差及原因。
- [ ] AC3　从快速调色切到调整图层后可继续修改同一参数。短片滤镜的预览与已验收输出继续通过，保存并打开原生浅深色验收图。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
