import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

/// What a search with no matches shows: a message and, when it helps, a way to search everywhere.
struct BrowseNoResultsState: View {
    let store: StoreOf<BrowseFeature>

    var body: some View {
        guide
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
                SearchGuideButton(title: L10n.Browse.searchEverywhere) {
                    store.send(.search(.searchScopeChanged(.everywhere)))
                }
            }
        }
    }
}
