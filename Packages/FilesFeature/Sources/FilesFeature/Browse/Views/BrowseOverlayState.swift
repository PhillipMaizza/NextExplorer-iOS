import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// Which branch of `BrowseOverlayContent` is currently showing: a plain discriminant so the
/// overlay can cross fade between states instead of hard cutting between them.
enum BrowseOverlayState: Hashable {
    case none, error, empty, searching, searchFailed, noResults

    @MainActor
    init(store: StoreOf<BrowseFeature>) {
        if store.phase.errorMessage != nil {
            self = .error
        } else if store.isListingKnown, !store.isSearching, store.hasNothingToList {
            self = .empty
        } else if store.isAnySearchLanePending, store.isEverySearchLaneEmpty {
            // A recursive backend search is in flight with nothing to show yet (the instant
            // matches found nothing local): placeholders rather than a flash of "no results".
            self = .searching
        } else if store.searchFailureMessage != nil, store.isEverySearchLaneEmpty {
            self = .searchFailed
        } else if store.isSearching, store.displayedSearchResults != nil, store.isEverySearchLaneEmpty {
            switch store.elsewherePhase {
            case .loading: self = .searching
            case .loaded where store.isShowingElsewhereResults: self = .none
            default: self = .noResults
            }
        } else {
            self = .none
        }
    }
}

/// What fills the folder when there is nothing to list: the error, the empty folder and its upload
/// call to action, the searching placeholder, a failed search or no matches.
struct BrowseOverlayContent<Skeleton: View, EmptyFolder: View>: View {
    let store: StoreOf<BrowseFeature>
    @ViewBuilder let skeleton: () -> Skeleton
    @ViewBuilder let emptyFolder: () -> EmptyFolder
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    var body: some View {
        switch BrowseOverlayState(store: store) {
        case .searching:
            // The shape of the answer to come, like a folder's first load, rather than a second
            // spinner beside the one in the search field.
            skeleton()
                .transition(.opacity)
        case .error:
            #if os(macOS)
                if store.failureGuide == nil {
                    errorState
                }
            #else
                errorState
            #endif
        case .empty:
            emptyFolder()
                .transition(.opacity)
        case .searchFailed:
            if let message = store.searchFailureMessage {
                searchFailed(message)
                    .transition(.opacity)
            }
        case .noResults:
            BrowseNoResultsState(store: store)
                .transition(.opacity)
        case .none:
            EmptyView()
        }
    }

    @ViewBuilder
    private func searchFailed(_ message: String) -> some View {
        #if os(iOS)
            if !isRegularLayout {
                EmptyStateView(icon: IconKit.warning, message: message) {
                    store.send(.search(.searchRetryButtonTapped))
                }
            } else {
                searchFailedGuide(message)
            }
        #else
            searchFailedGuide(message)
        #endif
    }

    private func searchFailedGuide(_ message: String) -> some View {
        SearchGuide(
            icon: IconKit.warning,
            tone: .negative,
            title: L10n.EmptyGuide.searchFailedTitle,
            tip: message
        ) {
            SearchGuideButton(title: L10n.Common.retry) {
                store.send(.search(.searchRetryButtonTapped))
            }
            SearchGuideButton(title: L10n.EmptyGuide.clearSearch, isPrimary: false) {
                store.send(.search(.searchQueryChanged("")))
            }
        }
    }

    @ViewBuilder
    private var errorState: some View {
        if let errorMessage = store.phase.errorMessage {
            ListingFailedGuide(
                message: errorMessage,
                reason: store.phase.failure ?? .other,
                failureGuide: store.failureGuide,
                details: store.failureDetails,
                onDetailsTapped: { store.send(.failureDetailsButtonTapped) }
            ) {
                store.send(.refreshButtonTapped)
            }
            .transition(.opacity)
        }
    }
}
