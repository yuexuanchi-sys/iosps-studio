# 架构总览

- **状态**：v0.3（2026-12-02）。分层规则按 ADR-0006，双开源底座完整复用与全中文化按 [ADR-0007](../decisions/ADR-0007-open-source-editor-reuse.md)，主线交付目标为 **macOS 26.0+／`arm64`（`AppMac`）**。
- **关联**：[modules.md](modules.md)、ADR-0001 / 0002 / 0003 / 0004 / 0006 / 0007

## 1. 分层

```
┌──────────────────────── L3 界面层（SwiftUI）───────────────────────┐
│                     AppMac（macOS 壳）                                 │
│              DesignSystem（共享组件、主题、动效）                  │
└───────────────────────────────┬────────────────────────────────────┘
                                │ 只能向下依赖
┌──────────────── L2 引擎层（Apple 框架，CI 上测试）────────────────┐
│  ImageEngine          VideoEngine           MediaIO               │
│  Core Image/Metal     AVFoundation          Photos/文件/权限       │
│  Vision 抠图/人脸      照片转视频/导出        缩略图               │
└───────────────────────────────┬────────────────────────────────────┘
┌──────────────── L1 纯逻辑层（纯 Swift，Windows 可测）──────────────┐
│  BirthdayCore     TemplateKit      TimelineKit      GiftKit        │
│  工程模型/撤销栈   模板 JSON/布局   时间轴/时长计算   日期/倒计时/彩蛋 │
└────────────────────────────────────────────────────────────────────┘
          资源：Assets（LUT、贴纸、字体、音乐、模板 JSON + 许可证登记）
```

公共素材 ID、作品索引、模板和帧网格留在分层模块。开源底座可保有自己的编辑会话、历史与工程格式，由适配层向 AppMac 提供稳定工程引用、预览、保存和导出。UI 通过既有导航和共享接口组装功能。

## 2. 数据流（以修图为例）

```
Finder 导入 → 本地素材引用 → 开源底座编辑、预览和撤销
成功保存有变化的工程 → 发布稳定工程引用和保存时点
  → 本地回忆索引按工程更新 → 回忆预览／继续编辑／选入短片
导出照片 → 按当前实际像素尺寸写 JPEG／PNG
```

回忆短片通过 `TemplateKit`、`TimelineKit` 和 `PhotoMovieRenderer` 组装输出 1080p MP4。多段视频剪辑直接复用固定上游 MIT NovaCut 的原生可视化多轨时间轴工作区与 `AVFoundation` 合成管线（`T-0608 → T-0603–T-0606 → T-0609`），统一全中文交互、手机 VFR 自动兼容、草稿恢复与导出分享行为。

## 3. 代码目录与实际结构

SwiftPM 管理四个跨平台 L1 纯逻辑模块、`MediaIO`、`VideoEngine`（含 `PhotoMovieRenderer` 与 `NovaCut`）及 `DesignSystem`。`AppMac` 由 XcodeGen（`app/project.yml`）生成工程，编译集成 `app/ImageEngine/Compositor/`（MIT Compositor 完整修图工作区与渲染内核）及 `app/ImageEngine/Adapter/`（回忆桥接与礼物特化算法）。

```
app/
├── Package.swift                  # SwiftPM：L1 + MediaIO + VideoEngine + DesignSystem
├── project.yml                    # XcodeGen：AppMac（macOS 26.0 / arm64，Debug singlefile / Release wholemodule）
├── ImageEngine/
│   ├── Compositor/                # 固定上游 MIT Compositor 派生完整修图工作区、图层/滤镜/PSD/Metal 内核
│   └── Adapter/                   # 工程持久化桥接、原创 LUT/贴纸/海报/拼图/抠图/美颜算法（旧简化会话在 T-0430 清理）
├── Sources/
│   ├── BirthdayCore/  TemplateKit/  TimelineKit/  GiftKit/        # L1 纯逻辑层（Windows + CI 可测）
│   ├── MediaIO/                                                   # L2 素材库、缩略图、回忆索引、草稿存储
│   ├── VideoEngine/                                               # L2 PhotoMovieRenderer + NovaCut 多轨剪辑底座
│   ├── BirthdaySmokeSnapshot/                                     # 生日首屏四变体快照生成可执行入口
│   └── DesignSystem/                                              # L3 共享主题、生日贺卡与欢庆组件
├── Apps/
│   └── Mac/                       # AppMac 主窗口壳、全局中文菜单命令与 Localizable.xcstrings
├── Resources/                     # 内置原创 LUT、贴纸、模板、配乐与许可登记（Notices/licenses.json）
└── Tests/
    ├── BirthdayCoreTests/ GiftKitTests/ MediaIOTests/ TemplateKitTests/ TimelineKitTests/  # SwiftPM 测试
    ├── AppMacTests/               # AppMac 宿主像素/工程往返/音视频解码高速集成测试（主力验证层）
    └── AppMacUITests/             # 精简 XCUITest 真实窗口冒烟与浅深色截图套件（含 UITestFastIO）
.github/workflows/ci.yml           # `xcode-27` 双层缓存 + 三档极速模式（host_only / batch_gate / release_gate）
```

个人生日素材在目标 Mac 私下准备，结构见 [素材清单](../../content/README.md)。编辑作品索引和预览只在本机生成。

## 4. macOS 交互适配

| 方面 | macOS |
|---|---|
| 导航 | 侧栏切换、顶部工具栏、菜单和键盘快捷键 |
| 选图 | Finder 选择与拖拽、可选照片图库入口 |
| 画布 | 触控板 / 滚轮缩放，鼠标拖动 |
| 保存 | 系统保存面板写文件，可使用系统分享 |
| 生日体验 | App 打开时展示祝福，可手动重播 |

## 5. 关键技术风险（跟踪在对应任务里）

| 风险 | 应对 | 任务 |
|---|---|---|
| 大图与多图层内存 | Compositor 瓦片纹理与 Metal 管线 + 16 位色彩与批处理流式释放 | T-0401, T-0428, T-0429 |
| 色彩空间 / EXIF 方向 / 手机 VFR 视频 | 统一色彩配置与软打样（T-0428）、导入自动校正方向（T-0205）、NovaCut `ConformadoVFR` 自动转恒定帧率（T-0608） | T-0205, T-0428, T-0608 |
| 视频导出耗时或中断 | 实时进度、随时取消、同目录暂存原子替换防残片 | T-0505, T-0609 |
| 云端 macOS CI 耗时过长 | 双层编译缓存 + 剔除废弃旧 UI 测试 + 六大功能批次集中三档门禁（`host_only` ~5m / `batch_gate` ~10–14m / `release_gate` ~18–22m） | ADR-0004 |
