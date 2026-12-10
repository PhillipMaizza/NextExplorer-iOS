import AuthFeature
import ComposableArchitecture
import DesignSystem
import SwiftUI

/// The login sheet for adding another server while signed in. On the Mac both the main
/// window and the Settings window host it, and the one that was active when Add Account was
/// chosen shows it, so it never opens behind (or brings forward) the other window.
struct AddAccountSheet: ViewModifier {
    let store: StoreOf<AppFeature>

    #if os(macOS)
        @State private var isSheetOwner = false
    #else
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    private var shouldShowSheet: Bool {
        #if os(macOS)
            isSheetOwner
        #else
            true
        #endif
    }

    private var sheetStore: Binding<StoreOf<LoginFormFeature>?> {
        Binding(
            get: { shouldShowSheet ? store.scope(state: \.addAccount, action: \.addAccount.presented) : nil },
            set: { newValue in
                if newValue == nil, store.addAccount != nil {
                    store.send(.addAccount(.dismiss))
                }
            }
        )
    }

    func body(content: Content) -> some View {
        content
            .sheet(item: sheetStore, onDismiss: { store.send(.addAccountSheetDismissed) }) { addAccountStore in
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
