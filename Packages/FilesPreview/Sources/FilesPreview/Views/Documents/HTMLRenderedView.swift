import ComposableArchitecture
import DesignSystem
import FilesTextViewer
import SwiftUI

struct HTMLRenderedView: View {
    let cacheKey: String
    let html: String
    let resolveAsset: @Sendable (String) async -> URL?

    @State private var store = Store(initialState: HTMLPageFeature.State()) { HTMLPageFeature() }

    var body: some View {
        Group {
            if let staged = store.staged {
                HTMLWebView(
                    fileURL: staged.fileURL,
                    readAccessURL: staged.fileURL.deletingLastPathComponent(),
                    contentRules: staged.contentRules
                )
            } else {
                DSSpinner()
            }
        }
        .task(id: html) {
            await store.send(.stageRequested(.init(cacheKey: cacheKey, html: html, resolveAsset: resolveAsset)))
                .finish()
        }
    }
}

#Preview("Page") {
    HTMLRenderedView(cacheKey: "preview", html: "<h1>Preview</h1>") { _ in nil }
}
