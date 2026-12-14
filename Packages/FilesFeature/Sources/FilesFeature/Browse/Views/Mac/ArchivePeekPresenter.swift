#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import FilesArchive
    import FilesPreview
    import SwiftUI

    struct ArchivePeekPresenter: ViewModifier {
        let store: StoreOf<BrowseFeature>
        @Environment(MacPeekHost.self) private var host: MacPeekHost?

        private var owner: ObjectIdentifier {
            ObjectIdentifier(ArchiveBrowserFeature.self)
        }

        private var archive: FileItem? {
            store.isArchivePeek ? store.previewItem : nil
        }

        func body(content: Content) -> some View {
            content
                .onChange(of: archive?.id, initial: true) { present() }
                .onDisappear { host?.hide(owner: owner) }
        }

        private func present() {
            guard let archive else {
                host?.hide(owner: owner)
                return
            }
            let browse = store
            let dismiss: () -> Void = { browse.send(.previewDismissed) }
            guard let child = browse.scope(state: \.archiveBrowser, action: \.archiveBrowser.presented) else {
                host?.hide(owner: owner)
                return
            }
            let actions = browse.state.actions(for: archive)
            let extract: ArchivePeekExtract = if let version = actions.extractNeedsServer {
                .needsServer(version)
            } else if actions.canExtract {
                .available { paths in
                    dismiss()
                    browse.send(.extractButtonTapped(archive, entryPaths: paths))
                }
            } else {
                .hidden
            }
            let card = ArchivePeekCard(store: child, extract: extract, openWith: { source in
                MacOpenWithSplitButton(source: shareSource(source, of: child))
            }, onClose: dismiss)
            host?.show(card, owner: owner, onClose: dismiss)
        }

        private func shareSource(
            _ source: ArchiveBrowserFeature.Source,
            of child: StoreOf<ArchiveBrowserFeature>
        ) -> SystemShareSource {
            switch source {
            case .server: .remote(child.archive, serverURL: child.serverURL)
            case let .local(url): .local(url)
            case .unresolved: .unavailable
            }
        }
    }
#endif
