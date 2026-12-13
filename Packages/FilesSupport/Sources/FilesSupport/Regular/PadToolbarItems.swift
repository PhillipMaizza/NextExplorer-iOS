#if os(iOS)
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    public struct PadToolbarSpacer: ToolbarContent {
        public init(placement: ToolbarItemPlacement = .topBarTrailing) {
            self.placement = placement
        }

        var placement: ToolbarItemPlacement = .topBarTrailing

        public var body: some ToolbarContent {
            if #available(iOS 26.0, *) {
                ToolbarSpacer(.fixed, placement: placement)
            }
        }
    }

    public struct PadViewModeToolbar<SortControl: View>: ToolbarContent {
        public init(controls: PadGridControls<SortControl>) {
            self.controls = controls
        }

        let controls: PadGridControls<SortControl>

        public var body: some ToolbarContent {
            if controls.isGrid.wrappedValue {
                if let sort = controls.sort {
                    ToolbarItem(placement: .topBarTrailing) {
                        sort
                            .tint(Color.regularChromeText)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    PadGridSettingsButton(onToggle: controls.onToggle)
                        .tint(Color.regularChromeText)
                }
                PadToolbarSpacer()
            }
            ToolbarItem(placement: .topBarTrailing) {
                Picker(selection: controls.isGrid.animation(DSMotion.contentReveal)) {
                    IconKit.listBullet
                        .accessibilityLabel(L10n.Select.listView)
                        .tag(false)
                    IconKit.squareGrid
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

    public struct PadSelectToolbar: ToolbarContent {
        public init(
            isSelecting: Bool,
            isAllSelected: Bool,
            canSelect: Bool,
            onToggle: @escaping () -> Void,
            onSelectAll: @escaping () -> Void
        ) {
            self.isSelecting = isSelecting

            self.isAllSelected = isAllSelected

            self.canSelect = canSelect

            self.onToggle = onToggle

            self.onSelectAll = onSelectAll
        }

        let isSelecting: Bool
        let isAllSelected: Bool
        let canSelect: Bool
        let onToggle: () -> Void
        let onSelectAll: () -> Void

        public var body: some ToolbarContent {
            if isSelecting {
                ToolbarItem(placement: .topBarLeading) {
                    Button(isAllSelected ? L10n.Select.deselectAll : L10n.Select.selectAll, action: onSelectAll)
                        .tint(Color.regularChromeText)
                }
                PadToolbarSpacer(placement: .confirmationAction)
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.Common.done, action: onToggle)
                }
            } else if canSelect {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.Common.select, action: onToggle)
                        .tint(Color.regularChromeText)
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
                    Button(action: toggle.onToggle) { IconKit.inspectorToggle }
                        .accessibilityLabel(toggle.isOpen ? L10n.Menu.hideInspector : L10n.Browse.actionGetInfo)
                        .tint(toggle.isOpen ? Color.accent : Color.regularChromeText)
                }
            }
        }
    }
#endif
