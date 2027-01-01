#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import SampleData
    import SwiftUI

    /// The Settings screens for the Mac's own Settings window (⌘,), drawn as native grouped
    /// forms. The sidebar has no Settings section on the Mac.
    public struct MacSettingsContent: View {
        let store: StoreOf<SettingsFeature>

        public init(store: StoreOf<SettingsFeature>) {
            self.store = store
        }

        public var body: some View {
            SettingsView(store: store)
                .groupedListUsesNativeForm()
        }
    }

    #Preview {
        MacSettingsContent(
            store: Store(initialState: SettingsFeature.State(
                serverURL: SampleServer.cloudURL,
                user: User.previewAdmin
            )) { SettingsFeature() } withDependencies: { $0.filesClient = .previewValue }
        )
        .previewCanvas(.settingsWindow)
    }
#endif
