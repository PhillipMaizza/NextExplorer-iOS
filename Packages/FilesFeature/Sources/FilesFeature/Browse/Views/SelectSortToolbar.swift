import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct MoreMenuItems: OptionSet {
    let rawValue: Int

    static let select = MoreMenuItems(rawValue: 1 << 0)
    static let sort = MoreMenuItems(rawValue: 1 << 1)
    static let viewMode = MoreMenuItems(rawValue: 1 << 2)
    static let clipboard = MoreMenuItems(rawValue: 1 << 3)
}

/// The "Select / Sort / Grid List" toolbar chrome shared by Browse, Favorites, and Downloads:
/// the ellipsis menu with a "Select" entry, the top left Select All/Deselect All button plus
/// trailing Cancel once selecting, the grid/list toggle, the grid settings button in grid mode, and
/// the Trash button when the caller passes `onTrash`. What differs per screen: the sort menu's actual options, and what
/// shows in the bottom bar while selecting: stays with
/// each caller rather than being forced into this shared shape.
@MainActor
@ToolbarContentBuilder
func selectSortToolbar(
    isSelecting: Bool,
    isAllSelected: Bool,
    menuItems: MoreMenuItems,
    isGridView: Bool,
    onSelectModeToggled: @escaping () -> Void,
    onSelectAllToggled: @escaping () -> Void,
    onCancel: @escaping () -> Void,
    onToggleViewMode: @escaping () -> Void,
    onTrash: (() -> Void)? = nil,
    @ViewBuilder extraMenuItems: () -> some View = { EmptyView() },
    @ViewBuilder clipboardMenu: () -> some View = { EmptyView() },
    @ViewBuilder sortMenu: () -> some View
) -> some ToolbarContent {
    #if os(macOS)
        // Mac file lists are tables that select natively, so there is no select mode and
        // no view toggle; the toolbar keeps only sort.
        ToolbarItemGroup(placement: .navigation) {
            sortMenu()
                .labelStyle(.iconOnly)
        }
    #else
        if isSelecting {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: onSelectAllToggled) {
                    IconKit.selectAll
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabelWithTooltip(isAllSelected ? L10n.Select.deselectAll : L10n.Select.selectAll)
            }
            ToolbarItem(placement: .primaryAction) {
                SelectModeCancelButton(action: onCancel)
            }
        } else {
            if let onTrash {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onTrash) {
                        IconKit.delete
                    }
                    .buttonStyle(DSPressableButtonStyle())
                    .accessibilityLabelWithTooltip(L10n.Trash.title)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Browse.trashButton)
                }
                if #available(iOS 26.0, *) {
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                }
            }
            if isGridView, menuItems.contains(.viewMode) {
                ToolbarItem(placement: .topBarTrailing) {
                    GridSettingsButton()
                }
                if #available(iOS 26.0, *) {
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                }
            }
            if !menuItems.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if menuItems.contains(.clipboard) {
                            clipboardMenu()
                        }
                        if menuItems.contains(.select) {
                            Button {
                                // Select mode swaps this menu's button for Cancel, so it waits for the
                                // menu to close into its button first; swapped at once, the menu popped off.
                                Task {
                                    try? await DSMotion.waitForStep(DSMotion.menuCloseDuration)
                                    onSelectModeToggled()
                                }
                            } label: {
                                Label { Text(L10n.Common.select) } icon: { IconKit.select }
                            }
                        }
                        if menuItems.contains(.sort) {
                            sortMenu()
                        }
                        if menuItems.contains(.viewMode) {
                            Button(action: onToggleViewMode) {
                                Label {
                                    Text(isGridView ? L10n.Select.listView : L10n.Select.gridView)
                                } icon: {
                                    isGridView ? IconKit.listBullet : IconKit.squareGrid
                                }
                            }
                        }
                        extraMenuItems()
                    } label: {
                        IconKit.moreOptions.foregroundStyle(Color.primaryDS)
                    }
                    // Menu glyphs follow the tint: primary like the system's own menus, not the accent.
                    .tint(Color.primaryDS)
                    .accessibilityLabelWithTooltip(L10n.Common.more)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Browse.moreMenu)
                }
            }
        }
    #endif
}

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
        .buttonStyle(DSPressableButtonStyle())
    }
}

#Preview("Cancel") {
    SelectModeCancelButton {}
        .padding(.space16)
}
