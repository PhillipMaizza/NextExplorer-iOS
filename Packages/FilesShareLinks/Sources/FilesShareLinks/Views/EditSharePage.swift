#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesSupport
    import Localization
    import NXTSwiftUI
    import SwiftUI

    private enum Constants {
        static let expiryAnchor = "expiry"
    }

    /// Edit for one share, pushed inside the detail sheet on top of its share page. Save is the
    /// check in the bar; once something changed Back asks before throwing the edits away. An expired share lands
    /// scrolled to Expires with the calendar open.
    public struct EditSharePage: View {
        @Bindable var store: StoreOf<EditShareFeature>
        @State private var isShowingPeople = false

        public init(store: StoreOf<EditShareFeature>) {
            self.store = store
        }

        private var discardBinding: Binding<Bool> {
            // The alert only closes through its own buttons, which drive the reducer.
            .shown(store.isConfirmingDiscard)
        }

        public var body: some View {
            ScrollViewReader { proxy in
                DSGroupedList {
                    if let errorMessage = store.usersPhase.errorMessage {
                        Section {
                            DSNote(errorMessage, kind: .error, actionTitle: L10n.Common.retry) {
                                store.send(.targetChanged(.users))
                            }
                            .clearRow()
                        }
                    }
                    labelSection
                    audienceSection
                    accessSection
                    if store.target == .anyone {
                        passwordSection
                    }
                    EditShareExpirySection(store: store)
                        .id(Constants.expiryAnchor)
                }
                .disabled(store.isSaving)
                .dsDimmed(store.isSaving)
                .contentMargins(.bottom, .space24, for: .scrollContent)
                .sharedSheetList()
                .onAppear {
                    if store.isExpired {
                        proxy.scrollTo(Constants.expiryAnchor, anchor: .top)
                    }
                }
            }
            .safeAreaInset(edge: .top, spacing: .zero) { header }
            .navigationTitle(L10n.EditShare.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: .zero) { saveBar }
            .navigationDestination(isPresented: $isShowingPeople) {
                SharePeopleList(
                    users: Array(store.shareableUsers),
                    selectedUserIDs: store.selectedUserIDs,
                    usersPhase: store.usersPhase,
                    onRetry: { store.send(.targetChanged(.users)) },
                    onToggleUser: { store.send(.userToggled($0)) }
                )
                .navigationTitle(L10n.Shared.people)
                .navigationBarTitleDisplayMode(.inline)
            }
            .task { store.send(.task) }
            .dsAlert(isPresented: discardBinding) {
                .unsavedChanges(
                    canSave: store.isSaveEnabled && !store.isPasswordMissing,
                    onSave: {
                        store.send(.discardCancelled)
                        store.send(.saveButtonTapped)
                    },
                    onDiscard: { store.send(.discardConfirmed) },
                    onCancel: { store.send(.discardCancelled) }
                )
            }
        }

        private var saveBar: some View {
            DSSheetFooter {
                VStack(spacing: .space12) {
                    if let errorMessage = store.errorMessage {
                        DSNote(errorMessage, kind: .error)
                    }
                    Button(L10n.EditShare.save) { store.send(.saveButtonTapped) }
                        .buttonStyle(.ds(.primary, width: .full, isLoading: store.isSaving))
                        .disabled(!store.isSaveEnabled || store.isPasswordMissing)
                        .accessibilityIdentifier(AccessibilityIdentifiers.Shared.saveEdit)
                }
            }
            .dsBottomBarBackground()
        }

        private var header: some View {
            DSSheetHeader(
                icon: IconKit.link,
                title: L10n.EditShare.title,
                back: .init(accessibilityLabel: L10n.Common.back) { store.send(.cancelButtonTapped) }
            )
            .disabled(store.isSaving)
            .padding(.horizontal, .space24)
            .padding(.vertical, .space16)
            .background(Color.backgroundPrimary)
        }

        private var labelSection: some View {
            ShareFieldSection(label: L10n.CreateShare.sectionLabel) {
                DSTextField(
                    L10n.CreateShare.sectionLabel,
                    text: $store.label.sending(\.labelChanged),
                    prompt: Text(verbatim: store.share.displayName).foregroundStyle(Color.tertiaryText)
                )
                .autocorrectionDisabled()
                .submitLabel(.done)
                .accessibilityIdentifier(AccessibilityIdentifiers.Shared.editLabel)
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
                    SharePeopleRow(
                        count: store.selectedUserIDs.count,
                        isLoading: store.usersPhase == .loading
                    ) { isShowingPeople = true }
                }
            } header: {
                DSFieldLabel(L10n.CreateShare.sectionWhoCanAccess).listTitleEdge()
            }
        }

        private var accessSection: some View {
            Group {
                Section {
                    ShareAccessOptions(
                        isDirectory: store.share.isDirectory,
                        choice: $store.accessChoice.sending(\.accessChoiceChanged).animation(DSMotion.stateFade),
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
                    isOn: $store.isPasswordEnabled.sending(\.wantsPasswordChanged).animation(DSMotion.stateFade)
                )
                if store.isPasswordEnabled {
                    VStack(alignment: .leading, spacing: .space12) {
                        DSSecureField(
                            L10n.Common.password,
                            text: $store.newPassword.sending(\.newPasswordChanged),
                            prompt: Text(L10n.Common.password).foregroundStyle(Color.tertiaryText),
                            error: store.fieldError == .passwordRequired
                                ? EditShareFeature.FieldError.passwordRequired.message
                                : nil
                        )
                        .environment(\.hasOuterFieldLabel, true)
                        .textContentType(.newPassword)
                        if store.share.hasPassword {
                            DSNote(L10n.EditShare.passwordKeepHint, kind: .info)
                        }
                    }
                }
            } header: {
                DSFieldLabel(L10n.Common.password).listTitleEdge()
            }
        }
    }

    @MainActor
    func editSharePreviewStore(
        _ share: Share,
        mutate: (inout EditShareFeature.State) -> Void = { _ in }
    ) -> StoreOf<EditShareFeature> {
        var state = EditShareFeature.State(serverURL: sharedPreviewServerURL, share: share, now: .now)
        mutate(&state)
        return Store(initialState: state) { EditShareFeature() } withDependencies: {
            $0.filesClient = .previewValue
        }
    }

    @MainActor
    private func editSharePreview(
        _ share: Share,
        mutate: (inout EditShareFeature.State) -> Void = { _ in }
    ) -> some View {
        NavigationStack { EditSharePage(store: editSharePreviewStore(share, mutate: mutate)) }
    }

    #Preview("Specific users, clean") {
        editSharePreview(.previewCard(target: .users)) {
            $0.selectedUserIDs = ["u4", "u5", "u6", "u2"]
        }
    }

    #Preview("Changed, dark") {
        editSharePreview(.previewCard(expiresAt: Date().addingTimeInterval(86_400 * 30))) {
            $0.label = "Board preview"
        }
        .preferredColorScheme(.dark)
    }

    #Preview("Expired lands on Expires") {
        editSharePreview(.previewCard(expiresAt: Date().addingTimeInterval(-86_400 * 9)))
    }

    #Preview("Password required") {
        editSharePreview(.previewCard()) {
            $0.isPasswordEnabled = true
            $0.fieldError = .passwordRequired
        }
    }

    #Preview("Saving") {
        editSharePreview(.previewCard()) {
            $0.label = "Renamed"
            $0.stage = .saving
        }
    }

    #Preview("Save error") {
        editSharePreview(.previewCard()) {
            $0.label = "Renamed"
            $0.errorMessage = FilesClientError.offline.userMessage
        }
    }

    #Preview("iPad tiles") {
        editSharePreview(.previewCard(target: .users))
            .environment(\.screen, .padLandscape)
    }

    #Preview("Large type") {
        editSharePreview(.previewCard())
            .dynamicTypeSize(.accessibility2)
    }
#endif
