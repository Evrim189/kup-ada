import SwiftUI
import UIKit
import WebKit

/// Full-screen WKWebView that runs the bundled game (Web/index.html).
struct GameView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // Default persistent data store: localStorage survives app restarts.
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(context.coordinator.gameCenter, name: GameCenterBridge.handlerName)
        config.userContentController.add(context.coordinator.store, name: PurchasesBridge.handlerName)
        // The game is English unless the device language is Turkish.
        let turkish = (Locale.preferredLanguages.first ?? "en").lowercased().hasPrefix("tr")
        config.userContentController.addUserScript(WKUserScript(
            source: "window.KUPADA_LANG = '\(turkish ? "tr" : "en")';",
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        print("[Language] \(Locale.preferredLanguages.first ?? "?") -> \(turkish ? "tr" : "en")")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.alwaysBounceVertical = false
        webView.scrollView.alwaysBounceHorizontal = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.minimumZoomScale = 1
        webView.scrollView.maximumZoomScale = 1
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = false
        #if DEBUG
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        #endif

        context.coordinator.gameCenter.webView = webView
        context.coordinator.gameCenter.signIn()
        context.coordinator.store.webView = webView
        context.coordinator.store.configure()

        if let url = Self.gameURL() {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            webView.loadHTMLString(
                "<body style='background:#000;color:#fff;font:20px sans-serif;padding:40px'>index.html not found in app bundle. Run ios/sync.sh and rebuild.</body>",
                baseURL: nil)
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func gameURL() -> URL? {
        Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Web")
            ?? Bundle.main.url(forResource: "index", withExtension: "html")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let gameCenter = GameCenterBridge()
        let store = PurchasesBridge()

        // Keep local pages in the game; send web links to Safari.
        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url,
                  let scheme = url.scheme?.lowercased() else {
                decisionHandler(.allow)
                return
            }
            let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
            if isMainFrame, scheme != "file", scheme != "about", scheme != "blob", scheme != "data" {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        // window.open / target=_blank -> Safari.
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url, url.scheme?.lowercased() != "file" {
                UIApplication.shared.open(url)
            }
            return nil
        }
    }
}
