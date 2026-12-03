import SwiftUI

/// Friendly onboarding & quick-start guide sheet presented from the empty canvas, quick studio bar,
/// or Help menu. Respects host light/dark mode outside `.dark` editor chrome.
struct QuickStartGuideSheet: View {
    let workspace: ProjectWorkspace
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("修图快速上手指南")
                        .font(.title2.weight(.semibold))
                    Text("无需记忆复杂快捷键，3 步即可完成日常调色、抠图与生日贺卡制作")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("关闭指南")
                .accessibilityLabel("关闭指南")
            }

            VStack(alignment: .leading, spacing: 10) {
                guideCard(step: "1", title: "导入照片与一键美化",
                          detail: "点击「选取照片」或把照片拖入窗口。使用顶部快捷栏的「调色」「滤镜」「美颜」实时微调，随时点「对比原图」查看前后差别。")
                guideCard(step: "2", title: "抠图换底、花字与拼图",
                          detail: "点「抠图换底」可离线一键抠图并更换纯色、渐变或照片背景；点「花字」「贴纸」添加生日祝福；点「模板」「拼图」自动新建独立贺卡或拼图工程。")
                guideCard(step: "3", title: "常用功能全部免快捷键",
                          detail: "画蒙版时直接点「涂黑隐藏 / 50%半透 / 涂白恢复」；选区可点「加选 / 减选」；仿制图章点「点画布取样」即可取样，不小心点错图层也会有温和提示一键修复。")
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text("离线互动示例工程（点开即可边练边学）")
                    .font(.headline)
                HStack(spacing: 10) {
                    ForEach(BuiltInPracticeSample.allCases) { sample in
                        Button {
                            workspace.openPracticeSample(sample)
                            onClose()
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 6) {
                                    Image(systemName: sample.systemImage)
                                        .foregroundStyle(Color.accentColor)
                                    Text(sample.shortTitle)
                                        .font(.callout.weight(.semibold))
                                        .foregroundStyle(.primary)
                                }
                                Text(sample.summary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(sample.accessibilityIdentifier)
                    }
                }
            }

            HStack {
                Text("需要进阶工具或图层管理时，可随时切换顶部「精简 / 专业」模式。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("开始修图") { onClose() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("quick-guide-close")
            }
        }
        .padding(24)
        .frame(width: 600)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quick-start-guide-sheet")
    }

    private func guideCard(step: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(step)
                .font(.callout.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Color.accentColor, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.callout.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
