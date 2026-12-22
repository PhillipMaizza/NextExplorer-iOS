import ComposableArchitecture
import DesignSystem
import Localization
import SampleData
import SwiftUI

struct APITokenRenameSheet: View {
    @Bindable var store: StoreOf<APITokensFeature>
    @FocusState private var isNameFocused: Bool

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction, isResizable: false) {
            VStack(alignment: .leading, spacing: .space24) {
                DSSheetHeader(
                    icon: IconKit.rename,
                    title: L10n.ApiTokens.renameTitle,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: { store.send(.renameCancelled) }
                )
                DSTextField(L10n.ApiTokens.fieldName, text: $store.renameName, focused: $isNameFocused)
                    .submitLabel(.done)
                    .onSubmit { store.send(.renameSubmitted) }
                if let message = store.errorMessage {
                    DSNote(message, kind: .error)
                }
                Button(L10n.ApiTokens.renameSave) {
                    store.send(.renameSubmitted)
                }
                .buttonStyle(.ds(.primary, width: .full, isLoading: store.isWorking))
                .disabled(!store.isRenameEnabled)
            }
            .padding(.space24)
        }
        .task { isNameFocused = true }
    }
}

#Preview("Rename token") {
    Color.clear.sheet(isPresented: .constant(true)) {
        APITokenRenameSheet(
            store: Store(initialState: APITokensFeature.State(serverURL: SampleServer.url, phase: .loaded)) {
                APITokensFeature()
            }
        )
    }
}
