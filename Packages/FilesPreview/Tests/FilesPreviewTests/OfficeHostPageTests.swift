import CoreModels
@testable import FilesPreview
import Foundation
import Testing
import TestUtils
import WebKit

@MainActor
struct OfficeHostPageTests {
    private final class Inbox: NSObject, WKScriptMessageHandler {
        private(set) var bodies: [Any] = []
        let arrived = AsyncGate()

        func userContentController(_: WKUserContentController, didReceive message: WKScriptMessage) {
            bodies.append(message.body)
            arrived.open()
        }
    }

    @Test("A Document Server that cannot be reached is reported, not left as a blank page", .timeLimit(.minutes(1)))
    func anUnreachableDocumentServerIsReported() async throws {
        let server = try #require(URL(string: "http://127.0.0.1:1"))
        let launch = OfficeLaunch(documentServerURL: server, config: Data(), sessionID: nil)
        let inbox = Inbox()
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.add(inbox, name: OfficeHostPage.messageHandler)
        let webView = WKWebView(frame: .zero, configuration: configuration)

        webView.loadHTMLString(OfficeHostPage.html(for: launch), baseURL: server)
        try await inbox.arrived.wait()

        let event = try #require(inbox.bodies.first.map(OfficeHostPage.event(from:)))
        #expect(event == .failed)
    }
}
