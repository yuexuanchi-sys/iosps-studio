---
id: T-0702
title: 生日海报与贺卡模板
milestone: M7
status: done
priority: P1
modules: TemplateKit, ImageEngine, AppMac, Assets
features: F-22
depends: T-0405, T-0406
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0702 · 生日海报与贺卡模板

## 目标

在修图工作区使用当前照片制作可编辑生日海报或贺卡。选择布局、填写标题或祝福、在原画布预览，一次提交后可继续调整文字和贴纸，保存工程或导出图片。

## 背景与依据

- [功能清单 F-22](../docs/product/features.md)、[修图流程](../docs/product/ux-flows.md)、[易用性原则](../docs/product/ux-principles.md)、[模块边界](../docs/architecture/modules.md)、[T-0405 文字](T-0405-photo-text-tool.md)、[T-0406 贴纸](T-0406-photo-stickers.md)。

## 验收标准

- [x] AC1：可离线选择两张竖版海报、两张横版贺卡布局。模板清单经过 TemplateKit 校验；照片等比填充，标题、祝福和可选贴纸落在定义区域，入口及预览可用键盘操作。（L1 `BirthdayPrintTemplateTests` 2/2，L2 宿主与原生预览，run `46297860729`）
- [x] AC2：预览和取消保留原工程，模板提交计一步撤销／重做。提交的文字和贴纸可继续编辑，原图文件只读。`.comp` 重开和 PNG 导出内容一致，海报输出 1200×1500，贺卡输出 1500×1000。（同 run `PhotoPrintTemplateTests` 1/1）
- [x] AC3：原生 UI 验证选模板、粘贴中文祝福、应用及保存重开；人工打开浅深色截图。签名 Release、本机启动哈希、空权限与内置模板及许可字节经 CI 和独立验视核对，全量回归零失败零跳过。（同 run `PhotoPrintTemplateUITests` 1/1、131/131 与产物回读）

## 实施要点

- WIP 原则下待 T-0703 验收后从其已验证候选开工。使用隔离分支 `codex/t-0702-birthday-print-templates` 和工作树 `artifacts/worktrees/t-0702-birthday-print-templates`。
- TemplateKit 校验原创布局数据和归一化矩形。ImageEngine 复用当前照片渲染、CoreText 与 Compositor 文字／贴纸层。模板使用现有已许可生日贴纸及系统字体，原创布局按随包素材流程登记。
- 假设套用对象是当前修图成品。模板内的照片保留套用前的画面，模板标题、祝福与贴纸为独立图层，原编辑状态通过单步撤销可恢复。应用后用户可以沿原入口另存工程。

## 需要用户提供 / 确认

- 无。

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-29：补齐验收和默认布局规格，排在 T-0703 完成之后。
- 2026-11-29：T-0703 修正候选 `972fb9929f644d1d98bee18548d35d6573fa2b02` 独立验视通过，按该提交建立隔离工作树并开工。
- 2026-11-29：候选 `432cd81792993e155c986463897a7340b048504f` 完成四套原创布局、中文标题／祝福、贴纸选项、单步应用和保存导出测试。授权分支已推送，相同 SHA 的 [run 46297433715](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46297433715) 正在运行。Windows 自检为 0 error，布局 JSON 校验通过，随包许可及模板字节对比已接入 CI。
- 2026-11-29：首轮 SwiftPM 通过，AppMac Release 的严格成员导入检查发现 `PhotoEditorView.swift` 消费模板标题和标识时缺少 `import TemplateKit`。原始日志已下载至 `artifacts/photo-print/46297433715/ci.log`，修正显式导入后重新回归。
- 2026-11-29：修正提交 `782b380243bed2c2a5233e71746a891b5ae167f7` 已推送并触发 [run 46297860729](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46297860729)，等待宿主、原生 UI、模板许可及签名产物证据。
- 2026-11-29：[run 46297860729](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46297860729) 通过 70 SwiftPM、42 宿主、19 UI，共 131 项，零失败零跳过。证据在 `artifacts/photo-print/46297860729/`，签名 ZIP SHA-256 `ad5a92205e167d1ce22654c9d6702a0e55d4d4b4dcad9bf93f264f0585ae58e2`、实启 Mach-O `5816eb6be11e9d3df21d3beef15b3b3f2ac1b5c37d0d92061e9e3ea46972e301`。独立核对四套布局 JSON、许可原文和登记字节一致。已打开 `print-panel-light`（`C41BC658-70DC-4CD7-A1A4-8E42FAF3411E.png`）及 `print-restored-dark`（`DAF03BE5-DC53-407B-9645-CDEA702BF55B.png`），星光版的中文标题、粘贴祝福、贴纸及剪裁照片无截断，深色重启画面一致。自查通过，状态改为 `done`。
