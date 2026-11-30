#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import SwiftUI

    struct PadBrowseInspector: ViewModifier {
        let store: StoreOf<BrowseTabFeature>
        @State private var shareTarget: FileItem?
        @State private var toastMessage: DSToastMessage?
        @Environment(\.isRegularLayout) private var isRegularLayout

        func body(content: Content) -> some View {
            if isRegularLayout, let screen = visibleScreen {
                content
                    .modifier(MacBrowsePanels(
                        store: screen,
                        isPeeking: .constant(false),
                        shareTarget: $shareTarget,
                        toastMessage: $toastMessage,
                        onOpen: { screen.send(.rowTapped($0)) }
                    ))
                    .dsSheet(item: $shareTarget) { item in
                        BrowseShareLinkSheet(store: screen, item: item) {
                            screen.send(.delegate(.goToSharedTab))
                        }
                    }
                    .dsToast($toastMessage)
            } else {
                content
            }
        }

        private var visibleScreen: StoreOf<BrowseFeature>? {
            guard store.trash == nil else { return nil }
            guard let id = store.path.ids.last else {
                return store.scope(state: \.root, action: \.root)
            }
            return store.scope(state: \.path[id: id], action: \.path[id: id])
        }
    }

    #Preview("Inspector open") {
        var state = BrowseTabFeature
            .State(serverURL: URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/"))
        state.root = .preview(items: browsePreviewItems)
        state.root.infoItem = browsePreviewItems[1]
        return BrowseTabView(store: Store(initialState: state) { BrowseTabFeature() } withDependencies: {
            $0.filesClient = .previewValue
        })
        .environment(\.isRegularLayout, true)
        .macPalette()
    }
#endif
