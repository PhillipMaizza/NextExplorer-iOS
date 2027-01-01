import ComposableArchitecture
import CoreModels
import DesignSystem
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
                        Button { store.send(.newFolderButtonTapped) } label: {
                            Label { Text(L10n.Browse.actionNewFolder) } icon: { IconKit.folder }
                        }
                    }
                    if store.canCreateFileHere {
                        Button { store.send(.newFileButtonTapped) } label: {
                            Label { Text(L10n.Browse.actionNewFile) } icon: { IconKit.newFile }
                        }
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
