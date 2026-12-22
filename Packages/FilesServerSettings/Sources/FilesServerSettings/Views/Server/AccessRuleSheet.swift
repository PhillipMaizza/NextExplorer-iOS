import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct AccessRuleSheet: View {
    @Bindable var store: StoreOf<AccessRuleEditorFeature>
    let onClose: () -> Void

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: .space16) {
                DSSheetHeader(
                    icon: IconKit.folder,
                    title: store.original?.path ?? L10n.AccessRules.newRule,
                    closeAccessibilityLabel: L10n.Common.close,
                    leading: AnyView(FolderTile(size: EmptyGuideTile.cardSize)),
                    onClose: onClose
                )
                LabeledField(L10n.ShareUpload.folderLabel) {
                    DSTextField(
                        L10n.ShareUpload.folderLabel,
                        text: $store.rule.path.sending(\.pathChanged),
                        prompt: Text(L10n.AccessRules.pathPlaceholder)
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .environment(\.hasOuterFieldLabel, true)
                    .onSubmit { store.send(.saveButtonTapped) }
                }
                if let message = store.errorMessage {
                    DSNote(message, kind: .error)
                }
                Card {
                    ChoiceRowList(
                        items: AccessRule.Permission.allCases,
                        title: \.title,
                        isSelected: { store.rule.permission == $0 },
                        onSelect: { store.send(.permissionSelected($0)) }
                    )
                }
                Card {
                    DSToggleRow(
                        title: L10n.AccessRules.recursive,
                        isOn: $store.rule.isRecursive.sending(\.recursiveChanged)
                    )
                }
            }
            .disabled(store.isSaving)
            .padding(.horizontal, .space24)
            .padding(.vertical, .space24)
        } footer: {
            DSSheetFooter {
                VStack(spacing: .space8) {
                    Button(store.isNew ? L10n.AccessRules.addRule : L10n.AccessRules.saveButton) {
                        store.send(.saveButtonTapped)
                    }
                    .buttonStyle(.ds(.primary, width: .full, isLoading: store.isSaving))
                    .disabled(!store.isSaveEnabled)
                    if !store.isNew {
                        Button(L10n.AccessRules.removeRule) { store.send(.removeButtonTapped) }
                            .buttonStyle(.ds(.destructiveText, width: .full))
                            .disabled(store.isSaving)
                    }
                    Button(L10n.Common.cancel, action: onClose)
                        .buttonStyle(.ds(.ghost, width: .full))
                        .disabled(store.isSaving)
                }
            }
        }
        .interactiveDismissDisabled(store.isSaving)
        .dsAlert(isPresented: .shown(store.phase == .confirmingRemoval)) {
            DSAlertSheet(
                icon: .delete,
                title: L10n.AccessRules.removeTitle,
                message: L10n.AccessRules.removeMessage(store.rule.path),
                confirmTitle: L10n.AccessRules.removeRule,
                role: .destructive,
                onConfirm: { store.send(.removeConfirmed) },
                onDismiss: { store.send(.removeCancelled) }
            )
        }
    }
}

#Preview("Edit") {
    AccessRuleSheet(
        store: Store(initialState: .init(editing: AccessRule(
            id: "1",
            path: "Documents/Reports",
            isRecursive: true,
            permission: .readOnly
        ))) { AccessRuleEditorFeature() },
        onClose: {}
    )
}

#Preview("New, dark") {
    AccessRuleSheet(
        store: Store(initialState: .init(newRuleID: "1")) { AccessRuleEditorFeature() },
        onClose: {}
    )
    .preferredColorScheme(.dark)
}
