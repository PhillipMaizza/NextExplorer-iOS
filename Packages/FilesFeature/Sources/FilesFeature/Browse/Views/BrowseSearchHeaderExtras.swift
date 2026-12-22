import ComposableArchitecture
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct BrowseSearchHeaderExtras: View {
    let store: StoreOf<BrowseFeature>
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        if isRegularLayout, !store.isSearching, case let .cached(fetchedAt) = store.dataSource {
            SavedCopyBanner(
                fetchedAt: fetchedAt,
                reason: store.savedCopyFailure
            ) {
                store.send(.refreshButtonTapped)
            }
            .transition(.opacity)
            .padding(.bottom, .space12)
        }
        #if os(iOS)
            BrowseFilterChipRow(store: store)
                .padding(.horizontal, isRegularLayout ? PaneInset.sectionHeader : .zero)
                .padding(.bottom, isRegularLayout ? .space12 : .zero)
            if !isRegularLayout, !store.isSearching, case let .cached(fetchedAt) = store.dataSource {
                DSNote(
                    L10n.Browse.offlineBannerDetail(OfflineRelativeTime.string(from: fetchedAt)),
                    kind: .warning
                )
                .padding(.horizontal, .space16)
                .padding(.top, .space12)
                .transition(.opacity)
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
