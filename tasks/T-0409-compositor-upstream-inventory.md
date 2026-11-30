---
id: T-0409
title: 固定 Compositor 上游能力与迁移基线
milestone: M4
status: done
priority: P0
modules: ImageEngine, AppMac, docs
features: F-31, F-33
depends: T-0008, T-0401
verify: L0,L2
owner: AI
updated: 2026-11-30
---

# T-0409 · 固定 Compositor 上游能力与迁移基线

## 目标

给每项上游编辑能力确定来源、正常入口、迁移状态及可复现的验收方法。固定产品恢复前后的对照样本。

## 背景与依据

- [恢复计划](../docs/workflow/compositor-restoration-plan.md)、[ADR-0007](../docs/decisions/ADR-0007-open-source-editor-reuse.md)、[派生原型](T-0008-compositor-integrated-prototype.md)、[正式内核接入](T-0401-photo-editor-foundation.md)。

## 验收标准

- [x] AC1　新建 `docs/product/compositor-capability-matrix.md`。以固定提交 `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2` 的菜单、命令、工具、面板、格式、README 和可见入口为全集。每项记录稳定标识、源码位置、触发条件、原型与 IOSPS 状态、所属切片、离线依赖及实测方法。沿功能分组逐项核对，覆盖快捷键、文件观察、格式和各滤镜子项。（L0）
- [x] AC2　记录上游 SHA、派生原型 SHA、产品基线 SHA 及来源。至少固定上游派生 `.comp` 和当前 IOSPS `.comp` 两组样本，包含旧文字、贴纸、调色、蒙版等实际存在的状态。通过现有 macOS 产物或基线 CI 生成可追溯的清单、尺寸、复合 PNG 及 SHA，对样本测试许可和私密路径做核对。（L0/L2）
- [x] AC3　为上游编辑依赖、发行服务和 Photoshop 核心工作流各自录入可验证的差距。RAW 色表和体积光模型有追溯来源及任务，未实测能力有负责的切片和探测步骤。运行 `python tools/check_repo.py`，预期 0 error。（L0）

## 实施要点

1. 查固定上游源码和原型 `ec71c69046538bb14abf7366286b2b3eba1b5b95`，然后与最新已独立验收的累计候选逐项比对。拼图未收口时采用已验收 T-0702 `782b380243bed2c2a5233e71746a891b5ae167f7`。
2. 给矩阵设定「待测」「通过」「待恢复」「待补齐」「待许可或等效证明」「用户批准差异」等状态。静态存在的源码对应待测或待恢复。用同一行关联验收产物和差距。
3. 优先复用历史 CI 的有许可样本、原生截图和日志。缺工程样本时，在目标 SHA 上由 macOS CI 用合成图生成，记录确切生成路径和哈希。`artifacts/` 只保存证据，入库测试样本必须满足独立许可和测试资源边界。

### 交付物与检查

| 验收项 | 交付物 | 检查 |
|---|---|---|
| AC1 | `docs/product/compositor-capability-matrix.md` | 逐行回读固定上游的菜单、命令注册、工具条、各面板、格式与 README；比对原型和产品的正常入口，源码证据保留为待测或待恢复 |
| AC2 | 两组 Mac 生成的 `.comp`、完整尺寸 PNG、工程清单与 SHA-256 | 复用两个固定候选的编辑与保存测试链路。在其临时检出中执行样本生成，随后回读工程图层结构和导出像素。记录确切候选、run、输入来源与路径审计 |
| AC3 | 矩阵的依赖、发行和 Photoshop 工作流表 | 逐项核对来源、许可限制、离线试验和责任卡；根目录与任务工作树分别运行 `git diff --check`、`python tools/check_repo.py` |

## 进度日志

- 2026-11-29　依用户澄清创建任务卡，等待 T-0704 收口或明确移交后的执行时段。
- 2026-11-30　T-0704 的 136 项 macOS 回归和签名 Release 已独立验收。从 `61f36281e449691984189e52cfb186a225e8a771` 建立隔离工作树 `artifacts/worktrees/t-0409-compositor-upstream-inventory`。固定上游源码归档 SHA-256 与 R04 一致。现有产物目录只有截图、日志和签名包，尚未查到可直接用作迁移样本的 `.comp`。
- 2026-11-30　AC1：[能力矩阵](../docs/product/compositor-capability-matrix.md) 盘点 118 条入口与操作，另记录快捷键族、外部依赖与 Photoshop 工作流。比对上游、原型和冻结候选，逐行校对源码路径、责任卡与 25 项 `FilterKind`，仅静态存在的能力保持待测或待接。
- 2026-11-30　AC2：样本工作流提交 `c302570d58ee64af5294182ce5887506e7c0569f` 的 [run 46384347540](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46384347540) 两个测试任务成功。原型 `ec71c69046538bb14abf7366286b2b3eba1b5b95`、产品 `61f36281e449691984189e52cfb186a225e8a771` 各自原生保存、重开并输出。已在 Windows 回读两组 v22 层结构、清单及 PNG 文件哈希，打开 320×224 原型及 451×300 产品的复合 PNG。产品使用固定 CC0 测试图，原型使用合成图。母样本、日志、哈希和独立回读在 `artifacts/compositor-baseline/46384347540/`，详见矩阵。
- 2026-11-30　AC3：矩阵记录两份 RAW 色表及模型的来源和待核授权，列入 T-0417／T-0418。发行和 Photoshop 差距已落实到责任切片与验证输入。本切片应用源码沿用 T-0704 已验收运行；新增工作流和测试辅助均限于证据生成，包内依赖与素材许可边界保持。根目录及隔离工作树的 `git diff --check` 和 `python tools/check_repo.py` 通过，自查通过。
