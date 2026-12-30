#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import FilesTransfers
    import SwiftUI

    struct PadBrowseChrome: ViewModifier {
        let store: StoreOf<BrowseFeature>
        @Binding var shareTarget: FileItem?
        let uploads: Binding<UploadPicker?>
        let isGrid: Bool
        @Environment(\.isRegularLayout) private var isRegularLayout

        func body(content: Content) -> some View {
            content
                .paneContentInset()
                .toolbarBackground(isRegularLayout ? .hidden : .automatic, for: .navigationBar)
                .navigationBarBackButtonHidden(isRegularLayout && store.isSelecting)
                .toolbar {
                    if isRegularLayout {
                        RegularBrowseToolbar(
                            store: store,
                            uploads: uploads,
                            isGrid: isGrid
                        )
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: .zero) {
                    if isRegularLayout, store.isSelecting, store.hasSelectionOnScreen {
                        BrowseSelectionBar(store: store) { shareTarget = $0 }
                    }
                }
                .animation(DSMotion.selectModeStep, value: store.isSelecting && store.hasSelectionOnScreen)
        }
    }
#endif
