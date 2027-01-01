#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import FolderPickerFeature
    import Localization
    import SwiftUI

    struct PadAccessRuleSheet: View {
        @Bindable var store: StoreOf<AccessRuleEditorFeature>
        let onClose: () -> Void

        var body: some View {
            FormSheet(
                title: store.isNew ? L10n.AccessRules.newRule : L10n.AccessRules.editRule,
                confirmTitle: store.isNew ? L10n.AccessRules.addRule : L10n.AccessRules.saveButton,
                isConfirmEnabled: store.isSaveEnabled,
                phase: FormSheetPhase(isWorking: store.isSaving),
                errorMessage: store.failureMessage,
                destructiveTitle: store.isNew ? nil : L10n.AccessRules.removeRule,
                onDestructive: { store.send(.removeButtonTapped) },
                width: .dialogWidthLarge,
                onCancel: onClose,
                onConfirm: { store.send(.saveButtonTapped) }
            ) {
                FormSheetRow(L10n.ShareUpload.folderLabel) {
                    RegularFolderField(
                        path: store.rule.isBlank ? "" : PersonalSpace.trail(store.rule.path),
                        buttonTitle: store.rule.isBlank ? L10n.MacSettings.choose : L10n.Common.change
                    ) { store.send(.folderButtonTapped) }
                }
                FormSheetRow(L10n.CreateShare.summaryAccess) {
                    DSSegmentedControl(
                        L10n.CreateShare.summaryAccess,
                        options: AccessRule.Permission.allCases,
                        selection: $store.rule.permission.sending(\.permissionSelected),
                        isFullWidth: true
                    ) { $0.title }
                }
                FormGroup {
                    ToggleOption(
                        L10n.AccessRules.recursive,
                        icon: IconKit.folder,
                        isOn: $store.rule.isRecursive.sending(\.recursiveChanged)
                    )
                }
            }
            .disabled(store.isSaving)
            .interactiveDismissDisabled(store.isDirty || store.isSaving)
            .sheet(item: $store.scope(state: \.folderPicker, action: \.folderPicker)) {
                DestinationPickerView(store: $0)
            }
            .dsAlert(isPresented: .shown(store.phase == .confirmingRemoval)) { .removeAccessRule(store) }
        }
    }

    @MainActor
    private func editorPreview(_ state: AccessRuleEditorFeature.State) -> some View {
        Color.clear.sheet(isPresented: .constant(true)) {
            PadAccessRuleSheet(store: Store(initialState: state) { AccessRuleEditorFeature() }, onClose: {})
        }
    }

    #Preview("Edit") {
        editorPreview(.init(serverURL: ServerSettingsPreview.serverURL, editing: AccessRule(
            id: "1",
            path: "Documents/Reports",
            isRecursive: true,
            permission: .readOnly
        )))
    }

    #Preview("New") {
        editorPreview(.init(serverURL: ServerSettingsPreview.serverURL, newRuleID: "1"))
    }
#endif
