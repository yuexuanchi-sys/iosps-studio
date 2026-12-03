# Compositor 能力与迁移基线

固定上游是 MIT Compositor `4a17b264a93b6da5fa5ff81357e6194ef9ad61a2`。派生原型是 `ec71c69046538bb14abf7366286b2b3eba1b5b95`，IOSPS 迁移基线是 T-0704 `61f36281e449691984189e52cfb186a225e8a771`。产品基线通过 [run 46301911382](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46301911382) 独立验收。固定源码 ZIP SHA-256 为 `1defff87570d9bce2bbe64ea2a904cf648b47b654a6b36b1bb6540ce354d17cb`，与 [R04 固定源码记录](../research/R04-compositor-reuse.md) 一致。 [上游 README](https://github.com/robbietilton/Compositor/blob/4a17b264a93b6da5fa5ff81357e6194ef9ad61a2/README.md) · [MIT 许可证](https://github.com/robbietilton/Compositor/blob/4a17b264a93b6da5fa5ff81357e6194ef9ad61a2/LICENSE)

源码列以固定上游 `Compositor/` 为起点。相同相对路径可在原型 `app/Prototype/Editor/`、产品 `app/ImageEngine/Compositor/` 定位。对照以两棵固定 Git 树为准。除独立标注的历史路径，状态均为待测、待接或待核权。待接表示正常修图入口未开放，部分设置控件或引擎已可复用。历史通过只覆盖列明的用例，恢复版仍逐行复验。各行默认使用包内 Swift／AppKit／Core Image／Metal 公共实现，Vision、ICC、RAW、模型及发行依赖另标。验收按 [T-0409](../../tasks/T-0409-compositor-upstream-inventory.md) 和 [恢复计划](../workflow/compositor-restoration-plan.md) 的层级执行。

上游的入口链为 `CompositorApp` 和 `CompositorApplicationDelegate` → `ProjectTabs.ProjectWorkspaceView` → `ContentView`、菜单与 `ProjectController` → 活跃 `EditorSession` → `ProjectStore` 或 `ImageExporter`。原型保留上述主体和中文礼物入口。产品从 `IOSPSApp` 的 `photo-editor-entry` 进入 `PhotoEditorView`，经 `PhotoEditingSession` 委托现有引擎。T-0410 已验收实验参数入口、双标签与活跃会话，T-0411 继续由同一文档权威接入草稿和回忆，T-0430 对照两条路径后切换默认入口。未在产品工作区生效的功能沿表逐项接回。

## 工作区、文件命令与导航

| ID | 正常入口与操作 | 固定源码 | 原型／产品基线 | 责任卡 | 实测方法 |
|---|---|---|---|---|---|
| W-01 | 启动修图、主画布／工作区、工具条、图层面板 | CompositorApp.swift, UI/ProjectTabs.swift, ContentView.swift | 原型画布历史通过；产品派生入口与双标签已验收 | T-0410 | 签名 App 从修图选两张图，确认各文档画布、标签、工具和图层可见；切生日再返回仍编辑同一文档 |
| W-02 | 标签新建／切换／关闭、可排序、溢出切换、关闭有未保存内容 | UI/ProjectTabs.swift, UI/ProjectTabLayout.swift, Document/ProjectWorkspace.swift | 原型待测；产品待接 | T-0412 | 多标签选中、拖动、关闭时验证修改提醒、取消和切回文档状态 |
| W-03 | Finder Open With／Dock 拖入、窗口恢复 | IO/CompositorApplicationDelegate.swift, UI/ProjectWindowBridge.swift | 原型待测；产品编辑入口只验过 App 内选择 | T-0410 | App 未启动及已有窗口时双击合成 .comp 或拖图，核对打开事件的活跃标签 |
| W-04 | New Canvas，尺寸、分辨率、背景和撤进导入 | UI/NewCanvasSheet.swift, IO/ProjectController.swift | 原型待测；产品待接 | T-0410 | 新建透明／实色画布，测试非法尺寸、取消和后续图层导入 |
| W-05 | Open Project、Open Recent／Clear Menu | CompositorApp.swift, IO/RecentProjects.swift, IO/ProjectController.swift | 原型 .comp 打开历史通过；产品打开已验收，最近项待接 | T-0411 | 文件包打开、重复开同一工程、最近项重启可重开、清除菜单、失效路径可恢复 |
| W-06 | Save、Save As、后台保存和文档关闭 | IO/ProjectController.swift, IO/ProjectStore.swift, Document/ProjectWorkspace.swift | 原型存取历史通过；产品原子保存、另存与草稿已验收 | T-0411 | 旧包读回、保存中继续操作、写入失败回退、另存独立 ID、无更改与自动草稿不登记回忆 |
| W-07 | 历史／Undo、Redo、焦点随菜单、文本与画布分发 | CompositorApp.swift, Document/DocumentHistory.swift, Rendering/InlineTextEditor.swift | 原型裁剪历史通过；产品至少 25 步及回忆历史通过 | T-0412 | 开两文档，文字撤销留给文字控件，画布撤销路由活跃工作区，新操作清重做 |
| W-08 | 外部 .comp 写入后复载、文本或选区在编辑时延后 | IO/ProjectWatcher.swift, IO/ProjectDigest.swift, IO/ProjectController+ExternalChanges.swift | 原型待测；产品待接 | T-0412 | 外部原子换包、应用自身保存、损坏版本及未保存冲突各测一次，旧包和未保存内容可恢复 |
| W-09 | Search Commands，菜单与各工具／子模式，Return 执行 | UI/CommandPalette.swift, UI/CommandPaletteView.swift, CompositorApp.swift | 原型待测；产品待接 | T-0412 | 中英文关键词查菜单／工具，结果匹配上下文及禁用态，Esc 后焦点回原位置 |
| W-10 | Keyboard Shortcuts，保存重绑、冲突拒绝、恢复默认与键盘布局映射 | UI/KeyboardShortcuts.swift, UI/LatinKeys.swift | 原型待测；产品待接 | T-0412 | 重绑菜单、工具及文本键，重启保留，重复和 macOS 保留键有反馈，输入法按键保留文字 |
| W-11 | Canvas-only Fullscreen、显隐 Transform Controls、Extras | CompositorApp.swift, ContentView.swift, Rendering/EditorCanvas.swift | 原型待测；产品待接 | T-0412 | F 显示纯画布，Esc 恢复面板，逐项切换变换手柄、选区／参考元素并核对焦点 |
| W-12 | Fit、Actual Pixels、Zoom In/Out、拖移、临时 Hand | ContentView.swift, Rendering/CanvasViewport.swift, Rendering/EditorCanvas.swift | 原型待测；产品适合窗口与缩放证据见 T-0401 | T-0412 | 比对画布中心、100% 与任意缩放，空格拖移只在画布启用 |
| W-13 | Navigator（300%）、Pixel Grid（800%）、高质量缩小 | UI/NavigatorMinimap.swift, Rendering/DownsampleCache.swift, Rendering/EditorCanvas.swift | 原型待测；产品待接 | T-0412 | 跨阈值验证开关，拖动小地图到指定象限，用棋盘像素检查缩小混合及近看像素网格 |
| W-14 | Rulers、拖参考线、显示／锁定／清除 Guides | UI/CanvasRulers.swift, Document/Guides.swift | 原型待测；产品待接 | T-0412 | 从水平及垂直尺各拖参考线，锁定后尝试移动，保存重开检查清除和保留 |
| W-15 | Grid、Grid Settings 的间距／细分与显示 | UI/GridSettingsSheet.swift, Rendering/CanvasLinesOverlay.swift | 原型待测；产品待接 | T-0412 | 快照核对间距和 subdivisions，取消面板后读回值 |
| W-16 | Snap 总开关及 Guides／Grid／Layers／Document Bounds | CompositorApp.swift, Document/Guides.swift, Document/LayerTransform.swift | 原型待测；产品待接 | T-0412 | 分别单独打开四种目标，拖跨吸附阈值并检查位置；总关闭后按自由位置提交 |
| W-17 | 拖数值标签 scrub、方向键步进、工具条窄高变化 | UI/NumericScrub.swift, UI/AppSlider.swift, UI/ToolRail.swift | 原型待测；产品有独立常用滑杆 | T-0421 | 在浅深色 960×640、760×640 和更矮窗口检查工具条双栏、变换参数横向可达性，键盘和鼠标调同值并检查精确读数 |
| W-18 | Hide Compositor、Hide Others、Show All 和系统关闭窗口 | CompositorApp.swift, UI/ProjectWindowBridge.swift | 原型待测；产品系统菜单已保留 | T-0412 | 带工作区与礼物页面打开其他窗口，隐藏和恢复后活动文档仍正确 |
| W-19 | Cut／Copy／Paste 按文本、选区、整个图层／文件夹分流 | CompositorApp.swift, Document/SelectionClipboard.swift, UI/NativeLayerList.swift | 原型待测；产品待接 | T-0412 | 文字、选区、图层三个目标逐个复制；跨标签粘贴、拖层、Option 拖复制保留组结构 |
| W-20 | 选区与图层上下文中的 Copy Merged | CompositorApp.swift, Document/SelectionClipboard.swift | 原型待测；产品待接 | T-0420 | 粘贴到空画布，用 PNG 对照选区范围、透明与全画布结果 |

## 图层与变换

| ID | 正常入口与操作 | 固定源码 | 原型／产品基线 | 责任卡 | 实测方法 |
|---|---|---|---|---|---|
| L-01 | 新建空白层、选择／Shift 连选、删除一层或多层 | CompositorApp.swift, UI/NativeLayerList.swift, Document/LayerGroups.swift | 原型待测；产品待接 | T-0413 | 创建三个层，逐一校验选中、行定位和删除撤销 |
| L-02 | 双击／右键改名、显示隐藏、拖眼睛切换可见性 | UI/NativeLayerList.swift, Document/LayerAppearance.swift | 原型待测；产品有特化层名 | T-0413 | 输入中文名称并隐藏两行，重开核对名称、可见标记及合成结果 |
| L-03 | Duplicate、Layer via Copy、Option 拖、上移／下移及拖重排 | CompositorApp.swift, UI/NativeLayerList.swift, Document/SelectionClipboard.swift | 原型待测；产品待接 | T-0413 | 有无选区各复制一次，拖前后核对结果、ID 和层序 |
| L-04 | Group／Ungroup、展开折叠、移出组、拖入嵌套 | UI/LayersPanel.swift, UI/NativeLayerList.swift, Document/LayerGroups.swift | 原型待测；产品待接 | T-0413 | 建立两层嵌套，折叠后按键仍选中正确组，读回 parentID 与顺序 |
| L-05 | 图层／组不透明度、滑杆／数字键、混合模式及键盘循环 | UI/BlendModePicker.swift, UI/LayerAppearanceControls.swift, Document/LayerAppearance.swift | 原型待测；产品贴纸透明度历史通过 | T-0413 | 逐个切换该枚举提供的 24 个混合模式，数值叠加用金样核对；组透明应作用于复合画面 |
| L-06 | Merge Down、Merge Layers、Merge Group | CompositorApp.swift, Document/LayerMerge.swift | 原型待测；产品待接 | T-0413 | 分三种选中情形，核对合并前后像素、撤销恢复结构 |
| L-07 | 移动、手柄缩放／旋转、横竖翻层、保留源像素 | UI/TransformInspector.swift, Document/LayerTransform.swift, Document/LayerFlip.swift | 原型待测；产品四向操作和贴纸变换已验收 | T-0413 | 单／多层及文件夹变换，缩回放大对照原始像素和新坐标 |
| L-08 | 自由扭曲 ⌘拖手柄、Shift 锁轴 | Rendering/TransformOverlay.swift, Document/Distort.swift | 原型待测；产品待接 | T-0413 | 分别拖两角，限制轴后序列化顶点，重开继续变换 |
| L-09 | 精确位置、大小、比例、角度，距离标尺与 ⌘ 悬停 | UI/TransformInspector.swift, Document/LayerDistances.swift | 原型待测；产品待接 | T-0413 | 两层设不等间距，核对边、中心、像素读数及 1／10px 步进 |
| L-10 | Align 六向、Distribute 中心／间距、选区／画布目标 | CompositorApp.swift, Document/LayerAlign.swift | 原型待测；产品待接 | T-0413 | 三个不同尺寸层逐项比较边界、中点、间距，选区目标坐标可复现 |
| L-11 | Crop 拖框、比例、吸附、选区起框及 Option 对称 | UI/CropControls.swift, Document/Crop.swift, IO/CanvasResizer.swift | 原型裁剪历史通过；产品比例和方向已验收 | T-0413 | 原图／常用／自定义比例、取消和重开；按 T-0402 验 EXIF 方向 |
| L-12 | Canvas Size 锚点与画布方向，Image Size 重采样，Trim | UI/CanvasSizeSheet.swift, UI/ImageSizeSheet.swift, UI/TrimSheet.swift, Document/ImageTrim.swift | 原型旋转历史通过；产品以简化四向入口通过 | T-0413 | 九点锚定扩画、缩采样、透明／边色修边，四次旋转和双翻恢复像素 |
| L-13 | 8↔16 位图层转换与读取保真 | CompositorApp.swift, Document/DeepLayers.swift, IO/ProjectStore.swift | 原型待测；产品待接 | T-0428 | 16 位渐变层转换、关闭重开，再导出和测量渐变台阶 |

## 选区、蒙版与绘画

| ID | 正常入口与操作 | 固定源码 | 原型／产品基线 | 责任卡 | 实测方法 |
|---|---|---|---|---|---|
| S-01 | Rectangle／Ellipse Marquee，M 切形状 | UI/CommandPalette.swift, Rendering/EditorCanvas.swift, Document/Selection.swift | 原型待测；产品待接 | T-0414 | 绘制矩形和椭圆，量化边缘、约束键和预览反馈 |
| S-02 | Freehand／Polygonal Lasso，闭合、撤一点、取消 | UI/LassoControls.swift, Document/Selection.swift | 原型待测；产品待接 | T-0414 | 闭合自由路径与多段路径，验证 Delete 撤点、Esc 取消及羽化覆盖 |
| S-03 | Magic Wand 按色、Object Selection 点击追踪、Tab 切换 | Document/MagicWand.swift, Document/ObjectSelection.swift, UI/CommandPalette.swift | 原型待测；产品待接 | T-0414 | 相邻与孤立色块、不同主体各取样；Vision 及本地 WandPixels |
| S-04 | Select All、Deselect、Inverse，保留文本选择语义 | CompositorApp.swift, Document/Selection.swift | 原型待测；产品待接 | T-0414 | 文本和画布均用 ⌘A，拍下反选及清空的边界 |
| S-05 | Select Subject | CompositorApp.swift, Document/SubjectRemoval.swift | 原型待测；产品的换背景 Vision 路径已验收 | T-0414 | 本地 Vision 前景实例蒙版，有主体、无主体与取消，允许继续变更选区 |
| S-06 | Color Range 抽色和阈值预览 | UI/ColorRangeSheet.swift, Document/ColorRangeSelection.swift | 原型待测；产品待接 | T-0414 | 多色阶图上取色设置容差，检查掩模和取消 |
| S-07 | Load Layer Pixels、Mask's Black Areas | CompositorApp.swift, Document/MaskTracing.swift | 原型待测；产品待接 | T-0414 | 透明像素与灰度蒙版分别加载，比较轮廓与覆盖率 |
| S-08 | Expand、Contract、Feather | CompositorApp.swift, Document/Selection.swift | 原型待测；产品待接 | T-0414 | 边界各变化指定像素，保留复合软边 |
| S-09 | 选区增减、移动轮廓、浮动像素、移动／复制选中像素 | Document/Selection.swift, Document/FloatingSelection.swift, Document/SelectionClipboard.swift | 原型待测；产品待接 | T-0414 | 对同一参考图做并集、差集，移动轮廓不改源，重复像素和浮动提交计入历史 |
| S-10 | 图层／文件夹 Reveal All、Hide All、从选择显示或隐藏 | UI/NativeLayerList.swift, UI/LayerMaskMenu.swift, Document/LayerMask.swift | 原型待测；产品 Vision 创建蒙版已验收 | T-0414 | 四种初值、文件夹蒙版和作用域，重开蒙版 PNG 与 alpha 对照 |
| S-11 | 蒙版启停、删除、关联／解绑、独立变换、羽化范围 | UI/NativeLayerList.swift, Document/LayerMask.swift, Document/LiveLayerMask.swift | 原型待测；产品待接 | T-0414 | 像素图越界处画蒙版，移动解绑目标，预览软边并重开检查可编辑 |
| S-12 | 剪贴蒙版的建立和解除、文字作为剪贴基底 | CompositorApp.swift, UI/NativeLayerList.swift, Document/LiveLayerMask.swift | 原型待测；产品待接 | T-0414 | 图层与文字分别成剪贴基底，重开核对父层、像素范围和撤销 |
| S-13 | 前景／背景填充、Clear Selection Pixels、Invert Mask | CompositorApp.swift, Document/SelectionEdits.swift, Document/LayerMask.swift | 原型待测；产品待接 | T-0414 | 像素与蒙版分别填充、清除和反相，检查选区外像素原样 |
| S-14 | RGB Split 的 Split to Layers | UI/FilterSheet.swift, Document/SplitChannels.swift | 原型待测；产品待接 | T-0414 | 已知 RGBA 的图分四层，各通道逐像素比较后再执行 E-13 |
| P-01 | Brush／Eraser，直线、大小、硬度、透明度、平滑，像素及蒙版 | UI/BrushControls.swift, Document/EditorSession+Brush.swift, Document/BrushStroke.swift | 派生工作区通过像素笔刷大小、硬度、橡皮擦、蒙版绘制和单笔历史。Shift 直线与平滑单项待验证 | T-0415 | 像素／蒙版各做单笔与 Shift 直线，边界/撤销/全尺寸一致 |
| P-02 | 画笔压感，大小和不透明度 | UI/PenInput.swift, Rendering/EditorCanvas.swift, Document/EditorSession+Brush.swift | 派生工作区通过 0.25/1.0 合成压力的笔宽和透明度对照。手写板事件接入与手感待实物 | T-0415 | 用记录的压力事件给同笔两个压力档、分别开关压感；实物手感单列 |
| P-03 | Spot Healing Brush | Document/EditorSession+Brush.swift, Rendering/HealPixels.c | 派生工作区通过污点去除、局部边界和撤销／重做 | T-0415 | 合成污点去除，采样边界原样，撤销检查原输入 |
| P-04 | Clone Stamp，Option 取源、Aligned、当前或所有层 | Document/CloneStamp.swift, UI/BrushControls.swift | 派生工作区通过四组采样组合与原生 Option 取源 | T-0415 | 叠两层已知纹理，四种组合核对采样、连续和重复笔迹 |
| P-05 | Blur、Smudge、Liquify | Document/SmudgeLiquify.swift, UI/BrushControls.swift, Document/EditorSession+Brush.swift | 派生工作区通过像素模糊／涂抹／液化和蒙版模糊。蒙版上的涂抹／液化待验证 | T-0415 | 锐边与格点图分别做模糊、涂抹、液化；可用像素与蒙版目标各测试 |
| P-06 | Content-Aware Fill，选区清理或补到图外 | CompositorApp.swift, Document/ContentFill.swift, Document/Filters.swift | 派生工作区通过原生菜单与取消重试、选区内清理与画布补边 | T-0415 | 小物体移除与画布外补边，取消原样，坏输入有反馈 |
| P-07 | Gradient，线性／径向、端点、前景透明、反转、透明度 | UI/GradientControls.swift, Document/Gradient.swift, Document/BrushStroke.swift | 派生工作区通过可编辑线性渐变、端点保存重开／复制／撤销和切换径向后取消。径向提交、反转与像素／蒙版目标专项待验证 | T-0415 | 复核各工作目标的预览／应用结果，空白层渐变的端点与参数随 .comp 复开。 |
| P-08 | Shape，矩形／圆角／椭圆／线，样式、描边、变换 | UI/ShapeControls.swift, Document/ShapeTool.swift | 派生工作区通过矩形、圆角、椭圆和线，圆角重开回改。独立描边与形状变换专项待验证 | T-0415 | 逐个绘制，非破坏调整尺寸和描边后检查 ProjectLayerRecord.shape |
| P-09 | Type，画布内多行输入、Font List、颜色、字号、框大小、对齐／行距／字距 | UI/TypeControls.swift, UI/FontListPanel.swift, Document/TypeTool.swift, Rendering/InlineTextEditor.swift | 派生工作区通过中文多行、表情、字号、文本框、对齐／行距／字距和缺字体回退。字体列表选取及混合字符样式待验证 | T-0415 | 输入中文、英文及表情，改变段落框、排列方式和字符样式，重开继续修改 |
| P-10 | Eyedropper、Sample Ring、颜色选择及前后景互换／重置 | UI/ColorPaletteControls.swift, UI/ColorPickerSheet.swift, Rendering/SampleRingOverlay.swift | 派生工作区通过合成取样色值。取色环及拾色器交互待验证 | T-0415 | 已知颜色图取样，切换前／后景、拖拾色器并取消，核对笔刷用色 |
| P-11 | IOSPS 马赛克和快捷目标切换 | Document/EditorSession+Brush.swift；产品 Adapter/PhotoEditingSession.swift | 派生工作区通过像素马赛克、文字和蒙版保护、文字转像素目标、单笔撤销／重做与全尺寸像素。贴纸快捷目标待和礼物贴纸复验 | T-0415 | 同一工作区像素、蒙版及非像素目标反馈；比对 T-0407 的单笔历史、输出与原件 |

[T-0415](../../tasks/T-0415-compositor-paint-retouch-type.md) 的绘画和排字证据来自同一派生工作区候选的[全量 run 46816835149](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46816835149)。已回读工程、导出像素和五张原生实窗图。

## 文件格式与导出

| ID | 正常入口与操作 | 固定源码 | 原型／产品基线 | 责任卡 | 实测方法 |
|---|---|---|---|---|---|
| E-01 | Import JPEG／PNG／HEIC／HEIF／TIFF／WebP，大图预算、批量拖入 | ContentView.swift, IO/ImageImporter.swift, IO/ImageFileDrop.swift, Document/DocumentLimits.swift | 原型 JPEG 方向历史通过；产品 JPEG／PNG／HEIC 历史通过 | T-0420 | 六组格式各走系统面板与拖入，测方向、色彩与 alpha；过预算时报错或处理边界有证据 |
| E-02 | Import SVG，作为图层栅格化入口 | IO/ImageImporter.swift, Document/EditorSession.swift | 原型待测；产品待接 | T-0420 | 导入许可明确的矢量圆角与透明色块，记录解析与实际图层像素尺寸 |
| E-03 | Import PDF，每页一层，300 DPI 或适配画布 | IO/ImageImporter.swift, Document/EditorSession.swift | 原型待测；产品待接 | T-0420 | 两页不同页面尺寸，分别在空工程及有画布导入，核对尺度和层序 |
| E-04 | Import animated GIF，逐帧选择、播放、笔画、复制／删除、帧延迟 | IO/GIFDecoder.swift, UI/GIFTimeline.swift, Document/EditorSession+GIF.swift, Document/GIFAnimation.swift | 原型待测；产品待接 | T-0420 | 透明 GIF 3 帧，修改中帧与时间，重开检查动画和随包帧 |
| E-05 | Import OpenEXR／Radiance HDR | IO/ProjectStore.swift, IO/ImageImporter.swift, Document/DeepLayers.swift | 原型待测；产品待接 | T-0428 | 浮点值超过 1 的线性色阶分别导入，导出及重开时检查 HDR 亮点与裁切 |
| E-06 | RAW 导入、选择显影入口 | IO/RawImporter.swift, UI/RawDevelopSheet.swift, Document/EditorSession.swift | 原型控制仍在，资源待核权；产品待接 | T-0417 | 固定许可的 RAW 经显影、原始白平衡与镜头校正，失败与取消可返回 |
| E-07 | Import PSD／PSB 8 位 RGB、画板、转换警告与过大裁边 | IO/PSD/PSDReader.swift, IO/PSD/PSDDocumentBuilder.swift, UI/PSDConversionSheet.swift | 原型待测；产品待接 | T-0419 | 分层 PSD、PSB 各一，命名画板、文本／向量与蒙版；CMYK 和不支持位深报告；过大图层裁到画布 |
| E-08 | Export PNG，保留原像素与透明度 | IO/ProjectController.swift, IO/ImageExporter.swift | 原型 PNG 历史通过；产品全尺寸原子导出已验收 | T-0420 | 一张 alpha 渐变图经系统保存；核对尺寸、颜色、透明与失败重试 |
| E-09 | Export As，缩放／预览／大小提示与 JPEG 质量 | UI/ExportAsSheet.swift, IO/ImageResizer.swift, IO/ImageExporter.swift | 原型 JPEG 历史通过；产品 JPEG 质量与原子输出已验收 | T-0420 | 同图导出 50% 和 200%，不同质量对照字节、输出像素、禁覆盖和取消 |
| E-10 | Export As TIFF 与 PDF 印刷尺寸 | UI/ExportAsSheet.swift, IO/ImageExporter.swift | 原型待测；产品待接 | T-0420 | 用透明 TIFF 和已知 PPI 的单页 PDF，核对 alpha、MediaBox、缩放与文件大小 |
| E-11 | Export As 动画 GIF，定时、透明、循环及重新载入 | UI/ExportAsSheet.swift, IO/GIFExportSchedule.swift, IO/GIFExporter.swift | 原型待测；产品待接 | T-0420 | 不同帧延迟及透明的合成 GIF，比较导出各帧、持续时间和循环 |
| E-12 | Export As EXR 与高位深 PNG／TIFF，HDR 条件 | UI/ExportAsSheet.swift, IO/ImageExporter.swift, Document/DeepLayers.swift | 原型待测；产品待接 | T-0428 | 检查 EXR 仅在存在 HDR 光栅时可选，随文件回读浮点与 16 位通道 |
| E-13 | Export As Channel Pack，选择 R/G/B/A 源层 | UI/ExportAsSheet.swift, IO/ChannelPack.swift | 原型待测；产品待接 | T-0414 | 四灰度层打包按通道相等，空通道和输入不足有反馈，联合 S-14 往返 |
| E-14 | Export As PSD，报告转换与限制 | UI/ExportAsSheet.swift, IO/PSD/PSDWriter.swift, UI/PSDConversionSheet.swift | 原型待测；产品待接 | T-0419 | 有文本／组／混合／蒙版的样本导出，报告并保护原 .comp，目标应用回读 |
| E-15 | 图层右键 Export Layer(s) as PNG(s)，裁到内容 | UI/NativeLayerList.swift, IO/ProjectController.swift | 原型待测；产品待接 | T-0420 | 单／多图层、透明裁边、同名文件与失败回执，核对 PNG 层级 |
| E-16 | View CMYK Proof Colors／Gamut Warning／Profile，导出配置 | CompositorApp.swift, IO/CMYK.swift, UI/ExportAsSheet.swift | 原型待测；产品待接 | T-0428 | 用明确许可 ICC 色表测色域警告、导出有无配置、可指定配置与错误恢复 |
| E-17 | Finder 定位、系统分享、文件写入防覆盖 | 产品 Adapter/PhotoEditingSession.swift, Apps/Mac/PhotoEditorView.swift | 原型待接；产品 T-0408 已验收 | T-0420 | 从完整导出复用系统回执，确认禁覆盖、可重试、导出不登记回忆 |

## 调整、滤镜与图层效果

| ID | 正常入口与操作 | 固定源码 | 原型／产品基线 | 责任卡 | 实测方法 |
|---|---|---|---|---|---|
| CF-01 | Image › Curves 或调整层 | Document/Curves.swift, UI/CurvesControls.swift | 原型待测；产品部分调色已验收 | T-0416 | 以三段 RGB、主曲线和单通道输出对照，保存调整层并重新进入 |
| CF-02 | Image › Levels 或调整层，Auto、亮度／RGB 取样 | Document/Levels.swift, Document/LevelsAutomatic.swift, UI/LevelsSheet.swift | 原型待测；产品待接 | T-0416 | 端点、灰阶及 Auto 输出，Option-P 对比，重开保持参数 |
| CF-03 | Image › Hue/Saturation 或调整层，范围下拉与预览 | Document/HueSaturation.swift, UI/HueSaturationSheet.swift | 原型饱和度历史通过；产品饱和度已验收 | T-0416 | 全局与单色调、选区及调整层路径分别回读 |
| CF-04 | Image › Exposure 或调整层 | Document/ImageAdjustments.swift, UI/FilterSheet.swift | 原型曝光历史通过；产品曝光已验收 | T-0416 | 固定灰阶亮度对照，曝光、偏移和伽马的实际控制逐项复验 |
| CF-05 | Image › Gradient Map 或调整层 | Document/ImageAdjustments.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 用两端色和灰阶验证映射、反向预览、重开可改 |
| CF-06 | Image › Grain 或调整层 | Document/ImageAdjustments.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 按落盘 seed 核对代理与原尺寸一致，调量和粒度后重开 |
| CF-07 | Image › Black & White 或调整层 | Document/ImageAdjustments.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 混色块调各颜色贡献，核对灰度差 |
| CF-08 | Image › Color Balance 或调整层 | Document/ImageAdjustments.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 独立调阴影、中间调、高光，测亮度保留及参数复开 |
| CF-09 | Image › Invert、Invert Mask 或 Invert 调整层 | Document/PixelInvert.swift, Document/LayerAdjustment.swift | 原型待测；产品待接 | T-0416 | 像素取负、蒙版灰度反相、启停调整层，分别确认 alpha |
| CF-10 | Filter › Gaussian Blur 或滤镜层 | Document/Filters.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 孤立源斑点在透明图层扩散，切换保留透明度并量化 |
| CF-11 | Filter › Motion Blur 或滤镜层 | Document/Filters.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 同一斑点旋转方向，核对距离、角度、边缘扩散 |
| CF-12 | Filter › Progressive Blur 或滤镜层 | Document/Filters.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 线性与径向端点、反转、近远强度在画布和导出一致 |
| CF-13 | Filter › Sharpen 或滤镜层 | Document/Filters.swift, Document/LayerAdjustment.swift | 原型待测；产品锐化已验收 | T-0416 | 斜边锐度及透明边，分别测试滤镜和可回改的层 |
| CF-14 | Filter › Reduce Noise 或滤镜层 | Document/Filters.swift, Rendering/GPUReduceNoise.swift | 原型待测；产品待接 | T-0416 | 合成近似噪点、细节与 GPU 路径，量化保持真实边缘 |
| CF-15 | Filter › Add Noise 或滤镜层 | Document/Filters.swift, Rendering/GPUNoise.swift | 原型待测；产品待接 | T-0416 | 黑白与彩色噪声、缩放预览和相同种子导出 |
| CF-16 | Filter › Vignette 或滤镜层 | Document/Filters.swift, UI/FilterSheet.swift | 原型待测；产品暗角已验收 | T-0416 | 同一纯色图验证中心、羽化与四角，读回层参数 |
| CF-17 | Filter › Bloom / Glow 或滤镜层 | Document/Filters.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 点光高亮扩散，透明边及阈值有对照 |
| CF-18 | Filter › Dither | Document/Dither.swift, Rendering/DitherPixels.c, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 低色阶图逐种可选抖动方式，记录图案、调色板和选区约束 |
| CF-19 | Filter › Scanlines | Document/Scanlines.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 测试条纹方向／周期，预览与全尺寸波形一致 |
| CF-20 | Filter › RGB Split 或滤镜层 | Document/Filters.swift, Document/SplitChannels.swift | 原型待测；产品待接 | T-0416 | 径向与方向偏移，独立色块验偏移方向；通道分层另见 S-14 |
| CF-21 | Filter › Lens Effects 或滤镜层，anamorphic flare／starburst／mist／prism | Document/LensEffects.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 四种光学效果依次对合成光点截图与 PNG，参数和位置可回改 |
| CF-22 | Lens Effects 的 Bokeh，圆、六边形、椭圆、猫眼 | Document/LensEffects.swift, Rendering/MetalBokeh.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 四种虚化形状和非中心光斑，逐组对照尺寸和轮廓 |
| CF-23 | Filter › Tonal Contrast 或滤镜层 | Document/Filters.swift, UI/FilterSheet.swift | 原型待测；产品待接 | T-0416 | 低／高频纹理和不同强度，调节半径并验证层有效性 |
| CF-24 | Filter › Volumetric Light，位置、光雾、光束 | Document/VolumetricLight.swift, Rendering/MetalVolumetricLight.swift, IO/DepthModel.swift | 原型禁用下载；产品待核权 | T-0418 | 断网冷启动测本地模型或等效输入、前后景雾强、光束及资源损坏 |
| CF-25 | Filter › Rim Light，最多三盏色光、包裹光 | Document/RimLight.swift, Rendering/MetalRimLight.swift | 原型待测；产品待接 | T-0416 | 透背景物体允许独立调位置和颜色，确认外溢及透明度 |
| CF-26 | Filter › Lens Correction | Document/Filters.swift, Rendering/LensPixels.c | 原型待测；产品待接 | T-0416 | 单图直线、镜头畸变与色差参数，校正后用网格对比 |
| CF-27 | Filter › Camera Raw Filter 与分区重置 | Document/CameraRaw.swift, UI/CameraRawControls.swift, Document/CameraRawReset.swift | 原型界面存在、色表排除；产品待核权 | T-0417 | 用同图对照 Light、Color、Effects、Curve、Mixer、Grading、Detail、Optics、Geometry、Calibration 十组，记录重置与直方图／示波器 |
| CF-28 | Filter › Remove Background | Document/Filters.swift, Document/SubjectRemoval.swift | 原型待测；产品 T-0701 已验收 | T-0423 | 本地 Vision 处理单／多主体和无主体，确认选区、可编辑蒙版与失败恢复 |
| CF-29 | Filter › Last Filter、各滤镜实时预览、对比及限制于选区 | CompositorApp.swift, Document/Filters.swift, UI/FilterSheet.swift | 原型待测；产品预览与对照历史通过 | T-0416 | 有／无选区逐滤镜验证取消、应用、重用同参数；选区外像素恒等 |
| CF-30 | Layer › Edit Adjustment、调整层与滤镜层的上下文 | CompositorApp.swift, Document/LayerAdjustment.swift, UI/LayersPanel.swift | 原型待测；产品待接 | T-0416 | 从列表打开每种 CF-01–CF-17／CF-20–CF-23 支持调整层的项，重开并对比混合、遮罩和顺序 |
| CF-31 | Effects › Stroke | UI/EffectsSheet.swift, Document/LayerEffects.swift, Rendering/MetalLayerEffects.swift | 原型待测；产品文字描边已验收 | T-0416 | 内外描边或可用位置、大小、色值，重开和开关后核对 |
| CF-32 | Effects › Drop Shadow | UI/EffectsSheet.swift, Document/LayerEffects.swift, Rendering/MetalLayerEffects.swift | 原型待测；产品文字阴影已验收 | T-0416 | 方向、偏移、模糊、颜色与透明合成 |
| CF-33 | Effects › Color Overlay | UI/EffectsSheet.swift, Document/LayerEffects.swift, Rendering/MetalLayerEffects.swift | 原型待测；产品待接 | T-0416 | 已知 alpha 的图层叠色并验证原图数据不变 |
| CF-34 | Effects › Inner Shadow | UI/EffectsSheet.swift, Document/LayerEffects.swift, Rendering/MetalLayerEffects.swift | 原型待测；产品待接 | T-0416 | 边内阴影局部增强，重开核对方向与参数 |
| CF-35 | Effects › Outer Glow | UI/EffectsSheet.swift, Document/LayerEffects.swift, Rendering/MetalLayerEffects.swift | 原型待测；产品待接 | T-0416 | 透明像素外扩发光，检查变换后大小和软边 |
| CF-36 | Effects › Inner Glow | UI/EffectsSheet.swift, Document/LayerEffects.swift, Rendering/MetalLayerEffects.swift | 原型待测；产品待接 | T-0416 | 边内亮光与带蒙版图层渲染，验证互叠和删除回滚 |

## IOSPS 已有功能的保留与迁移

| ID | 正常入口与操作 | 固定源码 | 原型／产品基线 | 责任卡 | 实测方法 |
|---|---|---|---|---|---|
| I-01 | 旧 .comp、回忆入口和事件、草稿双槽 | IO/ProjectStore.swift；产品 Adapter/PhotoProjectAdapter.swift, Adapter/PhotoEditingSession.swift | 原型 .comp 历史通过；产品 T-0401／T-0302 已验收 | T-0411 | 两组旧包兼容再回归只读、取消、版本冲突、实质保存事件和短片交接 |
| I-02 | 八项调色及原图对比 | Document/LayerAdjustment.swift, Document/Filters.swift；产品 Adapter/PhotoBasicAdjustments.swift | 原型有部分上游调整；产品 T-0403 已验收 | T-0416 | 八项控制逐项与旧 sRGB 输出对照 |
| I-03 | 12 个原创 LUT、缩略图、强度与短片调用方 | Document/Filters.swift；产品 Adapter/PhotoFilterPreset.swift | 原型待接；产品 T-0404 已验收 | T-0422 | 入包逐字节、画布应用及短片接口，与旧版本全尺寸对照 |
| I-04 | 离线中文文字效果与 12 枚贴纸 | Document/TypeTool.swift, Document/LayerEffects.swift；产品 Adapter/PhotoTextStyle.swift, Adapter/PhotoSticker.swift | 原型待接；产品 T-0405／T-0406 已验收 | T-0422 | 旧作品重开逐层定位和再编辑，验证原字体、描边、阴影、贴纸资源与哈希 |
| I-05 | 全界面中文化清偿、内部易上手特化（免修饰键／去暗语／预设／错层容错）、动态提示与入门样例、常用快捷栏及同一撤销 | ContentView.swift, UI/*.swift, Apps/Mac/CompositorWorkspaceCommands.swift, Apps/Mac/Localizable.xcstrings | 原型有部分中文入口；`T-0410`–`T-0415` 内部视图仍留上游英文及 `textformat` 图标错显，统一由 `T-0421` 清偿改造 | T-0421 | 在 `T-0416`–`T-0420` 与 `T-0425`–`T-0429` 完成后，核验 58 个内部视图零英文遗漏、免修饰键完成选区／仿制／变换、错层一键新建涂鸦层、内置示例工程打开及快捷与专业同源撤销 |
| I-06 | 换背景预设／本地照片、可编辑主体遮罩和美颜 | Document/SubjectRemoval.swift；产品 Adapter/PhotoBackground.swift, Adapter/PhotoBeauty.swift | 原型待接；产品 T-0701／T-0703 已验收 | T-0423 | 复验无脸／无主体及取消，手工修蒙版，验证独立磨皮／提亮和眼唇保护 |
| I-07 | 四套海报贺卡、九宫格／自由／长图 | 产品 Adapter/PhotoPrintTemplate.swift, Adapter/PhotoCollage.swift, Sources/TemplateKit/PhotoCollageLayout.swift | 原型待接；产品 T-0702／T-0704 已验收 | T-0424 | 用正常入口另开独立工程，检查层序、文字／贴纸再编辑、取消、像素及图层重开 |

## 快捷键注册

表内各组源自 `UI/KeyboardShortcuts.swift` 的 `ShortcutDefinition.all`，菜单另与 `CompositorApp.swift` 对读。原型有注册，组合待测。产品独立入口开放其现有绑定。T-0412 按 W-10 逐项验证映射。命令搜索由 `CommandPaletteMenu` 读取菜单状态，另注册画布工具和两种添加蒙版动作，菜单同名项依据路径和出现位置重新定位。

| ID | 上下文 | 逐项复验的绑定或注册项 |
|---|---|---|
| K-01 | 文件与历史 | New Canvas ⌘N、Open Project ⌘O、Save ⌘S、Save As ⇧⌘S、Export PNG ⇧⌘E、Export As ⇧⌥⌘S、Close Project ⌘W、Undo ⌘Z、Redo ⇧⌘Z。Export As 另有 ⇧⌥⌘W |
| K-02 | 画布显示 | Fit ⌘0、Actual Pixels ⌘1、Zoom In ⌘=、Zoom Out ⌘-、Search Commands ⌘F、Transform Controls ⌘H、Hide Compositor ⌥⌘H、Canvas Only F／Esc |
| K-03 | 图层和导引 | Transform ⌘T、Duplicate／Layer via Copy ⌘J、Clipping Mask ⌥⌘G、Group ⌘G、Ungroup ⇧⌘G、New Blank Layer ⇧⌘N、Move Up ⌘]、Move Down ⌘[、Merge ⌘E、Grid ⌘'、Guides ⌘;、Rulers ⌘R、Snap ⇧⌘;、Lock Guides ⌥⌘; |
| K-04 | 编辑和选择 | Cut ⌘X、Copy ⌘C、Copy Merged ⇧⌘C、Paste ⌘V、前景填充 ⌥Delete、背景填充 ⌘Delete、内容感知填充 ⇧Delete、All ⌘A、Deselect ⌘D、Inverse ⇧⌘I、Subject ⌥⌘A |
| K-05 | 位图与滤镜 | Last Filter ⌃⌘F、Curves ⌘M、Levels ⌘L、Levels Preview ⌥P、Hue/Saturation ⌘U、Invert Pixels／Mask ⌘I、Canvas Size ⌥⌘C、Image Size ⌥⌘I、CMYK Proof Colors 与 Gamut Warning 默认未绑定 |
| K-06 | 工具链 | 无工具 A、Move V、Hand H、Zoom Z、Brush B、Eraser E、Spot Healing J、Clone S、Type T、Gradient G、Shape U／⇧U、Eyedropper I、Marquee M、Magic W、Lasso L、Blur／Smudge／Liquify R、Crop C |
| K-07 | 画布操作 | Swap Colors X、Reset D、Tab 切模式、Space 按住临时 Hand、Delete 删除选区／层／效果／套索点、Return 应用、Esc 取消、[ 与 ] 调笔刷大小、⇧[ 与 ⇧] 调硬度、⇧- 与 ⇧= 循环混合模式、0–9 调不透明度及两位输入 |
| K-08 | 方向键与文本 | 四方向移 1px、加 Shift 10px、加 Command 移选中像素 1px、加 Shift+Command 10px、⌘Return 完成文字、⌥左右调字距、⌥上下调行距、加 Shift 调 10 |
| K-09 | App 壳冲突 | macOS 保留 ⌘Q、⌘逗号、⌥⌘M。核对生日 ⇧⌘E 与编辑器 Export PNG 在各自可见上下文，键盘只路由活跃编辑器 |

## 离线依赖、许可与发行

| ID | 追溯与当前状态 | 核对与责任 |
|---|---|---|
| DBC-01 | Compositor Swift、C、Metal 源码依固定 MIT 根许可。原型和产品均随包携带原文。 | T-0430 对照上游版权、LICENSES 和 Notices，检查 Release 和关于页。[固定许可证](https://github.com/robbietilton/Compositor/blob/4a17b264a93b6da5fa5ff81357e6194ef9ad61a2/LICENSE) |
| DBC-02 | `Resources/CameraRawTables.bin`，SHA-256 `e67ff4dbcce35cb7765752acff4405be5c934d913ef1396b2ca3fc6dc8a85190`。源码注明由 Photoshop Camera Raw 测量。再分发权待核。 | T-0417 核权或验证合法离线色彩路径，量化相同 RAW 的色差和参数组合，记录不等效范围。[色表使用方](https://github.com/robbietilton/Compositor/blob/4a17b264a93b6da5fa5ff81357e6194ef9ad61a2/Compositor/Document/CameraRawTables.swift) |
| DBC-03 | `Resources/CameraRawShadows.bin`，SHA-256 `76578539bc45a32817aff669c4e41523d7040f3c691ad35adf0723a70a89a705`。源码指出拟合自 Photoshop 渲染样本，来源照片与系数许可待核。 | T-0417 对比小图和大图的局部响应，固定许可及发布字节。[阴影使用方](https://github.com/robbietilton/Compositor/blob/4a17b264a93b6da5fa5ff81357e6194ef9ad61a2/Compositor/Document/CameraRawShadows.swift) |
| DBC-04 | `IO/DepthModel.swift` 固定 `depth-model-1` 的 Manifest、Core ML 模型和权重哈希。README 记载教师模型和初始化权重许可证。成品训练来源及再分发权待核。原型和 IOSPS 未随包收录。 | T-0418 核对实际三文件及许可，复验无深度雾效、离线模型、取消和损坏反馈。[加载器](https://github.com/robbietilton/Compositor/blob/4a17b264a93b6da5fa5ff81357e6194ef9ad61a2/Compositor/IO/DepthModel.swift) · [模型发布](https://github.com/robbietilton/Compositor/releases/tag/depth-model-1) |
| DBC-05 | Vision、Core ML、Core Image、Metal、ColorSync 和本机字体来自系统。ICC 导入为用户文件。 | T-0414、T-0418、T-0422、T-0423、T-0428 分别核对断网运行、字体回退、P3／CMYK 配置。 |
| DBC-06 | Sparkle 2.10.0、更新源、公钥、XPC 和更新菜单为上游发行依赖，产品使用离线签名 ZIP。 | T-0430 核对实际启动 SHA、空权限、无上游更新框架。[依赖锁](https://github.com/robbietilton/Compositor/blob/4a17b264a93b6da5fa5ff81357e6194ef9ad61a2/Compositor.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved) |
| DBC-07 | Developer ID、公证、DMG、Homebrew 属上游发行。IOSPS D-03 采用 ad-hoc ZIP 与安装说明。 | T-0430、T-0803 解包验签、部署 26.0／arm64 和实启。[分发 ADR](../decisions/ADR-0005-distribution.md) |
| DBC-08 | `ProjectStore` 的 .comp 可供脚本写入并支持文件观察。 | T-0412 用固定有效包原子替换，再写坏包检查保护机制。[上游工程格式](https://github.com/robbietilton/Compositor/blob/4a17b264a93b6da5fa5ff81357e6194ef9ad61a2/docs/writing-comp-files.md) |

## Photoshop 核心离线差距

固定源码按 `ProjectLayerRecord`、`EditorSession`、`PSDReader`、`PSDWriter` 及工具入口核对。Photoshop 的对应工作流采用 Adobe 的功能文档。 [Adobe 非破坏编辑](https://helpx.adobe.com/photoshop/desktop/create-manage-layers/create-layer-compositions/non-destructive-editing-techniques.html) · [Adobe Alpha 通道](https://helpx.adobe.com/photoshop/desktop/create-masks/layer-masks/alpha-channels-and-masks-in-photoshop.html)

| ID | 当前源证据 | 缺口、样本和责任 |
|---|---|---|
| PS-01 | 固定源码有多层混合、文字、剪贴、形状和调整层。 | 实测上游等效合成并独立调层。T-0413–T-0416、T-0430。 |
| PS-02 | 矢量形状、套索、羽化和像素蒙版有实现。任意路径编辑、矢量蒙版、选区修边及 Alpha 通道存取待补。 | 透明细边、多段贝塞尔及两路 Alpha，记录结构与边缘。T-0425。 |
| PS-03 | 保留源像素、非破坏变换和可调滤镜层。嵌入／链接源替换、滤镜排序及蒙版需对照。 | 重复缩放、替换源、丢失链接、滤镜顺序与范围重开。T-0426。 |
| PS-04 | PSD／PSB 导入有转换边界，PSD 写入器的调整、复杂文本、CMYK、位深、画板分别实测。 | 明确许可的 Photoshop 生成样本，测试结构、像素和目标应用，超范围前置报告。T-0419、T-0427。 |
| PS-05 | 系统 RAW 显影和相机滤镜依赖 DBC-02/03。 | 固定 RAW 样本、白平衡、几何、光学校正，离线等效和容差。T-0417。 |
| PS-06 | 上游有 16 位、HDR、CMYK 软打样入口。 | 带 ICC 的色块、斜坡及印刷 PDF，核对色差、灰度和位深。T-0428。 |
| PS-07 | Last Filter 支持重复参数，工程格式可供脚本操作。多文件批处理和取消待补。 | 同设定三图及坏输入，逐项结果、取消、重试与原件保护。T-0429。 |
| PS-08 | 画笔、克隆、修复与画板转换有源码。笔刷库／预设和跨画板组织待细查。 | 汇总复验未覆盖项并分派，整体验收核对关闭状态。T-0429、T-0430。 |

## B2 源码与验收复核

这里记录恢复工作区的实际入口和证据。上方「原型／产品基线」保留当时的迁移记录。B2 新增用例以这批次的 macOS 门禁及回读为准。

| 行 | 恢复工作区与证据 | 离线边界 |
|---|---|---|
| W-01、W-02、W-04、W-05、W-07 | `ProjectWorkspace`、`ProjectTabs`、`NewCanvasSheet`、`RecentProjects` 和命令路由。标签独立像素与历史、活动文档、焦点与恢复由 `CompositorWorkspaceTests` 和 `CompositorWorkspaceUITests` 覆盖。 | 礼物页的修图默认切换在 T-0430。 |
| W-03 | App 的文档类型在 `AppMac-Info.plist` 声明，工作区可从自己的打开面板和拖放打开工程。 | Finder 冷启动与 Dock 打开的系统路由随 T-0430 的签名包验收。 |
| W-06、W-08 | `ProjectController`、`ProjectStore`、草稿快照与文件监听。宿主用例覆盖原子替换、同尺寸外部变化、未保存冲突、只读恢复和另存身份。 | 工程位置由用户的本地文件权限决定。 |
| W-09、W-10、W-11、W-12、W-13 | T-0412 原生菜单、命令搜索、快捷键、全屏画布、缩放导航、像素网格。命令和绑定双语别名由宿主测；交互由同一历史全量运行的原生用例测。 | 系统保留快捷键由 macOS 截获。 |
| W-14、W-15、W-16、W-17、W-18 | `Guides` 和 `TransformInspector`。参考线、网格与吸附有 T-0412／T-0413 保存重开证据，B1 修正 960×640 数字字段裁切。系统窗口操作通过 `CompositorWorkspaceCommands`。 | 较窄窗与内部控件易用性的统一验收归 T-0421。 |
| W-19、W-20 | `SelectionClipboard` 和 `CompositorWorkspaceTests.testCopyGroupAcrossTabsKeepsHierarchyPixelsAndSeparateUndo`。B1 对照复制合成与导出全画布像素。 | 剪贴板是用户主动触发的本机操作。 |
| L-01、L-02、L-03、L-04、L-05、L-06 | `CompositorLayersTransformsTests` 校验嵌套组、合并、混合、不透明度、复制／删除和独立撤销。列表行、显示、重排与透明度在 T-0413 原生运行中覆盖。 | Photoshop 独有混合语义见 PS-04 的转换记录。 |
| L-07、L-08、L-09、L-10、L-11、L-12 | `CompositorTransformGeometryTests` 测分数坐标、扭曲回读和源像素、画布翻转、对齐与分布；T-0413 另有裁剪、锚点、画布大小和实窗状态证据。 | 自由扭曲应用为像素历史，普通变换保留源。 |
| L-13、E-05、E-12 | `DeepLayers`、`ImageImporter`、`ImageExporter`、`CompositorProfessionalColorTests`。P3 颜色斜坡、16 位 PNG／TIFF 与半浮点 OpenEXR 重开分别验证。 | OpenEXR 保存超白亮度；标准整数格式输出标准亮度范围。 |
| S-01、S-02、S-03、S-04、S-05、S-06、S-07、S-08、S-09 | 选框、套索、魔棒、对象／主体、色彩范围与选区几何使用 `Selection` 和 `EditorCanvas`。T-0414 合成色块及细边样本核对增减、软化、浮动选区和取消。 | 物体识别使用系统 Vision，可用本地几何／色彩工具补选。 |
| S-10、S-11、S-12、S-13、S-14 | `CompositorSelectionsMasksTests` 核对图层、文件夹、剪贴蒙版、画笔和撤销。 `CompositorChannelPackTests` 回读拆分与合并的像素。 | 选区和图层蒙版使用相同覆盖率语义。 |
| P-01、P-02、P-03、P-04、P-05、P-06 | `BrushStroke`、`CloneStamp`、`ContentFill` 与 T-0415 宿主像素复核。B2 笔刷预设可在同一画笔工具保存和载入，宿主检查参数、去重与坏数据。 | 压感通过合成输入验证，实体笔手感依设备而异。Adobe ABR 笔头包未移植。 |
| P-07、P-08、P-09、P-10、P-11 | `CompositorPaintRetouchTypeTests` 检验渐变、形状、画布内中文文字、离线字体回退和马赛克。原生实窗见 T-0415。 | 字型使用系统及已安装字体，特殊字符的等效外观取决于本机字库。 |
| E-01、E-02、E-03、E-08、E-09、E-10、E-15、E-17 | B1 宿主产生 JPEG／PNG／TIFF／HEIC、读 WebP、SVG 与双页 PDF，同时验证方向、透明度、ICC 与原子写出。B1 原生导出验证定位、分享及真实 JPEG。B2 增补 CMYK TIFF 和 PDF 纸面尺寸。 | SVG、PDF 导入为像素图层；系统分享接续系统的用户选择。 |
| E-04、E-11 | `CompositorBatchB1Tests.testAnimatedGIFEditingAndAtomicExport` 读帧、重排、延迟保存重开与导出。 | GIF 受 256 色和定时精度约束。 |
| E-06、CF-27、PS-05 | B1 合成 DNG、相机滤镜按分区、十六位原始保留与撤销。使用本机 RAW 解码与源码内解析色彩路径。 | RAW 型号覆盖由 Apple 的本机解码器决定。未再分发来源不明的 Adobe 实测表。 |
| E-07、E-14、PS-04 | `PSDReader`、`PSDWriter`、`PSDDocumentBuilder`，B1 解析 RGB PSD／PSB、分层及画板。B2 核对可编辑水平单样式文字、七种调整层、RGB 十六位与图层颜色标签。转换差异在导入／导出前显示。 | 商用 Photoshop 实机待独立读回。16 位 CMYK、32 位、混排或变形文字、Photoshop 图层效果与智能对象按中文报告处理。 |
| E-13 | `ChannelPack` 和 `CompositorChannelPackTests` 逐像素核对 RGBA、空通道与尺寸；B1 原生选项截图。 | 输出单个 PNG。 |
| E-16、PS-06 | `PhotoColorPanel`、`CMYK`、`ExportAsSheet`。可查看屏幕与印刷配置、警告和位深限制。切换打样的宿主用例核对工程像素不变。 | CMYK 为输出和软打样空间；图层继续用 RGB 编辑。灰度输出以白底填补透明区域。 |
| CF-01、CF-02、CF-03、CF-04、CF-05、CF-06、CF-07、CF-08、CF-09 | B1 `CompositorAdjustmentsEffectsTests` 的调色值、局部应用与可编辑调整层重开，原生调色面板。 | PSD 映射到该格式可表示的数值范围。 |
| CF-10、CF-11、CF-12、CF-13、CF-14、CF-15、CF-16、CF-17、CF-18、CF-19、CF-20、CF-21、CF-22、CF-23、CF-25、CF-26、CF-29、CF-30 | `Filters`、`LayerAdjustment`、`CompositorAdjustmentsEffectsTests`。B1 覆盖滤镜渲染、调整层、上次滤镜及撤销，B2 补同一随机种子在单图与批处理结果一致。 | 合成滤镜和开源实现可用范围以面板提供的参数为准。 |
| CF-24 | B1 的 `VolumetricLight`、Vision 本地估计和 Metal 光照；对照原像素、位置变更与工程重开。 | 不下载外部权重，复杂遮挡使用本地估计。 |
| CF-28 | `SubjectRemoval` 本机主体蒙版与 T-0414 等既有证据。 | 生日换背景界面重新接入在 T-0423。 |
| CF-31、CF-32、CF-33、CF-34、CF-35、CF-36、PS-01 | `LayerEffects`、`LayerRenderer` 和 B1 层样式宿主／原生证据。 | PSD 无对应参数时保留当前渲染像素。 |
| PS-02 | `PrecisionSelections`、`SelectionRefiner`、`CompositorPathAlphaTests`，验证贝塞尔、矢量蒙版、命名 Alpha、修边和重开。 | .comp 记录几何与覆盖率。PSD 导出当前图层蒙版像素。 |
| PS-03 | `SmartSource`、`CompositorSmartSourceTests`，替换图像时保持形变和图层蒙版，智能滤镜顺序、显隐和蒙版可重开，断链保持缓存。 | 解析本机图片和链接。Photoshop 的嵌套智能文档格式不在往返范围。 |
| PS-07 | `BatchPhotoQueue` 与 `CompositorBatchPhotoTests`。多图独立解码、调色、指定尺寸与格式、取消、跳过损坏件、重试，检查输入和成功文件的哈希。 | 动画和分层源用合成的静态画面，当前目标格式为 PNG、JPEG、TIFF。 |
| PS-08 | B2 笔刷预设；B1 两张命名 PSD 画板拆到独立工程标签，以及 T-0412 跨标签复制分组和历史；B2 PDF 与 TIFF 印刷尺寸。 | 画板在此工作区以独立画布组织。Photoshop 同一文档的多画板布局与 ABR 资源保留在外部应用。 |

历史对照运行包括 [工作区](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46457269255)、[兼容性](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46607793667)、[命令](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46640066978)、[图层](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46666318661)、[选区](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46714901164)、[绘画](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46816835149)、[B1 门禁](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47061618444)、[B2 门禁](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47097654704)（候选 `00f2af7e02ee30590e638d7a27f89b0c8a3fe5c0`）与 [B3／M4 收官终审](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267)（候选 `2a45d87`）。

## B3 与 M4 收官验收复核

M4 修图整线已于 2026-12-03 通过精简 `release_gate` [run 47117601267](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/47117601267)（候选 `2a45d87`，74 SwiftPM + 98 `AppMacTests` + 8 `AppMacUITests` = 180/180 零失败零跳过）正式收官，证据位于 `artifacts/compositor-batch-b3/47117601267/`：

| 行 | 恢复工作区与证据 | 状态 |
|---|---|---|
| W-01、W-03、DBC-01、DBC-06、DBC-07 | `IOSPSApp.swift` 默认挂载 `CompositorWorkspaceCommands` 与 `ProjectWorkspaceView`，移除 `--compositor-workspace` 并物理删除旧 `PhotoEditorView`、`PhotoEditingSession`、`PhotoCanvasView`、`PhotoPaintTool`；签名 Release `IOSPS.app.zip`（SHA-256 `3c53b634d1488766b9f6a6dec87757daef26b351945718317ff9cc46667ea4d4`）无参数实启 Mach-O 哈希 `f073ad3c1c291f306b7f26de931595bc98b260847343fac80012bbefe39fda14` 匹配，空权限 `{}`、arm64 / minos 26.0 / adhoc、随包 10 份 Notices 与 `licenses.json`。 | 已验收（T-0430） |
| W-17、I-05 | 全量 100% 简体中文界面（含自定义 `T` 文字图标 `TypeToolIcon`、6 组中文混合模式、图层底栏 2 字微标签与纯中文 `像素` 单位）、单排 `QuickStudioBar`（含精简/专业切换与对比原图）、免修饰键显式控件（选区新建/加选/减选、仿制点画布取样、斜切扭曲开关、蒙版三态胶囊）、`WrongLayerBanner` 错层容错条、`QuickStartGuideSheet` 与 3 组离线 Core Graphics 互动示例；960×640 与 760×640 浅深色实窗逐张目视通过。 | 已验收（T-0421） |
| I-03、I-04 | `AdjustmentKind.lutFilter` 原生实时可回改调整层 + 12 套原创 17³ `.cube` 实时缩略图画廊与强度滑杆；6 套中文庆生花字预设 `PhotoTextStylePreset` 驱动原生 `LayerTextStyle` + `LayerEffects`；12 枚透明边原创贴纸库 `PhotoStickerSheet` 直接插入标准图层；`PhotoFilterPresetTests`、`PhotoTextToolTests`、`PhotoStickerTests`、`CompositorAdjustmentsEffectsTests` 与 `CompositorReleaseUITests` 全绿。 | 已验收（T-0422） |
| CF-28、I-06 | 重写 `PhotoBackground.swift` 废除代码名与 1×1 Hack，纯色/渐变/照片生成原生矢量/渐变/照片层，配套 `CutoutBackgroundSheet` 与 `CutoutEdgeRefineBar`；`PhotoBeauty.swift` 接入 `.portraitBeauty` 可回改滤镜与自然/清透/柔和预设并保护眼眉唇；`PhotoBackgroundTests`、`PhotoBeautyTests` 与 `CompositorReleaseUITests` 全绿。 | 已验收（T-0423） |
| I-07 | `PhotoCollageLayout` 新增 `horizontalLong` 横向长图（L1 单测覆盖）；重写 `PhotoPrintTemplate.swift` 与 `PhotoCollage.swift` 废除破坏性裁切，以原生矢量画框 + `maskSourceID` 剪贴完整原图，独立标签隔离并支持槽位换图；`BirthdayTemplateSheet` 与 `PhotoCollageSheet`（含自适应对比度预览框）经 `PhotoPrintTemplateTests`、`PhotoCollageTests` 与 `CompositorReleaseUITests` 全绿验视。 | 已验收（T-0424） |
| PS-01、PS-08 | 全部 13 组历史 `Photo*Tests` 与 `PhotoMemoryUITests` 已完成至 Compositor 原生接口迁移并 100% 绿灯，M4 全部 25 张卡片清零关闭。 | 已验收（T-0430） |

## 工程回归样本

`tools/compositor-baseline/MigrationBaselineTests.swift` 在两个候选的独立检出中复用原有编辑、保存、重开和导出。测试对照源字节、文档 ID、层序、文字、蒙版和输出像素。母样本在 `artifacts/compositor-baseline/46384347540/`，各组包含 `baseline.comp/`、`composite.png` 及含源 SHA、清单和各文件哈希的 `readback.json`。同目录 `ci.log` 和 `windows-readback.txt` 记录 macOS 成功及 Windows 逐文件回读。 [run 46384347540](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/46384347540)

| 样本 | 图层与输入 | 证据 |
|---|---|---|
| `compositor-baseline-prototype` | v22，320×224。代码绘制位图及选区蒙版、Invert 调整层、可编辑英文文字三层。 | job `141730830129`，清单 SHA-256 `412ee70388db33f4cc1ff4b8e2299a9c7ee57d974b721ffaadad99d2803eeace`，复合 PNG `5b1672dbc7c3ed38cfaa5bedabc9c88b9e1df71e708b9489e62fb4d0638ef42e` |
| `compositor-baseline-iosps` | v22，451×300。天蓝背景、已调亮的 Chelsea 照片与 Vision 蒙版、中文文字及原创贴纸四层。照片使用 CC0 1.0 的固定测试版本。 | job `141730830564`，清单 SHA-256 `503934edc64a0b9a61bc82dbc9a0e2e637f33a62d94b8a39675e46b46886bf2e`，复合 PNG `4a0a8d083ff9fce19dbde1295ff6fea86c8b024ff05f55dff2456644dd324a26` |

上传使用明确的相对路径白名单。T-0411 使用样本副本复验兼容性，母样本保留供清单和像素比较。重新生成时 UUID 会变化，记录的哈希对应本次下载的字节。两张复合 PNG 已打开。 [照片许可](https://github.com/yuexuanchi-sys/iosps-studio/blob/61f36281e449691984189e52cfb186a225e8a771/app/Tests/PhotoBackgroundFixtures/LICENSE.md) · [候选素材清单](https://github.com/yuexuanchi-sys/iosps-studio/blob/61f36281e449691984189e52cfb186a225e8a771/app/Resources/LICENSES.md)
