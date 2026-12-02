---
id: T-0414
title: 选区、蒙版与上游通道工具
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac
features: F-31
depends: T-0413
verify: L0,L2,L3
owner: AI
updated: 2026-12-01
---

# T-0414 · 选区、蒙版与上游通道工具

## 目标

恢复固定上游的选区、图层蒙版和通道打包工具，补齐工作区菜单命令、快捷键注册、工具栏当前编辑目标指示及 Channel Pack 缺省／空通道反馈，并在含毛发边缘与透明区域的有许可样本及四张灰度标记图上完成自动化宿主与原生 UI 回归验收。

## 对应源码

`app/ImageEngine/Compositor/Document/Selection.swift`、`SelectionEdits.swift`、`MagicWand.swift`、`ObjectSelection.swift`、`SubjectRemoval.swift`、`ColorRangeSelection.swift`、`MaskTracing.swift`、`FloatingSelection.swift`、`LayerMask.swift`、`LiveLayerMask.swift`、`SplitChannels.swift`、`ColorPalette.swift`、`EditorSession+Brush.swift`、`IO/ChannelPack.swift`、`UI/LassoControls.swift`、`UI/ColorRangeSheet.swift`、`UI/LayerMaskMenu.swift`、`UI/BrushControls.swift`、`UI/TransformInspector.swift`、`UI/GradientControls.swift`、`UI/ToolHeaderStyle.swift`、`UI/ExportAsSheet.swift`、`UI/ColorPaletteControls.swift`、`UI/ToolRail.swift`、`app/Apps/Mac/CompositorWorkspaceCommands.swift`。

## 实施顺序

1. 登记并逐项接通矩形／圆形选框、自由与多边形套索、魔棒和物体／主体选区，复用上游增减、收扩、羽化、反选、移动、色彩范围和加载图层像素／蒙版黑色区域操作；在 `CompositorWorkspaceCommands` 接通「选择」菜单、前景／背景填充与清除选区像素、剪贴蒙版与图层蒙版子菜单、图像反相与通道拆层，并同步 `boundMenuShortcuts` 与中英文命令搜索别名。
2. 让当前图层、组与剪贴关系能够使用原生蒙版；保留黑白灰绘制（含 50% 灰直接绘／填及透明度／软边灰阶）、填充、反相、羽化、联动和独立变换；修复组蒙版独立偏移的导出渲染一致性，并在工具栏固定位置显示当前编辑目标徽标（`EditTargetBadge`）。
3. 恢复 Channel Pack 与颜色通道拆层，修复 `ChannelPack.defaultSource` 跳过调整层及缺失源层校验；在 `ExportAsSheet` 采用紧凑 2×2 通道映射与导出前通道映射摘要／空通道及无可用源层提示，核对 RGBA、遮罩和缺省通道。保存可重复使用的 Alpha 通道与专业路径在 T-0425 补齐。

## 交付物与检查

| 验收项 | 矩阵覆盖 | 交付物 | 检查方法 |
|---|---|---|---|
| AC1 | S-01–S-09、S-11、S-13、K-04、K-06–K-08 | `CompositorWorkspaceCommands.swift`、`ColorPalette.swift`、`EditorSession.swift`、`EditorSession+Brush.swift`、`BrushControls.swift`、`ColorPaletteControls.swift`、`LassoControls.swift`、`ColorRangeSheet.swift` | `AppMacTests/CompositorSelectionsMasksTests`：使用 CC0 1.0 `PhotoBackgroundFixtures/chelsea.png`（毛发边缘）叠加透明画布边距，依次验证矩形／椭圆选框、自由与多边形套索（含撤点与取消）、魔棒（邻接／非邻接／容差）、Vision 物体与主体选区（含有主体与无主体恢复）、Color Range 抽色与取消、选区增减／反选／移动轮廓／收扩／羽化、浮动像素变换与移动／复制选中像素、加载图层像素与蒙版黑区；由羽化选区生成蒙版并用黑（0）、50% 灰（128）、白（255）编辑后解绑并独立变换蒙版，保存 `.comp` 重开核对像素、蒙版与可再编辑性 |
| AC2 | S-10–S-13、K-03–K-05 | `CompositorWorkspaceCommands.swift`、`ToolHeaderStyle.swift`（`EditTargetBadge`）、`BrushControls.swift`、`LassoControls.swift`、`TransformInspector.swift`、`GradientControls.swift`、`LayerMaskMenu.swift`、`LiveLayerMask.swift`、`ImageExporter.swift` | `AppMacTests/CompositorSelectionsMasksTests` + `AppMacUITests/CompositorSelectionsMasksUITests`：两层与嵌套组验证图层蒙版（四初值）、组蒙版及剪贴蒙版（含文字图层作为剪贴基底），验证切目标时工具栏目标徽标更新且画笔／填充／清除／反相只作用于对应目标，启停／删除／复制／联动与每步撤销重做一致；原生 UI 从 `--compositor-workspace` 正常入口完成选区、蒙版、剪贴与目标切换，采集 960×640 浅深色原生截图 |
| AC3 | S-14、E-13 | `IO/ChannelPack.swift`、`UI/ExportAsSheet.swift`、`CompositorWorkspaceCommands.swift` | `AppMacTests/CompositorChannelPackTests` + `AppMacUITests/CompositorSelectionsMasksUITests`：四张带独特标记的灰度图打包为直通 RGBA PNG（含 `alpha = 0` 下 RGB 保真），再经 `splitChannels()` 拆为四层逐通道比对像素与透明度；验证空通道默认填充、缺失源层拒绝、调整层过滤、无像素层文档提示与取消导出保持工程原样；原生 UI 打开「导出为… → Channel Pack」验证导出前通道映射摘要可见、取消保持原工程，并执行「图像 › 拆分 RGBA 通道为图层」与撤销 |

## 验收标准

- [x] AC1　在包含毛发边缘和透明区域的有许可样本中，用选区增减和羽化生成蒙版。用黑、白、灰编辑并变换蒙版，保存重开后像素和蒙版仍可改。 — 证据：候选 SHA `5d7c3ce6c2de8849c35fb8fb16ce109933a60135` 全量 [run 46714901164](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46714901164) 通过 `CompositorSelectionsMasksTests/testFurSampleSelectionsFeatherMaskBlackGrayWhiteTransformAndReopen`；Windows 独立回读 `artifacts/compositor-selections/46714901164/windows-readback.txt` 核实保存前与重开合成图 520×360 字节一致（SHA-256 `a864d6b190cd2ab37857ae87d961b5c0335b53bcfa905e0e14d89659f7aef1cd`），并修复 `SubjectRemoval.MaskCache` 仅存 `ObjectIdentifier` 引发的跨画布 ABA 指针复用漏洞。
- [x] AC2　对两层及嵌套组分别验证图层、组和剪贴蒙版，切目标时画笔更新正确层或蒙版，每次命令可以撤销。跑浅深色原生截图。 — 证据：[run 46714901164](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46714901164) 通过 `CompositorSelectionsMasksTests/testLayerFolderAndClippingMasksTargetRoutingAndUndo` 与 `CompositorSelectionsMasksUITests/testSelectionsMasksClippingAndTargetBadgeLightAndDark`；160×120 组/剪贴重开合成图字节一致（SHA-256 `329a2d3427f050904e9a15bb00b0096489fbc32c334d14fd39d6e306a3282408`）；亲自打开并目视验过 960×640 浅色截图 `B370F996-0F0F-433F-BF87-14DEEA527382.png`（SHA-256 `79f9b4a000cc795fe2f6c447dc15b069dc431009861de6791ca3c74afee37d3f`）与深色截图 `3A2F6420-AF6F-419A-A159-1D1D88908205.png`（SHA-256 `c8dd149a2344fa3d8b378eb9055b8e057a8024d979e70ddae1606746ac41b802`），固定 `EditTargetBadge`（`蒙版 · Accent`）、`Gray · 50%` / `Black · Hide`、选区蚂蚁线与 `↳ Card / Clipped to Sky` 清晰无遮挡。
- [x] AC3　用四张不同灰度标记图打包再拆分 RGBA，逐通道对照像素与透明度。取消或无有效目标保持工程，导出前能看出通道映射。 — 证据：[run 46714901164](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46714901164) 通过 `CompositorChannelPackTests/testChannelPackAndSplitChannelsRoundTripPixelByPixel`、`CompositorChannelPackTests/testChannelPackDefaultsEmptyChannelsAndInvalidTargetGuards` 与 `CompositorSelectionsMasksUITests/testChannelPackMappingPreviewCancelAndSplitChannels`；Windows 纯 Python PNG IDAT 独立回读 64×48 直通 RGBA 全部 3072/3072 像素（含 `alpha = 0` 下 RGB 保真，SHA-256 `00cffe30d9463f4998f648920d45ed8bbb488ac78c60496e48386f57dfefa8e5`）；亲自打开并目视验过修复后的 960×640 `compositor-channel-pack` 截图 `C747FE7D-6370-469F-834F-ED8B38B367E1.png`（SHA-256 `9d13f4ab4b445c3039ad480b5077d4b6dfdce753baa0b19e2e37eb78819456c8`），确认 `Red`/`Green`/`Blue`/`Alpha` 四标签、通道映射摘要与底部 `Cancel`/`Export…` 按钮全部完整可见无裁切。

## 验收证据与进度日志

- **2026-12-01 · 最终全量验收通过**：
  - 最终候选 SHA：`5d7c3ce6c2de8849c35fb8fb16ce109933a60135`（分支 `codex/t-0414-compositor-selections-masks`）。
  - 定向预检 CI：[run 46711684284](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46711684284)（通过，归档于 `artifacts/compositor-selections/46711684284/`）。
  - 全量验收 CI：[run 46714901164](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46714901164) — 178/178 全部通过（73 SwiftPM [59 XCTest + 14 Swift Testing] + 74 AppMac 宿主 + 31 AppMac 原生 UI，0 失败、0 跳过）。
  - 签名 Release 包与实启：ZIP `10,632,846` 字节（SHA-256 `6db145b51a92187da71c7d9fd8eb8d375ee8dc75cec476a1ab17c2bda0547842`），实启 Mach-O SHA-256 `b5b3f060303638755e9aff6b12f60f2110c7565a0e557069bb01827716e9cce1`（`--compositor-workspace`），arm64 / macOS 26.0 / `adhoc`（`hashes=1762+3`、`Sealed Resources files=50`、`CDHash=4203d2c6f9246186ccdf6d5177f50773a6941a8e`）/ 空 entitlements `{}` / 禁含夹具与外部二进制均缺席。
  - 过程中发现并修复的两处真实问题：（1）全量回归 [run 46685506880](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46685506880) 暴露上游 `SubjectRemoval.MaskCache` 仅以 `ObjectIdentifier` 缓存而未持有源 `CGImage` 导致的跨画布 ABA 指针复用漏洞，已改为持有 `key: CGImage?` 并用 `key === image` 校验（对齐同模块 `RimLight.MaskCache`）；（2）[run 46698336932](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46698336932) 截图目视验收发现 `ExportAsSheet` 在 Channel Pack 模式下 640pt 窗高底部按钮裁切与 `Green`/`Alpha` 标签被压塌，已改用 200pt 紧凑预览高度与显式 4 列内嵌 `Grid` 并在 UI 测试补齐防回归坐标/宽度断言。
  - 独立回读脚本与证据：`artifacts/compositor-selections/verify_t0414.py`、`artifacts/compositor-selections/46714901164/windows-readback.txt`（前置诊断留档于 `46680974036/`、`46683486245/`、`46685506880/`、`46698336932/`）。
  - 完成前自查：全部验收项均有独立证据；新增 `app/` 变更零 `TODO`/`FIXME`/`fatalError`/`XCTSkip`；模块依赖与许可合规（测试样本仅用 CC0 1.0 `PhotoBackgroundFixtures/chelsea.png` 及合成图像，未打入 Release ZIP）；`git diff --check` 与 `python tools/check_repo.py` 均为 0 error — **自查通过**。

## 验证与交接

已按[恢复计划](../docs/workflow/compositor-restoration-plan.md)在隔离任务分支 `codex/t-0414-compositor-selections-masks` 完成 L0/L2/L3 全部验证、独立产物回读与三张原生 960×640 截图目视核验。下一张待领取任务卡为 [T-0415 绘画、修复、形状与画布内排字](T-0415-compositor-paint-retouch-type.md)。

### 2026-12-01 · 界面中文化与易上手审计对齐记录

- 本切片已完成选框／套索／魔棒／Vision 主体与物体选区、图层／组／剪贴蒙版及 RGBA 通道拆合的核心能力与「选择」菜单恢复（维持 `done` 历史证据）。
- 审核确认遗留项：`LassoControls`、`ColorRangeSheet`、`LayerMaskMenu`、`ColorPaletteControls`（`Gray · 50% / Black · Hide`）及 `ExportAsSheet` 的通道打包模式（`Red / Green / Blue / Alpha / Cancel / Export…`）仍保留英文或半英半中文案；且选区加减依赖 `Shift`／`Option` 修饰键。上述面板全量汉化（`ExportAsSheet` 由 [T-0420](../docs/workflow/compositor-task-drafts/T-0420-compositor-formats-share.md) 先行汉化，其余工具栏与弹窗由 [T-0421](../docs/workflow/compositor-task-drafts/T-0421-compositor-chinese-quick-workspace.md) 统一收口）、选区参数栏「新建／加选／减选」显式可视化按钮与蒙版「涂黑隐藏 · 涂白恢复 · 50%半透」通俗切换胶囊归入 `T-0421`，并由 [T-0430](../docs/workflow/compositor-task-drafts/T-0430-compositor-release-cutover.md) 终审。
