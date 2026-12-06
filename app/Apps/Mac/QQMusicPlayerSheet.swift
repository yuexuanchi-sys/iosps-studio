import AppKit
import DesignSystem
import SwiftUI
import WebKit

/// On-demand official QQ Music web player panel (ADR-0008 / ADR-0009 compliant).
/// - Zero automatic network calls on app startup: ONLY instantiates and loads `https://y.qq.com`
///   after the user explicitly taps "连上 QQ 音乐".
/// - Uses `WKWebsiteDataStore.default()` so official QQ/WeChat login sessions persist natively.
/// - Strictly avoids DRM circumvention or unofficial API scraping; enforces mutual exclusion with local AVFoundation audio.
@MainActor
struct QQMusicPlayerSheet: View {
    static let officialHomeURL = URL(string: "https://y.qq.com/")!

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.eyeCareTone) private var eyeCareTone
    @State private var currentURL: URL = QQMusicPlayerSheet.officialHomeURL
    @State private var isLoading = true
    @State private var pageTitle = "QQ 音乐 · 官方网页播放"
    @State private var loadError: String?
    @State private var reloadTrigger = 0
    @State private var backTrigger = 0

    let onSwitchToLocalMusic: () -> Void
    let onClose: () -> Void

    var body: some View {
        let palette = WarmAlbumPalette(colorScheme: colorScheme, surface: .gallery, eyeCareTone: eyeCareTone)
        VStack(spacing: 0) {
            // Minimal editorial header bar
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "music.quarternote.3")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.goldLeaf)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: pageTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.ink)
                            .lineLimit(1)
                            .accessibilityIdentifier("qqmusic-title")
                        Text("按需连接官方 y.qq.com · 登录态保存在本机 · 本地生日歌已自动暂停避让")
                            .font(.caption2)
                            .foregroundStyle(palette.secondaryInk)
                    }
                }

                Spacer(minLength: 8)

                Button {
                    backTrigger += 1
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("返回上一页")
                .accessibilityIdentifier("qqmusic-back")

                Button {
                    reloadTrigger += 1
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("刷新 QQ 音乐")
                .accessibilityIdentifier("qqmusic-reload")

                Button("切回本地生日歌") {
                    onSwitchToLocalMusic()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("qqmusic-switch-local")

                Button("收起面板", action: onClose)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.buttonTint)
                    .controlSize(.small)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("qqmusic-close")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(palette.paperElevated)

            Divider().overlay(palette.subtleBorder)

            ZStack {
                QQMusicOfficialWebView(
                    initialURL: Self.officialHomeURL,
                    reloadTrigger: reloadTrigger,
                    backTrigger: backTrigger,
                    onStateChange: { loading, title, url, err in
                        isLoading = loading
                        if let title, !title.isEmpty { pageTitle = title }
                        if let url { currentURL = url }
                        loadError = err
                    }
                )

                if let loadError {
                    VStack(spacing: 12) {
                        Image(systemName: "wifi.exclamationmark")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(palette.accent)
                        Text("暂时无法连接 QQ 音乐官方网页")
                            .font(.headline)
                            .foregroundStyle(palette.ink)
                        Text(verbatim: loadError)
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 360)
                        HStack(spacing: 10) {
                            Button("重试连接") { reloadTrigger += 1 }
                                .buttonStyle(.borderedProminent)
                                .tint(palette.buttonTint)
                            Button("切回离线生日歌", action: onSwitchToLocalMusic)
                                .buttonStyle(.bordered)
                        }
                    }
                    .padding(24)
                    .background(palette.paper.opacity(0.96), in: RoundedRectangle(cornerRadius: 14))
                    .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(palette.subtleBorder, lineWidth: 1) }
                    .accessibilityIdentifier("qqmusic-error-banner")
                } else if isLoading {
                    VStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.regular)
                        Text("正在打开 QQ 音乐官方网页…")
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                    }
                    .padding(16)
                    .background(palette.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 10))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 740, idealWidth: 880, minHeight: 520, idealHeight: 580)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("qqmusic-sheet")
    }
}

private struct QQMusicOfficialWebView: NSViewRepresentable {
    let initialURL: URL
    let reloadTrigger: Int
    let backTrigger: Int
    let onStateChange: @MainActor (Bool, String?, URL?, String?) -> Void

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let onStateChange: @MainActor (Bool, String?, URL?, String?) -> Void
        var lastReloadTrigger = 0
        var lastBackTrigger = 0

        init(onStateChange: @escaping @MainActor (Bool, String?, URL?, String?) -> Void) {
            self.onStateChange = onStateChange
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            onStateChange(true, webView.title, webView.url, nil)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onStateChange(false, webView.title, webView.url, nil)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            let nsError = error as NSError
            if nsError.code == NSURLErrorCancelled { return }
            onStateChange(false, nil, webView.url, error.localizedDescription)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            let nsError = error as NSError
            if nsError.code == NSURLErrorCancelled { return }
            onStateChange(false, nil, webView.url, error.localizedDescription)
        }

        /// Allows QQ / WeChat official login popups inside the same webview cleanly.
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onStateChange: onStateChange)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
        webView.load(URLRequest(url: initialURL))
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        if reloadTrigger != context.coordinator.lastReloadTrigger {
            context.coordinator.lastReloadTrigger = reloadTrigger
            if nsView.url != nil {
                nsView.reload()
            } else {
                nsView.load(URLRequest(url: initialURL))
            }
        }
        if backTrigger != context.coordinator.lastBackTrigger {
            context.coordinator.lastBackTrigger = backTrigger
            if nsView.canGoBack {
                nsView.goBack()
            }
        }
    }
}
