import ComposableArchitecture
import DesignSystem
import FilesSupport
import SwiftUI

extension View {
    func sharedListStates(
        store: StoreOf<SharedFeature>,
        model: SharedTableModel,
        segment: SharedFeature.Segment
    ) -> some View {
        syncRefreshFeedback(errorMessage: model.phase.errorMessage, shouldSignalErrorHaptic: false) {
            await store.send(.refreshRequested).finish()
        }
        .overlay {
            ListStateOverlay(
                phase: model.listPhase,
                loadPhase: model.phase,
                emptyIcon: IconKit.link,
                emptyMessage: store.state.emptyMessage(for: segment),
                noResultsMessage: store.state.noResultsMessage(for: segment),
                pullOffset: 0,
                guide: segment.guide,
                failureDetails: store.failureDetails,
                onFailureDetailsTapped: { store.send(.failureDetailsButtonTapped) },
                onClearSearch: { store.send(.searchQueryChanged("")) },
                onRetry: { store.send(.refreshRequested) }
            )
        }
        .animation(DSMotion.contentReveal, value: model.listPhase)
    }
}
