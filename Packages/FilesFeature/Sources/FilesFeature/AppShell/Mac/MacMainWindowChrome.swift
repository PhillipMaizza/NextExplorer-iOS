#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    /// Everything the main Mac window adds around the app shell: its title, the Dock upload
    /// status, the account and tip jar prompts it shares with the Settings window, Go to
    /// Folder, and the transfer notifications.
    struct MacMainWindowChrome: ViewModifier {
        let store: StoreOf<MainTabFeature>

        /// The window (and tab) title: the folder on screen in Browse or a pushed Favorites
        /// folder, otherwise the section's name.
        private var windowTitle: String {
            let folderTitle: String? = switch store.selectedTab {
            case .browse: store.browse.path.last?.title ?? store.browse.root.title
            case .favorites: store.favorites.path.last?.title
            case .shared: store.sharedBrowse.path.last?.title
            case .downloads, .settings, .trash: nil
            }
            return folderTitle ?? store.selectedTab.title
        }

        private var isGoToFolderPresented: Binding<Bool> {
            Binding(get: { store.macPrompt == .goToFolder }, set: {
                if !$0 {
                    store.send(.goToFolderDismissed)
                }
            })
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
                .sheet(isPresented: isGoToFolderPresented) {
                    MacGoToFolderSheet(
                        onGo: { store.send(.goToFolderRequested($0)) },
                        onCancel: { store.send(.goToFolderDismissed) }
                    )
                }
                .modifier(MacTransferNotifications(
                    uploadsRemaining: store.uploads.remainingCount,
                    uploadsCompleted: store.uploads.completedCount,
                    uploadsFailed: store.uploads.failedCount,
                    downloadsRemaining: store.downloadQueue.remainingCount,
                    downloadsSaved: store.downloadQueue.savedCount,
                    downloadsFailed: store.downloadQueue.failedCount,
                    lastSavedURL: store.downloadQueue.lastSavedURL
                ))
        }
    }

    #Preview {
        Text(verbatim: "Browse")
            .previewCanvas(.window)
            .modifier(MacMainWindowChrome(store: Store(initialState: MainTabFeature.State(
                serverURL: URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/"),
                user: User.preview
            )) { MainTabFeature() } withDependencies: { $0.filesClient = .previewValue }))
    }
#endif
