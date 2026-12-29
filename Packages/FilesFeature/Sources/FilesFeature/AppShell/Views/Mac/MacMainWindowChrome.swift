#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSettings
    import FilesTransfers
    import Localization
    import SampleData
    import SwiftUI

    /// Everything the main Mac window adds around the app shell: its title, the Dock upload
    /// status, the account and tip jar prompts it shares with the Settings window, Go to
    /// Folder, and the transfer notifications.
    struct MacMainWindowChrome: ViewModifier {
        @Bindable var store: StoreOf<MainTabFeature>

        /// The window (and tab) title: the folder on screen in Browse or a pushed Favorites
        /// folder, otherwise the section's name.
        private var windowTitle: String {
            let folderTitle: String? = switch store.selectedTab {
            case .browse: store.browse.path.last?.title ?? store.browse.root.title
            case .favorites: store.favorites.stack.path.last?.title
            case .shared: store.sharedBrowse.path.last?.title
            case .downloads, .settings, .trash: nil
            }
            return folderTitle ?? store.selectedTab.title
        }

        func body(content: Content) -> some View {
            content
                .modifier(MacDockUploadStatus(
                    remaining: store.uploads.remainingCount,
                    progress: store.uploads.overallProgress
                ))
                .windowTitle(windowTitle)
                .modifier(AccountConfirmations(store: store.scope(state: \.settings, action: \.settings)))
                .modifier(TipJarPresentation(store: store.scope(state: \.settings, action: \.settings)))
                .sheet(item: $store.scope(
                    state: \.macPrompt?.goToFolder,
                    action: \.macPrompt.goToFolder
                )) { folderStore in
                    RegularGoToFolderSheet(
                        store: folderStore,
                        onGo: { store.send(.goToFolderRequested($0)) },
                        onCancel: { store.send(.goToFolderDismissed) }
                    )
                }
        }
    }

    #Preview {
        Text(verbatim: "Browse")
            .previewCanvas(.window)
            .modifier(MacMainWindowChrome(store: Store(initialState: MainTabFeature.State(
                serverURL: SampleServer.cloudURL,
                user: User.preview
            )) { MainTabFeature() } withDependencies: { $0.filesClient = .previewValue }))
    }
#endif
