import CoreModels
import DesignSystem
import Localization
import NXTSwiftUI
import SwiftUI

struct AccessRuleRow: View {
    static let textInset: CGFloat = .size32 + .space12

    let rule: AccessRule
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: .space12) {
                FolderTile(size: .size32)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(rule.path)
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .leftToRightText()
                    Text(rule.isRecursive ? L10n.AccessRules.withSubfolders : L10n.AccessRules.onlyThisFolder)
                        .type(.body3(.regular), style: .secondary)
                }
                Spacer(minLength: .space8)
                DSChip(text: rule.permission.title, tone: rule.permission.tone, size: .small)
                    .fixedSize()
                DSChevron()
            }
            .padding(.vertical, .space16)
            .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

private extension AccessRule.Permission {
    var tone: DSChip.Tone {
        switch self {
        case .readWrite: .green
        case .readOnly: .amber
        case .hidden: .red
        }
    }
}

#Preview {
    VStack {
        AccessRuleRow(rule: AccessRule(id: "1", path: "Documents/Reports", isRecursive: true, permission: .readOnly)) {}
        AccessRuleRow(rule: AccessRule(id: "2", path: "Private", isRecursive: false, permission: .hidden)) {}
        AccessRuleRow(rule: AccessRule(id: "3", path: "Team", isRecursive: true, permission: .readWrite)) {}
    }
    .padding()
}
