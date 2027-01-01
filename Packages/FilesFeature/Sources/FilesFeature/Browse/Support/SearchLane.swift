import ComposableArchitecture
import CoreModels
import FilesSupport
import Localization

struct SearchLane: Identifiable {
    let title: String
    let sections: SearchResultSections
    var phase: DataPhase = .loaded
    var onShowMore: (() -> Void)?
    var onRetry: (() -> Void)?

    var id: String {
        title
    }

    var rows: [SearchResultItem] {
        sections.onDevice + sections.remote
    }

    var isShown: Bool {
        !rows.isEmpty || phase != .loaded
    }
}

extension BrowseFeature.State {
    func searchLanes(send: @escaping (BrowseFeature.Action) -> Void) -> [SearchLane] {
        guard isSearchingMyFilesAndVolumes else { return [] }
        return [
            SearchLane(
                title: L10n.Browse.myFiles,
                sections: searchResultSections,
                onShowMore: canShowMoreSearchResults && searchPhase != .loading
                    ? { send(.search(.searchShowMoreButtonTapped)) }
                    : nil
            ),
            SearchLane(
                title: L10n.Search.volumes,
                sections: volumeResultSections,
                phase: volumeSearch.phase == .idle ? .loaded : volumeSearch.phase,
                onShowMore: volumeSearch.canShowMore ? { send(.search(.searchVolumesShowMoreButtonTapped)) } : nil,
                onRetry: { send(.search(.searchRetryButtonTapped)) }
            ),
        ]
    }
}

extension StoreOf<BrowseFeature> {
    var searchLanes: [SearchLane] {
        state.searchLanes { [self] in send($0) }
    }

    var shownSearchLanes: [SearchLane] {
        searchLanes.filter(\.isShown)
    }
}
