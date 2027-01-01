import AuthFeature
import ComposableArchitecture
import DesignSystem
import SwiftUI

/// The login sheet for adding another server while signed in. On the Mac both the main
/// window and the Settings window host it, and the one that was active when Add Account was
/// chosen shows it, so it never opens behind (or brings forward) the other window.
struct AddAccountSheet: ViewModifier {
    @Bindable var store: StoreOf<AppFeature>

    #if os(macOS)
        @State private var isSheetOwner = false
    #else
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    private var addAccountStore: Binding<StoreOf<LoginFormFeature>?> {
        #if os(macOS)
            if isSheetOwner {
                return $store.scope(state: \.addAccount, action: \.addAccount)
            }
            return .constant(nil)
        #else
            $store.scope(state: \.addAccount, action: \.addAccount)
        #endif
    }

    func body(content: Content) -> some View {
        content
            .sheet(item: addAccountStore, onDismiss: { store.send(.addAccountSheetDismissed) }) { addAccountStore in
                LoginFormView(
                    store: addAccountStore,
                    shouldAutoFocus: true,
                    presentation: .addAccount(onClose: { store.send(.addAccount(.dismiss)) })
                )
                #if os(iOS)
                .environment(\.horizontalSizeClass, horizontalSizeClass)
                #endif
            }
        #if os(macOS)
            .onWindowPromptChange(for: AddAccountSheet.self, of: store.addAccount != nil) { _, isOwner in
                isSheetOwner = isOwner
            }
        #endif
    }
}

#Preview("Add account") {
    Color.clear
        .previewCanvas(.sheet)
        .modifier(AddAccountSheet(store: .previewSignedIn(addAccount: true)))
}
