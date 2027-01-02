import SwiftUI
import WebKit

@MainActor
public enum LocalOnlyContentRules {
    private static let identifier = "LocalOnly"
    static let encoded = """
    [{"trigger":{"url-filter":".*"},"action":{"type":"block"}},\
    {"trigger":{"url-filter":"^file:"},"action":{"type":"ignore-previous-rules"}},\
    {"trigger":{"url-filter":"^data:"},"action":{"type":"ignore-previous-rules"}}]
    """
    private static var cached: WKContentRuleList?

    /// Compiled once per run; `nil` only when WebKit refuses the rules.
    public static func compiled() async -> WKContentRuleList? {
        if let cached {
            return cached
        }
        let rules = try? await WKContentRuleListStore.default()?.compileContentRuleList(
            forIdentifier: identifier,
            encodedContentRuleList: encoded
        )
        // Concurrent first callers all compile; the first to finish wins so everyone shares one instance.
        cached = cached ?? rules
        return cached
    }

    /// The configuration every rendered page loads with. The content is an untrusted file from the
    /// user's server (or an archive): JavaScript is disabled so a hostile page can't read
    /// neighbouring files off disk, `rules` block every remote load, and the navigation delegate
    /// pins navigation to the local file.
    static func webViewConfiguration(applying rules: WKContentRuleList) -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(rules)
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        // No shared cookie or storage jar for untrusted server content: nothing to reach even if
        // disabled scripts and pinned navigation were somehow bypassed.
        configuration.websiteDataStore = .nonPersistent()
        return configuration
    }
}

@MainActor
public struct HTMLWebView {
    let fileURL: URL
    let readAccessURL: URL
    let contentRules: WKContentRuleList
    let onLink: (URL) -> Void

    public init(
        fileURL: URL,
        readAccessURL: URL,
        contentRules: WKContentRuleList,
        onLink: @escaping (URL) -> Void
    ) {
        self.fileURL = fileURL
        self.readAccessURL = readAccessURL
        self.contentRules = contentRules
        self.onLink = onLink
    }

    private func makeWebView(coordinator: Coordinator) -> WKWebView {
        let configuration = LocalOnlyContentRules.webViewConfiguration(applying: contentRules)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = coordinator
        webView.loadFileURL(fileURL, allowingReadAccessTo: readAccessURL)
        return webView
    }

    private func updateWebView(_ webView: WKWebView, coordinator: Coordinator) {
        guard coordinator.lastLoadedURL != fileURL else { return }
        coordinator.lastLoadedURL = fileURL
        webView.loadFileURL(fileURL, allowingReadAccessTo: readAccessURL)
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(lastLoadedURL: fileURL, onLink: onLink)
    }

    public final class Coordinator: NSObject, WKNavigationDelegate {
        var lastLoadedURL: URL

        private let onLink: (URL) -> Void

        init(lastLoadedURL: URL, onLink: @escaping (URL) -> Void) {
            self.onLink = onLink
            self.lastLoadedURL = lastLoadedURL
        }

        public func webView(
            _: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction
        ) async -> WKNavigationActionPolicy {
            guard let url = navigationAction.request.url else { return .cancel }
            if !url.isFileURL, navigationAction.navigationType == .linkActivated {
                onLink(url)
            }
            return url.isFileURL ? .allow : .cancel
        }
    }
}

#if os(iOS)
    extension HTMLWebView: UIViewRepresentable {
        public func makeUIView(context: Context) -> WKWebView {
            makeWebView(coordinator: context.coordinator)
        }

        public func updateUIView(_ uiView: WKWebView, context: Context) {
            updateWebView(uiView, coordinator: context.coordinator)
        }
    }
#else
    extension HTMLWebView: NSViewRepresentable {
        public func makeNSView(context: Context) -> WKWebView {
            makeWebView(coordinator: context.coordinator)
        }

        public func updateNSView(_ nsView: WKWebView, context: Context) {
            updateWebView(nsView, coordinator: context.coordinator)
        }
    }
#endif
