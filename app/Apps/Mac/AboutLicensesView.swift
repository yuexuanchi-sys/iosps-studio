import AppKit
import DesignSystem
import Foundation
import SwiftUI

nonisolated struct LicenseNotice: Identifiable, Sendable {
    let id: String
    let title: String
    let license: String
    let source: URL
    let text: String

    private struct Entry: Decodable {
        let id: String
        let title: String
        let license: String
        let source: URL
    }

    static func load(from bundle: Bundle = .main) throws -> [Self] {
        func resource(_ name: String, type: String) throws -> URL {
            guard let url = bundle.url(forResource: name, withExtension: type, subdirectory: "Notices") else {
                throw CocoaError(.fileReadNoSuchFile)
            }
            return url
        }

        let entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: resource("licenses", type: "json")))
        return try entries.map { entry in
            let text = try String(contentsOf: resource(entry.id, type: "txt"), encoding: .utf8)
            return Self(id: entry.id, title: entry.title, license: entry.license, source: entry.source, text: text)
        }
    }
}

/// Ex Libris ("藏书票") style About & Open-Source Licenses view with subtle icon tilt sheen,
/// searchable collapsible accordion across all 13 notices, and full backward compatibility
/// for the primary picker (`license-picker`) and reader (`license-text`).
struct AboutLicensesView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @Environment(\.shiguangbuMotionLevel) private var motionLevel
    private let notices: [LicenseNotice]
    @State private var selection: LicenseNotice.ID?
    @State private var searchQuery = ""
    @State private var expandedNoticeIDs: Set<String> = []
    @State private var showsDirectory = false

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "版本 \(short)（\(build)）"
    }

    private var filteredNotices: [LicenseNotice] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return notices }
        return notices.filter {
            $0.title.localizedStandardContains(q)
                || $0.license.localizedStandardContains(q)
                || $0.id.localizedStandardContains(q)
        }
    }

    init() {
        let notices = (try? LicenseNotice.load()) ?? []
        self.notices = notices
        _selection = State(initialValue: notices.first?.id)
    }

    var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        VStack(alignment: .leading, spacing: 14) {
            exLibrisHeaderCard(palette: palette)
            licenseReaderCard(palette: palette)
        }
        .padding(18)
        .frame(minWidth: 540, minHeight: 450)
        .background { ArchivalPaperBackdrop(surface: .gallery) }
    }

    private func exLibrisHeaderCard(palette: WarmAlbumPalette) -> some View {
        HStack(spacing: 16) {
            if let icon = NSApp.applicationIconImage {
                Image(nsImage: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(palette.goldLeaf.opacity(0.45), lineWidth: 1)
                            .allowsHitTesting(false)
                    }
                    .shadow(color: palette.shadow, radius: 10, x: 0, y: 4)
                    .hoverTilt3D(cornerRadius: 14, maxDegrees: 6.0, liftOffset: -2.0)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("EX LIBRIS · 光影典藏室")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.goldLeaf)
                    Capsule()
                        .fill(palette.goldLeaf.opacity(0.4))
                        .frame(height: 1)
                        .frame(maxWidth: 46)
                        .accessibilityHidden(true)
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("拾光簿")
                        .font(.system(size: 25, weight: .semibold, design: .serif))
                        .foregroundStyle(palette.ink)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("about-app-name")
                    Text(appVersion)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(palette.secondaryInk)
                }
                Text("纯离线珍藏回忆、修图与视频剪辑的专属礼物。")
                    .font(.subheadline)
                    .foregroundStyle(palette.secondaryInk)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("共 \(notices.count) 项许可")
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(palette.surfaceTint, in: Capsule())
                Text("macOS 原生离线版")
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryInk)
            }
        }
        .padding(16)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(palette.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(palette.goldLeaf.opacity(0.24), lineWidth: 0.75)
                .padding(5)
                .allowsHitTesting(false)
        }
        .shadow(color: palette.shadow, radius: 10, x: 0, y: 4)
    }

    private func licenseReaderCard(palette: WarmAlbumPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("许可与致谢")
                    .font(.headline)
                    .foregroundStyle(palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(showsDirectory ? "返回全文阅读" : "检索全部 \(notices.count) 项许可") {
                    if let anim = ShiguangbuMotion.tactileSnap(for: motionLevel) {
                        withAnimation(anim) { showsDirectory.toggle() }
                    } else {
                        showsDirectory.toggle()
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("about-toggle-directory")
            }

            Text("本应用使用 macOS 系统框架与字体，以及以下开源组件与原创资源。")
                .font(.caption)
                .foregroundStyle(palette.secondaryInk)

            if let notice = notices.first(where: { $0.id == selection }) {
                Picker("组件与工具", selection: $selection) {
                    ForEach(notices) { item in
                        Text(verbatim: item.title).tag(Optional(item.id))
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("license-picker")

                HStack {
                    Text(verbatim: notice.license)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(palette.surfaceTint, in: Capsule())
                    Spacer()
                    Link("查看上游来源", destination: notice.source)
                        .font(.caption)
                }

                if showsDirectory {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                        TextField("按名称或协议筛选（如 MIT / CC0 / Apache）…", text: $searchQuery)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)
                            .accessibilityIdentifier("about-license-search")
                    }

                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(filteredNotices) { item in
                                DisclosureGroup(
                                    isExpanded: Binding(
                                        get: { expandedNoticeIDs.contains(item.id) },
                                        set: { expanded in
                                            if expanded { expandedNoticeIDs.insert(item.id) }
                                            else { expandedNoticeIDs.remove(item.id) }
                                        }
                                    )
                                ) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(verbatim: item.text)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(palette.ink)
                                            .textSelection(.enabled)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .padding(.top, 4)
                                        HStack {
                                            Button("在上方设为当前阅读") {
                                                selection = item.id
                                                showsDirectory = false
                                            }
                                            .buttonStyle(.bordered)
                                            .controlSize(.mini)
                                            Spacer()
                                            Link("上游来源", destination: item.source)
                                                .font(.caption2)
                                        }
                                    }
                                    .padding(.top, 4)
                                } label: {
                                    HStack(spacing: 8) {
                                        Text(verbatim: item.title)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(palette.ink)
                                        Spacer()
                                        Text(verbatim: item.license)
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(palette.accent)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(palette.surfaceTint, in: Capsule())
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(palette.surfaceTint.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
                                .accessibilityIdentifier("about-license-row-\(item.id)")
                            }
                        }
                    }
                    .accessibilityIdentifier("about-license-accordion")
                } else {
                    Divider()
                    ScrollView {
                        Text(verbatim: notice.text)
                            .font(.system(.body, design: .monospaced))
                            .foregroundStyle(palette.ink)
                            .textSelection(.enabled)
                            .accessibilityIdentifier("license-text")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .id(notice.id)
                }
            } else {
                Text("无法读取本机许可资料。")
                Spacer()
            }
        }
        .padding(16)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(palette.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
    }
}
