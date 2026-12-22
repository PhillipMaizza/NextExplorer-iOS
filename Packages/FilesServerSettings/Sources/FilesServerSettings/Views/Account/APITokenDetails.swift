import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct APITokenDetails: View {
    let token: APIToken
    let now: Date
    let errorMessage: String?
    let isWorking: Bool
    let onRename: () -> Void
    let onRevoke: () -> Void
    let onClose: () -> Void

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: .space16) {
                DSSheetHeader(
                    icon: IconKit.key,
                    title: token.name,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: onClose
                )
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
                    row(L10n.ApiTokens.fieldLastUsed, token.lastUsedValue)
                }
            }
            .padding(.space24)
        } footer: {
            DSSheetFooter {
                VStack(spacing: .space8) {
                    Button(L10n.ApiTokens.renameAction, action: onRename)
                        .buttonStyle(.ds(.secondary, width: .full))
                        .disabled(isWorking)
                    Button(L10n.ApiTokens.revokeAction, action: onRevoke)
                        .buttonStyle(.ds(.destructiveText, width: .full, isLoading: isWorking))
                    Button(L10n.Common.close, action: onClose)
                        .buttonStyle(.ds(.ghost, width: .full))
                }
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
        errorMessage: nil,
        isWorking: false,
        onRename: {},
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
        errorMessage: "Couldn't reach the server.",
        isWorking: false,
        onRename: {},
        onRevoke: {},
        onClose: {}
    )
    .preferredColorScheme(.dark)
}
