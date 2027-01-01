import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import SampleData
import SwiftUI

struct FavoritesInspector: ViewModifier {
    @Bindable var store: StoreOf<FavoritesFeature>

    @Environment(\.isRegularLayout) private var isRegularLayout

    func body(content: Content) -> some View {
        if isRegularLayout {
            content
                .inspectorPane(
                    isOpen: store.isInspectorShown,
                    onOpen: store.tableSelection.count == 1 ? { store.send(.infoSelectionButtonTapped) } : nil,
                    onClose: { store.send(.inspector(.infoDismissed)) }
                ) {
                    if let item = store.inspector.infoItem {
                        inspector(item)
                    }
                }
                .task(id: SharesLoad(isOpen: store.isInspectorShown, revision: store.shareLinksRevision)) {
                    store.send(.sharedLinksRequested)
                }
                .dsSheet(item: $store.scope(state: \.shareLink, action: \.shareLink)) { linkStore in
                    CreateShareLinkSheet(
                        store: linkStore,
                        onViewShares: { store.send(.previewCover(.viewSharesButtonTapped)) }
                    )
                }
        } else {
            content
        }
    }

    private func inspector(_ item: FileItem) -> some View {
        FileInspector(
            item: item,
            metadata: store.inspector.infoMetadata,
            usage: store.inspector.infoUsage,
            errorMessage: store.infoErrorMessage,
            serverURL: store.serverURL,
            permissions: store.inspector.infoPermissions,
            onLoadPermissions: { store.send(.inspector(.infoPermissionsRequested)) },
            isFavorite: store.infoFavorite != nil,
            onToggleFavorite: {
                guard let favorite = store.infoFavorite else { return }
                store.send(.removeButtonTapped(favorite))
            },
            shares: store.infoSharedLinks,
            onShare: store.inspector.infoMetadata == nil ? nil : { store.send(.infoShareButtonTapped) },
            onOpen: {
                guard let favorite = store.infoFavorite else { return }
                store.send(.rowButtonTapped(favorite))
            },
            onRetry: {
                guard let favorite = store.infoFavorite else { return }
                store.send(.infoButtonTapped(favorite))
            },
            shouldShowThumbnails: store.preferences.shouldShowThumbnails,
            more: { EmptyView() }
        )
    }
}

extension StoreOf<FavoritesFeature> {
    var isInspectorShown: Bool {
        state.isInspectorShown
    }

    var inspectorToggle: InspectorToggle {
        let isOpen = isInspectorShown
        return InspectorToggle(isShown: isOpen, isOpen: isOpen) { [self] in send(.inspector(.infoDismissed)) }
    }
}

#if os(macOS)
    private typealias PreviewTable = MacFavoritesTableView
#else
    private typealias PreviewTable = FavoritesPadTable
#endif

@MainActor
private enum PreviewData {
    static let serverURL = SampleServer.cloudURL

    static func store(phase: DataPhase, isOpen: Bool = true) -> StoreOf<FavoritesFeature> {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = IdentifiedArray(uniqueElements: FavoritePreviewData.favorites)
        state.phase = .loaded
        if isOpen, let favorite = FavoritePreviewData.favorites.first {
            state.inspector.infoItem = FileItem(
                name: favorite.folderName,
                path: (favorite.path as NSString).deletingLastPathComponent,
                dateModified: .distantPast,
                size: 0,
                kind: FileItem.directoryKind
            )
            state.inspector.infoPhase = phase
            if phase == .loaded {
                state.inspector.infoMetadata = FileMetadata(
                    path: favorite.path,
                    name: favorite.folderName,
                    kind: FileItem.directoryKind,
                    size: 0,
                    dateModified: .distantPast,
                    dateCreated: .distantPast
                )
            }
        }
        return Store(initialState: state) { EmptyReducer() }
    }

    static func preview(_ store: StoreOf<FavoritesFeature>) -> some View {
        PreviewTable(store: store, favorites: FavoritePreviewData.favorites)
            .modifier(FavoritesInspector(store: store))
            .environment(\.screen, .padLandscape)
            .previewCanvas(.table)
    }
}

#Preview("Loading") {
    PreviewData.preview(PreviewData.store(phase: .loading))
}

#Preview("Loaded") {
    PreviewData.preview(PreviewData.store(phase: .loaded))
}

#Preview("Failed") {
    PreviewData.preview(PreviewData.store(phase: .failed("Couldn't load the info.")))
}

#Preview("Closed") {
    PreviewData.preview(PreviewData.store(phase: .idle, isOpen: false))
}
