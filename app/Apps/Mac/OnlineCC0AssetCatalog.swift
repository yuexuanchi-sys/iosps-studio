import Foundation
import Observation

/// Authorized read-only online CC0/Public Domain catalogs (ADR-0008).
/// Zero API key, zero automatic background requests — strictly user-triggered.
nonisolated enum OnlineCC0Source: String, CaseIterable, Identifiable, Equatable, Sendable {
    case openverse = "openverse-cc0"
    case wikimediaCommons = "wikimedia-cc0"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openverse: "Openverse CC0"
        case .wikimediaCommons: "Wikimedia CC0"
        }
    }

    var licenseBadge: String {
        switch self {
        case .openverse: "CC0 / PDM"
        case .wikimediaCommons: "CC0 / PD"
        }
    }

    var descriptionText: String {
        switch self {
        case .openverse: "免 Key 检索 Openverse CC0 与公有领域图像（单页最多 12 条，客户端二次校验许可）"
        case .wikimediaCommons: "免 Key 检索 Wikimedia Commons 位图文件，仅放行核验为 CC0 / Public domain 的条目"
        }
    }
}

nonisolated struct OnlineCC0AssetItem: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    let title: String
    let creator: String?
    let licenseDisplay: String
    let source: OnlineCC0Source
    let downloadURL: URL
    let thumbnailURL: URL?
    let landingURL: URL?
    let width: Int?
    let height: Int?
}

nonisolated enum OnlineCC0CatalogError: Error, LocalizedError, Equatable, Sendable {
    case emptyQuery
    case invalidEndpoint
    case httpStatus(Int)
    case rateLimited
    case invalidResponse
    case insecureURL
    case downloadTooLarge(Int)
    case networkFailure(String)

    var errorDescription: String? {
        switch self {
        case .emptyQuery: "请输入要检索的英文或中文关键词（例如 birthday、cake、flower、star）。"
        case .invalidEndpoint: "无法构造在线检索地址。"
        case .httpStatus(let code): "在线目录返回异常状态（HTTP \(code)），请稍后重试；本地素材仍可离线使用。"
        case .rateLimited: "在线目录请求过于频繁（HTTP 429），请稍候片刻再试。"
        case .invalidResponse: "在线目录返回的数据无法解析。"
        case .insecureURL: "出于安全限制，仅允许通过 HTTPS 下载素材。"
        case .downloadTooLarge(let bytes): "该远程素材超过 10 MB 限制（\(bytes / 1024 / 1024) MB），已取消下载。"
        case .networkFailure(let detail): "无法连接在线 CC0 目录（\(detail)），核心编辑与本机素材均可继续离线使用。"
        }
    }
}

/// Strictly user-triggered read-only online CC0/PD discovery client (ADR-0008).
/// Downloads vetted bitmaps to a temporary file for `StudioAssetLibrary.importSticker(from:customName:)`.
@MainActor
@Observable
final class OnlineCC0AssetCatalog {
    static let maxDownloadBytes = 10 * 1024 * 1024
    static let userAgent = "IOSPS-Studio/0.1 (macOS offline photo-video gift app; https://github.com/yuexuanchi-sys/iosps-studio)"

    private let session: URLSession

    private(set) var results: [OnlineCC0AssetItem] = []
    private(set) var isSearching = false
    private(set) var downloadingID: String?
    private(set) var statusMessage: String?
    private(set) var errorMessage: String?

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 15
            config.timeoutIntervalForResource = 30
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            config.httpAdditionalHeaders = ["User-Agent": Self.userAgent]
            self.session = URLSession(configuration: config)
        }
    }

    func clearResults() {
        results = []
        statusMessage = nil
        errorMessage = nil
    }

    /// Executes a user-triggered read-only CC0/PD search against the selected catalog.
    func search(query: String, source: OnlineCC0Source) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = OnlineCC0CatalogError.emptyQuery.localizedDescription
            statusMessage = nil
            return
        }
        isSearching = true
        errorMessage = nil
        statusMessage = "正在从 \(source.displayName) 检索「\(trimmed)」…"
        defer { isSearching = false }

        do {
            let url = try Self.makeSearchURL(query: trimmed, source: source)
            var request = URLRequest(url: url)
            request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
            request.setValue("application/json", forHTTPHeaderField: "Accept")

            let (data, response) = try await fetchData(for: request)
            try Self.validateHTTPResponse(response)

            let parsed: [OnlineCC0AssetItem] = switch source {
            case .openverse: try Self.parseOpenverseResponse(data)
            case .wikimediaCommons: try Self.parseWikimediaResponse(data)
            }
            results = parsed
            if parsed.isEmpty {
                statusMessage = "未在 \(source.displayName) 找到通过 CC0 / 公有领域许可核验的匹配素材，可尝试英文关键词（如 flower、star、cake）。"
            } else {
                statusMessage = "已找到 \(parsed.count) 项通过 \(source.licenseBadge) 核验的素材；点击下载后即可离线复用。"
            }
        } catch let catalogError as OnlineCC0CatalogError {
            results = []
            errorMessage = catalogError.localizedDescription
            statusMessage = nil
        } catch {
            results = []
            errorMessage = OnlineCC0CatalogError.networkFailure(error.localizedDescription).localizedDescription
            statusMessage = nil
        }
    }

    /// Downloads one verified CC0 item into a temporary file and imports it into `StudioAssetLibrary`
    /// (PNG validated, SHA-256 deduplicated, stored offline).
    @discardableResult
    func downloadAndImport(_ item: OnlineCC0AssetItem, into library: StudioAssetLibrary) async -> StudioAssetImportOutcome? {
        guard item.downloadURL.scheme?.lowercased() == "https" else {
            errorMessage = OnlineCC0CatalogError.insecureURL.localizedDescription
            return nil
        }
        downloadingID = item.id
        errorMessage = nil
        statusMessage = "正在下载「\(item.title)」到本地离线素材库…"
        defer { downloadingID = nil }

        do {
            var request = URLRequest(url: item.downloadURL)
            request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
            let (data, response) = try await fetchData(for: request)
            try Self.validateHTTPResponse(response)
            guard data.count <= Self.maxDownloadBytes else {
                throw OnlineCC0CatalogError.downloadTooLarge(data.count)
            }
            let ext = item.downloadURL.pathExtension.isEmpty ? "img" : item.downloadURL.pathExtension
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("iosps-cc0-\(UUID().uuidString).\(ext)")
            defer { try? FileManager.default.removeItem(at: tempURL) }
            try data.write(to: tempURL, options: .atomic)

            let outcome = try library.importSticker(from: tempURL, customName: item.title)
            switch outcome {
            case .imported(_, let name):
                statusMessage = "已将「\(name)」（\(item.licenseDisplay)）保存到本地素材库，现可离线添加到修图。"
            case .duplicate(_, let name):
                statusMessage = "本地素材库已存在相同素材「\(name)」，已自动去重。"
            }
            return outcome
        } catch let catalogError as OnlineCC0CatalogError {
            errorMessage = catalogError.localizedDescription
            statusMessage = nil
            return nil
        } catch {
            errorMessage = "下载或导入失败：\(error.localizedDescription)"
            statusMessage = nil
            return nil
        }
    }

    private func fetchData(for request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: request)
        } catch {
            throw OnlineCC0CatalogError.networkFailure(error.localizedDescription)
        }
    }

    // MARK: - Pure Testable Request Builders & Strict CC0/PD Parsers

    nonisolated static func makeSearchURL(query: String, source: OnlineCC0Source) throws -> URL {
        switch source {
        case .openverse:
            var comps = URLComponents(string: "https://api.openverse.org/v1/images/")
            comps?.queryItems = [
                URLQueryItem(name: "q", value: query),
                URLQueryItem(name: "license", value: "cc0,pdm"),
                URLQueryItem(name: "page_size", value: "12"),
            ]
            guard let url = comps?.url else { throw OnlineCC0CatalogError.invalidEndpoint }
            return url
        case .wikimediaCommons:
            var comps = URLComponents(string: "https://commons.wikimedia.org/w/api.php")
            comps?.queryItems = [
                URLQueryItem(name: "action", value: "query"),
                URLQueryItem(name: "generator", value: "search"),
                URLQueryItem(name: "gsrsearch", value: "\(query) filetype:bitmap"),
                URLQueryItem(name: "gsrnamespace", value: "6"),
                URLQueryItem(name: "gsrlimit", value: "20"),
                URLQueryItem(name: "prop", value: "imageinfo"),
                URLQueryItem(name: "iiprop", value: "url|mime|size|extmetadata"),
                URLQueryItem(name: "iiurlwidth", value: "320"),
                URLQueryItem(name: "format", value: "json"),
            ]
            guard let url = comps?.url else { throw OnlineCC0CatalogError.invalidEndpoint }
            return url
        }
    }

    nonisolated static func validateHTTPResponse(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw OnlineCC0CatalogError.invalidResponse
        }
        if http.statusCode == 429 {
            throw OnlineCC0CatalogError.rateLimited
        }
        guard (200...299).contains(http.statusCode) else {
            throw OnlineCC0CatalogError.httpStatus(http.statusCode)
        }
    }

    /// Client-side strict whitelist allowing ONLY CC0 / Public Domain Mark / Public Domain.
    /// Explicitly rejects CC-BY, CC-BY-SA, CC-BY-NC, CC-BY-ND, or unknown licenses.
    nonisolated static func isAllowedPermissiveLicense(_ raw: String?) -> Bool {
        guard let raw else { return false }
        let normalized = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
        guard !normalized.isEmpty else { return false }
        if normalized.contains("by") || normalized.contains("sa") || normalized.contains("nc") || normalized.contains("nd") {
            return false
        }
        return normalized == "cc0"
            || normalized.hasPrefix("cc0 ")
            || normalized == "pdm"
            || normalized == "pd"
            || normalized.hasPrefix("pd ")
            || normalized.contains("public domain")
    }

    nonisolated static func parseOpenverseResponse(_ data: Data) throws -> [OnlineCC0AssetItem] {
        struct Payload: Decodable {
            struct Entry: Decodable {
                let id: String
                let title: String?
                let license: String?
                let license_version: String?
                let creator: String?
                let url: String?
                let thumbnail: String?
                let foreign_landing_url: String?
                let width: Int?
                let height: Int?
            }
            let results: [Entry]
        }

        let decoded: Payload
        do {
            decoded = try JSONDecoder().decode(Payload.self, from: data)
        } catch {
            throw OnlineCC0CatalogError.invalidResponse
        }

        return decoded.results.compactMap { entry in
            guard isAllowedPermissiveLicense(entry.license),
                  let urlString = entry.url,
                  let downloadURL = URL(string: urlString),
                  downloadURL.scheme?.lowercased() == "https" else {
                return nil
            }
            let cleanTitle = (entry.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let licenseTag = (entry.license ?? "cc0").uppercased()
            let versionSuffix = entry.license_version.map { $0.isEmpty ? "" : " \($0)" } ?? ""
            return OnlineCC0AssetItem(
                id: "ov-\(entry.id)",
                title: cleanTitle.isEmpty ? "Openverse CC0 素材" : cleanTitle,
                creator: entry.creator,
                licenseDisplay: "\(licenseTag)\(versionSuffix)",
                source: .openverse,
                downloadURL: downloadURL,
                thumbnailURL: entry.thumbnail.flatMap(URL.init(string:)).flatMap { $0.scheme?.lowercased() == "https" ? $0 : nil },
                landingURL: entry.foreign_landing_url.flatMap(URL.init(string:)),
                width: entry.width,
                height: entry.height
            )
        }
    }

    nonisolated static func parseWikimediaResponse(_ data: Data) throws -> [OnlineCC0AssetItem] {
        struct Payload: Decodable {
            struct Query: Decodable {
                let pages: [String: Page]?
            }
            struct Page: Decodable {
                let pageid: Int
                let title: String
                let imageinfo: [ImageInfo]?
            }
            struct ImageInfo: Decodable {
                let url: String?
                let thumburl: String?
                let descriptionurl: String?
                let mime: String?
                let width: Int?
                let height: Int?
                let extmetadata: [String: MetaValue]?
            }
            struct MetaValue: Decodable {
                let value: String?
            }
            let query: Query?
        }

        let decoded: Payload
        do {
            decoded = try JSONDecoder().decode(Payload.self, from: data)
        } catch {
            throw OnlineCC0CatalogError.invalidResponse
        }

        let supportedMimes: Set<String> = ["image/png", "image/jpeg", "image/webp", "image/tiff"]
        let pages = (decoded.query?.pages?.values).map(Array.init) ?? []
        return pages
            .sorted { $0.pageid < $1.pageid }
            .compactMap { page in
                guard let info = page.imageinfo?.first,
                      let mime = info.mime?.lowercased(), supportedMimes.contains(mime),
                      let lic = info.extmetadata?["LicenseShortName"]?.value,
                      isAllowedPermissiveLicense(lic),
                      let urlString = info.url,
                      let downloadURL = URL(string: urlString),
                      downloadURL.scheme?.lowercased() == "https" else {
                    return nil
                }
                let strippedTitle = page.title
                    .replacingOccurrences(of: "File:", with: "")
                    .replacingOccurrences(of: "_", with: " ")
                let stem = (strippedTitle as NSString).deletingPathExtension
                let cleanTitle = stem.trimmingCharacters(in: .whitespacesAndNewlines)
                return OnlineCC0AssetItem(
                    id: "wm-\(page.pageid)",
                    title: cleanTitle.isEmpty ? "Wikimedia CC0 素材" : cleanTitle,
                    creator: nil,
                    licenseDisplay: lic.trimmingCharacters(in: .whitespacesAndNewlines),
                    source: .wikimediaCommons,
                    downloadURL: downloadURL,
                    thumbnailURL: info.thumburl.flatMap(URL.init(string:)).flatMap { $0.scheme?.lowercased() == "https" ? $0 : nil },
                    landingURL: info.descriptionurl.flatMap(URL.init(string:)),
                    width: info.width,
                    height: info.height
                )
            }
    }
}
