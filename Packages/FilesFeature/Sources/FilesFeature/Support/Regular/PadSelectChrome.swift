#if os(iOS)
    import DesignSystem
    import SwiftUI

    struct PadSelectChrome<Bar: View>: ViewModifier {
        let isSelecting: Bool
        let isAllSelected: Bool
        let canSelect: Bool
        let isBarShown: Bool
        let onToggle: () -> Void
        let onSelectAll: () -> Void
        @ViewBuilder let bar: () -> Bar
        @Environment(\.isRegularLayout) private var isRegularLayout

        func body(content: Content) -> some View {
            content
                .toolbarBackground(isRegularLayout ? .hidden : .automatic, for: .navigationBar)
                .toolbar {
                    if isRegularLayout {
                        PadSelectToolbar(
                            isSelecting: isSelecting,
                            isAllSelected: isAllSelected,
                            canSelect: canSelect,
                            onToggle: onToggle,
                            onSelectAll: onSelectAll
                        )
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: .zero) {
                    if isRegularLayout, isBarShown {
                        PadSelectionBar { bar() }
                    }
                }
                .animation(DSMotion.selectModeStep, value: isBarShown)
        }
    }
#endif
