import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

/// What a search with no matches shows: a message and, when it helps, a way to search everywhere.
struct BrowseNoResultsState: View {
    let store: StoreOf<BrowseFeature>
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    var body: some View {
        #if os(macOS)
            guide
        #else
            if isRegularLayout {
                guide
            } else {
                iOSBody
            }
        #endif
    }

    private var canSearchEverywhere: Bool {
        store.canWidenSearch && !store.isSearchTermTooShort && store.elsewherePhase != .loaded
    }

    private var tip: String {
        if store.isSearchTermTooShort {
            SearchStatusFooter.tooShortMessage
        } else if canSearchEverywhere {
            L10n.EmptyGuide.searchNoMatchesTip
        } else {
            L10n.EmptyGuide.searchNoMatchesAnywhereTip
        }
    }

    private var guide: some View {
        SearchGuide(
            icon: IconKit.search,
            title: L10n.EmptyGuide.searchNoMatchesTitle(store.searchQuery),
            tip: tip
        ) {
            if canSearchEverywhere {
                SearchGuideButton(title: L10n.Browse.searchEverywhere, icon: IconKit.search) {
                    store.send(.search(.searchScopeChanged(.everywhere)))
                }
            }
        }
    }

    private var iOSBody: some View {
        VStack(spacing: Constants.emptyStateSpacing) {
            IconKit.search
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.secondaryDS)
                .frame(width: Constants.emptyStateIconSize, height: Constants.emptyStateIconSize)
            Text(L10n.Browse.searchNoMatchesInFolder(store.searchQuery))
                .type(.body1(.semibold), style: .secondary)
            if store.isSearchTermTooShort {
                Text(SearchStatusFooter.tooShortMessage)
                    .type(.body3(.regular), style: .secondary)
                    .multilineTextAlignment(.center)
            } else if store.canWidenSearch {
                DSButton(
                    L10n.Browse.searchEverywhere,
                    icon: IconKit.search,
                    style: .secondary,
                    size: .small,
                    isLoading: false,
                    action: {
                        store.send(.search(.searchScopeChanged(.everywhere)))
                    }
                )
                .padding(.top, Constants.emptyStateSpacing)
            }
        }
        .padding(.space16)
        .multilineTextAlignment(.center)
    }
}

private enum Constants {
    static let emptyStateSpacing: CGFloat = .space8
    static let emptyStateIconSize: CGFloat = .superIcon
}

#Preview("No matches") {
    BrowseNoResultsState(store: Store(initialState: .preview(mutate: { $0.search.searchQuery = "invoice" })) {
        BrowseFeature()
    })
}

#Preview("No matches anywhere") {
    let state = BrowseFeature.State.preview { state in
        state.search.searchQuery = "invoice"
        state.search.elsewherePhase = .loaded
    }
    BrowseNoResultsState(store: Store(initialState: state) { BrowseFeature() })
}

#if os(iOS)
    #Preview("iPad, landscape") {
        BrowseNoResultsState(store: Store(initialState: .preview(mutate: { $0.search.searchQuery = "invoice" })) {
            BrowseFeature()
        })
        .environment(\.screen, .padLandscape)
        .frame(width: 1000, height: 700)
        .background(Color.regularCard)
        .regularPalette()
    }

    #Preview("iPad, portrait, dark, anywhere") {
        let state = BrowseFeature.State.preview { state in
            state.search.searchQuery = "invoice"
            state.search.elsewherePhase = .loaded
        }
        BrowseNoResultsState(store: Store(initialState: state) { BrowseFeature() })
            .environment(\.screen, .padLandscape)
            .frame(width: 760, height: 1000)
            .background(Color.regularCard)
            .regularPalette()
            .preferredColorScheme(.dark)
    }
#endif

#Preview("Term too short") {
    BrowseNoResultsState(store: Store(initialState: .preview(mutate: { $0.search.searchQuery = "v" })) {
        BrowseFeature()
    })
}
