---
id: T-0703
title: 局部人像美颜（磨皮和提亮）
milestone: M7
status: done
priority: P1
modules: ImageEngine, AppMac
features: F-23
depends: T-0403
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0703 · 局部人像美颜（磨皮和提亮）

## 目标

从修图入口离线检测人脸，分别预览和调整面部磨皮、提亮。单次确认计一步撤销，可保存、重开和按原分辨率导出。

## 背景与依据

- [功能清单 F-23](../docs/product/features.md)、[修图流程](../docs/product/ux-flows.md)、[易用性原则](../docs/product/ux-principles.md)、[模块边界](../docs/architecture/modules.md)、[T-0403 基础调色](T-0403-photo-basic-adjustments.md)。
- [Apple Vision 人脸特征点](https://developer.apple.com/documentation/vision/vndetectfacelandmarksrequest)。

## 验收标准

- [x] AC1：在公有领域固定人像上实际运行 Vision。磨皮和提亮可分别调整，面部像素有变化，眼、嘴和面部之外保留细节。无可用人脸时有明确反馈，历史保持不变。（L2，`PhotoBeautyTests` 2/2，run `46293800550`）
- [x] AC2：原图对比、重置及取消保持当前工程；一次应用只新增 1 步，可撤销和重做，原始文件只读，`.comp` 重开和全分辨率 PNG 导出逐像素一致。（同一宿主日志与像素比较）
- [x] AC3：原生窗口验证正常入口、滑杆、应用、保存及深色恢复。两张原生截图打开验视；全量云端回归、签名 ZIP、实启哈希、空权限、arm64、macOS 26.0 最低版本独立核验。（同 run `PhotoBeautyUITests` 1/1、127/127 和独立验视）

## 实施要点

- 从 T-0701 验收候选 `21096607fcdac0339a03b66514c8894cea53e325` 创建 `codex/t-0703-photo-beauty`，工作树 `artifacts/worktrees/t-0703-photo-beauty`。
- 将 Vision 面部区域归一到照片像素坐标，生成软遮罩，排除眼眉和嘴唇。通过 Compositor 滤镜会话复用代理图预览、原图对比、历史和全尺寸确认。
- 假设首版将美白表现为局部提亮。两个滑杆分别控制轻微平滑和提亮，默认强度偏低；测试使用经许可且移除拍摄元数据的公开人像，Release 不含该图片。

## 需要用户提供 / 确认

- 无。

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-29：在 T-0701 实际 Vision、浅深截图和签名包验收后开工，WIP = 1。
- 2026-11-29：候选 `0ad38385f4d05cb187a3b7b1e0f6e692c00b23ad` 将磨皮和提亮接入代理图预览及全尺寸提交，加入公有领域 NASA 测试照片和无脸合成样例。Windows 仓库自检 0 error，候选已推送并触发 [run 46290651353](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46290651353)。
- 2026-11-29：首轮 68 SwiftPM + 41 宿主 + 18 UI = 127/127 全通过，下载签名包及 UTF-8 日志，实启哈希、空权限及部署目标均通过独立验视。打开 `artifacts/photo-beauty/46290651353/photo-beauty/` 两张原生截图后发现美颜面板下有重复的旧调色按钮。已将美颜面板独立接入侧栏，并在原生测试加入两项回归断言。等待修正候选的全量回归和截图。
- 2026-11-29：修正提交 `972fb9929f644d1d98bee18548d35d6573fa2b02` 已推送。同 SHA 的 [run 46293800550](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46293800550) 正在回归，任务保留 `in-progress`。
- 2026-11-29：[run 46293800550](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46293800550) 通过 68 SwiftPM、41 宿主、18 UI，共 127 项，零失败零跳过。产物、UTF-8 日志与独立验视在 `artifacts/photo-beauty/46293800550/`。签名 ZIP SHA-256 `88d123f1bd0c8f3e9eb125f5b2315c74e6748a4b61227898cb179fc6eb282a51`，实启 Mach-O `1d132b3c318544a12216946a411e9c7be6ee95b76a877c54c30425c425e9e71d`，目录中 `windows-readback.txt` 保留核对结果。亲自打开 `beauty-panel-light`（`CD738296-A64A-412B-9891-76020650983B.png`）和 `beauty-restored-dark`（`8BCA7EB1-2AB2-496B-992B-4DDB8AB908A3.png`），浅色只显示一组美颜操作，深色恢复照片和常规工具入口。自查通过，测试人像未进入签名包，状态为 `done`。
