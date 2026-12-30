#if os(iOS)
    import DesignSystem
    import SwiftUI

    public struct PadSelectChrome<Bar: View, SortControl: View>: ViewModifier {
        let isSelecting: Bool
        let isAllSelected: Bool
        let canSelect: Bool
        let isBarShown: Bool
        let onToggle: () -> Void
        let onSelectAll: () -> Void
        var grid: PadGridControls<SortControl>?
        @ViewBuilder let bar: () -> Bar

        public init(
            isSelecting: Bool,
            isAllSelected: Bool,
            canSelect: Bool,
            isBarShown: Bool,
            onToggle: @escaping () -> Void,
            onSelectAll: @escaping () -> Void,
            grid: PadGridControls<SortControl>? = nil,
            @ViewBuilder bar: @escaping () -> Bar
        ) {
            self.isSelecting = isSelecting
            self.isAllSelected = isAllSelected
            self.canSelect = canSelect
            self.isBarShown = isBarShown
            self.onToggle = onToggle
            self.onSelectAll = onSelectAll
            self.grid = grid
            self.bar = bar
        }

        @Environment(\.isRegularLayout) private var isRegularLayout

        public func body(content: Content) -> some View {
            content
                .toolbarBackground(isRegularLayout ? .hidden : .automatic, for: .navigationBar)
                .toolbar {
                    if isRegularLayout {
                        PadSelectToolbar(
                            isSelecting: isSelecting,
                            isAllSelected: isAllSelected,
                            canSelect: canSelect && grid == nil,
                            onToggle: onToggle,
                            onSelectAll: onSelectAll
                        )
                        if let grid, !isSelecting {
                            PadToolbarSpacer()
                            PadMoreToolbar(controls: grid, onSelect: canSelect ? onToggle : nil)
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

    public extension PadSelectChrome where SortControl == EmptyView {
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
