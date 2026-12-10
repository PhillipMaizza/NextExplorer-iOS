import ComposableArchitecture
import DesignSystem
import SwiftUI

struct SharedFilterStrip: View {
    let store: StoreOf<SharedFeature>
    let segment: SharedFeature.Segment

    private var isShown: Bool {
        store.state.phase(for: segment).hasLoaded && store.state.isFilterRowVisible(for: segment)
    }

    var body: some View {
        if isShown {
            VStack(spacing: .zero) {
                SharedPeopleRail(
                    options: store.state.filterOptions(for: segment),
                    selection: store.state.filter(for: segment),
                    onSelect: { store.send(.filterChanged(segment, $0)) },
                    isCompact: true
                )
                .padding(.vertical, .space12)
                Divider()
            }
        }
    }
}

#Preview("Strip") {
    SharedFilterStrip(store: sharedPreviewStore(), segment: .byMe)
}

#Preview("Strip, one person") {
    SharedFilterStrip(
        store: sharedPreviewStore { $0.filters[.byMe] = .people(["u6"]) },
        segment: .byMe
    )
    .preferredColorScheme(.dark)
}
