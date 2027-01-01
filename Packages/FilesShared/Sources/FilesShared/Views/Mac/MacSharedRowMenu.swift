import FilesShareLinks
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    /// A By me share's right click menu: Copy (the share link, or the direct file or folder link in
    /// each mode), the system Share menu, Edit and Delete.
    struct MacSharedRowMenu: View {
        let share: Share
        let serverURL: URL
        let onEdit: () -> Void
        let onDelete: () -> Void
        let onToast: (DSToastMessage) -> Void

        var body: some View {
            MacSubmenu {
                Button {
                    onToast(.success(share.copyShareLink(serverURL: serverURL)))
                } label: {
                    Label { Text(L10n.Shared.actionShareLink) } icon: { MenuIcon.shareLink.image }
                }
                if share.directLinkChoices.count > 1 {
                    MacSubmenu {
                        directButtons
                    } label: {
                        Label { Text(L10n.Shared.direct) } icon: { MenuIcon.directLink.image }
                    }
                } else {
                    directButtons
                }
            } label: {
                Label { Text(L10n.Common.copy) } icon: { MenuIcon.copy.image }
            }
            .tint(.primaryDS)
            if let url = URL(string: share.shareLink(serverURL: serverURL)) {
                MacShareMenuItem(item: url) {
                    Label { Text(L10n.Common.share) } icon: { MenuIcon.systemShare.image }
                }
                .tint(.primaryDS)
            }
            Section {
                Button { onEdit() } label: {
                    Label { Text(L10n.Common.edit) } icon: { MenuIcon.rename.image }
                }
                .tint(.primaryDS)
            }
            Section {
                RemovableMenuButton(title: L10n.Common.delete, icon: MenuIcon.delete.image, isRemoval: true) {
                    onDelete()
                }
            }
        }

        private var directButtons: some View {
            ForEach(share.directLinkChoices) { choice in
                Button {
                    onToast(.success(share.copyDirectLink(serverURL: serverURL, mode: choice.mode)))
                } label: {
                    Text(choice.title)
                    Text(choice.detail)
                }
            }
        }
    }

    struct MacReceivedShareMenu: View {
        let share: Share
        let serverURL: URL
        let onDownload: () -> Void
        let onOpen: (Share) -> Void
        let onToast: (DSToastMessage) -> Void

        var body: some View {
            Button { onOpen(share) } label: {
                Label { Text(L10n.Browse.open) } icon: { MenuIcon.open(isDirectory: share.isDirectory).image }
            }
            .tint(.primaryDS)
            if share.receivedFileItem != nil, share.isDownloadAllowed {
                Button { onDownload() } label: {
                    Label { Text(L10n.Browse.actionDownload) } icon: { MenuIcon.download.image }
                }
                .tint(.primaryDS)
            }
            Section {
                Button {
                    onToast(.success(share.copyShareLink(serverURL: serverURL)))
                } label: {
                    Label { Text(L10n.Shared.copyLink) } icon: { MenuIcon.directLink.image }
                }
                .tint(.primaryDS)
            }
        }
    }

    #Preview("Row menu") {
        sharedPanePreview(.byMe) { store in
            Menu(L10n.Common.copy) {
                MacSharedRowMenu(
                    share: Share.previewSharedByMe[0],
                    serverURL: store.serverURL,
                    onEdit: {},
                    onDelete: {},
                    onToast: { _ in }
                )
            }
            .padding()
        }
        .previewCanvas(.control)
    }
#endif
