import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

private typealias Metrics = APITokensMetrics

/// The form for a new token: name, access as the app's segmented control, how long it lasts as a
/// row of buttons, and the account password when the account has one. An account without a password
/// gets a warning instead, since the server then issues tokens without asking for one.
struct APITokenCreateSheet: View {
    @Bindable var store: StoreOf<APITokensFeature>
    @FocusState private var field: Field?

    private enum Field {
        case name
        case password
    }

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: .space24) {
                DSSheetHeader(
                    icon: IconKit.key,
                    title: L10n.ApiTokens.formTitle,
                    closeAccessibilityLabel: L10n.Common.close
                ) { store.send(.createCancelled) }
                if !store.isPasswordRequired {
                    noPasswordWarning
                }
                LabeledField(L10n.ApiTokens.fieldName) {
                    DSTextField(
                        L10n.ApiTokens.fieldName,
                        text: $store.createName,
                        prompt: Text(L10n.ApiTokens.namePlaceholder),
                        error: store.createNameError
                    )
                    .accessibilityIdentifier(AccessibilityIdentifiers.Settings.apiTokenNameField)
                    .focused($field, equals: .name)
                    .submitLabel(store.isPasswordRequired ? .next : .go)
                    .onSubmit(submitName)
                }
                LabeledField(L10n.ApiTokens.fieldAccess) {
                    DSSegmentedControl(options: APIToken.Scope.allCases, selection: $store.createScope) { $0.title }
                }
                if store.createScope == .write {
                    DSNote(L10n.ApiTokens.scopeWriteWarning, kind: .warning)
                }
                LabeledField(L10n.ApiTokens.fieldExpiry) {
                    DSChoiceChips(
                        APITokensFeature.Expiry.allCases,
                        selected: store.createExpiry,
                        title: \.length,
                        onSelect: { store.createExpiry = $0 }
                    )
                    .dsCard()
                }
                if store.isPasswordRequired {
                    LabeledField(L10n.ApiTokens.fieldPassword, help: L10n.ApiTokens.passwordHint) {
                        DSSecureField(
                            L10n.ApiTokens.fieldPassword,
                            text: $store.createPassword,
                            error: store.dialog?.create?.passwordError
                        )
                        .textContentType(.password)
                        .lastFieldStep(.password, in: $field) { store.send(.createSubmitted) }
                    }
                }
                if let message = store.errorMessage {
                    DSNote(message, kind: .error)
                }
            }
            .padding(.space24)
        } footer: {
            DSSheetFooter {
                Button(L10n.ApiTokens.createSubmit) { store.send(.createSubmitted) }
                    .buttonStyle(.ds(.primary, width: .full, isLoading: store.isWorking))
                    .disabled(!store.isCreateEnabled)
            }
        }
        .interactiveDismissDisabled(store.isWorking)
        .dsDiscardGuard(isDirty: store.isCreateDirty, canSave: store.isCreateEnabled) {
            store.send(.createSubmitted)
        }
        .onAppear { field = .name }
    }

    private func submitName() {
        if store.isPasswordRequired {
            field = .password
        } else {
            store.send(.createSubmitted)
        }
    }

    private var noPasswordWarning: some View {
        DSNote(L10n.ApiTokens.noPasswordWarning, kind: .warning)
    }
}

extension APITokensFeature.Expiry {
    var title: String {
        switch self {
        case .days30: L10n.ApiTokens.expiry30
        case .days90: L10n.ApiTokens.expiry90
        case .year: L10n.ApiTokens.expiryYear
        case .never: L10n.ApiTokens.expiryNever
        }
    }

    var length: String {
        switch self {
        case .days30: DayCount.text(30)
        case .days90: DayCount.text(90)
        case .year: L10n.ApiTokens.lengthYear
        case .never: L10n.ApiTokens.expiryNever
        }
    }
}

extension APIToken.Scope {
    var title: String {
        switch self {
        case .write: L10n.ApiTokens.scopeWrite
        case .read: L10n.ApiTokens.scopeRead
        }
    }

    var chipTone: DSChip.Tone {
        switch self {
        case .write: .green
        case .read: .gray
        }
    }
}

@MainActor
private func createSheetPreview(isPasswordRequired: Bool, configure: (inout APITokensFeature.State) -> Void = { _ in
}) -> some View {
    var state = APITokensFeature.State(
        serverURL: SampleServer.url,
        isPasswordRequired: isPasswordRequired,
        phase: .loaded
    )
    state.dialog = .create(.init(name: "ci runner", scope: .write))
    configure(&state)
    return APITokenCreateSheet(store: Store(initialState: state) { EmptyReducer() })
}

#Preview("With password") { createSheetPreview(isPasswordRequired: true) }
#Preview("No password: warning") { createSheetPreview(isPasswordRequired: false) }
#Preview("Wrong password") {
    createSheetPreview(isPasswordRequired: true) { $0.errorMessage = SampleName.wrongPassword }
}

#Preview("Creating") { createSheetPreview(isPasswordRequired: true) { $0.isWorking = true } }
