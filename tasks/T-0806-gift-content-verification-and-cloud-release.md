---
id: T-0806
title: T-0104 私人素材加载链路核实、合成实启复验与云端发布交付
milestone: M8
status: done
priority: P0
modules: GiftKit, AppMac, infra, docs
features: F-01, F-03, F-04, F-05, F-34, F-35, F-36
depends: T-0104, T-0304, T-0711, T-0712, T-0713
verify: L0,L2,L3
owner: AI
updated: 2026-12-06
---

# T-0806 · T-0104 私人素材加载链路核实、合成实启复验与云端发布交付

## 目标
分三层核实 `T-0104`（本机素材准备、App 实际读取、最终交付包显示）并查清用户只看到默认首页的根因；补强零终端的应用内文件夹导入入口；在云端 macOS CI 使用合成资料实启验证全部祝福、多签彩蛋、可选日期与语音导入/重载/重启及回退表现，并以 `batch_gate` / `release_gate` 验收新候选与复核 `T-0710`。

## 背景与依据
- 任务卡与交付文档：[T-0104](T-0104-gift-content-checklist.md)、[content/README.md](../content/README.md)、[docs/workflow/mac-install-guide.md](../docs/workflow/mac-install-guide.md)、[docs/workflow/gift-delivery-runbook.md](../docs/workflow/gift-delivery-runbook.md)
- 验证规范：[docs/workflow/verification.md](../docs/workflow/verification.md)

## 范围
**做：**
- 只读核验本机 `content/private/` 与 `artifacts/gift-delivery-ready/content-private/` 的目录结构、清单合法性、编码与文件数（严禁输出或入库任何真实私人内容）。
- 在「生日」菜单与统一「设置」页新增「从文件夹导入生日素材…」入口，安全校验清单与相对文件并原子复制到 `~/Library/Application Support/org.iosps.birthday/content/private/` 后即时重载，消除拖入「应用程序」后同目录扫描不到的痛点。
- 用全合成资料在宿主单测及打包实启原生 UI 测试中验证：导入、热重载、重启保留、祝福文案、多签彩蛋翻阅、可选生日/相识日期显示、定制语音播放与缺失/损坏语音优雅回退至内置八音盒。
- 核实仓库隐私与额度条件后在 GitHub Actions 运行集中 macOS `batch_gate` / `release_gate`，逐张检查浅深色/护眼/缩放/960×640/760×640 截图，并更新安装与交付说明。

**不做：**
- 严禁将 `content/private/` 或 `artifacts/` 内任何真实个人信息提交 Git 或传入 CI。

## 验收标准
- [x] AC1（L0/L2）：形成 T-0104 三层独立核查证据（本机准备合法性、App 读取与导入逻辑、历史交付包与云测为何只显示默认页的完整根因），并落地应用内零终端导入入口及宿主单测。
- [x] AC2（L2/L3）：云端 macOS 测试以合成资料验证导入、热重载、重启持久化及祝福/彩蛋/日期/语音正常与回退路径，并保留截图证据。
- [x] AC3（L0/L2/L3）：任务分支精确 SHA 通过 GitHub Actions 集中 macOS 门禁与 `release_gate`，签名 `IOSPS.app.zip`（arm64 / minos 26.0 / ad-hoc / 空权限 / 零 `content/private/` / 含 `AssetPacks`）与实启哈希一致，双工作区 `python tools/check_repo.py` 均为 0 error，并复核 `T-0710` 各项截图与行为。

## 实施要点
- `BirthdayHomeSession.importGiftFolder(from:)` 使用 `checkedFile` 防止符号链接与目录穿越，验证 `GiftManifest` v1 通过后再原子写入本地 `content/private/` 并清理过时可选文件，最后 `reload()` 并暴露中文状态反馈（`giftSourceSummary` 仅展示来源与文件类型计数，不泄露私密正文）。

## 需要用户提供 / 确认
- 已完成（2026-12-06，D-15）：经零隐私审计获准临时公开仓库跑云端 macOS CI，并于最终 `release_gate` 完成后立即将 `yuexuanchi-sys/iosps-studio` 恢复为 `PRIVATE`。真实 `content/private/` 内容仍仅由用户在本机或目标 Mac 按指引完成 L4 复核。

## 进度日志
- 2026-12-05：创建任务卡并完成本机 `content/private/` 与既有发布包根因核查（已定位三大原因：Codemagic 云测不含 `.gitignore` 私人目录；`47607275813` 旧包编于 `6a14fac` 之前不支持同目录自动导入；且拖入 `/Applications` 后同目录扫描无法命中下载目录中的 `content-private/`）。
- 2026-12-06：完成零终端应用内导入入口（`设置 → 从文件夹导入生日素材…` 与菜单 `生日 → 从文件夹导入生日素材…`）、更新 `docs/workflow/gift-delivery-runbook.md` 与 `docs/workflow/mac-install-guide.md`。候选 `eb0a9f6d76fa9eadfa0d9032cd17b7244449701f`（分支 `codex/t-0711-studio-extensions`）通过完整 [`release_gate` 47634802348](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47634802348)（`24m12s`，**88 SwiftPM + 129 `AppMacTests` + 11 `AppMacUITests` = 228/228**，零失败零跳过）。本地下载核验 `artifacts/studio-extensions-b7/47634802348/iosps-macos-build/IOSPS.app.zip`（`15,347,087` B，SHA-256 `ee0ff29f07488a4389f42b2c9b1ed493f34684c7fe6d33bffe710775eabdeba3`，`arm64` / `minos 26.0` / `adhoc` / 空权限 `{}` / 105 项含 24 份 `AssetPacks` 与 14 份 `Notices`，零 `content/private/`），实启 Mach-O 哈希 `e2af17d66683a955697124844f46248b2ee06af6d388fa4e6752f1feaaa24518` 一致；已目视验收 `b7-t0104-synthetic-home-960x640.png`、`b7-t0104-synthetic-egg-960x640.png` 等 24 张关键原图，并已立即将远端仓库恢复为 `PRIVATE`。真实私人素材仅留待用户在目标 Mac 本地导入验收（L4）。
