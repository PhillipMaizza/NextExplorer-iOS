#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import FilesSupport
    import SwiftUI

    struct SharedDetailPresentation: ViewModifier {
        @Bindable var store: StoreOf<SharedFeature>
        @Binding var toast: DSToastMessage?
        var isRootVisible = true
        let filePreview: SharedFilePreview
        @Environment(\.isRegularLayout) private var isRegularLayout

        private var detailBinding: Binding<SharedFeature.Detail?> {
            Binding(
                get: { isRegularLayout ? nil : store.detail },
                set: { newValue in
                    if newValue == nil, store.detail != nil {
                        store.send(.detailDismissed)
                    }
                }
            )
        }

        private var inspectedItem: SharedFeature.Item? {
            store.detail.flatMap { store.state.item(for: $0) }
        }

        func body(content: Content) -> some View {
            if isRegularLayout {
                let item = inspectedItem
                content
                    .inspectorPane(isOpen: isRootVisible && item != nil, onClose: { store.send(.detailDismissed) }) {
                        if let item, let detail = store.detail {
                            SharedInspector(
                                store: store,
                                segment: detail.segment,
                                item: item,
                                selectedShareID: detail.pushedShareID,
                                onSelectShare: { store.send(.detailShareSelected($0)) },
                                onOpen: { store.send(.openButtonTapped($0)) },
                                filePreview: filePreview,
                                onToast: { toast = $0 }
                            )
                        }
                    }
                    .modifier(SharedActionPresentations(store: store, toast: $toast))
            } else {
                content
                    .sheet(item: detailBinding) { detail in
                        SharedDetailSheet(store: store, presented: detail)
                    }
                    .sharedActionToast(store: store, toast: $toast, isActive: store.detail == nil)
            }
        }
    }
#endif
