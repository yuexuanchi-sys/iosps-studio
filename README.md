# 生日礼物 App（IOSPS）

给朋友的离线生日礼物 App。照片编辑和多段视频剪辑是主线，首页显示祝福和彩蛋，「回忆」通过时间线找回在 App 中保存的修图作品。

| 项 | 现状 |
|---|---|
| 阶段 | M0–M3、M5 已完成；当前按六大集中联调批次（B1–B6）推进 M4 Compositor 修图与 M6 NovaCut 多轨剪辑恢复及全中文化改造 |
| 目标平台 | **macOS 26.0+（`arm64`）**，见 [ADR-0003](docs/decisions/ADR-0003-target-platform.md) |
| 技术栈 | MIT Compositor（修图底座）+ MIT NovaCut（多轨剪辑底座）+ Swift 6 / SwiftUI / Core Image / Metal / AVFoundation / Vision |
| 构建方式 | Windows 上按功能批次连续编码 → GitHub Actions `xcode-27` 云端三档极速构建、测试与签名打包 |
| 当前进度 | 见 [STATUS.md](STATUS.md) |

## 从哪里开始看

- **想知道现在做到哪了** → [STATUS.md](STATUS.md)
- **想看所有任务** → [tasks/BOARD.md](tasks/BOARD.md)
- **想看调研结论** → [docs/research/README.md](docs/research/README.md)
- **想看产品要做什么** → [docs/product/prd.md](docs/product/prd.md)、[docs/product/features.md](docs/product/features.md)
- **想看技术怎么搭** → [docs/architecture/overview.md](docs/architecture/overview.md)
- **想了解工作流** → [docs/workflow/session-protocol.md](docs/workflow/session-protocol.md)
- **想让 AI 代理接着干** → [docs/workflow/executor-prompt.md](docs/workflow/executor-prompt.md)（复制提示词 + 启动语）
- **文档总索引** → [docs/README.md](docs/README.md)

## 给协作者（包括 AI）的规则

全部写在 [CLAUDE.md](CLAUDE.md)。每次会话：先读 STATUS → 读最新交接记录 → 打开当前任务卡 → 干活 → 更新卡片 / 看板 / STATUS / 交接日志 → `python tools/check_repo.py` 自检通过。
