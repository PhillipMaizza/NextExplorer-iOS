import CoreModels
import DesignSystem
import Localization
import SwiftUI

public struct MoreMenuItems: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let select = MoreMenuItems(rawValue: 1 << 0)
    public static let sort = MoreMenuItems(rawValue: 1 << 1)
    public static let viewMode = MoreMenuItems(rawValue: 1 << 2)
    public static let clipboard = MoreMenuItems(rawValue: 1 << 3)
    public static let launchFolder = MoreMenuItems(rawValue: 1 << 4)
}

#if os(iOS)
    public struct SelectSortState {
        let isSelecting: Bool
        let isAllSelected: Bool
        let menuItems: MoreMenuItems
        var isGridView = false

        public init(isSelecting: Bool, isAllSelected: Bool, menuItems: MoreMenuItems, isGridView: Bool = false) {
            self.isSelecting = isSelecting
            self.isAllSelected = isAllSelected
            self.menuItems = menuItems
            self.isGridView = isGridView
        }
    }

    public struct SelectSortActions {
        let toggleSelectMode: () -> Void
        let toggleSelectAll: () -> Void
        var toggleViewMode: () -> Void = {}
        var trash: (() -> Void)?

        public init(
            toggleSelectMode: @escaping () -> Void,
            toggleSelectAll: @escaping () -> Void,
            toggleViewMode: @escaping () -> Void = {},
            trash: (() -> Void)? = nil
        ) {
            self.toggleSelectMode = toggleSelectMode
            self.toggleSelectAll = toggleSelectAll
            self.toggleViewMode = toggleViewMode
            self.trash = trash
        }
    }

    @MainActor
    @ToolbarContentBuilder
    public func selectSortToolbar(
        _ state: SelectSortState,
        actions: SelectSortActions,
        @ViewBuilder extraMenuItems: () -> some View = { EmptyView() },
        @ViewBuilder clipboardMenu: () -> some View = { EmptyView() },
        @ViewBuilder sortMenu: () -> some View
    ) -> some ToolbarContent {
        if state.isSelecting {
            ToolbarItem(placement: .topBarLeading) {
                Button(
                    state.isAllSelected ? L10n.Select.deselectAll : L10n.Select.selectAll,
                    action: actions.toggleSelectAll
                )
                .fixedSize()
                .padding(.horizontal, .space8)
                .buttonStyle(DSPressableButtonStyle())
            }
            ToolbarItem(placement: .primaryAction) {
                SelectModeCancelButton(action: actions.toggleSelectMode)
            }
        } else {
            leadingTools(state, actions: actions)
            if !state.menuItems.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    moreMenu(
                        state,
                        actions: actions,
                        extraMenuItems: extraMenuItems,
                        clipboardMenu: clipboardMenu,
                        sortMenu: sortMenu
                    )
                }
            }
        }
    }

    @MainActor
    @ToolbarContentBuilder
    private func leadingTools(_ state: SelectSortState, actions: SelectSortActions) -> some ToolbarContent {
        if let trash = actions.trash {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: trash) {
                    IconKit.delete.foregroundStyle(Color.primaryDS)
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabelWithTooltip(L10n.Trash.title)
                .accessibilityIdentifier(AccessibilityIdentifiers.Browse.trashButton)
            }
            if #available(iOS 26.0, *) {
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
            }
        }
        if state.isGridView, state.menuItems.contains(.viewMode) {
            ToolbarItem(placement: .topBarTrailing) {
                GridSettingsButton()
            }
            if #available(iOS 26.0, *) {
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
            }
        }
    }

    @MainActor
    private func moreMenu(
        _ state: SelectSortState,
        actions: SelectSortActions,
        @ViewBuilder extraMenuItems: () -> some View,
        @ViewBuilder clipboardMenu: () -> some View,
        @ViewBuilder sortMenu: () -> some View
    ) -> some View {
        Menu {
            if state.menuItems.contains(.clipboard) {
                clipboardMenu()
            }
            if state.menuItems.contains(.select) {
                Button {
                    let toggleSelectMode = actions.toggleSelectMode
                    Task {
                        try? await DSMotion.waitForStep(DSMotion.menuCloseDuration)
                        toggleSelectMode()
                    }
                } label: {
                    Label { Text(L10n.Common.select) } icon: { IconKit.select }
                }
            }
            if state.menuItems.contains(.sort) {
                sortMenu()
            }
            if state.menuItems.contains(.viewMode) {
                Button(action: actions.toggleViewMode) {
                    Label {
                        Text(state.isGridView ? L10n.Select.listView : L10n.Select.gridView)
                    } icon: {
                        state.isGridView ? IconKit.listBullet : IconKit.squareGrid
                    }
                }
            }
            extraMenuItems()
        } label: {
            IconKit.moreOptions.foregroundStyle(Color.primaryDS)
        }
        .tint(Color.primaryDS)
        .accessibilityLabelWithTooltip(L10n.Common.more)
        .accessibilityIdentifier(AccessibilityIdentifiers.Browse.moreMenu)
    }
#endif

/// Cancel while selecting: hides the circles first through the screen's `selectModeChrome`, then
/// ends select mode; with no chrome around it, it ends select mode at once.
private struct SelectModeCancelButton: View {
    let action: () -> Void
    @Environment(\.leaveSelectMode) private var leaveSelectMode

    var body: some View {
        Button(L10n.Common.cancel) {
            if let leaveSelectMode {
                leaveSelectMode { action() }
            } else {
                action()
            }
        }
        .padding(.horizontal, .space8)
        .buttonStyle(DSPressableButtonStyle())
    }
}

#Preview("Cancel") {
    SelectModeCancelButton {}
        .padding(.space16)
}
