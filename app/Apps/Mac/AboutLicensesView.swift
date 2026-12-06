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

struct AboutLicensesView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    private let notices: [LicenseNotice]
    @State private var selection: LicenseNotice.ID?

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "版本 \(short)（\(build)）"
    }

    init() {
        let notices = (try? LicenseNotice.load()) ?? []
        self.notices = notices
        _selection = State(initialValue: notices.first?.id)
    }

    var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                if let icon = NSApp.applicationIconImage {
                    Image(nsImage: icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 58, height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("拾光簿")
                        .font(.system(size: 24, weight: .semibold, design: .serif))
                        .foregroundStyle(palette.ink)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("about-app-name")
                    Text(appVersion)
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                    Text("纯离线珍藏回忆、修图与视频剪辑的专属礼物。")
                        .font(.subheadline)
                        .foregroundStyle(palette.secondaryInk)
                }
                Spacer()
            }
            .padding(14)
            .background(palette.paper, in: RoundedRectangle(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(palette.border, lineWidth: 1)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("许可与致谢")
                    .font(.headline)
                    .foregroundStyle(palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("本应用使用 macOS 系统框架与字体，以及以下开源组件与原创资源。")
                    .font(.subheadline)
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
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(palette.accent)
                        Spacer()
                        Link("查看上游来源", destination: notice.source)
                    }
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
            }
        }
        .padding(18)
        .frame(minWidth: 520, minHeight: 420)
        .background { WarmAlbumBackdrop(surface: .gallery) }
    }
}
