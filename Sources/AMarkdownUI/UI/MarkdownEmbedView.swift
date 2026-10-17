//
//  MarkdownEmbedView.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/20/26.
//

import SwiftUI
import WebKit

struct MarkdownEmbedView: View {
    let url: URL

    init(url: URL) {
        self.url = url
    }

    init(media: MarkdownMedia) {
        self.url = media.resolvedEmbedURL ?? media.resolvedURL ?? URL(fileURLWithPath: "")
    }

    var body: some View {
        PlatformWebView(url: url)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Embed Content Helper

@MainActor
enum MarkdownEmbedHelper {
    static func isVideoURL(_ url: URL) -> Bool {
        let s = url.absoluteString.lowercased()
        return s.contains("youtube.com")
            || s.contains("youtu.be")
            || s.contains("vimeo.com")
            || s.hasSuffix(".mp4")
            || s.hasSuffix(".mov")
            || s.hasSuffix(".m3u8")
            || s.hasSuffix(".webm")
    }

    static func normalizedEmbedURL(from url: URL) -> URL {
        let raw = url.absoluteString
        if raw.contains("youtube.com/watch"),
           let components = URLComponents(string: raw),
           let videoId = components.queryItems?.first(where: { $0.name == "v" })?.value {
            return URL(string: "https://www.youtube.com/embed/\(videoId)?playsinline=1&enablejsapi=1") ?? url
        }
        if raw.contains("youtu.be/"),
           let videoId = raw.components(separatedBy: "youtu.be/").last?.components(separatedBy: "?").first, !videoId.isEmpty {
            return URL(string: "https://www.youtube.com/embed/\(videoId)?playsinline=1&enablejsapi=1") ?? url
        }
        if raw.contains("youtube.com/shorts/"),
           let videoId = raw.components(separatedBy: "youtube.com/shorts/").last?.components(separatedBy: "?").first, !videoId.isEmpty {
            return URL(string: "https://www.youtube.com/embed/\(videoId)?playsinline=1&enablejsapi=1") ?? url
        }
        if raw.contains("youtube.com/embed/"), !raw.contains("playsinline=1") {
            let sep = raw.contains("?") ? "&" : "?"
            return URL(string: "\(raw)\(sep)playsinline=1&enablejsapi=1") ?? url
        }
        if raw.contains("vimeo.com/") && !raw.contains("player.vimeo.com"),
           let videoId = raw.components(separatedBy: "vimeo.com/").last?.components(separatedBy: "?").first, !videoId.isEmpty {
            return URL(string: "https://player.vimeo.com/video/\(videoId)") ?? url
        }
        return url
    }

    static func makeConfiguration(isMedia: Bool) -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        #if os(iOS)
        config.allowsInlineMediaPlayback = true
        #endif
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.isElementFullscreenEnabled = true

        // Only inject responsive viewport script for non-media arbitrary web pages.
        // Dedicated media players (YouTube, Vimeo) supply their own responsive layout;
        // modifying their DOM stylesheets breaks internal video scaling and controls.
        if !isMedia {
            let viewportScriptSource = """
            (function() {
                var meta = document.querySelector('meta[name="viewport"]');
                if (!meta) {
                    meta = document.createElement('meta');
                    meta.name = 'viewport';
                    meta.content = 'width=device-width, initial-scale=1.0, shrink-to-fit=no';
                    document.head.appendChild(meta);
                }
                var style = document.createElement('style');
                style.type = 'text/css';
                style.innerHTML = `
                    html, body {
                        max-width: 100vw !important;
                        overflow-x: hidden !important;
                        -webkit-text-size-adjust: 100% !important;
                    }
                    img, video, iframe, embed, object {
                        max-width: 100% !important;
                        box-sizing: border-box !important;
                    }
                `;
                document.head.appendChild(style);
            })();
            """
            let userScript = WKUserScript(
                source: viewportScriptSource,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
            config.userContentController.addUserScript(userScript)
        }
        return config
    }

    static func loadContent(in webView: WKWebView, url: URL) {
        let targetURL = normalizedEmbedURL(from: url)
        let urlString = targetURL.absoluteString

        if urlString.contains("embed") || urlString.contains("player.vimeo.com") {
            let embedSrc: String
            if urlString.contains("youtube.com/embed") {
                embedSrc = urlString.replacingOccurrences(of: "youtube.com/embed/", with: "youtube-nocookie.com/embed/")
            } else {
                embedSrc = urlString
            }

            let html = """
            <!DOCTYPE html>
            <html>
            <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, minimum-scale=1.0, user-scalable=no, shrink-to-fit=no">
            <style>
            * {
                margin: 0;
                padding: 0;
                box-sizing: border-box;
                -webkit-tap-highlight-color: transparent;
            }
            html, body {
                width: 100%;
                height: 100%;
                margin: 0;
                padding: 0;
                overflow: hidden;
                background-color: #000000;
            }
            .video-container {
                position: absolute;
                top: 0;
                left: 0;
                right: 0;
                bottom: 0;
                width: 100%;
                height: 100%;
                display: flex;
                align-items: center;
                justify-content: center;
                overflow: hidden;
                background-color: #000000;
            }
            iframe {
                position: absolute;
                top: 0;
                left: 0;
                width: 100%;
                height: 100%;
                border: 0;
            }
            </style>
            </head>
            <body>
            <div class="video-container">
            <iframe src="\(embedSrc)"
                    frameborder="0"
                    allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
                    referrerpolicy="strict-origin-when-cross-origin"
                    allowfullscreen>
            </iframe>
            </div>
            </body>
            </html>
            """
            let baseURL = embedSrc.contains("youtube")
                ? URL(string: "https://www.youtube-nocookie.com")
                : (embedSrc.contains("vimeo") ? URL(string: "https://player.vimeo.com") : targetURL)
            webView.loadHTMLString(html, baseURL: baseURL)
        } else if urlString.hasSuffix(".mp4") || urlString.hasSuffix(".mov") || urlString.hasSuffix(".m3u8") || urlString.hasSuffix(".webm") {
            let html = """
            <!DOCTYPE html>
            <html>
            <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, minimum-scale=1.0, user-scalable=no, shrink-to-fit=no">
            <style>
            * { margin: 0; padding: 0; box-sizing: border-box; }
            html, body {
                width: 100%;
                height: 100%;
                margin: 0;
                padding: 0;
                overflow: hidden;
                background-color: #000000;
                display: flex;
                align-items: center;
                justify-content: center;
            }
            video {
                width: 100%;
                height: 100%;
                object-fit: contain;
            }
            </style>
            </head>
            <body>
            <video src="\(urlString)" controls playsinline webkit-playsinline></video>
            </body>
            </html>
            """
            webView.loadHTMLString(html, baseURL: targetURL)
        } else {
            webView.load(URLRequest(url: targetURL))
        }
    }
}

// MARK: - Platform WebView Coordinator

@MainActor
final class PlatformWebViewCoordinator: NSObject {
    var loadedURL: URL?
}

extension PlatformWebViewCoordinator: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let s = url.absoluteString.lowercased()
        // Allow initial document load, iframe loading, and embed endpoints
        if navigationAction.navigationType == .other
            || s.contains("embed")
            || s.contains("player.vimeo.com")
            || s.hasPrefix("about:")
            || s.hasPrefix("blob:") {
            decisionHandler(.allow)
            return
        }

        // External link navigation (user tapped YouTube logo, title, or external link):
        // Open in system browser rather than replacing the embedded player inside Markdown.
        if navigationAction.navigationType == .linkActivated || navigationAction.targetFrame == nil {
            decisionHandler(.cancel)
            #if os(iOS)
            UIApplication.shared.open(url)
            #elseif os(macOS)
            NSWorkspace.shared.open(url)
            #endif
            return
        }

        decisionHandler(.allow)
    }
}

extension PlatformWebViewCoordinator: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let targetURL = navigationAction.request.url {
            #if os(iOS)
            UIApplication.shared.open(targetURL)
            #elseif os(macOS)
            NSWorkspace.shared.open(targetURL)
            #endif
        }
        return nil
    }
}

// MARK: - Platform-agnostic WebView

#if os(iOS)
private struct PlatformWebView: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> PlatformWebViewCoordinator {
        PlatformWebViewCoordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let isVideo = MarkdownEmbedHelper.isVideoURL(url)
        let config = MarkdownEmbedHelper.makeConfiguration(isMedia: isVideo)
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.scrollView.isScrollEnabled = !isVideo
        webView.scrollView.bounces = !isVideo
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear

        context.coordinator.loadedURL = url
        MarkdownEmbedHelper.loadContent(in: webView, url: url)
        return webView
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: WKWebView, context: Context) -> CGSize? {
        if let width = proposal.width, let height = proposal.height {
            return CGSize(width: width, height: height)
        }
        let width = proposal.width ?? 320
        let height = proposal.height ?? (width * 9.0 / 16.0)
        return CGSize(width: width, height: height)
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        let isVideo = MarkdownEmbedHelper.isVideoURL(url)
        uiView.scrollView.isScrollEnabled = !isVideo
        uiView.scrollView.bounces = !isVideo
        if context.coordinator.loadedURL != url {
            context.coordinator.loadedURL = url
            MarkdownEmbedHelper.loadContent(in: uiView, url: url)
        }
    }
}
#elseif os(macOS)
private struct PlatformWebView: NSViewRepresentable {
    let url: URL

    func makeCoordinator() -> PlatformWebViewCoordinator {
        PlatformWebViewCoordinator()
    }

    func makeNSView(context: Context) -> WKWebView {
        let isVideo = MarkdownEmbedHelper.isVideoURL(url)
        let config = MarkdownEmbedHelper.makeConfiguration(isMedia: isVideo)
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.autoresizingMask = [.width, .height]
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator

        context.coordinator.loadedURL = url
        MarkdownEmbedHelper.loadContent(in: webView, url: url)
        return webView
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: WKWebView, context: Context) -> CGSize? {
        if let width = proposal.width, let height = proposal.height {
            return CGSize(width: width, height: height)
        }
        let width = proposal.width ?? 320
        let height = proposal.height ?? (width * 9.0 / 16.0)
        return CGSize(width: width, height: height)
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        if context.coordinator.loadedURL != url {
            context.coordinator.loadedURL = url
            MarkdownEmbedHelper.loadContent(in: nsView, url: url)
        }
    }
}
#endif
