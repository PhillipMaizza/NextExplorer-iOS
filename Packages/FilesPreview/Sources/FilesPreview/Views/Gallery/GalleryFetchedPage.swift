import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

/// A gallery page whose content is fetched first (a document's local file, a text file's text).
/// It fetches only while near the page on screen and lets go of the content when swiped far away,
/// so a long folder never holds a viewer per page; a value the preview already fetched on open is
/// shown at once. A failure offers a retry; a cancelled fetch (swiped away) is not a failure.
public struct GalleryFetchedPage<Value: Equatable & Sendable, Content: View>: View {
    let isNear: Bool
    var preloaded: Value?
    /// Shown when the error carries no message of its own.
    let failureMessage: String
    let fetch: @Sendable () async throws -> Value
    @ViewBuilder let content: (Value) -> Content

    @State private var store = Store(initialState: GalleryFetchFeature<Value>.State()) {
        GalleryFetchFeature<Value>()
    }

    public init(
        isNear: Bool,
        preloaded: Value? = nil,
        failureMessage: String,
        fetch: @escaping @Sendable () async throws -> Value,
        @ViewBuilder content: @escaping (Value) -> Content
    ) {
        self.isNear = isNear
        self.preloaded = preloaded
        self.failureMessage = failureMessage
        self.fetch = fetch
        self.content = content
    }

    public var body: some View {
        Group {
            switch store.phase {
            case .loading:
                DSSpinner()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case let .loaded(value):
                content(value)
            case let .failed(message):
                PreviewErrorView(message: message) { store.send(.retryButtonTapped) }
            }
        }
        .task(id: "\(isNear)\u{0}\(store.attempt)") {
            await store.send(.loadRequested(.init(
                isNear: isNear, preloaded: preloaded, failureMessage: failureMessage, fetch: fetch
            ))).finish()
        }
    }
}

private enum PreviewFetchError: Error {
    case unreachable
}

public struct RemoteTextPreview: View {
    let item: FileItem
    let serverURL: URL
    var isNear = true
    let inset: CGFloat

    @Dependency(\.filesClient) private var filesClient

    public init(
        item: FileItem,
        serverURL: URL,
        isNear: Bool = true,
        inset: CGFloat
    ) {
        self.item = item
        self.serverURL = serverURL
        self.isNear = isNear
        self.inset = inset
    }

    public var body: some View {
        GalleryFetchedPage(
            isNear: isNear,
            failureMessage: L10n.TextPreview.loadFailed,
            fetch: { [filesClient, serverURL, path = item.id] in
                try await filesClient.fetchTextContent(serverURL, path).content
            },
            content: { text in
                TextDocumentBody(
                    item: item,
                    serverURL: serverURL,
                    kind: item.kind,
                    content: text,
                    text: .constant(text)
                )
                .padding(inset)
            }
        )
    }
}

#Preview("Loaded") {
    GalleryFetchedPage(isNear: true, preloaded: "Hello", failureMessage: L10n.TextPreview.loadFailed) {
        "Hello"
    } content: { Text(verbatim: $0) }
}

#Preview("Loading") {
    GalleryFetchedPage(isNear: true, failureMessage: L10n.TextPreview.loadFailed) {
        try await Task.sleep(for: .seconds(3_600))
        return "Hello"
    } content: { Text(verbatim: $0) }
}

#Preview("Error") {
    GalleryFetchedPage(isNear: true, failureMessage: L10n.TextPreview.loadFailed) { () throws -> String in
        throw PreviewFetchError.unreachable
    } content: { Text(verbatim: $0) }
}
