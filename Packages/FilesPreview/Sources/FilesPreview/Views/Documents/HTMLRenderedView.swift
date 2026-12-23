import ComposableArchitecture
import DesignSystem
import FilesTextViewer
import Localization
import SwiftUI

struct HTMLRenderedView: View {
    let cacheKey: String
    let html: String
    let resolveAsset: @Sendable (String) async -> URL?

    @State private var store = Store(initialState: HTMLPageFeature.State()) { HTMLPageFeature() }

    var body: some View {
        Group {
            switch store.phase {
            case .staging:
                DSSpinner()
            case let .staged(staged):
                HTMLWebView(
                    fileURL: staged.fileURL,
                    readAccessURL: staged.fileURL.deletingLastPathComponent(),
                    contentRules: staged.contentRules
                )
            case .failed:
                PreviewErrorView(message: L10n.Archive.openFailed) {
                    store.send(.stageRequested(request))
                }
            }
        }
        .task(id: html) {
            await store.send(.stageRequested(request)).finish()
        }
    }

    private var request: HTMLPageFeature.Request {
        .init(cacheKey: cacheKey, html: HTMLViewport.added(to: html), resolveAsset: resolveAsset)
    }
}

#Preview("Page") {
    HTMLRenderedView(cacheKey: "preview", html: "<h1>Preview</h1>") { _ in nil }
}
