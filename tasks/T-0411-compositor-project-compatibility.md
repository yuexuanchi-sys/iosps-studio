---
id: T-0411
title: 保留旧修图工程、草稿和回忆连接
milestone: M4
status: ready
priority: P0
modules: ImageEngine, AppMac, MediaIO, BirthdayCore
features: F-02, F-14, F-31
depends: T-0410, T-0302
verify: L0,L2,L3
owner: AI
updated: 2026-11-29
---

# T-0411 · 保留旧修图工程、草稿和回忆连接

## 目标

原型和 IOSPS 已保存的 `.comp` 工程从新的完整工作区继续编辑。保存、双槽草稿恢复及回忆登记沿一个工程标识和提交事务运行。

## 背景与依据

- [恢复计划](../docs/workflow/compositor-restoration-plan.md)、[T-0401 保存与恢复](T-0401-photo-editor-foundation.md)、[T-0302 作品时间线](T-0302-edited-photo-memories.md)、[基线清单](T-0409-compositor-upstream-inventory.md)。

## 验收标准

- [ ] AC1　T-0409 两组历史 `.comp` 可用正常入口读取、副本保存、关闭和重开。对照项目 ID、画布、层级、变换、蒙版、文字／贴纸及基准渲染。无法读取的版本或资源有可恢复提示，源工程的文件校验和保持。（L2/L3）
- [ ] AC2　一次实质保存更新一次原回忆条目；另存为分配新工程标识，后续保存更新相应项目。取消、失败、仅导出、草稿写入和恢复保持回忆列表不变。以既有边界用例覆盖写入失败、重复保存、目标冲突及重试。（L2）
- [ ] AC3　同一文档退出后从有效草稿或回忆重开。主槽损坏使用备槽，失败不覆盖有效文件，多个标签顺序写入各自的草稿。签名 Release 实启、浅深色恢复截图及仓库检查有独立证据。（L0/L2/L3）

## 实施要点

1. 对照 `ProjectController`、`ProjectStore` 和 T-0401 的 `PhotoEditingSession`／`PhotoProjectAdapter`，把保存回调挂到成功提交的文档事务。沿用 `PhotoProjectReference`、`PhotoProjectSavedEvent` 和 `PhotoContentFingerprint`，每个项目协调写入、活跃会话与最近成功版本。
2. 复用同目录暂存、原子替换和双槽校验；给多个活动文档测试不同草稿键和退出时的冲刷顺序。保留旧版本解码。已解码的一般图层直接在完整工作区编辑；遇到额外的 IOSPS 数据用兼容读取处理并保留基准工程。
3. 迁移 `PhotoEditingSessionTests` 的保存矩阵和回忆回归，扩充旧包的结构检查、同路径冲突、连续成功保存和失败重试。将回忆「继续编辑」路由到已打开的文档或从 `.comp` 打开新标签，继续验证短片交接。

## 进度日志

- 2026-11-29　创建任务卡，待 T-0410 工作区验收后执行。
