import CoreModels
import SwiftUI
import WebKit

@MainActor
struct OfficeWebView {
    let launch: OfficeLaunch
    let onEvent: (OfficeEditorFeature.EditorEvent) -> Void

    @Environment(\.openURL) private var openURL

    func makeCoordinator() -> Coordinator {
        Coordinator(onEvent: onEvent, openURL: { openURL($0) })
    }

    private func makeWebView(coordinator: Coordinator) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.userContentController.add(
            WeakMessageHandler(coordinator),
            contentWorld: .page,
            name: OfficeHostPage.messageHandler
        )
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        #if os(iOS)
            webView.isOpaque = false
            webView.backgroundColor = .clear
            webView.scrollView.backgroundColor = .clear
            webView.scrollView.bounces = false
            webView.scrollView.contentInsetAdjustmentBehavior = .never
        #endif
        load(into: webView, coordinator: coordinator)
        return webView
    }

    private func updateWebView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.onEvent = onEvent
        guard coordinator.loadedLaunch != launch else { return }
        load(into: webView, coordinator: coordinator)
    }

    private func load(into webView: WKWebView, coordinator: Coordinator) {
        coordinator.loadedLaunch = launch
        guard let origin = launch.origin else { return }
        webView.loadHTMLString(OfficeHostPage.html(for: launch), baseURL: origin)
    }

    static func dismantle(_ webView: WKWebView) {
        webView.configuration.userContentController.removeScriptMessageHandler(
            forName: OfficeHostPage.messageHandler,
            contentWorld: .page
        )
        webView.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var onEvent: (OfficeEditorFeature.EditorEvent) -> Void
        var loadedLaunch: OfficeLaunch?
        private let openURL: (URL) -> Void

        init(
            onEvent: @escaping (OfficeEditorFeature.EditorEvent) -> Void,
            openURL: @escaping (URL) -> Void
        ) {
            self.onEvent = onEvent
            self.openURL = openURL
        }

        func isDocumentServer(_ url: URL?) -> Bool {
            loadedLaunch?.isDocumentServer(url) ?? false
        }

        func webViewWebContentProcessDidTerminate(_: WKWebView) {
            onEvent(.failed)
        }

        func webView(
            _: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction
        ) async -> WKNavigationActionPolicy {
            guard let url = navigationAction.request.url else { return .cancel }
            if isDocumentServer(url) || OfficeHostPage.isBlankFrame(url) {
                return .allow
            }
            if navigationAction.navigationType == .linkActivated,
               OfficeLaunch.allowedSchemes.contains(url.scheme?.lowercased() ?? "")
            {
                openURL(url)
            }
            return .cancel
        }

        func webView(
            _: WKWebView,
            createWebViewWith _: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures _: WKWindowFeatures
        ) -> WKWebView? {
            if let url = navigationAction.request.url,
               OfficeLaunch.allowedSchemes.contains(url.scheme?.lowercased() ?? "")
            {
                openURL(url)
            }
            return nil
        }

        func userContentController(_: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame,
                  isDocumentServer(OfficeHostPage.url(of: message.frameInfo.securityOrigin)),
                  let event = OfficeHostPage.event(from: message.body)
            else { return }
            onEvent(event)
        }
    }

    private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
        weak var target: WKScriptMessageHandler?

        init(_ target: WKScriptMessageHandler) {
            self.target = target
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            target?.userContentController(controller, didReceive: message)
        }
    }
}

#if os(iOS)
    extension OfficeWebView: UIViewRepresentable {
        func makeUIView(context: Context) -> WKWebView {
            makeWebView(coordinator: context.coordinator)
        }

        func updateUIView(_ uiView: WKWebView, context: Context) {
            updateWebView(uiView, coordinator: context.coordinator)
        }

        static func dismantleUIView(_ uiView: WKWebView, coordinator _: Coordinator) {
            dismantle(uiView)
        }
    }
#else
    extension OfficeWebView: NSViewRepresentable {
        func makeNSView(context: Context) -> WKWebView {
            makeWebView(coordinator: context.coordinator)
        }

        func updateNSView(_ nsView: WKWebView, context: Context) {
            updateWebView(nsView, coordinator: context.coordinator)
        }

        static func dismantleNSView(_ nsView: WKWebView, coordinator _: Coordinator) {
            dismantle(nsView)
        }
    }
#endif
