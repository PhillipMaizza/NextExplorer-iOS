import ComposableArchitecture
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct BrowseSearchHeaderExtras: View {
    let store: StoreOf<BrowseFeature>
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        if !store.isSearching, case let .cached(fetchedAt) = store.dataSource {
            SavedCopyBanner(
                fetchedAt: fetchedAt,
                reason: store.savedCopyFailure
            ) {
                store.send(.refreshButtonTapped)
            }
            .transition(.opacity)
            .padding(.bottom, isRegularLayout ? .space12 : .zero)
        } else if !store.isSearching, store.refreshFailure != nil {
            RefreshFailureNote(store.refreshFailure) { store.send(.refreshButtonTapped) }
                .padding(.bottom, isRegularLayout ? .space12 : .zero)
        }
        #if os(iOS)
            BrowseFilterChipRow(store: store)
                .padding(.horizontal, isRegularLayout ? PaneInset.sectionHeader : .zero)
                .padding(.bottom, isRegularLayout ? .space12 : .zero)
            if !isRegularLayout, store.isSearching, store.search.searchScope == .everywhere,
               !store.directoryPath.isEmpty
            {
                DSNote(
                    L10n.Search.fromAllFolders,
                    kind: .info,
                    actionTitle: L10n.Search.onlyFolder(store.title),
                    actionStyle: .link
                ) {
                    store.send(.search(.searchScopeChanged(.thisFolder)))
                }
                .transition(.opacity)
            }
            if isRegularLayout, store.isTooShortHintOverResults {
                SearchTooShortHeaderNote()
            }
            if isRegularLayout, store.isSearchFailedBannerShown {
                FailureBanner(title: L10n.EmptyGuide.searchFailedBanner, inset: PaneInset.sectionHeader) {
                    store.send(.search(.searchRetryButtonTapped))
                }
                .transition(.opacity)
            }
        #endif
    }
}

#Preview("At rest") {
    VStack {
        BrowseSearchHeaderExtras(
            store: Store(initialState: BrowseFeature.State(
                serverURL: URL(fileURLWithPath: "/"),
                directoryPath: "",
                title: "Files"
            )) { BrowseFeature() }
        )
    }
    .frame(width: 900)
    .background(Color.backgroundPrimary)
}

#Preview("At rest, dark") {
    VStack {
        BrowseSearchHeaderExtras(
            store: Store(initialState: BrowseFeature.State(
                serverURL: URL(fileURLWithPath: "/"),
                directoryPath: "",
                title: "Files"
            )) { BrowseFeature() }
        )
    }
    .frame(width: 900)
    .background(Color.backgroundPrimary)
    .preferredColorScheme(.dark)
}
