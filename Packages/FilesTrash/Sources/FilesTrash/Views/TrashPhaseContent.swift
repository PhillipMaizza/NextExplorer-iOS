import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

enum TrashSkeleton {
    case table
    case files
    case trashedItems
}

private struct TrashedItemsSkeleton: View {
    private static let entries = [(8, 6), (12, 9), (7, 8), (14, 7), (10, 9), (6, 6), (11, 8), (9, 7)]
        .map { name, location in
            SkeletonEntry(
                name: SkeletonEntry.text(name),
                subtitle: [SkeletonEntry.text(14), SkeletonEntry.text(location), SkeletonEntry.text(14)]
                    .joined(separator: InspectorMetrics.separator)
            )
        }

    var body: some View {
        DSGroupedList {
            Section {
                SkeletonFileRows(entries: Self.entries, shouldWrapText: true)
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, .space4, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .scrollDisabled(true)
        .allowsHitTesting(false)
    }
}

/// What a trash screen shows around its list: a spinner while nothing is listed yet, the failure with
/// Retry, the screen's own empty state, a search that matched nothing, or the list. A reload keeps the list on screen.
struct TrashPhaseContent<Empty: View, Loaded: View>: View {
    let phase: DataPhase
    let isEmpty: Bool
    var searchMiss: String?
    var skeleton = TrashSkeleton.files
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
                BrowseDelayedSkeleton {
                    switch skeleton {
                    case .table: ColumnsTableSkeleton(columns: SkeletonColumn.trash)
                    case .files: BrowseSkeletonView(isGridView: false)
                    case .trashedItems: TrashedItemsSkeleton()
                    }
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
