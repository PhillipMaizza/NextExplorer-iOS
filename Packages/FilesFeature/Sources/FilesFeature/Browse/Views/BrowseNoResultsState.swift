import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

/// What a search with no matches shows: a message and, when it helps, a way to search everywhere.
struct BrowseNoResultsState: View {
    let store: StoreOf<BrowseFeature>
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        if isRegularLayout {
            guide
        } else {
            ScrollView {
                phoneGuide
                    .padding(.horizontal, .space16)
            }
            .guideAlignment(isGuideShown: true)
        }
    }

    private var phoneGuide: some View {
        EmptyGuide(title: title, isEmbedded: true) {
            EmptyGuideTile(icon: IconKit.search, tone: .accent)
        } detail: {
            GuideBody(tip)
            if canSearchEverywhere {
                GuideButton(L10n.Browse.searchEverywhere) {
                    store.send(.search(.searchScopeChanged(.everywhere)))
                }
                .padding(.top, .space4)
            }
            GuideButton(L10n.EmptyGuide.clearSearch, role: .secondary) {
                store.send(.search(.searchQueryChanged("")))
            }
        }
    }

    private var title: String {
        store.isSearchTermTooShort
            ? L10n.Search.typeOneMoreLetter
            : L10n.EmptyGuide.searchNoMatchesTitle(store.searchQuery)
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
            title: title,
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
