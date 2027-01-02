import ComposableArchitecture
import DesignSystem
import FilesShared
import FilesSupport
import SampleData
import SwiftUI

struct SharedTabView: View {
    let store: StoreOf<SharedFeature>
    var folders: StoreOf<BrowseTabFeature>?

    var body: some View {
        SharedView(
            store: store,
            isFolderRootVisible: folders?.path.isEmpty ?? true,
            folderStack: SharedFolderStack(folders: folders),
            filePreview: { item, serverURL in
                InspectorPreview.Kind(item).map {
                    AnyView(InspectorPreview(item: item, kind: $0, serverURL: serverURL))
                }
            },
            peek: { request in
                #if os(macOS)
                    MacItemPeek(
                        item: request.item,
                        items: { request.items },
                        isPeeking: request.isPeeking,
                        serverURL: request.serverURL,
                        shouldShowThumbnails: true,
                        showsHiddenFiles: false,
                        size: { $0.isDirectory || $0.size == .zero ? nil : $0.size },
                        onSelect: request.onSelect,
                        showsMore: false,
                        isListFocused: request.isListFocused,
                        more: { _ in EmptyView() }
                    )
                #else
                    EmptyModifier()
                #endif
            }
        )
    }
}

private struct SharedFolderStack: ViewModifier {
    let folders: StoreOf<BrowseTabFeature>?

    func body(content: Content) -> some View {
        if let folders {
            SharedFolderNavigation(store: folders) { content }
        } else {
            NavigationStack { content }
        }
    }
}

private struct SharedFolderNavigation<Root: View>: View {
    @Bindable var store: StoreOf<BrowseTabFeature>
    @ViewBuilder let root: () -> Root

    var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            root()
        } destination: { screen in
            BrowseContentView(store: screen)
                .hidesSystemBackOnMac()
        }
        .platformAccentTint()
        .instantPushOnMac(depth: store.path.count)
        #if os(iOS)
            .modifier(PadFolderInspector(screen: store.pushedFolder))
        #endif
    }
}

#Preview {
    SharedTabView(store: Store(initialState: SharedFeature.State(serverURL: SampleServer.cloudURL)) {
        SharedFeature()
    })
}
