#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    struct CreateShareForm: View {
        @Bindable var store: StoreOf<CreateShareLinkFeature>

        var body: some View {
            ScrollViewReader { proxy in
                DSGroupedList {
                    if let errorMessage = store.errorMessage ?? store.usersPhase.errorMessage {
                        Section { DSNote(errorMessage, kind: .error).clearRow() }
                    }
                    labelSection
                    audienceSection
                    accessSection
                    if store.target == .anyone {
                        passwordSection
                            .id(EditShareFeature.FieldError.passwordRequired)
                    }
                    expirySection
                        .id(EditShareFeature.FieldError.pastExpiration)
                }
                .onChange(of: store.refusedSubmits) {
                    withAnimation(DSMotion.stateFade) { proxy.scrollTo(store.fieldError, anchor: .center) }
                }
            }
            .sharedSheetList()
            .animation(DSMotion.stateFade, value: store.accessChoice)
            .animation(DSMotion.stateFade, value: store.isPasswordEnabled)
            .animation(DSMotion.stateFade, value: store.isExpiryEnabled)
        }

        private var labelSection: some View {
            Section {
                TextField(
                    L10n.CreateShare.sectionLabel,
                    text: $store.label.sending(\.labelChanged),
                    prompt: Text(verbatim: store.itemName).foregroundStyle(Color.tertiaryText)
                )
                .type(.body2(.regular), style: .primaryOnSurface)
                .autocorrectionDisabled()
                .onSubmit { store.send(.createButtonTapped) }
                .submitLabel(.done)
            } header: {
                DSFieldLabel(L10n.CreateShare.sectionLabel)
                    .padding(.leading, -.space4)
            }
        }

        private var audienceSection: some View {
            Section {
                EditShareChoices(
                    options: ShareTarget.allCases,
                    selection: store.target,
                    title: \.title,
                    hint: \.hint,
                    icon: \.icon,
                    onSelect: { store.send(.targetChanged($0), animation: DSMotion.stateFade) }
                )
                if store.target == .users {
                    ShareUserPicker(store: store)
                }
            } header: {
                DSFieldLabel(L10n.CreateShare.sectionWhoCanAccess)
                    .padding(.leading, -.space4)
            }
        }

        private var accessSection: some View {
            Group {
                Section {
                    ShareAccessOptions(
                        isDirectory: store.isDirectory,
                        isWritable: store.isWritable,
                        choice: $store.accessChoice.sending(\.accessChoiceChanged),
                        permissions: $store.permissions.sending(\.permissionsChanged)
                    )
                } header: {
                    DSFieldLabel(L10n.CreateShare.peopleCan)
                }
                Section {
                    ShareVersionsToggles(permissions: $store.permissions.sending(\.permissionsChanged))
                }
            }
        }

        private var passwordSection: some View {
            Section {
                DSToggleRow(
                    title: L10n.CreateShare.togglePasswordProtect,
                    icon: IconKit.lock,
                    isOn: $store.isPasswordEnabled.sending(\.passwordEnabledChanged)
                )
                if store.isPasswordEnabled {
                    SecureField(
                        L10n.Common.password,
                        text: $store.password.sending(\.passwordChanged),
                        prompt: Text(L10n.Common.password).foregroundStyle(Color.tertiaryText)
                    )
                    .type(.body2(.regular), style: .primaryOnSurface)
                    .textContentType(.newPassword)
                    .onSubmit { store.send(.createButtonTapped) }
                }
            } header: {
                DSFieldLabel(L10n.Common.password)
            } footer: {
                if let error = store.fieldError, error == .passwordRequired {
                    DSNote(error.message, kind: .error)
                }
            }
        }

        private var expirySection: some View {
            Section {
                DSToggleRow(
                    title: L10n.CreateShare.toggleSetExpiration,
                    icon: IconKit.calendar,
                    isOn: $store.isExpiryEnabled.sending(\.expiryEnabledChanged)
                )
                if store.isExpiryEnabled {
                    DatePicker(
                        L10n.CreateShare.fieldExpires,
                        selection: $store.expiresAt.sending(\.expiresAtChanged),
                        in: Date()...,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .datePickerStyle(.compact)
                    .tint(Color.accent)
                }
            } header: {
                DSFieldLabel(L10n.CreateShare.summaryExpires)
            } footer: {
                if let error = store.fieldError, error == .pastExpiration {
                    DSNote(error.message, kind: .error)
                }
            }
        }
    }

    #Preview("Create form") {
        CreateShareForm(
            store: Store(
                initialState: CreateShareLinkFeature.State(
                    serverURL: sharedPreviewServerURL,
                    itemName: "Electricity",
                    itemPath: "Documents/Bills",
                    isDirectory: true,
                    now: .now
                )
            ) {
                CreateShareLinkFeature()
            } withDependencies: {
                $0.filesClient = .previewValue
            }
        )
    }
#endif
