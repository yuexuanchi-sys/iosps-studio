---
id: T-0601
title: 多段剪辑时间轴命令
milestone: M6
status: done
priority: P0
modules: TimelineKit
features: F-16
depends: T-0501
verify: L0,L1
owner: AI
updated: 2026-11-24
---

# T-0601 · 多段剪辑时间轴命令

## 目标与范围

为 T-0602 提供主线单轨片段裁切、分割、删除、换序及撤销／重做。复用已有的 30 fps 时间轴和命令栈。正常 App 编辑入口和完整工程恢复由 T-0602 验收。

## 背景与依据

- [F-16](../docs/product/prd.md)、[时间轴基础](T-0501-memory-templates-and-timeline.md)、[原生剪辑底座隔离证据](T-0607-open-source-video-editor-spike.md)、[模块卡](../docs/architecture/modules.md)。

## 验收标准

- [x] AC1：两个来源的区间在整数帧网格裁切、分割、删除及重新排序。序列重排后按新顺序计算绝对位置。相同原件的不同片段可独立编辑。
- [x] AC2：命令进入既有撤销栈，完整往返；非法索引、越界裁切或空区间等失败原子。修改保留相邻关系未变的转场数据，新交界默认为硬切，非法转场仍走既有验证。
- [x] AC3：`swift test --package-path app` 通过旧时间轴验证及新的边界、命令往返用例。

## 实施要点

- 假设：以片段索引定位当前时间轴，裁切和分割参数相对于片段入点。旧工程 Codable 保持现有存储字段。变化交界默认无叠化，未变化的边界保留，仍需符合原有叠化约束。
- 文件：`app/Sources/TimelineKit/TimelineEdit.swift` 与 `app/Tests/TimelineKitTests/TimelineEditTests.swift`。使用 `Timeline` 构造器验证变换，复用 BirthdayCore `EditCommand` 与 `UndoStack`。
- AC1/AC2：`swift test --package-path app --filter TimelineEditTests`，预期常规与边界用例通过。AC3：任务分支 macOS CI 全量 SwiftPM，保留旧工程及原有 App 测试。

## 验收记录

| AC | 预期 | 实际结果 | 环境 | 命令或 run ID＋SHA | 证据路径 |
|---|---|---|---|---|---|
| AC1 | 两源及重复片段支持四种编辑，输出位置精确 | 合成 60、30 帧素材裁切、分割、换序、删除通过。尾段与时间轴位置按 30 fps 精确计算 | macOS CI arm64，Swift 6.3.3 | [45414940236](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/45414940236)，`88d5a17514fd989e8bf8058fec4978d85080a301` | `artifacts/timeline/45414940236/run.log` 中 `testTrimSplitReorderAndDeleteUseExactFrameBoundaries` |
| AC2 | 失败状态原子，撤销和重做复原，保留未变化转场 | 4 次撤销与重做、空草稿、重叠约束、接近 `Int.max`、过期命令、无效区间和稳定 Codable 往返均通过 | 同一 macOS CI | 同 run 与 SHA，新的 `TimelineEditTests` 4/4 | 同日志 |
| AC3 | 全量逻辑、旧行为和 App 回归通过 | SwiftPM 52/52，宿主 5/5、UI 1/1，通过 Release 构建和 ZIP 回读，四张生日快照与 44935080119 字节一致 | 同一 macOS CI 和 Windows 回读 | 同 run 与 SHA，`swift test --package-path app` | 同日志，ZIP 与截图在同目录 |

## 进度日志

- 2026-11-24：`codex/t-0601-video-timeline` 提交值语义时间轴编辑，复用 `UndoStack`，无工程文件格式变化。Windows 未安装 Swift，本地筛选命令无法执行，在 CI 全量运行。自查通过，任务要求全部核验，主线剪辑 UI 接入由 T-0602 验收。
