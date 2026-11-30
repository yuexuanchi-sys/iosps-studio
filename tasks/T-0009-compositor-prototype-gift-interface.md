---
id: T-0009
title: Compositor 原型中文编辑、生日和回忆
milestone: M0
status: done
priority: P0
modules: AppMac, DesignSystem, GiftKit, MediaIO
features: F-01, F-02, F-07, F-08, F-13, F-14
depends: T-0008
verify: L0,L2,L3
owner: AI+用户
updated: 2026-11-27
---

# T-0009 · Compositor 原型中文编辑、生日和回忆

## 目标

在派生编辑器上呈现简体中文礼物首页、回忆与简单编辑入口，并回读实际画面。

## 背景与依据

- [R04](../docs/research/R04-compositor-reuse.md)、[T-0008](T-0008-compositor-integrated-prototype.md)、[易用性原则](../docs/product/ux-principles.md)。

## 验收标准

- [x] AC1：简体中文入口完成 JPEG/PNG 选择、平移缩放、固定比例裁剪、90° 旋转、曝光、饱和度、撤销重做、工程重开和原像素尺寸 PNG/JPEG 导出。[run 44920382778](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44920382778)（`374019515edc7e93b1f17382f1f40cc5b2d01a70`）的 `xcodebuild … test` 中，`testPhotoWorkflowThroughCommandsAndFilePanels` 通过，回读 160×320、sRGB、PNG 透明边缘、JPEG 无透明及两份原件字节。日志 `artifacts/prototype/44920382778/run.log`。
- [x] AC2：首屏显示生日信息，通过 GiftKit 读取合成回忆包并浏览照片，回到首页时编辑工程正确保留。[run 44919189467](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44919189467) 的 `8346db969ad63268d86e1aef8c0e22b23bb26930`，Debug `testChineseEntryAndAppearanceVariants` 通过，截图在 `artifacts/prototype/44919189467/`。
- [x] AC3：用 [run 44920382778](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44920382778) 的两个 XCUITest 核对浅色、深色、放大字号、导航快捷键、画布和原生面板路径。九张截图原始索引为 `artifacts/prototype/44920382778/iosps-compositor-ui/manifest.json`，2026-11-27 已复核 `review-sheet.png` 与 `light-editor.png`，按用户授权完成待评审核并收口。

## 实施要点

- 假设：在原型工作树复用 AppKit 画布和编辑会话，简体中文主界面提供「生日」「回忆」「修图」，修图首批操作按「选图」「裁剪」「调色」「保存」组织。保留打开工程与撤销快捷键，切换页面时持续持有当前编辑会话。
- 交付物：`app/Prototype/Editor/` 的中文原型入口，`app/compositor-prototype.yml` 的本地 SwiftPM 依赖与 UI 测试组。由 `GiftKit` 读取合成回忆包与日期，图片经本地文件访问，已编辑工程留在派生应用的文档边界。
- 验收：在 `xcode-27` 上重新执行原型构建和既有测试，再用 `xcodebuild -project IOSPSCompositorPrototype.xcodeproj -scheme CompositorPrototype -destination 'platform=macOS' test` 执行中文导航与编辑流程的 UI 检查。实际运行生成浅色、深色和放大字号 PNG，回读并对照易用性原则。原型代码继续留在隔离分支。
- 实施顺序：先在 `app/Prototype/UITests/` 定义可从应用入口重跑的验收脚本和截图，再用 `app/Prototype/Editor/Gift/` 与现有应用入口组装三页。系统面板继续用于选取与保存文件，修图调用已有画布、项目控制器、裁剪和调色事务。固定比例默认取画布内居中区域，可用画布手柄改选。工程跨页面保留，由已有 `.comp` 保存与打开，不创建第二种工程格式。
- 影响文件：`app/compositor-prototype.yml` 接本地 GiftKit 和 UI 测试目标，`.github/workflows/compositor-prototype.yml` 保留既有构建、测试和签名并上传测试截图，`app/Resources/LICENSES.md` 登记仓库生成的合成示例。预期 47 个基线和 3 个派生编辑回归继续通过，UI 测试全部通过并输出三组 PNG。

## 进度日志

- 2026-11-27：按用户授权执行待评审核。实查 `artifacts/prototype/44920382778/review-sheet.png` 及 `light-editor.png`，确认浅色、深色与放大字号 9 屏完整可读，中文三入口（生日/回忆/修图）及裁剪/调色/撤销/保存/导出路径清晰无错位，结合 run `44920382778` 客观证据自查通过，状态改为 `done`。
- 2026-11-25：T-0010 最新原型 `4bbda3e40de12bb18aadad141a3da77534972620` 的 [44921126380](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44921126380) 日志中，三页导航和编辑文件流程两项 UI 回归均通过。主线 T-0301 收到独立反馈。隔离原型的中文界面与实际编辑入口仍等本卡评审。

- 2026-11-20：从 T-0008 细化，承接原 AC2 的界面与原 AC3 的生日和回忆验收。
- 2026-11-21：先运行验收测试。[run 44918131135](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44918131135)（`70e24805d124407b15e1c217faf7e75d8ac86fe5`）完成 L1 和 Release 构建，旧入口在 `testChineseEntryAndAppearanceVariants` 第 11 行因缺少「生日快乐」按预期失败。
- 2026-11-21：[run 44918616083](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44918616083)（`499ae9ba0b00d6e393d819463f7474a91e9b5e85`）通过构建、编辑回归和导航。下载浅／深色六张并查看 `artifacts/prototype/44918616083/review-sheet.png`。首轮放大组和浅色 PNG 内容相同，已改用 App 内字号选项及标题尺寸断言。 [SwiftUI 字号在 macOS 的行为](https://developer.apple.com/documentation/swiftui/environmentvalues/dynamictypesize)
- 2026-11-21：[run 44918850143](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44918850143)（`443dc11058fa88b32ab2bdc809bb75cc053c7145`）导航通过，系统选图面板选中 `source.jpg` 后仍停在面板，未到画布。失败日志 `artifacts/prototype/44918850143/failed.log`。测试改为等待每个原生面板的确认按钮可用后操作，再检查画布。
- 2026-11-21：[run 44919189467](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44919189467) 的导航和字号高度断言通过。下载并查看九张 PNG，合成图在 `artifacts/prototype/44919189467/review-sheet.png`。浅深色文字、控件与相册图片可辨识，放大版回忆页可滚动。回忆日期取消年份千位分隔。文件流程暴露 macOS 静态文本通过 AX value 表示画布尺寸，已修正测试。
- 2026-11-21：[run 44919349925](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44919349925)（`404e6416b1e895617307c9976734d9d2baf6cb48`）从原生面板选取 JPEG、PNG 后通过画布尺寸，按 ⌘= 后失败快照确认缩放数值为 125%。缩放断言同样改读 AX value。macOS 焦点循环现在可从画布用 Tab 移出，画布可用方向键平移。工作流验收命令与文件流程证据继续跟随下一次 SHA。
- 2026-11-21：[run 44919865640](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44919865640)（`a42a91623e84c812152e5b8238abb0c7eb68986a`）通过三种外观及字号，文件流程通过缩放、拖动平移、2:1 裁剪、90° 旋转、撤销和重做。曝光滑杆可更新，但焦点在画布时 Return 未应用调色。将应用调色放进全局菜单，键盘入口改为 ⌘Return。日志 `artifacts/prototype/44919865640/failed.log`。
- 2026-11-21：[run 44920382778](https://github.com/yuexuanchi-sys/iosps-studio/actions/runs/44920382778) 为 success。保留 Swift 6 严格并发、47 项基线、3 项继承回归与 arm64 Release，两项 UI 测试通过。自查通过：中文三入口、选图 → 编辑 → 保存、可见导出与撤销、调色预览、空态、失误反馈、浅深外观和实际字号。焦点经快捷键与系统面板走完主要路径。长期自动草稿、原图对比与目标机手感各由对应任务验收。
