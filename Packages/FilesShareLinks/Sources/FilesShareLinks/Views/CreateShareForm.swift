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
                    if let errorMessage = store.usersPhase.errorMessage {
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
            .overlay(alignment: .bottom) { DSBottomFade() }
            .animation(DSMotion.stateFade, value: store.accessChoice)
            .animation(DSMotion.stateFade, value: store.isPasswordEnabled)
            .animation(DSMotion.stateFade, value: store.isExpiryEnabled)
        }

        private var labelSection: some View {
            ShareFieldSection(label: L10n.CreateShare.sectionLabel) {
                DSTextField(
                    L10n.CreateShare.sectionLabel,
                    text: $store.label.sending(\.labelChanged),
                    prompt: Text(verbatim: store.itemName).foregroundStyle(Color.tertiaryText)
                )
                .autocorrectionDisabled()
                .onSubmit { store.send(.createButtonTapped) }
                .submitLabel(.done)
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
                    ShareUserSearch(
                        users: Array(store.shareableUsers),
                        selectedUserIDs: store.selectedUserIDs,
                        usersPhase: store.usersPhase,
                        onToggleUser: { store.send(.userToggled($0)) }
                    )
                }
            } header: {
                DSFieldLabel(L10n.CreateShare.sectionWhoCanAccess).listTitleEdge()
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
                    DSFieldLabel(L10n.CreateShare.peopleCan).listTitleEdge()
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
                .dimmedWhenDisabled()
                if store.isPasswordEnabled {
                    DSSecureField(
                        L10n.Common.password,
                        text: $store.password.sending(\.passwordChanged),
                        prompt: Text(L10n.Common.password).foregroundStyle(Color.tertiaryText),
                        error: store.fieldError == .passwordRequired
                            ? EditShareFeature.FieldError.passwordRequired.message
                            : nil
                    )
                    .environment(\.hasOuterFieldLabel, true)
                    .textContentType(.newPassword)
                    .onSubmit { store.send(.createButtonTapped) }
                }
            } header: {
                DSFieldLabel(L10n.Common.password).listTitleEdge()
            }
        }

        private var expirySection: some View {
            Section {
                DSChoiceChips(EditShareFeature.ExpiryPreset.allCases, selected: store.expiryPreset, title: \.title) {
                    store.send(.expiryPresetButtonTapped($0), animation: DSMotion.stateFade)
                }
                .dimmedWhenDisabled()
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                if store.isExpiryEnabled {
                    DatePicker(
                        L10n.CreateShare.fieldDate,
                        selection: $store.expiresAt.sending(\.expiresAtChanged),
                        in: Date()...,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .datePickerStyle(.compact)
                    .tint(Color.accent)
                }
            } header: {
                DSFieldLabel(L10n.CreateShare.summaryExpires).listTitleEdge()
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
