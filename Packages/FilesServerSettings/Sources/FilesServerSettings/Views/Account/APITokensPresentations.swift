import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import NXTSwiftUI
import SwiftUI

private typealias Metrics = APITokensMetrics

struct APITokensPresentations: ViewModifier {
    @Bindable var store: StoreOf<APITokensFeature>

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: .shown(store.createForm != nil, onDismiss: { store.send(.createCancelled) })) {
                APITokenCreateSheet(store: store)
            }
            .sheet(item: .forwarding(store.issued, to: {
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
                    errorMessage: store.errorMessage,
                    isWorking: store.isWorking,
                    onRename: { store.send(.renameButtonTapped(token)) },
                    onRevoke: { store.send(.revokeButtonTapped(token)) },
                    onClose: { store.send(.tokenClosed) }
                )
                .modifier(APITokenChanges(store: store))
            }
    }
}

struct APITokenChanges: ViewModifier {
    @Bindable var store: StoreOf<APITokensFeature>

    func body(content: Content) -> some View {
        content
            .dsSheet(isPresented: .shown(store.rename != nil, onDismiss: { store.send(.renameCancelled) })) {
                APITokenRenameSheet(store: store)
            }
            .dsAlert(isPresented: .shown(store.tokenPendingRevoke != nil)) {
                revokeSheet
            }
    }

    private var revokeSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .delete,
            title: L10n.ApiTokens.revokeTitle,
            message: L10n.ApiTokens.revokeMessage(store.tokenPendingRevoke?.name ?? ""),
            confirmTitle: L10n.ApiTokens.revokeConfirm,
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
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                    Text(L10n.ApiTokens.issuedIntro).type(.body3(.regular), style: .secondary)
                    CopyField(issued.secret, isCopied: hasCopied, onCopy: copy)
                    Button(hasCopied ? L10n.ApiTokens.copiedToken : L10n.ApiTokens.copyToken, action: copy)
                        .buttonStyle(.ds(.primary, width: .full))
                        .formActionAlignment()
                    Button(L10n.Common.done, action: onDone)
                        .buttonStyle(.ds(.ghost, width: .full))
                        .formActionAlignment()
                }
                .padding(.horizontal, Metrics.horizontalPadding)
                .padding(.vertical, Metrics.sectionSpacing)
            }
            .backgroundGradient()
            .navigationTitle(L10n.ApiTokens.issuedTitle)
            .navigationBarTitleDisplayMode(.inline)
        }
        .interactiveDismissDisabled()
        #if os(macOS)
            .frame(minWidth: Metrics.sheetMinWidth, minHeight: Metrics.sheetMinHeight)
        #endif
    }
}

#Preview("Secret") {
    APITokenIssuedSheet(issued: IssuedAPIToken(
        token: APIToken(id: "t1", name: "backup script", scope: .read, createdAt: "2026-11-01T07:00:00.000Z"),
        secret: "nxt_0123456789abcdef.0123456789abcdef0123456789abcdef"
    )) {}
}
