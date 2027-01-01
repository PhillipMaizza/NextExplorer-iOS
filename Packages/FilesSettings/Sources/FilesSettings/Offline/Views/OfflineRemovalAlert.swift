import DesignSystem
import Localization
import SwiftUI

public extension View {
    /// The confirmation every Available Offline removal shares. Both buttons drive the reducer, so the
    /// presentation is a constant that never writes back.
    func offlineRemovalAlert(
        _ request: OfflineRemovalRequest?,
        onConfirm: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) -> some View {
        dsAlert(isPresented: .constant(request != nil)) {
            DSAlertSheet(
                icon: .offline,
                title: request?.title ?? "",
                message: request?.message ?? L10n.Offline.removeItemMessage,
                confirmTitle: L10n.Browse.actionRemoveFromOffline,
                dismissTitle: L10n.Browse.actionKeepOffline,
                role: .destructive,
                onConfirm: onConfirm,
                onDismiss: onCancel
            )
        }
    }
}
