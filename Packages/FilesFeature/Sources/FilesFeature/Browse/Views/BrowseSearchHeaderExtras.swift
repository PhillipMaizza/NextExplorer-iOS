import ComposableArchitecture
import DesignSystem
import SwiftUI

struct BrowseSearchHeaderExtras: View {
    let store: StoreOf<BrowseFeature>
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        #if os(iOS)
            BrowseFilterChipRow(store: store)
                .padding(.horizontal, isRegularLayout ? PaneInset.sectionHeader : .zero)
                .padding(.bottom, isRegularLayout ? .space12 : .zero)
        #endif
        if showsFailedBanner {
            SearchFailedBanner(inset: isRegularLayout ? PaneInset.sectionHeader : PaneInset.card) {
                store.send(.searchRetryTapped)
            }
            .transition(.opacity)
        }
    }

    private var showsFailedBanner: Bool {
        #if os(macOS)
            let isRegular = true
        #else
            let isRegular = isRegularLayout
        #endif
        return isRegular && store.searchFailureMessage != nil && !store.isEverySearchLaneEmpty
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
