import ComposableArchitecture
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

extension FileActionsMenu {
    @ViewBuilder
    var archiveActions: some View {
        if actions.canExtract {
            MenuAction(L10n.Browse.actionExtract, MenuIcon.extract.image) {
                store.send(.extractButtonTapped(item))
            }
            MenuAction(L10n.Browse.actionExtractHere, MenuIcon.extract.image) {
                store.send(.extractHereButtonTapped(item))
            }
        }
        if let version = actions.extractNeedsServer {
            extractUnavailable(version)
                .disabled(true)
        }
        MenuAction(L10n.Browse.actionCompress, MenuIcon.compress.image) {
            store.send(.compressButtonTapped(item))
        }
    }

    private func extractUnavailable(_ version: String) -> MenuAction {
        #if os(macOS)
            MenuAction(
                "\(L10n.Browse.actionExtract) (\(L10n.Settings.serverNeeds(version)))",
                MenuIcon.extract.image
            ) {}
        #elseif os(iOS)
            MenuAction(
                L10n.Browse.actionExtract,
                subtitle: L10n.Settings.serverNeedsVersion(version),
                MenuIcon.extract.image
            ) {}
        #endif
    }
}
