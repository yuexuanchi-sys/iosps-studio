# ADR-0007 · 优先复用开源编辑器底座

- 状态：Accepted
- 日期：2026-11-21
- 关联：[ADR-0001](ADR-0001-native-swift-stack.md)、[ADR-0002](ADR-0002-no-ffmpeg.md)、[ADR-0003](ADR-0003-target-platform.md)、[D-12/D-13](../../STATUS.md)

## 决策

照片编辑和多段视频剪辑优先复用可审计、可修改、可随 App 分发的开源底座。AppMac 负责简体中文入口、共享素材、IOSPS 导航和项目引用。Compositor 完整工作区拥有活跃文档、编辑命令、画布和保存，适配层把实质保存事件及可重开的工程交给 IOSPS。

| 方向 | 已有证据 | 下一道门槛 |
|---|---|---|
| 照片编辑 | MIT Compositor（固定提交 `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2`）隔离原型已完成构建、中文入口、画布、编辑历史、工程保存／重开、图片与短片导出验收。见 [T-0008](../../tasks/T-0008-compositor-integrated-prototype.md)、[T-0009](../../tasks/T-0009-compositor-prototype-gift-interface.md)、[T-0010](../../tasks/T-0010-compositor-prototype-offline-movie.md) | [T-0401](../../tasks/T-0401-photo-editor-foundation.md) 的任务分支已验证内核接入。按 2026-11-29 的 D-12 澄清恢复完整工作区，并用 T-0409–T-0430 迁移 IOSPS 特化、验收上游能力及相应专业流程 |
| 视频剪辑 | [T-0501](../../tasks/T-0501-memory-templates-and-timeline.md) 已验证帧网格模型。[T-0607](../../tasks/T-0607-open-source-video-editor-spike.md) 已验证 NovaCut 原生子集。[T-0602](../../tasks/T-0602-appmac-multi-clip-editor.md) 已验证 `722178133bc8d82592ddc093382511e3e8e591b2` 底层合成与导出，但前端仅做了无时间轴手填帧号表单 | 按 2026-12-02 审查对齐，通过 [NovaCut 完整恢复计划](../workflow/novacut-restoration-plan.md)（`T-0608 → T-0603–T-0606 → T-0609`）直接接回 NovaCut `src/ui/` 完整可视化多轨时间轴工作区、100% 汉化原西班牙语界面、兼容手机 VFR 并删除旧手搓表单 |

## 候选和接入规则

1. 固定上游提交或发行版本，核对源码、直接与传递依赖、资源及随包声明。依照仓库宽松许可政策，评估维护可持续性及改造范围，采用后在 `app/Resources/LICENSES.md` 登记。
2. 在 Apple 芯片 macOS 上验证构建、离线核心路径、工程保存／重开与产物回读。候选缺证据时保留开项，记录实际失败与补证命令。
3. 主线部署目标以 ADR-0003 和 D-12 为准。2026-11-27 用户确认 D-12 方案 A 后，主线最低部署目标正式升级为 macOS 26.0／arm64，直接以 Compositor 为正式基座并在其上修改融合其余模块。
4. 视频候选同时遵守 ADR-0002 的现有编解码与依赖边界。候选触及这些约束时记录冲突，经新的明确决策后才能变更。
5. 该决定确认复用方向。上游项目、版本和正式接入路径分别以对应任务证据为准。候选均达不到门槛时，将具体差距和备选路线写入任务卡提请决定。

## 2026-11-29 · D-12 / D-13 澄清（2026-12-02 修图与剪辑双开源底座彻底对齐）

1. **修图底座（Compositor）**：完整采用固定提交的 Compositor 编辑器与功能，先恢复其工作区、工具、文件能力、菜单和图层管理（`T-0409`–`T-0420`）并补齐 Photoshop 核心离线工作流差距（`T-0425`–`T-0429`）；随后对派生编辑器**内部控件与交互**做全量简体中文化清偿、降门槛易上手改造（免背修饰键按钮、去暗语图标、混合模式与蒙版通俗化、场景预设联动、错层一键容错）、轻量引导及礼物资产重构融合（`T-0421`–`T-0424`）；**大胆修改或物理删除跑偏期（`T-0401`–`T-0408`、`T-0701`–`T-0704`）自造的平行旧视图、状态机、`IOSPS.*` 代码层名与破坏性裁图包装**，在 `T-0430` 切换默认入口并完成零英文残留终审。见 [Compositor 恢复计划](../workflow/compositor-restoration-plan.md)。
2. **视频剪辑底座（NovaCut）**：同样直接采用固定提交的 NovaCut `src/ui/` 完整原生 macOS 剪辑工作区（可视化多轨时间轴 `VistaMontaje`、素材箱、监视器、检查器、混音器、字幕工作台与手机 VFR 自动兼容），将上游原西班牙语界面 100% 汉化为自然简体中文，打通变速、转场、12 套原创 LUT 共享、内置配乐混音闪避、配音与可视化字幕，做新手顺手特化并在 `T-0609` **物理删除 `T-0602` 手搓的无时间轴帧号表单 `VideoEditorView.swift`**。见 [NovaCut 恢复计划](../workflow/novacut-restoration-plan.md)。
