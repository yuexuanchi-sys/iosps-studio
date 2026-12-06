import AppKit
import DesignSystem
import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// Strictly offline custom URL scheme handler (`shiguangbu-stage://`) serving:
///   1. Bundled `StageCore/stage.html` and `StageCore/stage-core.js` directly from memory (zero port, zero network).
///   2. Verified local photo memory preview files registered by `PhotoMemoryStore` via `shiguangbu-stage://memory-photo/<uuid>.png`.
/// Rejects path traversal, symlinks, and any unapproved host/path.
final class OpticalStageSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "shiguangbu-stage"

    private let stageCoreDirectory: URL?
    private var memoryPhotoMap: [String: URL] = [:]

    init(stageCoreDirectory: URL? = Bundle.main.resourceURL?.appending(path: "StageCore", directoryHint: .isDirectory)) {
        self.stageCoreDirectory = stageCoreDirectory
        super.init()
    }

    func updateMemoryPhotos(_ map: [String: URL]) {
        memoryPhotoMap = map
    }

    /// Pure testable resolver separating path validation from WKURLSchemeTask callbacks.
    func resolveFile(for url: URL) -> (url: URL, mimeType: String)? {
        guard url.scheme == Self.scheme, let host = url.host else { return nil }
        let rawPath = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !rawPath.isEmpty,
              !rawPath.contains(".."),
              !rawPath.contains("\\"),
              !rawPath.contains("/") else {
            return nil
        }

        switch host {
        case "app":
            guard rawPath == "stage.html" || rawPath == "stage-core.js",
                  let baseDir = stageCoreDirectory else {
                return nil
            }
            let target = baseDir.appending(path: rawPath, directoryHint: .notDirectory)
            guard Self.isSafeRegularFile(target, inside: baseDir) else { return nil }
            let mime = rawPath.hasSuffix(".html") ? "text/html; charset=utf-8" : "application/javascript; charset=utf-8"
            return (target, mime)

        case "memory-photo":
            let key = rawPath.hasSuffix(".png") ? String(rawPath.dropLast(4)) : rawPath
            guard UUID(uuidString: key) != nil,
                  let target = memoryPhotoMap[key],
                  Self.isSafeRegularFile(target, inside: nil) else {
                return nil
            }
            let ext = target.pathExtension.lowercased()
            let mime: String
            switch ext {
            case "jpg", "jpeg": mime = "image/jpeg"
            case "webp": mime = "image/webp"
            case "heic": mime = "image/heic"
            default: mime = "image/png"
            }
            return (target, mime)

        default:
            return nil
        }
    }

    private static func isSafeRegularFile(_ url: URL, inside root: URL?) -> Bool {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
        guard let values = try? url.resourceValues(forKeys: keys),
              values.isRegularFile == true,
              values.isSymbolicLink != true else {
            return false
        }
        if let root {
            let stdRoot = root.standardizedFileURL.path
            let stdFile = url.standardizedFileURL.path
            return stdFile.hasPrefix(stdRoot + "/")
        }
        return true
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        guard let requestURL = urlSchemeTask.request.url,
              let resolved = resolveFile(for: requestURL),
              let data = try? Data(contentsOf: resolved.url) else {
            let error = NSError(
                domain: "org.iosps.stage",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "Stage resource unavailable"]
            )
            urlSchemeTask.didFailWithError(error)
            return
        }

        let headers: [String: String] = [
            "Content-Type": resolved.mimeType,
            "Content-Length": "\(data.count)",
            "Access-Control-Allow-Origin": "*",
            "Cache-Control": "no-store",
        ]
        if let httpResponse = HTTPURLResponse(
            url: requestURL,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        ) {
            urlSchemeTask.didReceive(httpResponse)
        } else {
            let pureMime = resolved.mimeType.split(separator: ";").first.map(String.init) ?? "application/octet-stream"
            let response = URLResponse(
                url: requestURL,
                mimeType: pureMime,
                expectedContentLength: data.count,
                textEncodingName: resolved.mimeType.contains("utf-8") ? "utf-8" : nil
            )
            urlSchemeTask.didReceive(response)
        }
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {
        // Synchronous memory delivery already completes in start(_:).
    }
}

/// Serializable payload matching `StageLightBoxItem` in `stage-core.js`.
struct StageCatalogPayloadItem: Codable, Equatable, Sendable {
    let id: String
    let code: String
    let kind: String
    let moduleId: String?
    let memoryId: String?
    let title: String
    let subtitle: String
    let category: String
    let story: String
    let dateLabel: String
    let photoUrl: String?
    let accentHex: String
    let isFavorite: Bool

    init(from item: ArchiveLightBoxItem) {
        self.id = item.id
        self.code = item.code
        self.kind = item.kind.rawValue
        self.moduleId = item.destination?.rawValue ?? (item.kind == .module ? "birthday" : nil)
        self.memoryId = item.memoryIDString
        self.title = item.title
        self.subtitle = item.subtitle
        self.category = item.category
        self.story = item.story
        self.dateLabel = item.dateLabel
        self.photoUrl = item.stagePhotoURLString
        self.accentHex = item.accentHex
        self.isFavorite = item.isFavorite
    }
}

/// Observable bidirectional controller connecting SwiftUI HUD & `stage-core.js` WebGL2 stage.
@MainActor
@Observable
final class OpticalStageBridge: NSObject {
    let schemeHandler: OpticalStageSchemeHandler
    private weak var webView: WKWebView?
    private(set) var isReady = false
    private(set) var lastError: String?
    private(set) var isSuspended = false

    private(set) var activeItemID: String = "module-birthday"
    private(set) var activeItemIndex: Int = 0
    private(set) var totalItemCount: Int = 5
    private(set) var isExtracted: Bool = false
    private(set) var mode: String = "hall"
    private(set) var boxExploded: Bool = false
    private(set) var boxSpread: Double = 0
    private(set) var boxMaterial: KeepsakeBox3DState.MaterialStyle = .clearGlass
    private(set) var boxActiveLayerID: String?
    private(set) var boxYawDegrees: Int = 28
    private(set) var boxZoomPct: Int = 100

    var onHallSelectionChanged: ((String, Int, Bool) -> Void)?
    var onBoxLayerPicked: ((String) -> Void)?
    var onBoxTelemetryChanged: ((Int, Int) -> Void)?

    private var pendingCatalog: [ArchiveLightBoxItem] = []
    private var currentThemeID: String = "light"
    private var currentQuality: StageRenderQuality = .high
    private var currentReducedMotion: Bool = false
    private var currentMusicPlaying: Bool = false
    private var lastCatalogSignature: String = ""

    init(schemeHandler: OpticalStageSchemeHandler = OpticalStageSchemeHandler()) {
        self.schemeHandler = schemeHandler
        super.init()
    }

    func attach(_ webView: WKWebView) {
        self.webView = webView
    }

    func detach() {
        eval("window.__stage && window.__stage.dispose();")
        webView = nil
        isReady = false
        isSuspended = true
        lastCatalogSignature = ""
    }

    func syncState(
        catalog: [ArchiveLightBoxItem],
        themeID: String,
        quality: StageRenderQuality,
        reducedMotion: Bool,
        musicPlaying: Bool,
        suspended: Bool
    ) {
        var photoMap: [String: URL] = [:]
        for item in catalog {
            if let key = item.memoryIDString, let url = item.photoURL {
                photoMap[key] = url
            }
        }
        schemeHandler.updateMemoryPhotos(photoMap)

        let payload = catalog.map(StageCatalogPayloadItem.init(from:))
        let signature = Self.catalogSignature(for: payload)
        let catalogChanged = signature != lastCatalogSignature
        pendingCatalog = catalog

        if isReady {
            if catalogChanged {
                lastCatalogSignature = signature
                pushCatalog(payload)
            }
            if themeID != currentThemeID {
                currentThemeID = themeID
                eval("window.__stage && window.__stage.setTheme(\(jsString(themeID)), false);")
            }
            if quality != currentQuality {
                currentQuality = quality
                eval("window.__stage && window.__stage.setQuality(\(jsString(quality.rawValue)));")
            }
            if reducedMotion != currentReducedMotion {
                currentReducedMotion = reducedMotion
                eval("window.__stage && window.__stage.setReducedMotion(\(reducedMotion ? "true" : "false"));")
            }
            if musicPlaying != currentMusicPlaying {
                currentMusicPlaying = musicPlaying
                eval("window.__stage && window.__stage.setMusicPlaying(\(musicPlaying ? "true" : "false"));")
            }
            if suspended != isSuspended {
                isSuspended = suspended
                eval("window.__stage && window.__stage.setSuspended(\(suspended ? "true" : "false"));")
            }
        } else {
            currentThemeID = themeID
            currentQuality = quality
            currentReducedMotion = reducedMotion
            currentMusicPlaying = musicPlaying
            isSuspended = suspended
        }
    }

    func selectItem(id: String) {
        activeItemID = id
        eval("window.__stage && window.__stage.selectItemById(\(jsString(id)));")
    }

    func selectItem(index: Int) {
        activeItemIndex = index
        eval("window.__stage && window.__stage.selectItemIndex(\(index));")
    }

    func navigateHall(axis: String, direction: Int) {
        eval("window.__stage && window.__stage.navigateHall(\(jsString(axis)), \(direction));")
    }

    func setExtracted(_ extracted: Bool) {
        isExtracted = extracted
        eval("window.__stage && window.__stage.setExtracted(\(extracted ? "true" : "false"));")
    }

    func setMode(_ nextMode: String) {
        mode = nextMode
        eval("window.__stage && window.__stage.setMode(\(jsString(nextMode)));")
    }

    func setBoxExploded(_ exploded: Bool) {
        boxExploded = exploded
        boxSpread = exploded ? 1 : 0
        eval("window.__stage && window.__stage.setBoxExploded(\(exploded ? "true" : "false"));")
    }

    func setBoxExplosionAmount(_ amount: Double) {
        let clamped = min(1, max(0, amount))
        boxSpread = clamped
        boxExploded = clamped >= 0.5
        eval("window.__stage && window.__stage.setBoxExplosionAmount(\(String(format: "%.3f", clamped)));")
    }

    func setBoxMaterial(_ material: KeepsakeBox3DState.MaterialStyle) {
        boxMaterial = material
        let jsMode = material == .clearGlass ? "clear" : "frosted"
        eval("window.__stage && window.__stage.setBoxMaterial(\(jsString(jsMode)));")
    }

    func setBoxActiveLayer(_ layerID: String?) {
        boxActiveLayerID = layerID
        if let layerID {
            eval("window.__stage && window.__stage.setBoxActiveLayer(\(jsString(layerID)));")
        } else {
            eval("window.__stage && window.__stage.setBoxActiveLayer(null);")
        }
    }

    func setBoxHoveredLayer(_ layerID: String?) {
        if let layerID {
            eval("window.__stage && window.__stage.setBoxHoveredLayer(\(jsString(layerID)));")
        } else {
            eval("window.__stage && window.__stage.setBoxHoveredLayer(null);")
        }
    }

    func resetBoxView() {
        eval("window.__stage && window.__stage.resetBoxView(true);")
    }

    func zoomBox(factor: Double) {
        eval("window.__stage && window.__stage.zoomBox(\(String(format: "%.3f", factor)));")
    }

    func panBox(dx: Double, dy: Double) {
        eval("window.__stage && window.__stage.panBox(\(String(format: "%.3f", dx)), \(String(format: "%.3f", dy)));")
    }

    func rotateBox(deltaYawDegrees: Int) {
        let nextYaw = (boxYawDegrees + deltaYawDegrees) % 360
        boxYawDegrees = nextYaw
        let rad = Double(nextYaw) * .pi / 180.0
        let radius = 6.2
        let x = sin(rad) * radius
        let z = cos(rad) * radius
        eval(String(format: "window.__stage && window.__stage.setBoxPose(%.3f, 2.0, %.3f, 0, 0, 0, false);", x, z))
    }

    func releaseGPU() {
        isSuspended = true
        eval("window.__stage && window.__stage.setSuspended(true);")
    }

    func handleScriptMessage(_ body: Any) {
        guard let dict = body as? [String: Any],
              let type = dict["type"] as? String else {
            return
        }
        switch type {
        case "ready":
            isReady = true
            lastError = nil
            NSLog("[OpticalStage] Ready (version=%@)", (dict["version"] as? String) ?? "unknown")
            let payload = pendingCatalog.map(StageCatalogPayloadItem.init(from:))
            lastCatalogSignature = Self.catalogSignature(for: payload)
            pushCatalog(payload)
            eval("""
            if (window.__stage) {
              window.__stage.setTheme(\(jsString(currentThemeID)), true);
              window.__stage.setQuality(\(jsString(currentQuality.rawValue)));
              window.__stage.setReducedMotion(\(currentReducedMotion ? "true" : "false"));
              window.__stage.setMusicPlaying(\(currentMusicPlaying ? "true" : "false"));
              window.__stage.setMode(\(jsString(mode)));
              window.__stage.setExtracted(\(isExtracted ? "true" : "false"));
              if (\(isSuspended ? "true" : "false")) window.__stage.setSuspended(true);
            }
            """)
        case "hall":
            if let id = dict["itemId"] as? String { activeItemID = id }
            if let idx = dict["itemIndex"] as? Int { activeItemIndex = idx }
            if let total = dict["totalCount"] as? Int { totalItemCount = total }
            if let ext = dict["extracted"] as? Bool { isExtracted = ext }
            onHallSelectionChanged?(activeItemID, activeItemIndex, isExtracted)
        case "box":
            if let exp = dict["exploded"] as? Bool { boxExploded = exp }
            if let sp = dict["spread"] as? Double { boxSpread = sp }
            if let mat = dict["materialMode"] as? String {
                boxMaterial = mat == "frosted" ? .frostedPaper : .clearGlass
            }
            if let lid = dict["activeLayerId"] as? String {
                boxActiveLayerID = lid
            } else if dict["activeLayerId"] is NSNull {
                boxActiveLayerID = nil
            }
        case "boxTelemetry":
            if let yaw = dict["yawDeg"] as? Int { boxYawDegrees = yaw }
            if let zoom = dict["zoomPct"] as? Int { boxZoomPct = zoom }
            onBoxTelemetryChanged?(boxYawDegrees, boxZoomPct)
        case "layerPick":
            if let layerID = dict["layerId"] as? String {
                boxActiveLayerID = layerID
                onBoxLayerPicked?(layerID)
            }
        case "error":
            let message = dict["message"] as? String ?? "WebGL stage unavailable"
            lastError = message
            NSLog("[OpticalStage] JS error: %@", message)
        default:
            break
        }
    }

    func markNavigationError(_ error: any Error) {
        lastError = error.localizedDescription
        isReady = false
        NSLog("[OpticalStage] Navigation failed: %@", error.localizedDescription)
    }

    private func pushCatalog(_ payload: [StageCatalogPayloadItem]) {
        guard let data = try? JSONEncoder().encode(payload),
              let json = String(data: data, encoding: .utf8) else {
            return
        }
        eval("window.__stage && window.__stage.setCatalog(\(json), \(jsString(activeItemID)));")
    }

    private func eval(_ script: String) {
        webView?.evaluateJavaScript(script, completionHandler: nil)
    }

    private func jsString(_ raw: String) -> String {
        guard let data = try? JSONEncoder().encode(raw),
              let encoded = String(data: data, encoding: .utf8) else {
            return "\"\""
        }
        return encoded
    }

    static func catalogSignature(for items: [StageCatalogPayloadItem]) -> String {
        items.map { "\($0.id)|\($0.title)|\($0.story.count)|\($0.photoUrl ?? "")|\($0.isFavorite)" }.joined(separator: ";")
    }

    static func stageThemeID(colorScheme: ColorScheme, eyeCareTone: EyeCareResolvedTone) -> String {
        switch eyeCareTone {
        case .dayEyeCare: return "day-eyecare"
        case .nightEyeCare: return "night-eyecare"
        case .standard: return colorScheme == .dark ? "dark" : "light"
        }
    }

    /// Maps `KeepsakeBox3DState.LayerKind` <-> unified 6-layer JS layer IDs.
    static func jsLayerID(for kind: KeepsakeBox3DState.LayerKind) -> String {
        switch kind {
        case .outerHaloGlass: return "cover"
        case .goldSpinePlate: return "fasteners"
        case .blessingLetter: return "optics"
        case .candleWishArt: return "photo"
        case .secretEggSlip: return "vellum"
        case .musicBoxBase: return "carrier"
        }
    }

    static func layerKind(forJSID id: String) -> KeepsakeBox3DState.LayerKind? {
        switch id {
        case "cover": return .outerHaloGlass
        case "fasteners": return .goldSpinePlate
        case "optics": return .blessingLetter
        case "photo": return .candleWishArt
        case "vellum": return .secretEggSlip
        case "carrier": return .musicBoxBase
        default: return nil
        }
    }
}

/// Offline WKWebView wrapper hosting `StageCore` strictly via `shiguangbu-stage://` (ADR-0009).
struct OpticalStageWebView: NSViewRepresentable {
    let bridge: OpticalStageBridge
    let catalog: [ArchiveLightBoxItem]
    let themeID: String
    let quality: StageRenderQuality
    let reducedMotion: Bool
    let musicPlaying: Bool
    let suspended: Bool

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        let bridge: OpticalStageBridge

        init(bridge: OpticalStageBridge) {
            self.bridge = bridge
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            bridge.handleScriptMessage(message.body)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction
        ) async -> WKNavigationActionPolicy {
            // Strictly allow ONLY our local offline `shiguangbu-stage://` scheme!
            navigationAction.request.url?.scheme == OpticalStageSchemeHandler.scheme ? .allow : .cancel
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            NSLog("[OpticalStage] WKWebView didFinish: %@", webView.url?.absoluteString ?? "nil")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            bridge.markNavigationError(error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            bridge.markNavigationError(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            NSLog("[OpticalStage] WebContent process terminated; falling back gracefully.")
            bridge.detach()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(bridge: bridge)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.mediaTypesRequiringUserActionForPlayback = .all
        config.setURLSchemeHandler(bridge.schemeHandler, forURLScheme: OpticalStageSchemeHandler.scheme)
        config.userContentController.add(context.coordinator, name: "shiguangbuStage")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")
        webView.allowsMagnification = false
        webView.allowsBackForwardNavigationGestures = false

        bridge.attach(webView)
        bridge.syncState(
            catalog: catalog,
            themeID: themeID,
            quality: quality,
            reducedMotion: reducedMotion,
            musicPlaying: musicPlaying,
            suspended: suspended
        )

        if let entryURL = URL(string: "\(OpticalStageSchemeHandler.scheme)://app/stage.html") {
            webView.load(URLRequest(url: entryURL))
        }
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        bridge.syncState(
            catalog: catalog,
            themeID: themeID,
            quality: quality,
            reducedMotion: reducedMotion,
            musicPlaying: musicPlaying,
            suspended: suspended
        )
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        nsView.configuration.userContentController.removeScriptMessageHandler(forName: "shiguangbuStage")
        coordinator.bridge.detach()
    }
}
