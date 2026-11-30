---
id: T-0405
title: 文字工具（字体、颜色、字号、对齐、描边与阴影）
milestone: M4
status: done
priority: P0
modules: ImageEngine, DesignSystem, AppMac
features: F-10
depends: T-0401
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0405 · 文字工具（字体、颜色、字号、对齐、描边与阴影）

## 目标

基于 Compositor 原生非破坏文字图层（`LayerText` / `LayerTextStyle`）与图层特效（`LayerEffects` 的 `StrokeEffect` 与 `ShadowEffect`），在修图工作区提供离线可用的中文文字添加、编辑、字体切换（系统苹方/宋体/楷体/圆体/黑体等离线可用字体）、字号、颜色、对齐方式、位置调整、描边与阴影开关及参数调节，并保持单步撤销、`.comp` 工程可重开继续编辑及全分辨率导出像素一致，完整交付 F-10。

## 背景与依据

- [PRD §3/F-10](../docs/product/prd.md)、[功能清单](../docs/product/features.md)、[交互流程 §7](../docs/product/ux-flows.md)、[模块边界](../docs/architecture/modules.md)、[T-0401](T-0401-photo-editor-foundation.md)、[T-0404](T-0404-photo-lut-filters.md)。

## 范围

**做：**
- 在 `app/ImageEngine/Adapter/PhotoTextStyle.swift` 封装文字工具适配模型：内置离线中文字体预设（苹方常规/中粗、华文宋体、华文楷体、冬青黑体/苹方简等，含系统可用性回退保障）、预设颜色色板（白/暖米/炭黑/蜜糖红/暖金/森绿/天空蓝/樱花粉）与自定义 sRGB 颜色、字号（`16–240`）、对齐（左/中/右）、描边开关/粗细/颜色、阴影开关/模糊/距离/透明度，以及与 Compositor `LayerTextStyle` 和 `LayerEffects` 的无损双向映射。
- 在 `PhotoEditingSession` 提供非破坏文字图层会话操作：新增文字图层、选中并二次编辑已有文字图层、同步更新文字样式与描边/阴影特效（保持单步撤销语义）、画布位置微调（九宫格快捷位置 + 坐标平移）、删除文字图层，并保证 `.comp` 工程保存重开后文字图层保持可再次编辑、像素与特效完整保留，全分辨率 PNG/JPEG 导出含文字与描边阴影。
- 在 `PhotoEditorView` 右侧修图工具栏新增「文字工具」入口与编辑面板（中文输入框、字体选择、字号滑杆、颜色色板、对齐分段、快捷位置与微调、描边开关与粗细/色板、阴影开关与模糊/偏移、应用与删除/取消），并补齐 `Localizable.xcstrings`。
- 编写 L2 宿主像素级单测（`PhotoTextToolTests`：验证中文字体解析、新增文字产生非破坏文字图层且像素变化、切换颜色/字号/描边/阴影产生可测像素差异、二次编辑已有文字图层、单步撤销/重做、`.comp` 保存重开后仍为可编辑文字图层且保留描边/阴影与全分辨率导出一致、原图保持只读）与 L3 原生 macOS UI 测试（输入中文祝福文字、切换字体/颜色、开启描边与阴影、保存重启，捕获浅色文字编辑面板与深色成品截图并人工审视）。

**不做：**
- 不引入未核实许可的商业外部字体文件（100% 使用 macOS 系统离线自带中文字体，零额外字体版权风险）。
- 不含贴纸、涂鸦与马赛克（归属 T-0406、T-0407）。

## 验收标准

- [x] AC1（字体、颜色、字号与对齐渲染）：在照片上添加中文文字图层，可切换至少 4 种系统离线中文字体、颜色、字号与对齐方式，画布与全分辨率导出均正确绘制中文文字且不篡改底图与原图文件。（L2：`PhotoTextToolTests` 全绿）
- [x] AC2（描边与阴影非破坏特效与重开可编辑）：可独立开关并调节文字描边（粗细/颜色）与阴影（模糊/距离/透明度），实测开启描边与阴影后导出像素较无特效发生明确变化；新增/编辑/删除文字图层均支持撤销与重做，保存 `.comp` 工程重开后文字图层仍保持可二次编辑且特效与渲染像素一致，并触发回忆联动。（L2：`PhotoTextToolTests` 全绿）
- [x] AC3（原生 UI 中文文字流程与外观）：原生 macOS 窗口进入「文字工具」，粘贴输入中文祝福文案、调整字体/颜色并开启描边与阴影，保存后重启切换深色模式，捕获浅色文字面板与深色成品截图并由人工审视。（L3：`PhotoTextToolUITests` 及产物回读全绿）
- [x] AC4（零回归与离线纯净）：既有全部 68 SwiftPM + 33 宿主 + 13 UI 用例零回归零跳过，Release 签名包保持 `arm64`、`minos 26.0`、空权限 `{}` 与零未核实二进制。（L0/L1/L2/L3：`xcode-27` CI 全绿 + Windows 独立验视）

## 实施要点

- **分支与基线**：基于已验收通过的 `codex/t-0404-photo-lut-filters`（`1da64ce2477f146b8e407a43bbafad533d55fab5`）新建隔离 worktree `artifacts/worktrees/t-0405-photo-text-tool` 与分支 `codex/t-0405-photo-text-tool`。
- **Compositor 非破坏复用**：直接复用 `EditorSession.textImage(_:)` 生成文字栅格并写入 `ImageLayer.text = LayerText(style:image:)` 与 `ImageLayer.effects = LayerEffects(stroke:shadow:)`，确保画布实时合成、`ImageExporter.shared.render(snapshot)` 与 `.comp` 序列化自动全链路支持。
- **单步撤销事务**：创建或更新文字图层时把 `LayerText` 与 `LayerEffects` 合并在单次 `beginEdit(...)` / `endEdit()` 事务中，保证用户点击「应用文字」仅产生 1 步撤销历史。
- **云端中文输入**：UI 测试沿用已验证的 `NSPasteboard.general` + `⌘V` 粘贴中文祝福文案，避免英文键盘 runner 无法直输中文。

## 需要用户提供 / 确认

- 无

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-29：`T-0404` 一次性全绿收口为 `done` 后滚动细化创建本卡并转为 `in-progress`（WIP = 1），基于 `codex/t-0404-photo-lut-filters`（`1da64ce2`）启动实现。
- 2026-11-29：首跑 run `46245594289` 捕获真实 macOS 离线陷阱——直接调用 `NSFont(name:)` 查询未预装的可下载字体（`STSongti-SC-Regular`/`STKaitiSC-Regular`）会阻塞 `fontd` 资产下载 2001s；修复提交 `fff56082` 改为严格先查本地 `CTFontManagerCopyAvailablePostScriptNames()` 索引并增加 `< 5s` 耗时断言，解析耗时骤降至 0.046s；次跑 run `46249546948` 暴露文字图层条目将侧栏「编辑历史」顶出 502pt 视口，提交 `0929d6c6` 将「编辑历史」固定在右侧栏底部。
- 2026-11-29：全绿通过云端 `xcode-27` CI（分支 `codex/t-0405-photo-text-tool`，SHA `0929d6c6d84672d441fd25180a39046b8aa0882c`，run `46252193109`，总耗时 22m44s，macOS 27.0.1 / 26A434，Xcode 27.1 / Swift 6.4）：68 SwiftPM + 35 宿主（含 `PhotoTextToolTests` 2/2 耗时 0.30s）+ 14 UI（含 `PhotoTextToolUITests` 1/1）= 117/117 零失败零跳过；产物已下载至 `artifacts/photo-text/46252193109/` 并经 `python artifacts/photo-text/verify_t0405.py` 全绿验视（Release ZIP 9.37 MB，SHA-256 `1ef0f00f50c46beb6efa19f0fcef821a65698ae6827fd9ed319c157583ea858f`，实启 Mach-O SHA-256 `215e8e66db9ba86c3b434fb2870efdf01ed5be2f437a5391b98fa7b34ca05bfb`，`arm64` / `minos 26.0` / 空权限 `{}`）；已亲自审视两张 960×640 原生截图（`text-panel-light` -> `D191078A-84CB-4327-AD42-2F917B49EB10.png` 清晰呈现宋体暖金描边+阴影中文「生日快乐 · 岁岁常安」及零溢出完整控件；`text-applied-dark` -> `2A88F314-4E4D-4A3F-A8A5-D1BC66006591.png` 清晰呈现深色重启恢复后的成品文字、可二次编辑条目及底部固定历史栏），AC1–AC4 全部实证，收口为 `done`。
