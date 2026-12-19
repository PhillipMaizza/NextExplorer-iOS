import ComposableArchitecture
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct LaunchFolderAlerts: ViewModifier {
    let store: StoreOf<BrowseFeature>
    let isFrontmost: Bool

    func body(content: Content) -> some View {
        content
            .dsAlert(isPresented: .shown(store.changingLaunchFolder != nil && isFrontmost)) { changeSheet }
            .dsAlert(isPresented: .shown(
                store.launchFolderPrompt == .info && isFrontmost,
                onDismiss: { store.send(.launchFolderInfoDismissed) }
            )) { infoSheet }
    }

    private var infoSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .home,
            title: L10n.Browse.launchFolderInfoTitle,
            message: L10n.Browse.launchFolderInfoMessage,
            confirmTitle: L10n.Common.done,
            dismissTitle: L10n.Common.close,
            isDismissedByTappingOutside: true,
            onConfirm: { store.send(.launchFolderInfoDismissed) },
            onDismiss: { store.send(.launchFolderInfoDismissed) }
        )
    }

    private var changeSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .home,
            title: L10n.Browse.launchFolderChangeTitle,
            message: store.changingLaunchFolder.map {
                L10n.Browse.launchFolderChangeMessage(LaunchFolder.name(of: $0.old), LaunchFolder.name(of: $0.new))
            },
            confirmTitle: L10n.Browse.launchFolderChangeConfirm,
            dismissTitle: L10n.Browse.launchFolderChangeKeep,
            onConfirm: { store.send(.launchFolderChangeConfirmed) },
            onDismiss: { store.send(.launchFolderChangeCancelled) }
        )
    }
}
