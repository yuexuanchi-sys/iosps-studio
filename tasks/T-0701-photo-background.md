---
id: T-0701
title: 一键抠图与换背景
milestone: M7
status: done
priority: P1
modules: ImageEngine, AppMac
features: F-21
depends: T-0401
verify: L0,L1,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0701 · 一键抠图与换背景

## 目标

从修图侧栏一键识别前景，预览透明、纯色或从 Finder 选取的照片背景。提交后保留主体和原图像素，可以撤销、保存、重开和全分辨率导出。

## 背景与依据

- [功能清单 F-21](../docs/product/features.md)、[PRD](../docs/product/prd.md)、[修图交互流程](../docs/product/ux-flows.md)、[易用性原则](../docs/product/ux-principles.md)、[模块边界](../docs/architecture/modules.md)、[T-0401](T-0401-photo-editor-foundation.md)、[T-0407](T-0407-photo-doodle-mosaic.md)。
- 使用 Compositor 已接入的 [Vision 前景实例遮罩](https://developer.apple.com/documentation/vision/vngenerateforegroundinstancemaskrequest)。

## 验收标准

- [x] AC1：正常修图入口可异步识别显著前景。透明预览保留主体，主体以外可透明，原始照片及文字、贴纸叠加图层保留。无可用主体或处理失败有明确反馈并可安全返回。`PhotoBackgroundTests` 在 CC0 照片上实际运行 Vision 并检查透明度范围、原始图像对象、原始文件字节及叠加层。坏背景文件验证错误路径保留预览，可取消。（L2，run `46286970069`）
- [x] AC2：同一宿主用例核对透明、预设纯色和本地照片预览、坏文件回退、单次提交、撤销/重做，以及 `.comp` 重开和 451×300 无损 PNG 的逐像素一致性。照片背景以等比铺满的图层变换提交。（L2）
- [x] AC3：`PhotoBackgroundUITests` 从选图进入抠图并应用预设浅蓝背景，核对 1 步历史与保存重启，浅深色截图已亲自打开。签名 ZIP、实启哈希、空权限、`arm64` 与最低系统 `26.0` 均通过独立验视，124/124 全通过。（L0–L3）

## 实施要点

- 基线为 `codex/t-0407-photo-doodle-mosaic` 的 `396b7fb7de3adc192c269fde86d9f4bf117c6dae`，在 `artifacts/worktrees/t-0701-photo-background` 使用 `codex/t-0701-photo-background`。
- 调用现有 `SubjectRemoval` 获取软遮罩，适配层将其应用到照片图层，替换背景以独立的底部像素图层持久化。预览使用当前工程的显示栈，应用前恢复原状态再通过一个历史事务提交最终图层。
- 假设首版提供透明、现有色板中的纯色与本地照片。背景照片等比居中铺满，随 `.comp` 存入编辑所需像素。测试使用 CC0 照片，测试素材与 Release 资源分离。

## 需要用户提供 / 确认

- 无。

## 进度日志
<!-- 只追加，不修改；最新的在最下面 -->
- 2026-11-29：T-0407 已经云端回归和独立验视，按 M7 优先顺序细化本卡并建立隔离工作树。
- 2026-11-29：实现 Vision 主体遮罩与三种背景预览，接入宿主像素测试和原生浅深色流程。候选 `21096607fcdac0339a03b66514c8894cea53e325` 已推送到任务分支，[run 46286970069](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46286970069) 运行中。测试图许可见 `app/Tests/PhotoBackgroundFixtures/LICENSE.md`，工作流检查测试照片不进入签名 Release。Windows 仓库自检 0 error。
- 2026-11-29：[run 46286970069](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46286970069) 通过 68 SwiftPM、39 宿主、17 UI，共 124 项，零失败零跳过。证据在 `artifacts/photo-background/46286970069/`，包括 UTF-8 日志、`windows-readback.txt` 及签名 ZIP（SHA-256 `076df649b038cd0e72957d13fc2f6508004db24c04a38f39659d07bec47bde77`、实启 Mach-O `48de0c7bd156a459520779c9efd5ded6b4b045a8213b76cb36336eadd9e748f8`）。亲自打开 `background-panel-light`（`F70D97FF-1AF9-47E4-825D-AA7DB5D6F066.png`）与 `background-restored-dark`（`4EF912F9-2A5A-45B2-9873-62F79B318AFF.png`），两张均为 960×640，浅蓝背景环绕可辨识主体，深色重启恢复相同画面。自查通过，测试图不在签名 Release 内。无主体提示有代码路径，本轮证据覆盖实际识别与坏背景文件恢复。
