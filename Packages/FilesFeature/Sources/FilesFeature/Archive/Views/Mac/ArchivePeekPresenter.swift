#if os(macOS)
    import ComposableArchitecture
    import CoreModels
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
            let card = ArchivePeekCard(
                store: child,
                onExtract: browse.state.actions(for: archive).canExtract
                    ? { paths in
                        dismiss()
                        browse.send(.extractButtonTapped(archive, entryPaths: paths))
                    }
                    : nil,
                onClose: dismiss
            )
            host?.show(card, owner: owner, onClose: dismiss)
        }
    }
#endif
