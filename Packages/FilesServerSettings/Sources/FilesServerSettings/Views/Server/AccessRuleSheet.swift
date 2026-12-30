import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import FolderPickerFeature
import Localization
import SwiftUI

struct AccessRuleSheet: View {
    @Bindable var store: StoreOf<AccessRuleEditorFeature>
    let onClose: () -> Void

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: .space24) {
                DSSheetHeader(
                    icon: IconKit.folder,
                    title: store.isNew ? L10n.AccessRules.newRule : L10n.AccessRules.editRule,
                    closeAccessibilityLabel: L10n.Common.close,
                    leading: AnyView(FolderTile(size: EmptyGuideTile.cardSize)),
                    onClose: onClose
                )
                DSNavigationRow(
                    title: L10n.ShareUpload.folderLabel,
                    icon: IconKit.folder,
                    accessory: .navigation(
                        value: store.rule.isBlank
                            ? L10n.Uploads.reviewChooseFolder
                            : PersonalSpace.trail(store.rule.path)
                    )
                ) {
                    store.send(.folderButtonTapped)
                }
                .dsCard()
                Card(L10n.CreateShare.summaryAccess) {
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
                    if let message = store.failureMessage {
                        DSNote(message, kind: .error)
                    }
                    Button(store.isNew ? L10n.AccessRules.addRule : L10n.AccessRules.saveButton) {
                        store.send(.saveButtonTapped)
                    }
                    .buttonStyle(.ds(.primary, width: .full, isLoading: store.isSaving))
                    .disabled(!store.isSaveEnabled)
                    if !store.isNew {
                        Button(L10n.AccessRules.removeRule, role: .destructive) { store.send(.removeButtonTapped) }
                            .buttonStyle(.ds(.secondary, width: .full))
                            .disabled(store.isSaving)
                    }
                }
            }
        }
        .interactiveDismissDisabled(store.isSaving)
        .sheet(item: $store.scope(state: \.folderPicker, action: \.folderPicker)) {
            DestinationPickerView(store: $0)
        }
        .dsDiscardGuard(isDirty: store.isDirty, canSave: store.isSaveEnabled) {
            store.send(.saveButtonTapped)
        }
        .dsAlert(isPresented: .shown(store.phase == .confirmingRemoval)) { .removeAccessRule(store) }
    }
}

extension DSAlertSheet {
    static func removeAccessRule(_ store: StoreOf<AccessRuleEditorFeature>) -> DSAlertSheet {
        DSAlertSheet(
            icon: .delete,
            title: L10n.AccessRules.removeTitle,
            message: L10n.AccessRules.removeMessage(store.rule.path),
            confirmTitle: L10n.AccessRules.removeRule,
            dismissTitle: L10n.Dialog.keepRule,
            role: .destructive,
            onConfirm: { store.send(.removeConfirmed) },
            onDismiss: { store.send(.removeCancelled) }
        )
    }
}

#Preview("Edit") {
    AccessRuleSheet(
        store: Store(initialState: .init(serverURL: ServerSettingsPreview.serverURL, editing: AccessRule(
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
        store: Store(initialState: .init(serverURL: ServerSettingsPreview.serverURL, newRuleID: "1")) {
            AccessRuleEditorFeature()
        },
        onClose: {}
    )
    .preferredColorScheme(.dark)
}
