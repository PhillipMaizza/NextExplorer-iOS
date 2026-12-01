#if os(iOS)
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct PadToolbarSpacer: ToolbarContent {
        var placement: ToolbarItemPlacement = .topBarTrailing

        var body: some ToolbarContent {
            if #available(iOS 26.0, *) {
                ToolbarSpacer(.fixed, placement: placement)
            }
        }
    }

    struct PadViewModeToolbar<SortControl: View>: ToolbarContent {
        let controls: PadGridControls<SortControl>

        var body: some ToolbarContent {
            if controls.isGrid.wrappedValue {
                if let sort = controls.sort {
                    ToolbarItem(placement: .topBarTrailing) {
                        sort
                            .tint(Color.macChromeText)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    PadGridSettingsButton(onToggle: controls.onToggle)
                        .tint(Color.macChromeText)
                }
                PadToolbarSpacer()
            }
            ToolbarItem(placement: .topBarTrailing) {
                Picker(selection: controls.isGrid.animation(DSMotion.contentReveal)) {
                    IconKit.macToolbarList
                        .accessibilityLabel(L10n.Select.listView)
                        .tag(false)
                    IconKit.macToolbarGrid
                        .accessibilityLabel(L10n.Select.gridView)
                        .tag(true)
                } label: {
                    Text(controls.isGrid.wrappedValue ? L10n.Select.gridView : L10n.Select.listView)
                }
                .pickerStyle(.segmented)
                .fixedSize()
                .accessibilityIdentifier(AccessibilityIdentifiers.Browse.viewModeSwitch)
            }
        }
    }

    struct PadSelectToolbar: ToolbarContent {
        let isSelecting: Bool
        let isAllSelected: Bool
        let canSelect: Bool
        let onToggle: () -> Void
        let onSelectAll: () -> Void

        var body: some ToolbarContent {
            if isSelecting {
                ToolbarItem(placement: .topBarLeading) {
                    Button(isAllSelected ? L10n.Select.deselectAll : L10n.Select.selectAll, action: onSelectAll)
                        .tint(Color.macChromeText)
                }
                PadToolbarSpacer(placement: .confirmationAction)
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.Common.done, action: onToggle)
                }
            } else if canSelect {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.Common.select, action: onToggle)
                        .tint(Color.macChromeText)
                }
            }
        }
    }

    struct PadInspectorToolbar: ToolbarContent {
        let toggle: InspectorToggle

        var body: some ToolbarContent {
            if toggle.isShown {
                PadToolbarSpacer()
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: toggle.onToggle) {
                        Label {
                            Text(toggle.isOpen ? L10n.Menu.hideInspector : L10n.Browse.actionGetInfo)
                        } icon: {
                            IconKit.macToolbarInspector
                        }
                    }
                    .tint(toggle.isOpen ? Color.accent : Color.macChromeText)
                }
            }
        }
    }
#endif
