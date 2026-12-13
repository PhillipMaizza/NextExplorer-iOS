#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    struct BrowseVersionsMenu<MenuLabel: View>: View {
        let store: StoreOf<BrowseFeature>
        let item: FileItem
        @ViewBuilder let label: () -> MenuLabel
        var onPick: () -> Void = {}

        var body: some View {
            MacVersionsMenu(
                phase: store.inspectorVersions.menuPhase(for: item),
                canSaveCopy: store.canCreateFileHere,
                downloadName: { store.inspectorVersions.downloadName(of: $0, target: item) },
                onShowAll: {
                    store.send(.inspectorVersions(.revealRequested(item.id)))
                    store.send(.inspector(.infoButtonTapped(item)))
                },
                onRestore: { store.send(.inspectorVersions(.restoreButtonTapped($0, of: item))) },
                onSaveCopy: { store.send(.inspectorVersions(.saveCopyButtonTapped($0, of: item))) },
                onDownload: { store.send(.inspectorVersions(.downloadDestinationChosen($0, of: item, $1))) },
                label: label,
                onPick: onPick
            )
        }
    }

    extension BrowseVersionsMenu where MenuLabel == Label<Text, Image> {
        init(store: StoreOf<BrowseFeature>, item: FileItem) {
            self.init(store: store, item: item) {
                Label { Text(L10n.Browse.actionVersions) } icon: { MenuIcon.versions.image }
            }
        }
    }

    #Preview("Versions menu") {
        let item = browsePreviewItems[2]
        let store = withDependencies {
            $0.filesClient.serverFeatures = { _ in ServerFeatures(isVersionsEnabled: true) }
        } operation: {
            Store(initialState: .preview(items: browsePreviewItems)) { BrowseFeature() }
        }
        BrowseVersionsMenu(store: store, item: item)
            .task {
                await store.send(.inspectorVersions(.loadRequested(
                    item: item,
                    serverURL: URL(fileURLWithPath: "/"),
                    account: ""
                ))).finish()
            }
            .padding()
    }
#endif
