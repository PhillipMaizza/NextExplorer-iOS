#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import SampleData
    import SwiftUI

    struct PadFolderInspector: ViewModifier {
        let screen: StoreOf<BrowseFeature>?
        @State private var shareTarget: FileItem?
        @Environment(\.isRegularLayout) private var isRegularLayout

        func body(content: Content) -> some View {
            if isRegularLayout, let screen {
                content
                    .modifier(BrowsePanels(
                        store: screen,
                        isPeeking: .constant(false),
                        shareTarget: $shareTarget,
                        onOpen: { screen.send(.rowButtonTapped($0)) }
                    ))
                    .dsSheet(item: $shareTarget) { item in
                        BrowseShareLinkSheet(store: screen, item: item) {
                            screen.send(.delegate(.tab(.goToSharedTab)))
                        }
                    }
                    .dsToast(toastBinding(screen))
            } else {
                content
            }
        }

        private func toastBinding(_ screen: StoreOf<BrowseFeature>) -> Binding<DSToastMessage?> {
            let slot = screen.padToast
            return Binding(
                get: {
                    switch slot.kind {
                    case let .clipboardStaged(text, _): .success(text, id: slot.id)
                    case let .success(text): .success(text, id: slot.id)
                    case let .failure(text): .failure(message: text, id: slot.id)
                    case nil, .warning, .downloaded, .transferred, .movedToTrash, .transferFailed: nil
                    }
                },
                set: {
                    if $0 == nil {
                        screen.send(.padToastDismissed)
                    }
                }
            )
        }
    }

    extension StoreOf<BrowseTabFeature> {
        var visibleScreen: StoreOf<BrowseFeature>? {
            guard state.trash == nil else { return nil }
            return pushedFolder ?? scope(state: \.root, action: \.root)
        }

        var pushedFolder: StoreOf<BrowseFeature>? {
            guard let id = state.path.ids.last else { return nil }
            return scope(state: \.path[id: id], action: \.path[id: id])
        }
    }

    extension StoreOf<OfflineTabFeature> {
        var visibleFolder: StoreOf<BrowseFeature>? {
            guard let id = state.stack.path.ids.last else { return nil }
            return scope(state: \.stack.path[id: id], action: \.stack.path[id: id])
        }
    }

    extension StoreOf<FavoritesFeature> {
        var visibleFolder: StoreOf<BrowseFeature>? {
            guard let id = state.stack.path.ids.last else { return nil }
            return scope(state: \.stack.path[id: id], action: \.stack.path[id: id])
        }
    }

    #Preview("Inspector open") {
        var state = BrowseTabFeature
            .State(serverURL: SampleServer.cloudURL)
        state.root = .preview(items: browsePreviewItems)
        state.root.inspector.infoItem = browsePreviewItems[1]
        return BrowseTabView(store: Store(initialState: state) { BrowseTabFeature() } withDependencies: {
            $0.filesClient = .previewValue
        })
        .forcingRegularScreen()
        .regularPalette()
    }
#endif
