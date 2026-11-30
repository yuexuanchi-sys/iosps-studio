# ADR-0007 · 优先复用开源编辑器底座

- 状态：Accepted
- 日期：2026-11-21
- 关联：[ADR-0001](ADR-0001-native-swift-stack.md)、[ADR-0002](ADR-0002-no-ffmpeg.md)、[ADR-0003](ADR-0003-target-platform.md)、[D-12/D-13](../../STATUS.md)

## 决策

照片编辑和多段视频剪辑优先复用可审计、可修改、可随 App 分发的开源底座。AppMac 负责简体中文入口、共享素材、IOSPS 导航和项目引用。Compositor 完整工作区拥有活跃文档、编辑命令、画布和保存，适配层把实质保存事件及可重开的工程交给 IOSPS。

| 方向 | 已有证据 | 下一道门槛 |
|---|---|---|
| 照片编辑 | MIT Compositor（固定提交 `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2`）隔离原型已完成构建、中文入口、画布、编辑历史、工程保存／重开、图片与短片导出验收。见 [T-0008](../../tasks/T-0008-compositor-integrated-prototype.md)、[T-0009](../../tasks/T-0009-compositor-prototype-gift-interface.md)、[T-0010](../../tasks/T-0010-compositor-prototype-offline-movie.md) | [T-0401](../../tasks/T-0401-photo-editor-foundation.md) 的任务分支已验证内核接入。按 2026-11-29 的 D-12 澄清恢复完整工作区，并用 T-0409–T-0430 迁移 IOSPS 特化、验收上游能力及相应专业流程 |
| 视频剪辑 | [T-0501](../../tasks/T-0501-memory-templates-and-timeline.md) 已验证帧网格模型。[T-0607](../../tasks/T-0607-open-source-video-editor-spike.md) 已验证 NovaCut 原生子集。[T-0602](../../tasks/T-0602-appmac-multi-clip-editor.md) 已固定采用 `722178133bc8d82592ddc093382511e3e8e591b2` 的 MIT 原生合成与导出子集并完成界面、恢复与成片验收（`done`） | T-0603–T-0606 依赖已齐；在 T-0401 基座整合时随主线一并纳入 macOS 26.0／arm64，继续遵守 ADR-0002 |

## 候选和接入规则

1. 固定上游提交或发行版本，核对源码、直接与传递依赖、资源及随包声明。依照仓库宽松许可政策，评估维护可持续性及改造范围，采用后在 `app/Resources/LICENSES.md` 登记。
2. 在 Apple 芯片 macOS 上验证构建、离线核心路径、工程保存／重开与产物回读。候选缺证据时保留开项，记录实际失败与补证命令。
3. 主线部署目标以 ADR-0003 和 D-12 为准。2026-11-27 用户确认 D-12 方案 A 后，主线最低部署目标正式升级为 macOS 26.0／arm64，直接以 Compositor 为正式基座并在其上修改融合其余模块。
4. 视频候选同时遵守 ADR-0002 的现有编解码与依赖边界。候选触及这些约束时记录冲突，经新的明确决策后才能变更。
5. 该决定确认复用方向。上游项目、版本和正式接入路径分别以对应任务证据为准。候选均达不到门槛时，将具体差距和备选路线写入任务卡提请决定。

## 2026-11-29 · D-12 澄清

完整采用固定提交的 Compositor 编辑器与功能，恢复其工作区、工具、文件能力、菜单和图层管理。在派生编辑器内部优化中文操作、默认工具布局、专业入口和交互，再复用 IOSPS 已验收资产与功能。每个打开的文档共享一个编辑会话与历史。上游数据兼容、再分发权及离线等效列入[恢复计划](../workflow/compositor-restoration-plan.md)的保留矩阵。需要替换上游组件时，记录范围和同等结果证据。视频路线继续按 D-13 推进。
