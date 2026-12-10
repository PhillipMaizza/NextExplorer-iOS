#if os(iOS)
    import DesignSystem
    import SwiftUI

    struct PadSelectChrome<Bar: View, SortControl: View>: ViewModifier {
        let isSelecting: Bool
        let isAllSelected: Bool
        let canSelect: Bool
        let isBarShown: Bool
        let onToggle: () -> Void
        let onSelectAll: () -> Void
        var grid: PadGridControls<SortControl>?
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
                        if let grid, !isSelecting {
                            PadToolbarSpacer()
                            PadViewModeToolbar(controls: grid)
                        }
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

    extension PadSelectChrome where SortControl == EmptyView {
        init(
            isSelecting: Bool,
            isAllSelected: Bool,
            canSelect: Bool,
            isBarShown: Bool,
            onToggle: @escaping () -> Void,
            onSelectAll: @escaping () -> Void,
            @ViewBuilder bar: @escaping () -> Bar
        ) {
            self.init(
                isSelecting: isSelecting,
                isAllSelected: isAllSelected,
                canSelect: canSelect,
                isBarShown: isBarShown,
                onToggle: onToggle,
                onSelectAll: onSelectAll,
                grid: nil,
                bar: bar
            )
        }
    }
#endif
