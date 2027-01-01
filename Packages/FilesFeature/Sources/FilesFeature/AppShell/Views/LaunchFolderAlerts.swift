import ComposableArchitecture
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct LaunchFolderAlerts: ViewModifier {
    let store: StoreOf<LaunchFolderFeature>

    func body(content: Content) -> some View {
        content
            .dsAlert(isPresented: .shown(store.change != nil)) { changeSheet }
            .dsAlert(isPresented: .shown(store.prompt == .info, onDismiss: { store.send(.infoDismissed) })) { infoSheet
            }
    }

    private var infoSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .home,
            title: L10n.Browse.launchFolderInfoTitle,
            message: L10n.Browse.launchFolderInfoMessage,
            confirmTitle: L10n.Common.done,
            dismissTitle: L10n.Common.close,
            isDismissedByTappingOutside: true,
            onConfirm: { store.send(.infoDismissed) },
            onDismiss: { store.send(.infoDismissed) }
        )
    }

    private var changeSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .home,
            title: L10n.Browse.launchFolderChangeTitle,
            message: store.change.map {
                L10n.Browse.launchFolderChangeMessage(LaunchFolder.name(of: $0.old), LaunchFolder.name(of: $0.new))
            },
            confirmTitle: L10n.Browse.launchFolderChangeConfirm,
            dismissTitle: L10n.Browse.launchFolderChangeKeep,
            onConfirm: { store.send(.changeConfirmed) },
            onDismiss: { store.send(.changeCancelled) }
        )
    }
}
