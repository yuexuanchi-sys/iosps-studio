---
id: T-0805
title: 最终验收完成后将 GitHub 仓库恢复为私有
milestone: M8
status: done
priority: P0
modules: infra
features: none
depends: T-0804
verify: L0
owner: AI+用户
updated: 2026-12-05
---

# T-0805 · 最终验收完成后将 GitHub 仓库恢复为私有

> **执行批次归属：批次 B6 终极收官卡** —— 严格保持 `blocked` 直至 `T-0803` 与 `T-0804` 全部验收 `done`，防止开发期间提前改回私有切断免费云端 `xcode-27` CI。

## 目标与范围

在全功能开发、最终签名包验收（T-0803）及礼物交付预案（T-0804）全部收尾后，将远端 GitHub 仓库 `yuexuanchi-sys/iosps-studio` 的可见性从开发期临时公开（Public）恢复为**私有（Private）**，并同步更新 D-04、ADR-0004 与项目状态记录。

## 背景与依据

- [STATUS.md D-04](../STATUS.md#待用户决策)、[ADR-0004 构建流水线](../docs/decisions/ADR-0004-build-pipeline.md)、[T-0803 最终交付验收](T-0803-target-mac-acceptance.md)、[T-0804 看板排期](BOARD.md)。
- 2026-11-27 因私有仓库 GitHub Actions macOS 免费额度耗尽，用户授权在无个人隐私入库的前提下将仓库临时改为 Public 以使用标准 macOS runner 免费 CI，并明确要求在最终全部验收完成后改回 Private。

## 验收标准

- [x] AC1：确认 `T-0803` 与 `T-0804` 均已验收 `done`，不再需要依赖公开仓库的免费云端 macOS CI 跑常规构建。
- [x] AC2：执行仓库可见性变更，将 `yuexuanchi-sys/iosps-studio` 改回 `private`，并用 `gh repo view yuexuanchi-sys/iosps-studio --json visibility,isPrivate` 回读确认 `isPrivate: true`、`visibility: PRIVATE`。
- [x] AC3：同步更新 `STATUS.md`（D-04 改回私有）、`docs/decisions/ADR-0004-build-pipeline.md` 修订记录、`tasks/BOARD.md` 与 `logs/HANDOFF.md`，运行 `python tools/check_repo.py` 确认 0 error。

## 实施要点

- **执行命令**：
  ```powershell
  gh repo edit yuexuanchi-sys/iosps-studio --visibility private --accept-visibility-change-consequences
  gh repo view yuexuanchi-sys/iosps-studio --json nameWithOwner,visibility,isPrivate
  ```
- **注意事项**：改回私有前确认最终交付包与必要日志已妥善下载归档至本地 `artifacts/`；改回私有后若仍需偶尔触发云端 CI，须确认私有账户额度或改用本地 M4 Mac。

## 进度日志

- 2026-11-27：按用户指示创建本收尾切片（依赖 `T-0804`），确保全部验收结束后仓库恢复私有。
- 2026-12-02：状态由 `ready` 校准为 `blocked`（等待前置 `T-0803`、`T-0804` 全部收口后再解锁），确保开发批次队列中仅当前批次卡片处于 `ready`。
- 2026-12-05：`T-0304`、`T-0803`（最终 `release_gate` 47607275813 213/213 全绿并完成本地归档与独立校验）及 `T-0804` 均已验收 `done` 后，执行 `gh repo edit yuexuanchi-sys/iosps-studio --visibility private --accept-visibility-change-consequences`，回读 `gh repo view` 实证 `{"isPrivate":true,"nameWithOwner":"yuexuanchi-sys/iosps-studio","visibility":"PRIVATE"}`。已同步更新 `STATUS.md`、`ADR-0004`、`BOARD.md` 与 `HANDOFF.md`，本卡正式关闭 `done`。
