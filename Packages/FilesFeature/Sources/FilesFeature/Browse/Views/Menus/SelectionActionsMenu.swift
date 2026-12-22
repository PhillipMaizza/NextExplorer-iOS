import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import SwiftUI

/// The select mode bar's one menu, holding every action on the selection, grouped like the gallery's
/// title menu: about and moving the files, sending them, keeping them, then Delete on its own.
/// Actions that need exactly one item are left out while several are selected, rather than shown
/// greyed out.
struct SelectionActionsMenu: View {
    /// What the current selection allows; the screen works these out from its access and items.
    struct Availability: Equatable {
        var single: FileItem?
        /// Off on a screen pushed from the Offline tab, where only actions on kept files are offered.
        var canGetInfo = true
        var canWrite = false
        var canDuplicate = false
        var canShare = false
        /// Share hands the kept copies to the system share sheet (device content), for any number of
        /// files, instead of creating a link for one.
        var canShareKept = false
        var canTransfer = false
        var canCompress = false
        /// A move deletes the original, so it also needs the right to delete.
        var canMove = false
        var canDelete = false
        var canSave = false
        var canKeepOffline = false
        var offlineAction: OfflineBulkAction?
        var canFavorite = false
        var isAllFavorite = false
        var hasLoadedFavorites = true

        /// Whether the menu would list anything for this selection: with nothing, the button is
        /// disabled rather than opening an empty menu (device content with no kept pick).
        var hasActions: Bool {
            !actions.isEmpty
        }
    }

    let availability: Availability
    let onAction: (SelectionAction) -> Void

    private enum Constants {
        static let iconSize: CGFloat = .iconMedium
    }

    var body: some View {
        Menu {
            section([.getInfo, .rename, .copy, .move])
            section([.shareKept, .shareLink, .save])
            section([.offline, .favorite])
            section([.delete])
        } label: {
            IconKit.moreOptions
                .resizable()
                .scaledToFit()
                .frame(width: Constants.iconSize, height: Constants.iconSize)
                .foregroundStyle(Color.primaryDS)
        }
        // Menu glyphs follow the tint: primary like the system's own menus, not the accent.
        .tint(Color.primaryDS)
        .disabled(!availability.hasActions)
        .accessibilityLabel(L10n.Common.more)
    }

    private func section(_ actions: [SelectionAction]) -> some View {
        Section {
            ForEach(actions.filter(availability.offers)) { action in
                RemovableMenuButton(
                    title: availability.title(action),
                    icon: availability.icon(action),
                    isRemoval: availability.isRemoval(action),
                    action: { onAction(action) }
                )
                .disabled(!availability.isEnabled(action))
            }
        }
    }
}

@MainActor
private enum PreviewSample {
    static let report = FileItem(
        name: SampleName.reportPDF,
        path: "Docs",
        dateModified: .distantPast,
        size: 2_048,
        kind: "pdf"
    )

    static func menu(_ availability: SelectionActionsMenu.Availability) -> some View {
        SelectionActionsMenu(
            availability: availability,
            onAction: { _ in }
        )
        .padding()
        .background(Color.backgroundPrimary)
    }
}

#Preview("One file") {
    PreviewSample.menu(.init(
        single: PreviewSample.report,
        canWrite: true,
        canShare: true,
        canTransfer: true,
        canMove: true,
        canDelete: true,
        canSave: true,
        canKeepOffline: true,
        offlineAction: .add
    ))
}

#Preview("Several folders, all favorites and offline") {
    PreviewSample.menu(.init(
        canTransfer: true,
        canKeepOffline: true,
        offlineAction: .remove,
        canFavorite: true,
        isAllFavorite: true
    ))
}

#Preview("Inside a folder kept offline") {
    PreviewSample.menu(.init(
        single: PreviewSample.report,
        canGetInfo: false,
        canShareKept: true,
        canSave: true,
        canKeepOffline: true,
        offlineAction: .remove
    ))
}

#Preview("Read only") {
    PreviewSample.menu(.init(canTransfer: true))
}

#Preview("Offline, nothing kept picked") {
    PreviewSample.menu(.init(single: PreviewSample.report, canGetInfo: false))
}
