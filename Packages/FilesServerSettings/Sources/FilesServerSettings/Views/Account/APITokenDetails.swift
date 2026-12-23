import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct APITokenDetails: View {
    let token: APIToken
    let now: Date
    @Binding var name: String
    let nameError: String?
    let errorMessage: String?
    let isWorking: Bool
    let onRevoke: () -> Void
    let onClose: () -> Void

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: .space16) {
                DSSheetHeader(
                    icon: IconKit.key,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: onClose
                )
                DSTextField(L10n.ApiTokens.fieldName, text: $name, prompt: Text(token.name), error: nameError)
                    .submitLabel(.done)
                if let errorMessage {
                    DSNote(errorMessage, kind: .error)
                }
                Card {
                    row(L10n.ApiTokens.fieldStatus) {
                        let status = token.status(now: now)
                        DSChip(text: status.title, tone: status.tone, size: .small)
                    }
                    Divider()
                    row(L10n.ApiTokens.fieldAccess, token.scope.title)
                    Divider()
                    row(L10n.ApiTokens.fieldExpiry, token.expiresValue)
                    Divider()
                    row(L10n.ApiTokens.fieldCreated, token.createdValue)
                    Divider()
                    row(L10n.ApiTokens.fieldLastUsed, token.lastUsedOrigin)
                }
            }
            .padding(.space24)
        } footer: {
            DSSheetFooter {
                Button(L10n.ApiTokens.revokeAction, role: .destructive, action: onRevoke)
                    .buttonStyle(.ds(.secondary, width: .full, isLoading: isWorking))
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        row(title) { Text(value).type(.body2(.regular), style: .secondary) }
    }

    private func row(_ title: String, @ViewBuilder value: () -> some View) -> some View {
        DSTitleValueStack {
            Text(title).type(.body2(.regular), style: .primaryOnSurface)
        } value: {
            value()
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Active") {
    APITokenDetails(
        token: APIToken(id: "t1", name: "backup script", scope: .read, createdAt: "2026-11-01T07:00:00.000Z"),
        now: Date(timeIntervalSince1970: 1_797_000_000),
        name: .constant("backup script"),
        nameError: nil,
        errorMessage: nil,
        isWorking: false,
        onRevoke: {},
        onClose: {}
    )
}

#Preview("Expired, dark") {
    APITokenDetails(
        token: APIToken(
            id: "t3",
            name: "old test",
            scope: .write,
            createdAt: "2025-01-01T07:00:00.000Z",
            expiresAt: "2025-06-01T00:00:00.000Z"
        ),
        now: Date(timeIntervalSince1970: 1_797_000_000),
        name: .constant("old test"),
        nameError: nil,
        errorMessage: "Couldn't reach the server.",
        isWorking: false,
        onRevoke: {},
        onClose: {}
    )
    .preferredColorScheme(.dark)
}
