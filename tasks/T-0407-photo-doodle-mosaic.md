---
id: T-0407
title: 涂鸦画笔与马赛克笔刷（局部绘制、颜色粗细与方块打码）
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac
features: F-12
depends: T-0401
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0407 · 涂鸦画笔与马赛克笔刷（局部绘制、颜色粗细与方块打码）

## 目标

复用 Compositor 原生 `BrushStroke` 笔刷管线并扩展离线 Core Image `CIPixellate` 马赛克采样器，在修图工作区提供可实时在画布自由涂抹的「涂鸦画笔」（8 色板、笔刷粗细、不透明度、硬度）与「马赛克笔刷」（笔刷粗细、马赛克块大小），保持局部精准生效、单笔 1 步撤销/重做、`.comp` 保存重开与全分辨率导出一致，完整交付 F-12 并全量收官 M4 P0 核心修图功能。

## 背景与依据

- [PRD §3/F-12](../docs/product/prd.md)、[功能清单](../docs/product/features.md)、[交互流程 §7](../docs/product/ux-flows.md)、[模块边界](../docs/architecture/modules.md)、[T-0401](T-0401-photo-editor-foundation.md)、[T-0406](T-0406-photo-stickers.md)。

## 范围

**做：**
- 在 Compositor `BrushSettings` 增加 `mosaicBlockSize: CGFloat = 0`，并在 `BlurTool.swift` 中当 `mosaicBlockSize > 0` 时使用全离线 Core Image `CIPixellate` 采样器替换高斯模糊采样，复用 `BrushStroke` 局部笔触覆盖与实时 GPU/CPU 绘制通道。
- 在 `app/ImageEngine/Adapter/PhotoPaintTool.swift` 封装涂鸦与马赛克配置模型（`PhotoPaintMode`：涂鸦/马赛克；笔刷粗细 `4–120 px`、不透明度 `20%–100%`、硬度 `10%–100%`、8 色板、橡皮擦与马赛克块大小 `6–48 px`）。
- 在 `PhotoEditingSession` 增加画笔/马赛克会话控制（进入时自动选中底层照片像素图层避免误涂文字/贴纸图层、同步更新 `editor.tool` / `editor.brushMode` / `editor.blurMode` / `editor.brushSettings`、退出切回平移工具、单笔撤销/重做与自动草稿保存）及程序化笔画辅助（复用与鼠标拖拽完全一致的 `beginBrush`/`continueBrush`/`finishBrushImmediately`）。
- 在 `PhotoEditorView` 右侧「文字与装饰」区增加「涂鸦 / 马赛克」入口及独立笔刷控制面板（模式切换、色板/粗细/不透明度/硬度或马赛克块大小、面板内撤销/重做与完成），补齐 `Localizable.xcstrings`。
- 编写 L2 宿主像素级单测（`PhotoDoodleMosaicTests`：验证涂鸦笔画局部上色且未涂区域像素逐字节不变、马赛克笔画在高频棋盘图上显著降低局部相邻像素梯度并呈现方块效应且未涂区域不变、每笔独立计 1 步撤销/重做、`.comp` 保存重开与全分辨率 PNG 导出像素一致、触发回忆联动且原图保持只读）与 L3 原生 macOS UI 测试（在真实画布上分别拖拽涂鸦与马赛克笔画、验证历史步数与撤销/重做、保存后深色重启，捕获浅色画笔面板与深色成品截图并人工审视）。

**不做：**
- 不含抠图、美颜、海报或拼图（归属 M7 P1 任务 T-0701–T-0704）。

## 验收标准

- [x] AC1（涂鸦画笔局部绘制与参数）：启用涂鸦模式并调节颜色、粗细、不透明度与硬度后在画布涂抹，笔画区域呈现预期颜色变化，未涂抹区域逐像素保持原样；橡皮擦可擦除当前底图局部像素；每笔计 1 步撤销且可完整撤销/重做。（L2：run `46283587219` `PhotoDoodleMosaicTests` 1/1）
- [x] AC2（马赛克笔刷局部打码与持久导出）：启用马赛克模式并调节块大小与笔刷粗细后在高频纹理图上涂抹，涂抹区域呈现明显方块化（相邻像素差异显著下降）且未涂区域保持原样；单笔可撤销/重做，保存 `.comp` 工程重开与全分辨率 PNG 导出像素一致，触发回忆联动且原图保持只读。（L2：同一宿主像素用例）
- [x] AC3（原生 UI 真实画布涂抹与外观）：原生 macOS 窗口进入「涂鸦 / 马赛克」面板，在真实画布上分别拖拽完成涂鸦与马赛克笔画、验证撤销/重做与保存后重启切换深色模式，捕获浅色画笔面板与深色成品截图并由人工审视。（L3：同 run `PhotoDoodleMosaicUITests` 1/1，下方记录截图）
- [x] AC4（零回归与离线纯净）：既有全部 68 SwiftPM + 37 宿主 + 15 UI 用例零回归零跳过，Release 签名包保持 `arm64`、`minos 26.0`、空权限 `{}` 与零未核实二进制。（L0/L1/L2/L3：同 run 122/122 全绿及独立验视）

## 实施要点

- **分支与基线**：基于已验收通过的 `codex/t-0406-photo-stickers`（`62d955e6b60e0f3fb2869b6f393c2e3045219ed8`）新建隔离 worktree `artifacts/worktrees/t-0407-photo-doodle-mosaic` 与分支 `codex/t-0407-photo-doodle-mosaic`。
- **马赛克笔刷零额外渲染管线**：直接复用 `BlurTool.swift` 的 `blurSample(for: stroke)` 通道，当 `brushSettings.mosaicBlockSize > 0` 时用 `CIPixellate` 替代 `applyingGaussianBlur`，保留 `BrushStroke` 的离屏瓦片、实时预览与单步历史；未设置时（`mosaicBlockSize == 0`）保持原高斯模糊行为不变。
- **目标图层保护**：进入涂鸦/马赛克模式时自动选中底图像素图层（跳过文字与贴纸图层），保证在已有文字/贴纸叠加后依然能准确在底图上涂鸦或打码；退出时恢复 `.hand` 工具并立即调度草稿保存。
- **橡皮擦与鼠标回归**：复用 `.brush` 的 `.erase` 模式擦除底图的局部像素，保留原始照片及叠加图层；测试逐像素核对透明度和撤销。原生 UI 用 `XCUICoordinate.click(forDuration:thenDragTo:)` 触发画布鼠标事件，对同样的拖拽行为逐笔核对历史和浅深色截图。

## 需要用户提供 / 确认

- 无

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-29：`T-0406` 一次性全绿收口为 `done` 后滚动细化创建本卡并转为 `in-progress`（WIP = 1），基于 `codex/t-0406-photo-stickers`（`62d955e6`）启动 M4 最后一张 P0 开发切片实现。
- 2026-11-29：既有候选 `762d7697f75a338a2a3e627559a6d5a44dd0cbfc` 的 [run 46258143421](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46258143421) 完成 Release 编译及宿主像素验证，新增 UI 用例在第一笔历史断言失败。日志与失败断言附件保存在 `artifacts/photo-paint/46258143421/`，测试使用的按压接口在 macOS 面向 Touch Bar。接续修复鼠标输入测试并补齐橡皮擦覆盖。
- 2026-11-29：提交 `396b7fb7de3adc192c269fde86d9f4bf117c6dae`，改用原生鼠标拖拽，补橡皮擦和局部透明像素测试，按工程修订标识安排草稿写入，并在撤销/重做后重选底图。已推送至隔离任务分支并触发 [run 46283587219](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46283587219)，等待完成后独立验视。
- 2026-11-29：[run 46283587219](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46283587219) 在 `xcode-27` 全绿，68 SwiftPM + 38 宿主 + 16 UI = 122/122，零失败零跳过。`artifacts/photo-paint/verify_t0407.py` 对 `artifacts/photo-paint/46283587219/` 的独立验视通过。签名 ZIP 9.54 MB，SHA-256 `56bdf011faec8e6bac7b03a9b6193f2332d8f46356b987813ea38d46d901031d`；实启 Mach-O SHA-256 `5120c24c9ec7683a9cdbe7010e4f53ea6afbcd1d44d76869d58dc47161d95c24`。亲自打开两张 960×640 截图。`paint-panel-light`（`A71A3826-C91C-4A2D-9CBE-E07F78FE537B.png`）显示玫红笔迹、条纹区域的方块打码和固定历史栏；`paint-applied-dark`（`231B5FFD-B491-4644-A72A-188FA651873E.png`）显示深色重启后恢复的两种笔迹和两个工具入口。自查通过，变更未增加依赖或素材，关闭 T-0407 及 M4 P0。
