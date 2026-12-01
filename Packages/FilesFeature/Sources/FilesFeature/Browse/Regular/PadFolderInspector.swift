#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import SwiftUI

    struct PadFolderInspector: ViewModifier {
        let screen: StoreOf<BrowseFeature>?
        @State private var shareTarget: FileItem?
        @State private var toastMessage: DSToastMessage?
        @Environment(\.isRegularLayout) private var isRegularLayout

        func body(content: Content) -> some View {
            if isRegularLayout, let screen {
                content
                    .modifier(BrowsePanels(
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
            guard let id = state.path.ids.last else { return nil }
            return scope(state: \.path[id: id], action: \.path[id: id])
        }
    }

    extension StoreOf<FavoritesFeature> {
        var visibleFolder: StoreOf<BrowseFeature>? {
            guard let id = state.path.ids.last else { return nil }
            return scope(state: \.path[id: id], action: \.path[id: id])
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
