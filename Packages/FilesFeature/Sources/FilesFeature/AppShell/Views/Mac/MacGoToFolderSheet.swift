#if os(macOS)
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    struct MacGoToFolderSheet: View {
        @Bindable var store: StoreOf<GoToFolderFeature>
        let onGo: (String) -> Void
        let onCancel: () -> Void
        @FocusState private var isFocused: Bool

        var body: some View {
            FormSheet(
                title: L10n.Menu.goToFolderTitle,
                confirmTitle: L10n.Menu.go,
                isConfirmEnabled: store.isGoEnabled,
                layout: .stacked,
                onCancel: onCancel,
                onConfirm: { onGo(store.path) }
            ) {
                DSTextField(L10n.Menu.goToFolderTitle, text: $store.path, prompt: L10n.Menu.goToFolderPlaceholder)
                    .monospaced()
                    .autocorrectionDisabled()
                    .focused($isFocused)
                    .onSubmit { onGo(store.path) }
            }
            .task { isFocused = true }
        }
    }

    #Preview {
        MacGoToFolderSheet(
            store: Store(initialState: GoToFolderFeature.State()) { GoToFolderFeature() },
            onGo: { _ in },
            onCancel: {}
        )
    }
#endif
