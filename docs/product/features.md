# 功能清单（Feature Matrix）

> 功能 ID `F-NN` 永不复用。优先级按 **P0 核心、P1 补充、P2 候选**排序。先完成已纳入范围的整体功能，再按 [PRD](prd.md) 安排视觉、模块过渡、个性化和细节优化。
> “任务”列指向 [任务看板](../../tasks/BOARD.md)。平台列以 [ADR-0003](../decisions/ADR-0003-target-platform.md) 为准，— 表示当前版本范围外。

## A. 生日体验层

| ID | 功能 | 优先级 | 模块 | 任务 | 平台 | 说明 |
|---|---|---|---|---|---|---|
| F-01 | 生日首页祝福 | P0 | GiftKit, DesignSystem | T-0301 | Mac | 首页以祝福和彩蛋为主，日期、年龄与相识天数为补充 |
| F-02 | 回忆时间线：按最近成功保存时间浏览本机照片作品 | P0 | BirthdayCore, MediaIO, AppMac | T-0302 | Mac | 有实质编辑且成功保存后按稳定工程标识更新，点击重新打开工程或选入短片 |
| F-03 | 隐藏彩蛋：连点爱心与键盘等价入口 | P0 | GiftKit, DesignSystem | T-0303 | Mac | 至少 1 个 |
| F-04 | 生日歌 / 语音祝福播放 | P0 | GiftKit | T-0304 | Mac | 用户自己录制，可离线播放 |
| F-05 | 生日当天全屏祝福动画 | P0 | GiftKit, DesignSystem | T-0303 | Mac | App 打开时触发 |
| F-25 | 从 App 内主动进入全屏生日模式 | P1 | AppMac, DesignSystem | T-0705 | Mac | 含温暖彩带／星光烛光氛围动效与减弱动态效果静态版式 |
| F-27 | 心愿便签 / 纪念互动卡片 | P2 | GiftKit, DesignSystem | T-0709 | Mac | 首页吹蜡烛许愿轻互动与本机离线心愿便签 |

## B. 照片编辑（P图）

| ID | 功能 | 优先级 | 模块 | 任务 | 平台 | 说明 |
|---|---|---|---|---|---|---|
| F-06 | 导入照片 / 视频（相册 / 文件） | P0 | MediaIO | T-0205, T-0207 | Mac | Finder 文件选择与拖拽，照片图库作为补充入口 |
| F-14 | 撤销 / 重做（≥ 20 步）+ 草稿自动保存 | P0 | BirthdayCore, MediaIO | T-0204, T-0206, T-0401 | Mac | |
| F-07 | 裁剪 / 旋转 / 翻转 / 比例 | P0 | ImageEngine | T-0402 | Mac | |
| F-08 | 基础调整：亮度、对比度、饱和度、曝光、色温、高光阴影、锐化、暗角 | P0 | ImageEngine | T-0403 | Mac | Core Image |
| F-09 | 滤镜预设（≥ 12 个，基于 LUT） | P0 | ImageEngine, Assets | T-0404 | Mac | LUT 自己生成，保证许可干净 |
| F-10 | 文字（字体、颜色、描边、阴影） | P0 | ImageEngine, DesignSystem | T-0405、T-0415 | Mac | 离线本机字体与缺失回退，派生工作区已验收画布内多行中文、表情和可编辑工程。描边及阴影原路径经 T-0405 验收，派生层效果见 T-0416 |
| F-11 | 贴纸（内置生日贴纸包） | P0 | ImageEngine, Assets | T-0406 | Mac | 自绘 / CC0 |
| F-12 | 涂鸦 + 马赛克 | P0 | ImageEngine | T-0407、T-0415 | Mac | 画笔、橡皮擦与可调方块马赛克，单笔撤销，保存重开和全分辨率导出。派生工作区复用同一会话，工具栏显示像素／蒙版目标，快捷马赛克可从文字层定位到像素层 |
| F-13 | 保存到文件、系统分享 | P0 | MediaIO | T-0408 | Mac | |
| F-21 | 一键抠图 + 换背景 | P1 | ImageEngine（Vision） | T-0701 | Mac | 离线主体遮罩，透明、预设纯色或本地背景照片，预览后一次提交 |
| F-22 | 生日海报 / 贺卡模板 | P1 | TemplateKit, ImageEngine | T-0702 | Mac | 四套原创布局，中文标题、祝福与贴纸可编辑，支持工程恢复和原版式导出 |
| F-23 | 美颜：磨皮 / 美白 | P1 | ImageEngine（Vision 人脸） | T-0703 | Mac | 离线人脸定位，磨皮与局部提亮独立控制，避开眼眉和嘴唇 |
| F-24 | 拼图（九宫格 / 自由拼 / 长图） | P1 | TemplateKit, ImageEngine | T-0704, T-0424 | Mac | 原候选及完整工作区迁移分别验收 |
| F-31 | 固定上游版本的完整 Compositor 编辑工作区 | P0 | ImageEngine, AppMac, MediaIO | T-0409–T-0420, T-0430 | Mac | 覆盖矩阵逐项记录正常入口、离线资源、文件和验证证据；自 T-0416 起恢复面板直接简体中文交付 |
| F-32 | 全界面简体中文化、编辑器内部易上手特化、轻量引导及礼物融合 | P0 | DesignSystem, ImageEngine, AppMac, TemplateKit | T-0421–T-0424, T-0430 | Mac | 在底座与 PS 核心功能齐备后清偿全部遗留英文界面，改造内部暗语图标／隐藏修饰键／错层容错／场景预设，配动态提示与入门样例，并迁回既有礼物特化 |
| F-33 | Photoshop 核心离线工作流与可编辑 PSD 交换 | P0 | ImageEngine, AppMac, MediaIO | T-0409, T-0419, T-0425–T-0430 | Mac | 紧接开源底座先补齐路径／Alpha、智能对象、PSD 往返、16 位色彩与批处理，面板直接全中文交付，公开兼容边界 |
| F-28 | AI 超分 / 老照片修复 | P2 | ImageEngine（Core ML） | — | Mac | 模型许可证要逐个核实 |

## C. 视频

| ID | 功能 | 优先级 | 模块 | 任务 | 平台 | 说明 |
|---|---|---|---|---|---|---|
| F-15 | **一键回忆短片**：选照片 / 视频 → 选模板 → 自动成片（≥ 8 个模板） | P0 | TemplateKit, TimelineKit, VideoEngine | T-0501 ~ T-0506 | Mac | 核心卖点 |
| F-16 | 多段导入、可视化时间轴裁切／分割、拖拽换序拼接、预览、恢复与导出 | P0 | VideoEngine, AppMac, MediaIO | T-0601, T-0602, T-0607, T-0608, T-0603, T-0609 | Mac | 直接复用完整 NovaCut 原生多轨时间轴工作区并 100% 汉化，自动兼容手机可变帧率视频，淘汰旧手输帧号表单 |
| F-17 | 变速（0.25x–4x）与定格帧 | P0 | VideoEngine, AppMac | T-0603, T-0609 | Mac | 常用倍速胶囊预设与滑杆，音画同步 |
| F-18 | 转场（叠化、黑白场、推拉擦除等）与横竖屏比例适配／LUT 共享 | P1 | VideoEngine, ImageEngine, Assets | T-0604, T-0609 | Mac | 复用 12 套原创 `.cube` LUT 与 16:9／9:16 虚化填充 |
| F-19 | 背景音乐、原声混合、人声自动闪避、淡入淡出、录音配音 | P1 | VideoEngine, Assets, AppMac | T-0605, T-0609 | Mac | 直接共享 4 首原创合成配乐并支持多音轨混音 |
| F-20 | 可视化字幕轨、中文花字标题与 SRT 互导 | P1 | VideoEngine, DesignSystem, AppMac | T-0606, T-0609 | Mac | 内置清晰中文字幕／标题样式预设 |
| F-30 | 画中画 | P2 | VideoEngine | — | Mac | |

## D. 基础设施类

| ID | 功能 | 优先级 | 模块 | 任务 | 平台 | 说明 |
|---|---|---|---|---|---|---|
| F-26 | 开源许可 / 素材致谢页 | P0 | DesignSystem, Assets | T-0706 | Mac | 宽松许可也要求保留声明 |
| F-29 | AR 生日蛋糕 | P2 | — | — | — | 仅保留功能编号 |

## 变更记录
- 2026-11-20：根据 R01 §5.2 / §5.5 建立初版。
- 2026-11-20：按 macOS PRD v1.0 统一平台和交付入口，保留 P0 全量，基础视频剪辑作为 P1 更新。
- 2026-11-21：隔离原型的生日首屏、合成回忆和修图入口见 [T-0009](../../tasks/T-0009-compositor-prototype-gift-interface.md)，短片和离线交付的验收见 [T-0010](../../tasks/T-0010-compositor-prototype-offline-movie.md)。
- 2026-11-21：F-02 改为 App 内已保存照片作品，生日首页以祝福和彩蛋为主，F-16 纳入 P0。修图和剪辑优先复用开源底座，界面统一改版、模块动画及产品特化安排在整体功能验收后。
- 2026-11-29　D-12 明确以完整 Compositor 编辑器为主体。F-31–F-33 记录功能保留、同一工作区的易用性特化和 Photoshop 核心离线差距。执行口径见[恢复计划](../workflow/compositor-restoration-plan.md)。
