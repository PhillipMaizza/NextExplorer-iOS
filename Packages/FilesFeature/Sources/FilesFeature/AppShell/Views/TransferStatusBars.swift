import ComposableArchitecture
import DesignSystem
import FilesSettings
import FilesSupport
import FilesTransfers
import Localization
import SwiftUI

/// The floating offline sync failure above the tab bar; live progress is the toolbar ring.
struct TransferStatusBars: View {
    let store: StoreOf<MainTabFeature>

    var body: some View {
        if case let .failed(message) = store.offlineProgress.phase {
            TransferFailedBar(
                label: message,
                onRetry: { store.send(.offline(.resyncButtonTapped), animation: DSMotion.stateFade) },
                onDismiss: { store.send(.offline(.dismissStatusButtonTapped), animation: DSMotion.stateFade) }
            )
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
