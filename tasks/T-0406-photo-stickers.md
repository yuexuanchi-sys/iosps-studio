---
id: T-0406
title: 贴纸工具与原创生日贴纸包（12 枚透明 PNG 贴纸）
milestone: M4
status: done
priority: P0
modules: ImageEngine, Assets, AppMac
features: F-11
depends: T-0405
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0406 · 贴纸工具与原创生日贴纸包（12 枚透明 PNG 贴纸）

## 目标

以纯 Python 确定性脚本原创合成 12 枚抗锯齿透明背景（RGBA）生日主题 PNG 贴纸并完整登记许可，在修图工作区接入基于 Compositor 独立 `ImageLayer` 的贴纸叠加工具，支持预览挑选、缩放、旋转、不透明度、位置放置、单步撤销/重做、已有贴纸二次调整/删除、`.comp` 工程保存重开及全分辨率导出，完整交付 F-11。

## 背景与依据

- [PRD §3/F-11](../docs/product/prd.md)、[功能清单](../docs/product/features.md)、[交互流程 §7](../docs/product/ux-flows.md)、[模块边界](../docs/architecture/modules.md)、[T-0405](T-0405-photo-text-tool.md)、[T-0706](T-0706-about-and-license-notices.md)。

## 范围

**做：**
- 新增确定性脚本 `tools/generate_stickers.py`，以纯数学 SDF 与超采样抗锯齿算法原创合成 **12 枚 256×256 透明 RGBA 生日贴纸 PNG** 到 `app/Resources/Stickers/`（生日蛋糕、许愿蜡烛、彩色气球、礼物盒、小皇冠、暖心、星光、派对帽、纸杯蛋糕、彩带礼花、樱花朵、祝福徽章），全量登记于 `app/Resources/LICENSES.md`、`app/Resources/Notices/licenses.json` 与 `app/Resources/Notices/iosps-original-stickers.txt`（CC0-1.0 / MIT，零第三方版权风险）。
- 在 `app/ImageEngine/Adapter/PhotoSticker.swift` 实现 12 枚贴纸目录、随包 PNG 解码缓存、贴纸变换配置（缩放 `15%–100%`、旋转 `-180°–180°`、不透明度 `20%–100%`、五向位置锚点：左上/右上/居中/左下/右下）与 Compositor `ImageLayer`（含 `transform.rotation` 与 `opacity`）的无损双向映射。
- 在 `PhotoEditingSession` 与 `PhotoEditorView` 增加「贴纸包」入口（与「添加文字…」并排 2 列，不增加侧栏高度）与实时预览贴纸面板，支持新增/二次调整/删除贴纸图层、单步撤销/重做、`.comp` 保存重开与全分辨率 PNG/JPEG 导出。
- 编写 L2 宿主单测（`PhotoStickerTests`：校验全部 12 枚随包贴纸均成功解码为 256×256 含透明通道的互异 PNG，验证实时预览与取消 0 撤销、提交计 1 步撤销、缩放/旋转/位置/不透明度改变渲染像素、二次编辑与删除撤销、`.comp` 保存重开联动回忆与全分辨率导出一致、原图保持只读）与 L3 原生 macOS UI 测试及浅/深色截图验视。

**不做：**
- 不引入任何来源不明的第三方贴纸素材包。
- 不含涂鸦画笔与马赛克（归属 T-0407）。

## 验收标准

- [x] AC1（12 枚原创透明 PNG 生日贴纸与许可登记）：`app/Resources/Stickers/` 随包提供全部 12 枚 256×256 透明 RGBA 生日贴纸 PNG，由 `tools/generate_stickers.py` 确定性原创生成并在 `LICENSES.md`、`Notices/licenses.json` 与 `Notices/iosps-original-stickers.txt` 完整登记；随包 `Stickers/` 与 `Notices/` 经 CI `diff -rq` 核对一致且 `LicenseNoticeTests` 通过。（L0 + L2）
- [x] AC2（贴纸叠加、变换、重开与导出闭环）：全部 12 枚贴纸解码互异且保留透明边；新增贴纸支持缩放、旋转、位置与不透明度调节，取消不留撤销记录，应用仅提交 1 步撤销并支持撤销/重做、二次调整与删除；`.comp` 保存重开后贴纸图层、角度与透明度完整保留且全分辨率导出像素一致，并触发回忆联动。（L2：`PhotoStickerTests` 全绿）
- [x] AC3（原生 UI 贴纸流程与外观）：原生 macOS 窗口进入「贴纸包」，切换多枚生日贴纸、调整大小/旋转与位置并应用，保存后重启切换深色模式，捕获浅色贴纸面板与深色成品截图并由人工审视；原图保持只读。（L3：`PhotoStickerUITests` 及产物回读全绿）
- [x] AC4（零回归与离线纯净）：既有全部 68 SwiftPM + 35 宿主 + 14 UI 用例零回归零跳过，Release 签名包保持 `arm64`、`minos 26.0`、空权限 `{}` 与零未核实二进制。（L0/L1/L2/L3：`xcode-27` CI 全绿 + Windows 独立验视）

## 实施要点

- **分支与基线**：基于已验收通过的 `codex/t-0405-photo-text-tool`（`0929d6c6d84672d441fd25180a39046b8aa0882c`）新建隔离 worktree `artifacts/worktrees/t-0406-photo-stickers` 与分支 `codex/t-0406-photo-stickers`。
- **透明通道与非破坏图层**：贴纸作为独立 `ImageLayer` 叠加在底图之上，复用 Compositor 原生 `LayerTransform`（含 `origin`、`size`、`rotation`）与 `ImageLayer.opacity`，通过规范图层名称前缀（`"贴纸 · "`）在 `.comp` 重开后精准识别并支持二次编辑与删除，无需改动上游 `.comp` 文件格式。
- **侧栏紧凑复用**：在「文字与装饰」区将「添加文字…」与「贴纸包…」排为双列小按钮，不增加主工具栏高度；固定底部「编辑历史」保持常驻可见。

## 需要用户提供 / 确认

- 无

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-29：`T-0405` 全绿收口为 `done` 后滚动细化创建本卡并转为 `in-progress`（WIP = 1），基于 `codex/t-0405-photo-text-tool`（`0929d6c6`）启动实现。
- 2026-11-29：一次性全绿通过云端 `xcode-27` CI（分支 `codex/t-0406-photo-stickers`，SHA `62d955e6b60e0f3fb2869b6f393c2e3045219ed8`，run `46255141124`，总耗时 28m02s，macOS 27.0.1 / 26A434，Xcode 27.1 / Swift 6.4）：68 SwiftPM + 37 宿主（含 `PhotoStickerTests` 2/2 与 `LicenseNoticeTests` 1/1）+ 15 UI（含 `PhotoStickerUITests` 1/1）= 120/120 零失败零跳过；`diff -rq app/Resources/Stickers` 与 `Notices` 全一致；产物已下载至 `artifacts/photo-stickers/46255141124/` 并经 `python artifacts/photo-stickers/verify_t0406.py` 全绿验视（Release ZIP 9.51 MB，SHA-256 `cd659e75d42fdd2d77e2e0300351c684535ffe2851b32510e98ac2b236b2980a`，实启 Mach-O SHA-256 `3b5169cd4e7c7c9d6362b43481112ee31dc47a3403b3052efaf29bea7c98c16e`，`arm64` / `minos 26.0` / 空权限 `{}` / 12 枚随包 256×256 RGBA PNG 逐文件 SHA-256 及 `iosps-original-stickers` 许可原文核验一致）；已亲自审视两张 960×640 原生截图（`sticker-panel-light` -> `34D70CCE-174E-4D8E-A031-24AEBE87495A.png` 清晰展示 12 枚原创生日贴纸 4×3 缩略图网格、旋转 20° 生日蛋糕实景预览与全控件零滚动呈现；`sticker-applied-dark` -> `1C84D48E-2DAC-4FC0-B204-A7EB4FB6031C.png` 清晰展示深色重启恢复后的气球+蛋糕双贴纸成品与可二次调整条目），AC1–AC4 全部实证，收口为 `done`。
- 2026-11-29：接续时重新查询 [run 46255141124](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46255141124)，确认 `success` 与候选 SHA 一致。重新下载构建产物和 UTF-8 日志，逐文件复核与既有证据一致（日志仅有 BOM 差异），重跑独立脚本，重新打开两张截图。AC1–AC4 复验通过，T-0407 以该提交为直接基线。
