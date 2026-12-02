# 验证矩阵（没有 Mac 的前提下怎么证明"真的做好了"）

> 原则：**没有证据就不能说完成**。做不到的验证要明确写出来，交给下一层或交给用户。

## 验证层级

| 层级 | 验证什么 | 在哪里做 | 工具 | 证据形式 | 谁来做 |
|---|---|---|---|---|---|
| **L0** 静态检查 | 文档一致性、JSON 模板格式、许可证登记、L1 import 规则 | Windows 本地 | `python tools/check_repo.py`（后续扩展） | 命令输出 0 error | AI |
| **L1** 纯逻辑单测 | L1 模块（BirthdayCore / TemplateKit / TimelineKit / GiftKit） | Windows 本地（装好 Swift 工具链后，T-0007）**或** CI | `swift test --package-path app` | 测试通过数 / 失败数 | AI |
| **L2** Apple 平台构建 + 单测 | L2 引擎、App 能编译、引擎单测（固定测试图渲染、导出视频检查时长 / 分辨率） | GitHub Actions macOS | `xcodegen` + `xcodebuild build test` | CI run 链接 / 编号 + 结果 | AI 触发、读日志 |
| **L3** 视觉验证 | UI 长什么样、渲染效果对不对 | GitHub Actions macOS 产出 PNG → 下载到本地 | 快照测试 / XCUITest 截图，作为 artifact 上传；`gh run download` | 截图文件路径；AI 看图检查 + 用户确认 | AI + 用户 |
| **L4** 真机体验 | 手感、性能、发热、权限弹窗、安装流程 | 目标设备（朋友的 Mac / iPhone，或用户自己的设备） | 按任务卡的验收清单手动操作 | 用户的反馈（文字 / 截图 / 录屏） | 用户 |

## 各层的限制（必须清楚）

- **L1** 只能证明逻辑正确，不能证明在 Apple 平台上的表现（Windows 上的 Foundation 是跨平台实现，个别 API 行为有差异 → L1 的测试也要在 CI 上跑一遍）。
- **L2** 只能证明能编译、单测能过；CI 机器的 GPU 是虚拟的，**性能数据不可信**。
- **L3** 截图是静态的：动画、手势、流畅度看不出来。
- **L4** 是唯一能验证体验的层级，但成本最高（要用户动手）→ 把需要 L4 验证的东西**攒成批**，每个里程碑结束时做一次。

原签名候选的初装和素材入口依云端原包自测与用户确认关闭 T-0205 AC3 和 T-0803 AC1／AC2。最终交付包使用 [安装说明](mac-install-guide.md) 和 [目标 Mac 清单](mac-target-acceptance.md) 在目标设备复验。Compositor 隔离原型使用 [原型清单](prototype-offline-acceptance.md)。

## Windows L1 命令

在新 PowerShell 中先运行 `swift --version`。工程根目录运行 `swift build --package-path app` 与 `swift test --package-path app`。Windows 只构建跨平台部分。若安装要等用户处理，CI 使用同一 Swift 包跑 L1。安装依赖和最小冒烟命令见 [T-0007](../../tasks/T-0007-windows-swift-toolchain.md)。

## 分级 CI 与批次集中验证制度（2026-12-02 升级）

- **杜绝单切片一小时慢测**：`.github/workflows/ci.yml` 提供四档 `ci_mode`，按[任务体系批次规则](task-system.md)分级调用，**禁止在普通子切片上触发全量打包或已废弃旧修图 UI 测试**：
  1. **`ci_mode=host_only`（约 3–5 分钟，批次中途可选编译／算法核验）**：仅运行 `swift test`（73+ 项）与全量 `AppMacTests`（80+ 项宿主像素／清单／往返集成测试），不启动任何 XCUITest、不构建 Release 包。
  2. **`ci_mode=batch_gate`（约 10–15 分钟，功能批次 B1／B2 默认收口门禁）**：运行全量 `swift test` + 全量 `AppMacTests` + `test_filter` 指定的本批次综合 UI 测试套件，单次导出 `xcresult` 全部截图与附件至 `iosps-macos-preflight` 供本地回读与目视检查。
  3. **`ci_mode=release_gate`（约 20–25 分钟，仅限重大模块切口 B3 `T-0430`、B4 `T-0609`、B5 `T-0709` 执行）**：额外构建 `Release` arm64 签名 `IOSPS.app.zip`、校验无网络／空权限／随包资源与实启 Mach-O 哈希，并运行全量 `AppMacTests` + 各模块核心冒烟 UI 套件与当前收口模块 UI 套件。
  4. **`ci_mode=full_regression`（仅限最终交付 B6 `T-0803` 执行 1 次）**：在已物理删除旧废弃视图与旧测试的前提下，对最终签名交付包运行全部活跃测试套件终审。
- **CI 失败铁律**：先完整读日志与失败附件定位根因再改，严禁盲目重试；双层缓存已配置 `always()` 保存，即使红灯诊断也不会丢失编译缓存。

## 常规 macOS CI（T-0202）

`.github/workflows/ci.yml` 对目标分支为 `main` 的 PR 和 `main` 上的应用、工作流与检查配置变更自动运行，支持 `gh workflow run ci.yml --ref main` 手动触发。AppMac 的 Debug 测试由 `xcodebuild -project IOSPS.xcodeproj -scheme AppMac -configuration Debug -destination 'platform=macOS' test` 运行，Release 构建与测试目录按配置分开。从成功 run 下载 `iosps-macos-build`，用 `Get-FileHash -Algorithm SHA256` 核对 ZIP 与随包校验记录。首次冒烟的历史产物名和 run 见 [T-0005](../../tasks/T-0005-ci-smoke-test.md)。

任务分支可用 `gh workflow run ci.yml --ref <任务分支>` 验证指定候选。T-0301 与 T-0706 的 AppMac UI 用例经常规 macOS CI 验证。关于窗口和真实彩蛋按钮的截图分别在 `license-window/` 与 `birthday-control/`。当离屏 ImageRenderer 对原生控件输出占位时，用真实 App UI 的截图及交互验证控件。T-0801 解包复验 arm64、macOS 14.0、签名权限及许可字节，备用 runner 与精确候选见 [T-0801](../../tasks/T-0801-mac-release-zip.md)。

## 截图验证管线（T-0203）

1. 主线 CI 在 `macos-26` 渲染实际 `BirthdayGreetingView`，保留 720×480 冒烟图并输出三张 1280×800 PNG。用 `swift run --package-path app BirthdaySmokeSnapshot --variants <目录>` 本地重跑。
2. `iosps-macos-build` 的 `snapshots/` 包含 `birthday-light.png`、`birthday-dark.png`、`birthday-large.png`，CI 校验三组分辨率和内容差异。
3. AI 用 `gh run download` 下载到 `artifacts/`（已 gitignore），用读图能力检查布局、文字截断、对比度。
4. 需要用户看的截图，在任务卡里列出路径，任务状态改为 `review`。静态快照用于核对视觉，交互页面用 UI 测试补焦点和键盘证据。隔离原型实际运行截图见 [T-0009](../../tasks/T-0009-compositor-prototype-gift-interface.md)。

[T-0301 生日贺卡评审候选](../../tasks/T-0301-birthday-home.md) 额外输出 `birthday-control/` 的正常窗口及 430×720 窄窗长文案快照。其打包步骤直接启动解包的签名 Release，并记录进程路径和 Mach-O SHA-256。原交付候选的界面复制专项见 [T-0706](../../tasks/T-0706-about-and-license-notices.md)，通过独立 `license_copy_only` 工作流核对实际选区和剪贴板。

[T-0602 多段剪辑](../../tasks/T-0602-appmac-multi-clip-editor.md) 用 `video-editor/` 的原生窗口、保存工程和实际导出 MP4 核对应用入口、保存恢复、画面切点和两段音轨。宿主用例查混合批次、旧工程、写入取消／失败及重试。CI 另启动同一候选解包的签名 Release，核对启动路径、二进制哈希、最低部署系统和包内许可。

[T-0502 照片短片渲染器](../../tasks/T-0502-photo-movie-renderer.md)、[T-0503 转场与文字](../../tasks/T-0503-memory-movie-transitions-and-captions.md) 与 [T-0504 音乐与淡入淡出](../../tasks/T-0504-memory-movie-music-and-fades.md) 从 `photo-movie/` 下载宿主写出的 MP4。逐帧与逐窗核对分辨率、帧率、切点、溶解混合权重、中文文字叠加与省略文字洁净度、图像方向、五种运动以及 AAC 音轨时长、主频、截取循环和淡入淡出 RMS 包络，再核对坏输入、音频越界、取消和写入失败的原子恢复。[T-0505 短片预览与导出](../../tasks/T-0505-memory-movie-preview-and-export.md) 与 [T-0506 8 套模板与原创配乐](../../tasks/T-0506-memory-movie-templates-and-flow.md) 经 `photo-movie-ui/` 下载原生窗口截图与内置配乐／系统保存导出的 MP4，回读排序画面、自定义中文字幕、溶解帧与内置八音盒音轨包络，并核对随包 `Music/`、`Notices/` 许可与后台取消／只读恢复。
