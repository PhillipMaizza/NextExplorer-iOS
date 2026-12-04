import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

#if os(iOS)
    private enum Metrics {
        static let width: CGFloat = 360
    }

    struct SidebarAccountMenu<Label: View>: View {
        let store: StoreOf<SettingsFeature>
        let revealSettings: () -> Void
        @ViewBuilder let label: () -> Label

        @State private var isPresented = false

        var body: some View {
            Button { isPresented.toggle() } label: {
                label()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Settings.sectionAccounts)
            .accessibilityValue(store.activeAccount.displayName)
            .dsPopover(isPresented: $isPresented, arrowEdge: .bottom) {
                AccountSwitchPanel(
                    store: store,
                    width: Metrics.width,
                    dismissThen: { action in
                        isPresented = false
                        action()
                    },
                    openAccountSettings: {
                        revealSettings()
                        store.send(.accountSettingsTapped)
                    },
                    revealConfirmation: revealSettings
                )
            }
        }
    }
#endif
