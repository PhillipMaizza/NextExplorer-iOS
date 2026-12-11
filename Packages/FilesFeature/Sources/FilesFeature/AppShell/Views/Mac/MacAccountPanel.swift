#if os(macOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import SwiftUI

    private enum Metrics {
        static let width: CGFloat = 320
        static let fullBottomInset: CGFloat = .size72
        static let railLeadingInset: CGFloat = SidebarRail.width - .space8
    }

    struct MacAccountPanel: View {
        let store: StoreOf<SettingsFeature>
        let close: () -> Void
        @Environment(\.openSettings) private var openSettings
        @AppStorage(AppStorageKeys.macSettingsPane) private var settingsPane = SettingsCategory.appearance

        var body: some View {
            AccountSwitchPanel(
                store: store,
                width: Metrics.width,
                dismissThen: { action in
                    close()
                    action()
                },
                openAccountSettings: {
                    settingsPane = .accounts
                    openSettings()
                }
            )
            .background(AccountPanelSurface())
        }

        static func padding(isRail: Bool) -> EdgeInsets {
            isRail
                ? EdgeInsets(top: 0, leading: Metrics.railLeadingInset, bottom: .space12, trailing: 0)
                : EdgeInsets(top: 0, leading: .space16, bottom: Metrics.fullBottomInset, trailing: 0)
        }
    }

    #Preview {
        MacAccountPanel(
            store: Store(initialState: SettingsFeature.State.preview) {
                SettingsFeature()
            } withDependencies: {
                $0.filesClient = .previewValue
            },
            close: {}
        )
    }
#endif
