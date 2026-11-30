---
id: T-0704
title: 照片拼图（九宫格、自由布局与长图）
milestone: M7
status: done
priority: P1
modules: TemplateKit, ImageEngine, AppMac
features: F-24
depends: T-0401
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-30
---

# T-0704 · 照片拼图

## 目标

在修图中将当前画面和本地照片合成可保存的拼图。提供规则网格、可微调位置的自由布局和按顺序排列的竖长图。

## 背景与依据

- [F-24 功能清单](../docs/product/features.md)、[修图流程](../docs/product/ux-flows.md)、[模块边界](../docs/architecture/modules.md)、[T-0401](T-0401-photo-editor-foundation.md)、[T-0702](T-0702-birthday-print-templates.md)。

## 验收标准

- [x] AC1：布局计算支持 2–9 张照片，网格根据数量排版，自由布局允许选中和微调照片位置，长图按照片比例自上而下排布。单位测试覆盖空数据、尺寸及位置边界、顺序与长图限制。（L1）
- [x] AC2：通过 Finder 加入照片并预览，可重排、调整间距和切换布局。取消保持原工程，提交一步可撤销／重做。原文件只读，`.comp` 重开及全分辨率 PNG 导出像素一致。（L2）
- [x] AC3：正常原生入口选图、切换布局、应用和保存重启。两张浅深色截图打开验视，对照全量回归、部署目标、空权限、签名 ZIP 与实启哈希。（L0–L3）

## 实施要点

- T-0702 验收后再开工，基于该验证候选新建 `codex/t-0704-photo-collage` 与 `artifacts/worktrees/t-0704-photo-collage`。
- 假设当前修图成品为首张。其他照片通过系统多选面板加入，按面板提供顺序初始化并可手工调序。TemplateKit 计算无平台布局，ImageEngine 生成独立照片图层并复用 Compositor 工程历史。
- 默认为规则网格且保持输出大小固定。长图根据照片纵横比计算总高，使布局在上限内缩放。生成颜色由代码提供，复用现有素材与许可流程。

## 需要用户提供 / 确认

- 无。

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-29：按 F-24 细化验收，排在 T-0702 之后。
- 2026-11-29：T-0702 的 `782b380243bed2c2a5233e71746a891b5ae167f7` 已验收，从该提交建立隔离分支，WIP = 1。
- 2026-11-29　候选 `61f36281e449691984189e52cfb186a225e8a771` 已推送，[run 46301911382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46301911382) 在制定计划时仍在运行。按[恢复计划](../docs/workflow/compositor-restoration-plan.md)保留布局、可编辑图层和测试。正常收口或记录旧侧栏迁移依赖后，下一张为 T-0409，拼图在完整工作区的接入由 T-0424 验收。
- 2026-11-30　AC1：候选 `61f36281e449691984189e52cfb186a225e8a771` 的 [run 46301911382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46301911382) 中，`PhotoCollageLayoutTests` 3/3 通过。覆盖九图和不完整行、自由偏移边界、长图排序和高度上限、无输入和非法几何。
- 2026-11-30　AC2：同 run 的 `PhotoCollageTests.testPreviewReorderFreePositionLongExportAndProjectRoundTrip` 通过。预览取消后回到 600×200，提交一次可撤销／重做，重开后长图为 1200×2780，PNG 像素相同，两个源文件字节一致。混合导入保留有效照片并报告失败项。原生用例从工具栏修图入口以系统选图面板添加、切长图、调间距、应用、保存并重启恢复。
- 2026-11-30　AC3：同 run 通过 73 个 SwiftPM、43 个宿主、20 个 UI 用例，共 136 项，零失败零跳过。已打开 `artifacts/photo-collage/46301911382/photo-collage/` 的浅色 `E4E946D6-A385-4FCA-8BE7-1C217132CD21.png` 与深色 `0BF94CBC-D414-41EF-A2F5-6FB97C6E57A2.png`，均为 960×640。浅色布局与间距控件完整，深色显示恢复状态，两张画布区域像素相同。完整日志和独立回读保存在同 run 目录的 `ci.log` 和 `windows-readback.txt`。
- 2026-11-30　签名 ZIP SHA-256 `05da5b85f94e814c0e2e1d1bb38f56b9103bc76709b7894cd741417089de7492`。核对 CRC、arm64／macOS 26.0、ad-hoc CodeDirectory、1,639 个代码页和 50 个随包资源封印、空权限以及实启 Mach-O SHA-256 `ba71933ceb87d24ce217b7f98b4fdc14b223eca12b11a37374790159720baaa2` 一致。CI 已用 macOS `codesign --verify --deep --strict` 验证解包。自查通过，候选成为 T-0409 迁移基线。
