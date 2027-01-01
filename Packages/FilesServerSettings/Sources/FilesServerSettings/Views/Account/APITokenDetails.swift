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
    var isNameUnsaved = false
    var onSave: () -> Void = {}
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
                    .onSubmit(onSave)
                if let errorMessage {
                    DSNote(errorMessage, kind: .error)
                }
                DSFactCard {
                    DSFactRow(L10n.ApiTokens.fieldStatus) {
                        let status = token.status(now: now)
                        DSChip(text: status.title, tone: status.tone, size: .small)
                    }
                    DSFactRow(L10n.ApiTokens.fieldAccess, token.scope.title)
                    DSFactRow(L10n.ApiTokens.fieldExpiry, token.expiresValue)
                    DSFactRow(L10n.ApiTokens.fieldCreated, token.createdValue)
                    DSFactRow(L10n.ApiTokens.fieldLastUsed, token.lastUsedOrigin)
                }
            }
            .padding(.space24)
        } footer: {
            DSSheetFooter {
                VStack(spacing: .space12) {
                    if isNameUnsaved {
                        Button(L10n.Common.save, action: onSave)
                            .buttonStyle(.ds(.primary, width: .full, isLoading: isWorking))
                            .transition(.opacity)
                    }
                    Button(L10n.ApiTokens.revokeAction, role: .destructive, action: onRevoke)
                        .buttonStyle(.ds(.secondary, width: .full, isLoading: isWorking && !isNameUnsaved))
                        .disabled(isWorking)
                }
                .animation(DSMotion.stateFade, value: isNameUnsaved)
            }
        }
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
