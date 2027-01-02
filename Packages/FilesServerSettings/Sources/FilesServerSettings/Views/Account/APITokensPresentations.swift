import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

private typealias Metrics = APITokensMetrics

struct APITokensPresentations: ViewModifier {
    @Bindable var store: StoreOf<APITokensFeature>

    func body(content: Content) -> some View {
        content
            .dsSheet(isPresented: .shown(store.dialog?.create != nil, onDismiss: { store.send(.createCancelled) })) {
                APITokenCreateSheet(store: store)
            }
            .dsSheet(item: .forwarding(store.dialog?.issued, to: {
                if $0 == nil {
                    store.send(.issuedDismissed)
                }
            })) { issued in
                APITokenIssuedSheet(issued: issued) { store.send(.issuedDismissed) }
            }
            .dsSheet(item: .forwarding(store.openToken, to: {
                if $0 == nil {
                    store.send(.tokenClosed)
                }
            })) { token in
                APITokenDetails(
                    token: token,
                    now: store.now,
                    name: $store.openTokenName,
                    nameError: store.openTokenNameError,
                    errorMessage: store.errorMessage,
                    isWorking: store.isWorking,
                    isNameUnsaved: store.isOpenTokenNameUnsaved,
                    onSave: { store.send(.tokenNameSaveButtonTapped) },
                    onRevoke: { store.send(.revokeButtonTapped(token)) },
                    onClose: { store.send(.tokenClosed) }
                )
                .dsAlert(isPresented: .shown(store.dialog?.revoke != nil)) {
                    revokeSheet
                }
            }
    }

    private var revokeSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .delete,
            title: L10n.ApiTokens.revokeTitle,
            message: L10n.ApiTokens.revokeMessage(store.dialog?.revoke?.name ?? ""),
            confirmTitle: L10n.ApiTokens.revokeConfirm,
            dismissTitle: L10n.Dialog.keepToken,
            role: .destructive,
            onConfirm: { store.send(.revokeConfirmed) },
            onDismiss: { store.send(.revokeCancelled) }
        )
    }
}

extension View {
    func apiTokensPresentations(_ store: StoreOf<APITokensFeature>) -> some View {
        modifier(APITokensPresentations(store: store))
    }
}

extension APIToken {
    func isExpired(now: Date) -> Bool {
        APITokenDates.isExpired(expiresAt, now: now)
    }

    func status(now: Date) -> APITokenDates.Status {
        APITokenDates.status(expiresAt, now: now)
    }

    var expiresValue: String {
        expiresAt.flatMap { APITokenDates.display($0) } ?? L10n.ApiTokens.expiryNever
    }

    var createdValue: String {
        APITokenDates.display(createdAt) ?? ""
    }

    var lastUsedValue: String {
        lastUsedAt.flatMap { APITokenDates.display($0) } ?? L10n.ApiTokens.expiryNever
    }

    func expiryLine(now: Date) -> String {
        guard let expires = expiresAt.flatMap({ APITokenDates.display($0) }) else {
            return L10n.ApiTokens.neverExpires
        }
        return isExpired(now: now) ? L10n.ApiTokens.expired(expires) : L10n.ApiTokens.expires(expires)
    }

    var createdLine: String? {
        APITokenDates.display(createdAt).map { L10n.ApiTokens.created($0) }
    }

    var lastUsedOrigin: String {
        guard let ip = lastUsedIp, !ip.isEmpty, lastUsedAt != nil else { return lastUsedValue }
        return ServerSettingsMetrics.joined([lastUsedValue, ip])
    }

    var usageLine: String {
        guard let used = lastUsedAt.flatMap({ APITokenDates.display($0) }) else {
            return L10n.ApiTokens.neverUsed
        }
        if let ip = lastUsedIp, !ip.isEmpty {
            return L10n.ApiTokens.lastUsedFrom(used, ip)
        }
        return L10n.ApiTokens.lastUsed(used)
    }
}

private struct APITokenIssuedSheet: View {
    let issued: IssuedAPIToken
    let onDone: () -> Void
    @State private var hasCopied = false

    private func copy() {
        PlatformPasteboard.copySecret(issued.secret)
        hasCopied = true
    }

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                DSSheetHeader(
                    icon: IconKit.key,
                    title: L10n.ApiTokens.issuedTitle,
                    message: L10n.ApiTokens.issuedIntro,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: onDone
                )
                CopyField(issued.secret, lines: .single)
            }
            .padding(.space24)
        } footer: {
            DSSheetFooter {
                VStack(spacing: .space8) {
                    Button(action: copy) {
                        DSButtonLabel(
                            hasCopied ? L10n.ApiTokens.copiedToken : L10n.ApiTokens.copyToken,
                            icon: hasCopied ? IconKit.checkmark : IconKit.copy
                        )
                    }
                    .buttonStyle(.ds(.primary, width: .full))
                    Button(L10n.Common.done, action: onDone)
                        .buttonStyle(.ds(.ghost, width: .full))
                }
            }
        }
        .interactiveDismissDisabled()
    }
}

#Preview("Secret") {
    APITokenIssuedSheet(issued: IssuedAPIToken(
        token: APIToken(id: "t1", name: "backup script", scope: .read, createdAt: "2026-11-01T07:00:00.000Z"),
        secret: "nxt_0123456789abcdef.0123456789abcdef0123456789abcdef"
    )) {}
}
