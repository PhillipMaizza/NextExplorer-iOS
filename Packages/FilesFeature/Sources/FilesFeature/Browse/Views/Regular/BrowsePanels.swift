import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import SwiftUI

struct BrowsePanels: ViewModifier {
    let store: StoreOf<BrowseFeature>
    @Binding var isPeeking: Bool
    @Binding var shareTarget: FileItem?
    let onOpen: (FileItem) -> Void

    @Environment(\.isRegularLayout) private var isRegularLayout

    func body(content: Content) -> some View {
        if isRegularLayout {
            panels(content)
        } else {
            content
        }
    }

    private func panels(_ content: Content) -> some View {
        content
            .modifier(BrowseInspector(
                screen: store,
                versions: versionsStore,
                onOpen: onOpen,
                onShare: { shareTarget = $0 },
                more: moreMenu
            ))
        #if os(macOS)
            .modifier(MacPeekOverlay(
                store: store,
                isPeeking: $isPeeking,
                onOpen: onOpen,
                onShare: { shareTarget = $0 },
                more: moreMenu
            ))
        #endif
            .modifier(RegularVersionsDialogs(store: versionsStore))
            .task(id: versionsTarget?.id) {
                guard let item = versionsTarget else { return }
                await versionsStore.send(.loadRequested(
                    item: item,
                    serverURL: store.serverURL,
                    account: store.cacheScope,
                    settle: InspectorMetrics.followDelay
                )).finish()
            }
    }

    private var versionsStore: StoreOf<VersionsFeature> {
        store.scope(state: \.inspectorVersions, action: \.inspectorVersions)
    }

    private var versionsTarget: FileItem? {
        if let item = store.infoItem {
            return item.isDirectory ? nil : item
        }
        #if os(macOS)
            let selected = store.state.selectedItems
            guard selected.count == 1, let item = selected.first, !item.isDirectory else { return nil }
            return item
        #else
            return nil
        #endif
    }

    private func moreMenu(for item: FileItem) -> some View {
        InspectorMoreMenu(store: store, item: item) { store.send(.inspectorToastRaised(.failure($0))) }
    }
}

extension StoreOf<BrowseFeature> {
    var inspectorToggle: InspectorToggle {
        let isOpen = state.isInspectorOpen
        return InspectorToggle(
            isShown: !state.isSelecting && (isOpen || state.isSearching || !state.directoryPath.isEmpty),
            isOpen: isOpen
        ) { [self] in
            send(isOpen ? .inspector(.infoDismissed) : .infoSelectionButtonTapped)
        }
    }
}
