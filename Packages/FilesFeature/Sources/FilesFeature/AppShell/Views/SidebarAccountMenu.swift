import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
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

        var body: some View {
            Button { store.send(.account(.accountPanelChanged(.accounts))) } label: {
                label()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Settings.sectionAccounts)
            .accessibilityValue(store.activeAccount.displayName)
            .dsPopover(isPresented: isPresented, arrowEdge: .bottom) {
                AccountSwitchPanel(
                    store: store,
                    width: Metrics.width,
                    dismissThen: { action in
                        store.send(.account(.accountPanelChanged(.closed)))
                        action()
                    },
                    openAccountSettings: {
                        revealSettings()
                        store.send(.accountSettingsButtonTapped)
                    },
                    revealConfirmation: revealSettings
                )
            }
        }

        private var isPresented: Binding<Bool> {
            Binding(
                get: { store.account.accountPanel.isOpen },
                set: { store.send(.account(.accountPanelChanged($0 ? .accounts : .closed))) }
            )
        }
    }
#endif
