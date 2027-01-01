import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import Localization
import SwiftUI

/// The Offline tab's delete confirmations for saved files, one file or the selection, shared by the
/// list, the grid and the Mac table.
private struct DownloadDeleteAlerts: ViewModifier {
    let store: StoreOf<OfflineTabFeature>

    func body(content: Content) -> some View {
        content
            // Each sheet is dismiss disabled and only closes through its own buttons, which drive the
            // reducer, so the presentation never writes back.
            .dsAlert(isPresented: .constant(store.savedFile.deleteConfirmationItem != nil)) {
                DSAlertSheet(
                    icon: .offline,
                    title: store.deleteConfirmationTitle,
                    message: OfflineRemovalRequest.message(count: 1),
                    confirmTitle: L10n.Browse.actionRemoveFromOffline,
                    dismissTitle: L10n.Browse.actionKeepOffline,
                    role: .destructive,
                    onConfirm: { store.send(.savedFile(.deleteConfirmed)) },
                    onDismiss: { store.send(.savedFile(.deleteCancelled)) }
                )
            }
            .dsAlert(isPresented: .constant(store.bulkDeletePhase.isConfirming)) {
                DSAlertSheet(
                    icon: .offline,
                    title: store.bulkDeleteConfirmationTitle,
                    message: OfflineRemovalRequest.message(count: store.selectedCount),
                    confirmTitle: L10n.Browse.actionRemoveFromOffline,
                    dismissTitle: L10n.Browse.actionKeepOffline,
                    role: .destructive,
                    onConfirm: { store.send(.bulkDeleteConfirmed) },
                    onDismiss: { store.send(.bulkDeleteCancelled) }
                )
            }
    }
}

extension View {
    func downloadDeleteAlerts(store: StoreOf<OfflineTabFeature>) -> some View {
        modifier(DownloadDeleteAlerts(store: store))
    }
}

#Preview("Delete one") {
    var state = OfflineTabFeature.State()
    state.savedFile.deleteConfirmationItem = LocalDownload(
        url: URL(fileURLWithPath: "/tmp/report.pdf"),
        fileName: SampleName.reportPDF,
        size: 1_200_000,
        modifiedDate: Date()
    )
    return Color.clear.downloadDeleteAlerts(store: Store(initialState: state) { OfflineTabFeature() })
}

#Preview("Delete several") {
    var state = OfflineTabFeature.State()
    state.selectedDownloadIDs = ["/tmp/a.pdf", "/tmp/b.pdf"]
    state.bulkDeletePhase = .confirming
    return Color.clear.downloadDeleteAlerts(store: Store(initialState: state) { OfflineTabFeature() })
}
