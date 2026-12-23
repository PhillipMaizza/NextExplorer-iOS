import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// What a trash screen shows around its list: a spinner while nothing is listed yet, the failure with
/// Retry, the screen's own empty state, a search that matched nothing, or the list. A reload keeps the list on screen.
struct TrashPhaseContent<Empty: View, Loaded: View>: View {
    let phase: DataPhase
    let isEmpty: Bool
    var searchMiss: String?
    var showsTableSkeleton = false
    var failureDetails = FailureDetails.hidden
    var onFailureDetailsTapped: () -> Void = {}
    var onClearSearch: (() -> Void)?
    let onRetry: () -> Void
    @ViewBuilder let empty: () -> Empty
    @ViewBuilder let loaded: () -> Loaded

    var body: some View {
        if isEmpty {
            switch phase {
            case .idle, .loading:
                if showsTableSkeleton {
                    BrowseDelayedSkeleton { ColumnsTableSkeleton(columns: SkeletonColumn.trash) }
                } else {
                    BrowseDelayedSkeleton { BrowseSkeletonView(isGridView: false) }
                }
            case let .failed(message, reason):
                ListingFailedGuide(
                    message: message,
                    reason: reason,
                    details: failureDetails,
                    onDetailsTapped: onFailureDetailsTapped,
                    onRetry: onRetry
                )
            case .loaded:
                empty()
            }
        } else if let searchMiss {
            SearchMissGuide(message: searchMiss, onClear: onClearSearch)
        } else {
            loaded()
        }
    }
}

#Preview("Loading") {
    TrashPhaseContent(phase: .loading, isEmpty: true, onRetry: {}) { EmptyView() } loaded: { EmptyView() }
}

#Preview("Failed") {
    TrashPhaseContent(phase: .failed(L10n.Trash.loadFailed), isEmpty: true, onRetry: {}) { EmptyView() } loaded: {
        EmptyView()
    }
}

#Preview("Empty, dark") {
    TrashPhaseContent(phase: .loaded, isEmpty: true, onRetry: {}) {
        EmptyStateView(icon: IconKit.delete, message: L10n.Trash.emptyState)
    } loaded: {
        EmptyView()
    }
    .preferredColorScheme(.dark)
}

#Preview("No matches") {
    TrashPhaseContent(
        phase: .loaded,
        isEmpty: false,
        searchMiss: L10n.EmptyState.noSearchMatches("invoice"),
        onRetry: {}
    ) { EmptyView() } loaded: { EmptyView() }
}
