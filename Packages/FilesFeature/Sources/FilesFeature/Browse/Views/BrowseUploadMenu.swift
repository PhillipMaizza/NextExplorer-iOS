import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import FilesTransfers
import Localization
import SwiftUI

/// The toolbar's `+` menu: a new folder or file here, then the camera, Photos and Files uploads.
struct BrowseUploadMenu: View {
    let store: StoreOf<BrowseFeature>
    @Binding var picker: UploadPicker?

    var body: some View {
        UploadSourceMenu(
            label: { IconKit.plus.foregroundStyle(Color.primaryDS) },
            leadingActions: {
                if !store.directoryPath.isEmpty {
                    if store.canCreateFolderHere {
                        MenuAction(L10n.Browse.actionNewFolder, IconKit.folder) { store.send(.newFolderButtonTapped) }
                    }
                    if store.canCreateFileHere {
                        MenuAction(L10n.Browse.actionNewFile, IconKit.newFile) { store.send(.newFileButtonTapped) }
                    }
                }
            },
            shouldIncludeUploadSources: store.canUploadHere,
            picker: $picker
        )
        .accessibilityLabelWithTooltip(L10n.Uploads.menuTitle)
        .accessibilityIdentifier(AccessibilityIdentifiers.Browse.uploadMenu)
    }
}

#Preview {
    BrowseUploadMenu(
        store: Store(initialState: .preview(items: browsePreviewItems)) { BrowseFeature() },
        picker: .constant(nil)
    )
}
