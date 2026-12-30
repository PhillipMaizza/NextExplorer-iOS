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
                        .iconFrame(.size12)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.ds(.secondary))
            .fixedSize()
            .disabled(isDisabled)
        case let .newToken(isDisabled):
            plusButton(L10n.ApiTokens.newButton, tap: .newToken, isDisabled: isDisabled)
        case let .newAccessRule(isDisabled):
            plusButton(L10n.AccessRules.addRule, tap: .newAccessRule, isDisabled: isDisabled)
        case .createUser:
            plusButton(L10n.UserManagement.createUser, tap: .createUser)
        case let .save(save):
            saveButton(save)
        case let .buttonAndSave(button, save):
            HStack(spacing: .space8) {
                if button.isRunning {
                    DSSpinner(size: .small)
                }
                Button(button.title) { onTap(button.tap) }
                    .buttonStyle(.ds(.secondary))
                    .disabled(button.isDisabled)
                saveButton(save)
            }
        }
    }

    private func plusButton(_ title: String, tap: SettingsHeaderTap, isDisabled: Bool = false) -> some View {
        Button { onTap(tap) } label: {
            Label { Text(title) } icon: { IconKit.plus }
                .labelStyle(.titleAndIcon)
        }
        .buttonStyle(.ds(.primary))
        .disabled(isDisabled)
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
