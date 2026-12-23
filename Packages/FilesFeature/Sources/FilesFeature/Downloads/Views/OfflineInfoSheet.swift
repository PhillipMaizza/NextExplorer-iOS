import ComposableArchitecture
import CoreModels
import FilesPreview
import FilesSupport
import NXTSwiftUI
import SwiftUI

private extension OfflineInfoFeature.State {
    var sheetPhase: BrowseInfoSheetPhase? {
        switch phase {
        case .closed: nil
        case let .loading(item): .loading(item)
        case let .loaded(item, _), let .failed(item, _): .result(item)
        }
    }

    var metadata: FileMetadata? {
        if case let .loaded(_, metadata) = phase { metadata } else { nil }
    }

    var errorMessage: String? {
        if case let .failed(_, message) = phase { message } else { nil }
    }
}

private struct OfflineInfoSheet: ViewModifier {
    let store: StoreOf<OfflineInfoFeature>

    func body(content: Content) -> some View {
        content.dsSheet(item: .presented(store.state.sheetPhase, onDismiss: dismiss)) { phase in
            switch phase {
            case let .loading(item):
                FileInfoLoadingSheet(item: item, serverURL: store.serverURL, onDismiss: dismiss)
            case let .result(item):
                FileInfoSheet(
                    item: item,
                    metadata: store.state.metadata,
                    usage: store.usage,
                    errorMessage: store.state.errorMessage,
                    serverURL: store.serverURL,
                    onRetry: { store.send(.retryButtonTapped) },
                    onDismiss: dismiss
                ) { EmptyView() }
            }
        }
    }

    private func dismiss() {
        store.send(.dismissed)
    }
}

extension View {
    func offlineInfoSheet(store: StoreOf<OfflineInfoFeature>) -> some View {
        modifier(OfflineInfoSheet(store: store))
    }
}
