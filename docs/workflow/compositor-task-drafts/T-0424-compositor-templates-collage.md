---
id: T-0424
title: 迁移生日模板、贺卡和拼图
milestone: M4
status: backlog
priority: P1
modules: TemplateKit, ImageEngine, AppMac, Assets
features: F-22, F-24, F-32
depends: T-0422, T-0702
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0424 · 迁移生日模板、贺卡和拼图

## 目标

将四套海报贺卡与三种拼图布局迁入完整工作区，生成可继续编辑的作品。

## 对应源码

`app/Sources/TemplateKit/BirthdayPrintTemplate.swift`、`PhotoCollageLayout.swift`、`app/ImageEngine/Adapter/PhotoPrintTemplate.swift`、`PhotoCollage.swift`、上游工作区与原图层构建逻辑。

## 实施顺序

1. 核对 T-0702 模板及许可。保留规范化几何与排版算法；使用源渲染和上游文档 API 创建独立项目标签、照片、装饰及文字图层。
2. 根据 T-0704 CI 和交接，复用已验收或待迁移的拼图布局和测试，支持网格、自由与长图，保留顺序、间距、拖动或微调。
3. 在原生菜单和礼物入口加入预览应用流程。未提交内容可取消，源照片工程仍可编辑；每个新作品按稳定 ID 接入原有保存和回忆规则。

## 验收标准

- [ ] AC1　四套模板逐一用合成图打开，修改中文祝福、原始照片位置及贴纸，在专业图层里继续编辑；用旧工程等价样本核对尺寸和出现位置。
- [ ] AC2　拼图的 2–9 张、自由布局边界和最长宽高限制过 L1。通过 Finder 测顺序、间距、三种布局和取消；生成 `.comp` 可重开并逐层调整。
- [ ] AC3　源工程校验和值状态保持，独立作品保存有自己的回忆 ID，PNG 尺寸与复合像素可回读。T-0704 移交时从新入口覆盖原卡验收，用新 CI 证据同步其结果。

## 验证与交接

依[恢复计划](../compositor-restoration-plan.md)在隔离任务分支运行本地仓库检查和对应层级的 macOS CI。任务开始后按覆盖矩阵补上具体测试名、输入样本和预期，并将通过证据附到相应验收项。待依赖进入滚动执行窗口后迁到正式任务目录，原编号和验收目标一并沿用。
