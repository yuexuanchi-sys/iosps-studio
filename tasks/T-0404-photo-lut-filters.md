---
id: T-0404
title: 滤镜预设（原创 3D LUT 生成 + 12 套内置滤镜与强度滑杆）
milestone: M4
status: done
priority: P0
modules: ImageEngine, Assets, AppMac
features: F-09
depends: T-0403
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0404 · 滤镜预设（原创 3D LUT 生成 + 12 套内置滤镜与强度滑杆）

## 目标

以确定性脚本原创生成 12 套风格各异、许可完全干净的标准 3D `.cube` LUT 文件并随包登记许可，在修图工作区提供实时预览的滤镜预设切换、强度滑杆（0%–100%）、原图对比与单步撤销提交，完整交付 F-09。

## 背景与依据

- [PRD §3/F-09](../docs/product/prd.md)、[功能清单](../docs/product/features.md)、[交互流程 §7](../docs/product/ux-flows.md)、[模块边界](../docs/architecture/modules.md)、[T-0403](T-0403-photo-basic-adjustments.md)、[T-0706](T-0706-about-and-license-notices.md)。

## 范围

**做：**
- 新增确定性脚本 `tools/generate_luts.py`，以纯数学 sRGB 色彩映射生成 **12 套 17×17×17 标准 `.cube` 3D LUT** 到 `app/Resources/LUTs/`（暖纸相册、烛光微醺、晴日午后、樱粉柔雾、暖金胶片、清新青绿、晚霞橘光、复古褪色、清冷蓝调、森系深绿、经典黑白、旧时光棕），并全量登记于 `app/Resources/LICENSES.md`、`app/Resources/Notices/licenses.json` 与 `app/Resources/Notices/iosps-original-luts.txt`（零第三方版权风险）。
- 在 `app/ImageEngine/Adapter/PhotoFilterPreset.swift` 实现标准 `.cube` 解析器、内存缓存与 Core Image `CIColorCube` + `CIDissolveTransition` 强度融合管线（原图/0% 强度逐像素恒等；50% 位于原图与 100% 之间；12 套滤镜输出互不相同且方向正确），接入 Compositor `FilterKind.lutFilter` 实时画布预览与单步撤销提交。
- 在 `PhotoEditorView` 增加中文「滤镜预设」面板（原图 + 12 套预设网格选择、强度滑杆 0%–100%、对比原图切换、取消与应用），同步纳入 `project.yml` 资源打包与 `ci.yml` `diff -rq` 随包核对。
- 编写 L2 宿主像素级单测（`PhotoFilterPresetTests`：校验全部 12 份随包 `.cube` 可解析且尺寸为 17³、12 套滤镜输出像素两两互异、经典黑白去色/暖纸与烛光偏暖/清冷蓝调偏冷/复古褪色抬黑、0% 恒等与 50% 单调插值、取消无撤销记录、应用计 1 步撤销/重做及保存重开联动回忆）与 L3 原生 macOS UI 端到端测试及浅/深色截图验视。

**不做：**
- 不引入任何外部商业/第三方来源不明的 `.cube` 或 `.bin` 查找表。
- 不含文字、贴纸、涂鸦与马赛克（归属 T-0405–T-0407）。

## 验收标准

- [x] AC1（原创 12 套 `.cube` LUT 与许可登记）：`app/Resources/LUTs/` 随包提供全部 12 份有效 17×17×17 `.cube` LUT 文件，均由仓库脚本 `tools/generate_luts.py` 确定性原创生成并在 `LICENSES.md`、`Notices/licenses.json` 与 `Notices/iosps-original-luts.txt` 完整登记；随包 `LUTs/` 与 `Notices/` 经 CI `diff -rq` 核对一致且 `LicenseNoticeTests` 通过。（L0 + L2）
- [x] AC2（解析、强度插值、像素效果与撤销闭环）：全部 12 套预设在合成测试图上生成 12 份互不相同的色彩输出且主要风格方向正确（如黑白去色、暖纸/烛光偏暖、清冷蓝调偏冷、复古褪色抬升黑位）；选择「原图」或强度 0% 保持逐像素恒等，50% 强度处于原图与 100% 之间；取消不留撤销记录，应用仅提交 1 步撤销并支持撤销/重做、`.comp` 保存重开与回忆联动。（L2：`PhotoFilterPresetTests` 全绿）
- [x] AC3（原生 UI 滤镜流程与外观）：原生 macOS 窗口从「滤镜预设」切换多套预设、调节强度滑杆、切换对比原图并应用，捕获浅色滤镜面板与深色应用后截图并由人工审视；原图文件保持只读零修改。（L3：`PhotoFilterPresetUITests` 及产物回读全绿）
- [x] AC4（零回归与离线纯净）：既有全部 68 SwiftPM + 30 宿主 + 12 UI 用例零回归零跳过，Release 签名包保持 `arm64`、`minos 26.0`、空权限 `{}` 与零未核实二进制。（L0/L1/L2/L3：`xcode-27` CI 全绿 + Windows 独立验视）

## 实施要点

- **分支与基线**：基于已验收通过的 `codex/t-0408-photo-export-share`（`820a3f24bf678b395e756efbcafed0be4e5109bb`）新建隔离 worktree `artifacts/worktrees/t-0404-photo-lut-filters` 与分支 `codex/t-0404-photo-lut-filters`。
- **`.cube` 与 `CIColorCube` 内存序**：标准 `.cube` 规范规定循环顺序为 B 外层、G 中层、R 内层（R 变化最快），与 Core Image `CIColorCube` 的 `Float32 RGBA` 数据布局完全一致；直接按顺序填充 `(r, g, b, 1.0)` `Float32` 四元组并缓存解析结果即可获得毫秒级实时预览。
- **强度线性融合**：强度 `0.0` 直接返回原图（恒等），`1.0` 直接返回 `CIColorCube` 输出，`(0, 1)` 区间使用 `CIDissolveTransition`（`inputImage: original`, `inputTargetImage: filtered`, `inputTime: intensity`）保证平滑线性插值且无色彩空间漂移。
- **资源打包与关于页致谢**：在 `app/project.yml` 将 `Resources/LUTs` 加入 `AppMac` resources，在 `app/Resources/Notices/licenses.json` 注册 `iosps-original-luts`，`AboutLicensesView` 自动展示原创滤镜 LUT 致谢原文。

## 需要用户提供 / 确认

- 无

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-29：`T-0408` 一次性全绿收口为 `done` 后滚动细化创建本卡并转为 `in-progress`（WIP = 1），基于 `codex/t-0408-photo-export-share`（`820a3f24`）启动实现。
- 2026-11-29：一次性全绿通过云端 `xcode-27` CI（分支 `codex/t-0404-photo-lut-filters`，SHA `1da64ce2477f146b8e407a43bbafad533d55fab5`，run `46243127487`，总耗时 20m52s，macOS 27.0.1 / 26A434，Xcode 27.1 / Swift 6.4）：68 SwiftPM + 33 宿主（含 `PhotoFilterPresetTests` 3/3 与 `LicenseNoticeTests` 1/1）+ 13 UI（含 `PhotoFilterPresetUITests` 1/1）= 114/114 零失败零跳过；`diff -rq app/Resources/LUTs` 与 `Notices` 全一致；产物已下载至 `artifacts/photo-filters/46243127487/` 并经 `python artifacts/photo-filters/verify_t0404.py` 全绿验视（Release ZIP 9.27 MB，SHA-256 `e0029fe48ace00f1d4cbf817d9290fc0d4c418b8e13eb20ff6cc248182960d73`，实启 Mach-O SHA-256 `f9f0f7a51f8012c8fd1a33fea04b7b3b011c6dd728d4d57d6cbfd48a11b803c5`，`arm64` / `minos 26.0` / 空权限 `{}` / 12 份 `.cube` 逐文件 SHA-256 与 `iosps-original-luts` 许可原文核验一致）；已亲自审视两张 960×640 原生截图（`filter-panel-light` -> `1A47BD1D-6F9E-4EC2-BE3F-3B907F3B0C0C.png` 清晰展示 12 套预设网格、烛光微醺选中态、75% 强度滑杆与实时暖光画布；`filter-applied-dark` -> `46C71FA0-63D6-47C1-854E-DE75822470CC.png` 清晰展示深色重启恢复后的晚霞橘光成品与完整右侧工具栏），AC1–AC4 全部实证，收口为 `done`。
