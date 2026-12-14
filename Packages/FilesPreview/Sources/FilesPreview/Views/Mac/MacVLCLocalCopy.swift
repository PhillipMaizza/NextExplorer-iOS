#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesSupport
    import FolderPickerFeature
    import Localization
    import SwiftUI

    struct MacVLCLocalCopy: View {
        let item: FileItem
        let serverURL: URL
        let onReady: (URL) -> Void

        @State private var store: StoreOf<LocalCopyFeature>

        init(item: FileItem, serverURL: URL, errorMessage: String? = nil, onReady: @escaping (URL) -> Void) {
            self.item = item
            self.serverURL = serverURL
            self.onReady = onReady
            _store = State(initialValue: Store(
                initialState: LocalCopyFeature
                    .State(phase: errorMessage.map(LocalCopyFeature.Phase.failed) ?? .downloading)
            ) { LocalCopyFeature() })
        }

        static func isTooLarge(_ item: FileItem) -> Bool {
            item.size > MacPeekMetrics.byteLimit
        }

        var body: some View {
            if Self.isTooLarge(item) {
                MacNoPreviewPage(item: item, source: .remote(item, serverURL: serverURL))
            } else {
                download
            }
        }

        private var download: some View {
            ZStack {
                Color.black
                if let errorMessage = store.failureMessage {
                    PreviewErrorView(message: errorMessage) { store.send(.retryButtonTapped) }
                } else {
                    DSSpinner()
                }
            }
            .task(id: store.attempt) {
                await store.send(.downloadRequested(item, serverURL: serverURL)).finish()
                if !Task.isCancelled, let url = store.readyURL {
                    onReady(url)
                }
            }
        }
    }

    #Preview("Downloading") {
        MacVLCLocalCopy(
            item: FileItem(name: "clip.webm", path: "", dateModified: .distantPast, size: 3_667_214, kind: "webm"),
            serverURL: URL(fileURLWithPath: "/"),
            onReady: { _ in }
        )
        .frame(width: 480, height: 320)
    }

    #Preview("Too large") {
        MacVLCLocalCopy(
            item: FileItem(name: "film.mkv", path: "", dateModified: .distantPast, size: 4_000_000_000, kind: "mkv"),
            serverURL: URL(fileURLWithPath: "/"),
            onReady: { _ in }
        )
        .frame(width: 480, height: 320)
    }

    #Preview("Failed") {
        MacVLCLocalCopy(
            item: FileItem(name: "clip.webm", path: "", dateModified: .distantPast, size: 3_667_214, kind: "webm"),
            serverURL: URL(fileURLWithPath: "/"),
            errorMessage: L10n.TextPreview.loadFailed,
            onReady: { _ in }
        )
        .frame(width: 480, height: 320)
    }
#endif
