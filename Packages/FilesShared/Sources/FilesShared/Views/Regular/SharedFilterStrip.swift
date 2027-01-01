import ComposableArchitecture
import DesignSystem
import SwiftUI

struct SharedFilterStrip: View {
    let store: StoreOf<SharedFeature>
    let segment: SharedFeature.Segment

    var body: some View {
        if store.state.isLoadingFirstPeople(for: segment) {
            strip { SharedPeopleRailSkeleton(isCompact: true) }
        } else if store.state.phase(for: segment).hasLoaded, store.state.isFilterRowVisible(for: segment) {
            strip {
                SharedPeopleRail(
                    options: store.state.filterOptions(for: segment),
                    selection: store.state.filter(for: segment),
                    onSelect: { store.send(.filterChanged(segment, $0)) },
                    isCompact: true
                )
            }
        }
    }

    private func strip(@ViewBuilder rail: () -> some View) -> some View {
        VStack(spacing: .zero) {
            rail().padding(.vertical, .space12)
            Divider()
        }
    }
}

#Preview("Strip") {
    SharedFilterStrip(store: sharedPreviewStore(), segment: .byMe)
}

#Preview("Strip, loading") {
    SharedFilterStrip(store: sharedPreviewStore { $0.byMe = []; $0.phases[.byMe] = .loading }, segment: .byMe)
}

#Preview("Strip, one person") {
    SharedFilterStrip(
        store: sharedPreviewStore { $0.filters[.byMe] = .people(["u6"]) },
        segment: .byMe
    )
    .preferredColorScheme(.dark)
}
