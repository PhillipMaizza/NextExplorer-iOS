import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct RequireSignInView: View {
    @Bindable var store: StoreOf<SettingsFeature>

    private var requireSignIn: RequireSignIn? {
        store.requireSignIn
    }

    var body: some View {
        DSGroupedList {
            Section {
                DSToggleRow(
                    title: L10n.RequireSignIn.toggle,
                    icon: IconKit.shield,
                    isOn: $store.isRequiringSignIn.sending(\.security.requireSignInToggled)
                )
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.requireSignInToggle)
            } footer: {
                Text(L10n.RequireSignIn.footer)
                    .type(.body3(.regular), style: .tertiary)
                    .listFooterEdge()
            }
            .listRowBackground(Color.backgroundSecondary)

            if let requireSignIn {
                Section {
                    ForEach(RequireSignIn.LockAfter.allCases, id: \.self) { lockAfter in
                        DSRadioRow(
                            title: lockAfter.title,
                            verticalPadding: .space4,
                            isSelected: lockAfter == requireSignIn.lockAfter
                        ) {
                            store.send(.security(.lockAfterChanged(lockAfter)))
                        }
                    }
                } header: {
                    SettingsSectionHeader(L10n.RequireSignIn.sectionLock)
                }
                .listRowBackground(Color.backgroundSecondary)

                Section {
                    DSToggleRow(
                        title: L10n.RequireSignIn.keepOfflineFiles,
                        icon: IconKit.availableOffline,
                        isOn: $store.shouldKeepOfflineFiles.sending(\.security.shouldKeepOfflineFilesChanged)
                    )
                } footer: {
                    Text(L10n.RequireSignIn.keepOfflineFilesFooter)
                        .type(.body3(.regular), style: .tertiary)
                        .listFooterEdge()
                }
                .listRowBackground(Color.backgroundSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .backgroundGradient(bottomEdge: .faded)
        .navigationTitle(L10n.RequireSignIn.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .hapticFeedback(.selection, trigger: requireSignIn)
        .animation(DSMotion.disclosure, value: requireSignIn != nil)
    }
}

#Preview("Off") {
    NavigationStack {
        RequireSignInView(store: Store(initialState: .preview) { SettingsFeature() })
    }
}

#Preview("On") {
    NavigationStack {
        RequireSignInView(store: Store(initialState: .previewRequiringSignIn) { SettingsFeature() })
    }
}
