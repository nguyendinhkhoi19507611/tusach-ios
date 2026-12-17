import SwiftUI
import UIKit
import WebKit

/// Hiển thị một chương sách (HTML/XHTML) bằng WKWebView, được khóa chặt về bảo mật:
/// - Tắt JavaScript của nội dung sách.
/// - Chặn mọi tài nguyên từ Internet (ảnh, font, theo dõi...) bằng Content Rule List.
/// - Chỉ cho phép đọc tệp trong thư mục của chính cuốn sách.
/// - Không lưu cookie / bộ nhớ đệm web (nonPersistent).
struct WebReaderView: UIViewRepresentable {
    let rootURL: URL
    let chapterURL: URL
    let initialRatio: Double
    let style: ReaderStyle
    var onScroll: (Double) -> Void
    var onOpenFile: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.dataDetectorTypes = []

        let contentController = WKUserContentController()
        contentController.add(WeakScriptMessageHandler(context.coordinator),
                              contentWorld: .defaultClient,
                              name: Coordinator.messageName)
        contentController.addUserScript(Coordinator.userScript(css: style.css))
        configuration.userContentController = contentController

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.allowsLinkPreview = false
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic

        context.coordinator.webView = webView
        context.coordinator.currentStyle = style
        context.coordinator.installRulesThenLoad(chapterURL, ratio: initialRatio)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        if coordinator.currentStyle != style {
            coordinator.apply(style)
        }
        if coordinator.requestedURL != chapterURL {
            coordinator.load(chapterURL, ratio: 0)
        }
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.stopLoading()
        webView.configuration.userContentController.removeAllScriptMessageHandlers()
    }

    // MARK: - Coordinator

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        static let messageName = "reader"

        /// Chặn mọi URL, sau đó chỉ cho phép file: (tệp trong máy) và data: (ảnh nhúng).
        private static let blockRemoteRules = """
        [
          {"trigger": {"url-filter": ".*"}, "action": {"type": "block"}},
          {"trigger": {"url-filter": "^file:"}, "action": {"type": "ignore-previous-rules"}},
          {"trigger": {"url-filter": "^data:"}, "action": {"type": "ignore-previous-rules"}}
        ]
        """

        var parent: WebReaderView
        weak var webView: WKWebView?
        var currentStyle: ReaderStyle?
        private(set) var requestedURL: URL?
        private var pendingRatio: Double = 0
        private var rulesReady = false

        init(parent: WebReaderView) {
            self.parent = parent
        }

        func installRulesThenLoad(_ url: URL, ratio: Double) {
            requestedURL = url
            pendingRatio = ratio
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: "ebook-block-remote",
                encodedContentRuleList: Self.blockRemoteRules
            ) { [weak self] ruleList, _ in
                Task { @MainActor in
                    guard let self, let webView = self.webView else { return }
                    if let ruleList {
                        webView.configuration.userContentController.add(ruleList)
                    }
                    self.rulesReady = true
                    self.loadRequested()
                }
            }
        }

        func load(_ url: URL, ratio: Double) {
            requestedURL = url
            pendingRatio = ratio
            if rulesReady { loadRequested() }
        }

        private func loadRequested() {
            guard let url = requestedURL, let webView else { return }
            webView.loadFileURL(url, allowingReadAccessTo: parent.rootURL)
        }

        func apply(_ style: ReaderStyle) {
            currentStyle = style
            guard let webView else { return }
            let controller = webView.configuration.userContentController
            controller.removeAllUserScripts()
            controller.addUserScript(Self.userScript(css: style.css))
            let script = "window.__readerApplyStyle && window.__readerApplyStyle(\(Self.jsString(style.css))); true;"
            webView.evaluateJavaScript(script, in: nil, in: .defaultClient) { _ in }
        }

        // MARK: Script

        /// Script chạy trong "thế giới" riêng của ứng dụng (tách biệt với trang sách):
        /// áp CSS, thêm viewport cho màn hình điện thoại và báo vị trí cuộn để lưu tiến độ.
        static func userScript(css: String) -> WKUserScript {
            let source = """
            (function() {
              function apply(css) {
                var el = document.getElementById('__reader_style');
                if (!el) {
                  el = document.createElement('style');
                  el.id = '__reader_style';
                  (document.head || document.documentElement).appendChild(el);
                }
                el.textContent = css;
              }
              window.__readerApplyStyle = apply;
              if (!document.querySelector('meta[name="viewport"]')) {
                var meta = document.createElement('meta');
                meta.name = 'viewport';
                meta.content = 'width=device-width, initial-scale=1';
                (document.head || document.documentElement).appendChild(meta);
              }
              apply(\(jsString(css)));
              var timer = null;
              window.addEventListener('scroll', function() {
                if (timer) { return; }
                timer = setTimeout(function() {
                  timer = null;
                  var max = document.documentElement.scrollHeight - window.innerHeight;
                  var ratio = max > 0 ? window.scrollY / max : 1;
                  window.webkit.messageHandlers.\(messageName).postMessage(ratio);
                }, 400);
              }, { passive: true });
            })();
            """
            return WKUserScript(source: source,
                                injectionTime: .atDocumentEnd,
                                forMainFrameOnly: true,
                                in: .defaultClient)
        }

        private static func jsString(_ value: String) -> String {
            guard let data = try? JSONEncoder().encode(value),
                  let string = String(data: data, encoding: .utf8) else { return "\"\"" }
            return string
        }

        // MARK: WKScriptMessageHandler

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard message.name == Self.messageName,
                  let ratio = (message.body as? NSNumber)?.doubleValue else { return }
            // Bỏ qua tin nhắn đến muộn từ chương trước.
            if let frameURL = message.frameInfo.request.url, let requestedURL,
               frameURL.resolvingSymlinksInPath().path != requestedURL.resolvingSymlinksInPath().path {
                return
            }
            parent.onScroll(min(max(ratio, 0), 1))
        }

        // MARK: WKNavigationDelegate

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let ratio = pendingRatio
            pendingRatio = 0
            guard ratio > 0 else { return }
            let script = "window.scrollTo(0, \(ratio) * (document.documentElement.scrollHeight - window.innerHeight)); true;"
            webView.evaluateJavaScript(script, in: nil, in: .defaultClient) { _ in }
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }

            if url.isFileURL {
                let target = url.resolvingSymlinksInPath().path
                let root = parent.rootURL.resolvingSymlinksInPath().path
                // Chỉ cho phép tệp nằm trong thư mục của cuốn sách.
                guard target.hasPrefix(root + "/") else {
                    decisionHandler(.cancel)
                    return
                }
                let current = webView.url?.resolvingSymlinksInPath().path
                if navigationAction.navigationType == .linkActivated, target != current {
                    // Liên kết sang chương khác: để màn hình đọc chuyển chương.
                    decisionHandler(.cancel)
                    parent.onOpenFile(url)
                    return
                }
                decisionHandler(.allow)
                return
            }

            // Liên kết ra ngoài (web, email): chỉ mở bằng Safari/Mail khi người dùng chủ động chạm.
            if navigationAction.navigationType == .linkActivated,
               let scheme = url.scheme?.lowercased(),
               ["http", "https", "mailto"].contains(scheme) {
                UIApplication.shared.open(url)
            }
            decisionHandler(.cancel)
        }
    }
}

/// Tránh vòng tham chiếu giữa WKUserContentController và Coordinator.
private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    init(_ target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}
