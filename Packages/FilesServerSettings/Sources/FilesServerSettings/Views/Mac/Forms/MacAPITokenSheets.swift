import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

struct RegularAPITokenCreateSheet: View {
    @Bindable var store: StoreOf<APITokensFeature>
    @FocusState private var isNameFocused: Bool

    var body: some View {
        FormSheet(
            title: L10n.ApiTokens.formTitle,
            confirmTitle: L10n.ApiTokens.createSubmit,
            isConfirmEnabled: store.isCreateEnabled,
            phase: FormSheetPhase(isWorking: store.isWorking),
            errorMessage: store.errorMessage,
            onCancel: { store.send(.createCancelled) },
            onConfirm: { store.send(.createSubmitted) }
        ) {
            if !store.isPasswordRequired {
                DSNote(L10n.ApiTokens.noPasswordWarning, kind: .warning)
            }
            FormSheetRow(L10n.ApiTokens.fieldName) {
                DSTextField(
                    L10n.ApiTokens.fieldName,
                    text: $store.createName,
                    prompt: Text(L10n.ApiTokens.namePlaceholder),
                    focused: $isNameFocused
                )
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.apiTokenNameField)
            }
            FormSheetRow(L10n.ApiTokens.fieldAccess) {
                DSSegmentedControl(
                    L10n.ApiTokens.fieldAccess,
                    options: APIToken.Scope.allCases,
                    selection: $store.createScope,
                    isFullWidth: true
                ) { $0.title }
            }
            FormSheetRow(L10n.ApiTokens.fieldExpiry) {
                let expiry = store.createExpiry
                DSPopup(
                    L10n.ApiTokens.fieldExpiry,
                    valueLabel: expiry.title,
                    selection: $store.createExpiry,
                    shouldFillWidth: true
                ) {
                    ForEach(APITokensFeature.Expiry.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .popupsMatchFields()
            }
            if store.isPasswordRequired {
                FormSheetRow(L10n.Common.password, help: L10n.ApiTokens.passwordHint) {
                    DSSecureField(
                        L10n.Common.password,
                        text: $store.createPassword,
                        error: store.dialog?.create?.passwordError
                    )
                }
            }
        }
        .interactiveDismissDisabled(store.isCreateDirty || store.isWorking)
        .task { isNameFocused = true }
    }
}

struct RegularAPITokenRenameSheet: View {
    @Bindable var store: StoreOf<APITokensFeature>

    var body: some View {
        FormSheet(
            title: L10n.ApiTokens.renameTitle,
            confirmTitle: L10n.ApiTokens.renameSave,
            isConfirmEnabled: store.isRenameEnabled,
            phase: FormSheetPhase(isWorking: store.isWorking),
            errorMessage: store.errorMessage,
            onCancel: { store.send(.renameCancelled) },
            onConfirm: { store.send(.renameSubmitted) }
        ) {
            FormSheetRow(L10n.ApiTokens.fieldName) {
                DSTextField(
                    L10n.ApiTokens.fieldName,
                    text: $store.renameName
                )
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.apiTokenNameField)
            }
        }
    }
}

struct RegularAPITokenIssuedSheet: View {
    let issued: IssuedAPIToken
    let onDone: () -> Void

    var body: some View {
        FormSheet(
            title: L10n.ApiTokens.issuedTitle,
            message: L10n.ApiTokens.issuedIntro,
            confirmTitle: L10n.ApiTokens.issuedDone,
            cancelTitle: nil,
            onCancel: {},
            onConfirm: onDone
        ) {
            CopyField(
                issued.secret,
                copyLabel: L10n.ApiTokens.copyToken,
                copiedLabel: L10n.ApiTokens.copiedToken
            ) { PlatformPasteboard.copySecret(issued.secret) }
        }
        .interactiveDismissDisabled()
    }
}

extension View {
    func macAPITokenSheets(_ store: StoreOf<APITokensFeature>) -> some View {
        sheet(isPresented: .shown(store.dialog?.create != nil, onDismiss: { store.send(.createCancelled) })) {
            RegularAPITokenCreateSheet(store: store)
        }
        .sheet(isPresented: .shown(store.dialog?.rename != nil, onDismiss: { store.send(.renameCancelled) })) {
            RegularAPITokenRenameSheet(store: store)
        }
        .sheet(item: .constant(store.dialog?.issued)) { issued in
            RegularAPITokenIssuedSheet(issued: issued) { store.send(.issuedDismissed) }
        }
        .sheet(item: .constant(store.dialog?.revoke)) { token in
            AlertDialog(
                icon: .delete,
                title: L10n.ApiTokens.revokeTitle,
                message: L10n.ApiTokens.revokeMessage(token.name),
                confirmTitle: L10n.ApiTokens.revokeConfirm,
                cancelTitle: L10n.Dialog.keepToken,
                onConfirm: { store.send(.revokeConfirmed) },
                onCancel: { store.send(.revokeCancelled) }
            )
        }
    }
}

private enum PreviewFixtures {
    static let serverURL = SampleServer.url
    static let token = APIToken(
        id: "t2",
        name: "home automation",
        scope: .write,
        createdAt: "2026-11-10T07:00:00.000Z"
    )

    @MainActor
    static func store(
        isPasswordRequired: Bool = true,
        _ edit: (inout APITokensFeature.State) -> Void
    ) -> StoreOf<APITokensFeature> {
        var state = APITokensFeature.State(
            serverURL: serverURL,
            isPasswordRequired: isPasswordRequired,
            phase: .loaded,
            tokens: [token]
        )
        edit(&state)
        return Store(initialState: state) { EmptyReducer<APITokensFeature.State, APITokensFeature.Action>() }
    }
}

#Preview("New token") {
    RegularAPITokenCreateSheet(store: PreviewFixtures.store { $0.dialog = .create(.init(name: "home automation")) })
}

#Preview("New token, no password") {
    RegularAPITokenCreateSheet(store: PreviewFixtures.store(isPasswordRequired: false) {
        $0.dialog = .create(.init(name: "home automation"))
    })
}

#Preview("New token, wrong password") {
    RegularAPITokenCreateSheet(store: PreviewFixtures.store {
        $0.dialog = .create(.init(name: "home automation"))
        $0.errorMessage = SampleName.wrongPassword
    })
}

#Preview("Rename") {
    RegularAPITokenRenameSheet(store: PreviewFixtures.store { $0.dialog = .rename(.init(
        id: PreviewFixtures.token.id,
        name: PreviewFixtures.token.name
    )) })
}

#Preview("Secret") {
    RegularAPITokenIssuedSheet(issued: IssuedAPIToken(
        token: PreviewFixtures.token,
        secret: "nxt_0123456789abcdef.0123456789abcdef0123456789abcdef"
    )) {}
}
