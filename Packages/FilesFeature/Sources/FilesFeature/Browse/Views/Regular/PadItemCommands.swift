#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import SwiftUI

    struct PadItemCommands: ViewModifier {
        let store: StoreOf<BrowseFeature>
        var cursorID: FileItem.ID?
        let onOpen: (FileItem) -> Void

        func body(content: Content) -> some View {
            content.focusedSceneValue(\.padItemActions, actions)
        }

        private var actions: PadItemActions {
            let item = store.state.commandItem(at: cursorID)
            let available = item.map { store.state.actions(for: $0) }
            return PadItemActions(
                getInfo: { getInfo(item) },
                open: item.map { item in { onOpen(item) } },
                rename: item.flatMap { item in
                    available?.canRename == true ? { store.send(.renameButtonTapped(item)) } : nil
                },
                duplicate: item.flatMap { item in
                    available?.canDuplicate == true ? { duplicate(item) } : nil
                },
                copyPath: item.map { item in { PlatformPasteboard.copy(item.id) } }
            )
        }

        private func getInfo(_ item: FileItem?) {
            guard let item else {
                store.send(.infoSelectionButtonTapped)
                return
            }
            store.send(.inspector(store.infoItem?.id == item.id ? .infoDismissed : .infoButtonTapped(item)))
        }

        private func duplicate(_ item: FileItem) {
            store.send(.tableSelectionChanged([item.id]))
            store.send(.duplicateSelectionButtonTapped, animation: DSMotion.listDiff)
        }
    }
#endif
