import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct RegularSettingsHeaderTools: View {
    let tools: SettingsHeaderTools
    let onAddAccount: (URL?) -> Void
    let onTap: (SettingsHeaderTap) -> Void

    var body: some View {
        switch tools {
        case .none:
            EmptyView()
        case let .addAccount(servers, isDisabled):
            AddAccountChooser(servers: servers, add: onAddAccount) {
                HStack(spacing: .space4) {
                    Text(L10n.MacSettings.addAccount)
                    IconKit.chevronDown
                        .iconFrame(.iconXSmall)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.regularDS(.secondary))
            .fixedSize()
            .disabled(isDisabled)
        case let .newToken(isDisabled):
            Button { onTap(.newToken) } label: {
                Label {
                    Text(L10n.ApiTokens.newButton)
                } icon: {
                    IconKit.plus
                }
            }
            .buttonStyle(.regularDS(.primary))
            .disabled(isDisabled)
        case .createUser:
            Button { onTap(.createUser) } label: {
                Label { Text(L10n.UserManagement.createUser) } icon: { IconKit.plus }
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.regularDS(.primary))
        case let .save(save):
            saveButton(save)
        case let .buttonAndSave(button, save):
            HStack(spacing: .space8) {
                if button.isRunning {
                    DSSpinner(size: .small)
                }
                Button(button.title, role: button.role) { onTap(button.tap) }
                    .buttonStyle(.regularDS(.secondary))
                    .disabled(button.isDisabled)
                saveButton(save)
            }
        }
    }

    private func saveButton(_ save: SettingsHeaderTools.SaveButton) -> some View {
        RegularPaneSaveButton(title: save.title, isSaving: save.isSaving, isEnabled: save.isEnabled) {
            onTap(save.tap)
        }
    }
}

#Preview("Header tools") {
    VStack(alignment: .trailing, spacing: .space16) {
        RegularSettingsHeaderTools(
            tools: .addAccount(servers: [], isDisabled: false),
            onAddAccount: { _ in },
            onTap: { _ in }
        )
        RegularSettingsHeaderTools(tools: .createUser, onAddAccount: { _ in }, onTap: { _ in })
        RegularSettingsHeaderTools(
            tools: .buttonAndSave(
                .init(title: L10n.AccessRules.addRule, isDisabled: false, tap: .addAccessRule),
                .init(title: L10n.Common.save, isSaving: true, isEnabled: false, tap: .accessRulesSave)
            ),
            onAddAccount: { _ in },
            onTap: { _ in }
        )
    }
    .padding()
    .background(Color.regularCard)
}
