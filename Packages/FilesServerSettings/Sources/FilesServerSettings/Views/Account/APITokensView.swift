import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

enum APITokensMetrics {
    static let sectionSpacing: CGFloat = .space16
    static let horizontalPadding: CGFloat = .space16
    static let rowIconSize: CGFloat = .iconSmall
    static let sheetMinWidth: CGFloat = 420
    static let sheetMinHeight: CGFloat = 460
}

private typealias Metrics = APITokensMetrics

/// Turns the server's ISO 8601 timestamps into something to read, and says whether one has passed.
enum APITokenDates {
    private static func parse(_ iso: String) -> Date? {
        ServerTimestamp.date(from: iso)
    }

    /// `nil` for a timestamp that is not a date, so the row leaves the line out instead of showing noise.
    static func display(_ iso: String, locale: Locale = .current, timeZone: TimeZone = .current) -> String? {
        guard let date = parse(iso) else { return nil }
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale, timeZone: timeZone)
        style.calendar = Calendar(identifier: .gregorian)
        return date.formatted(style)
    }

    static func isExpired(_ iso: String?, now: Date) -> Bool {
        guard let iso, let date = parse(iso) else { return false }
        return date <= now
    }
}

public struct APITokensView: View {
    @Bindable var store: StoreOf<APITokensFeature>

    public init(store: StoreOf<APITokensFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                switch store.phase {
                case .loading:
                    DSSpinner().frame(maxWidth: .infinity)
                case let .failed(message):
                    DSNote(message, kind: .error)
                    RetryLinkButton { store.send(.retryButtonTapped) }
                case .loaded:
                    loadedContent
                }
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.sectionSpacing)
        }
        .backgroundGradient()
        .navigationTitle(L10n.ApiTokens.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { store.send(.task) }
        .apiTokensPresentations(store)
    }

    // MARK: - Loaded

    @ViewBuilder
    private var loadedContent: some View {
        Card {
            HStack(alignment: .top, spacing: .space8) {
                IconKit.key
                    .resizable().scaledToFit()
                    .foregroundStyle(Color.secondaryDS)
                    .frame(width: Metrics.rowIconSize, height: Metrics.rowIconSize)
                    .padding(.top, .space2)
                Text(L10n.ApiTokens.intro).type(.body3(.regular), style: .secondary)
            }
        }
        if let message = store.errorMessage, store.createForm == nil {
            DSNote(message, kind: .error)
        }
        if store.tokens.isEmpty {
            VStack(spacing: .space4) {
                Text(L10n.ApiTokens.emptyTitle).type(.body2(.semibold), style: .primaryOnSurface)
                Text(L10n.ApiTokens.emptyMessage).type(.body3(.regular), style: .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, .space16)
        } else {
            ForEach(store.tokens) { token in
                APITokenRow(token: token, now: store.now) {
                    store.send(.renameButtonTapped(token))
                } onRevoke: {
                    store.send(.revokeButtonTapped(token))
                }
            }
        }
        if store.hasReachedLimit {
            Text(L10n.ApiTokens.limitReached(APITokenLimits.maxTokensPerAccount))
                .type(.body3(.regular), style: .secondary)
        }
        DSButton(L10n.ApiTokens.newButton, style: .primary) {
            store.send(.newTokenButtonTapped)
        }
        .disabled(store.hasReachedLimit || store.isWorking)
        .formActionAlignment()
    }
}

private struct APITokenRow: View {
    let token: APIToken
    let now: Date
    let onRename: () -> Void
    let onRevoke: () -> Void

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: .space8) {
                VStack(alignment: .leading, spacing: .space4) {
                    Text(token.name).type(.body2(.semibold), style: .primaryOnSurface)
                    Text(token.scope.title).type(.body3(.regular), style: .secondary)
                    ForEach(detailLines, id: \.self) { line in
                        Text(line).type(.body3(.regular), style: .secondary)
                    }
                }
                Spacer(minLength: 0)
                expiryText
                Menu {
                    Button(L10n.ApiTokens.renameAction, action: onRename)
                    Button(L10n.ApiTokens.revokeAction, role: .destructive, action: onRevoke)
                } label: {
                    IconKit.moreOptions.accessibilityLabel(L10n.ApiTokens.menuAccessibilityLabel(token.name))
                }
            }
        }
    }

    private var expiryText: some View {
        Text(token.expiryLine(now: now))
            .type(.body3(.regular), style: .link)
            .foregroundStyle(token.isExpired(now: now) ? Color.negativeText : Color.accentText)
            .multilineTextAlignment(.trailing)
    }

    private var detailLines: [String] {
        [token.createdLine, token.usageLine].compactMap(\.self)
    }
}

private enum PreviewFixtures {
    static let serverURL = SampleServer.url
    static let tokens = [
        APIToken(
            id: "t1",
            name: "backup script",
            scope: .read,
            createdAt: "2026-11-01T07:00:00.000Z",
            expiresAt: "2027-02-01T00:00:00.000Z",
            lastUsedAt: "2026-11-10T08:00:00.000Z",
            lastUsedIp: "10.0.0.5"
        ),
        APIToken(id: "t2", name: "home automation", scope: .write, createdAt: "2026-10-01T07:00:00.000Z"),
        APIToken(
            id: "t3",
            name: "old test",
            scope: .read,
            createdAt: "2025-01-01T07:00:00.000Z",
            expiresAt: "2025-06-01T00:00:00.000Z"
        ),
    ]

    @MainActor
    static func view(_ state: APITokensFeature.State) -> some View {
        NavigationStack {
            APITokensView(store: Store(initialState: state) { EmptyReducer() })
        }
    }
}

#Preview("Loading") { PreviewFixtures.view(.init(serverURL: PreviewFixtures.serverURL, phase: .loading)) }
#Preview("Failed") { PreviewFixtures.view(.init(
    serverURL: PreviewFixtures.serverURL,
    phase: .failed("This installation runs without accounts, so it issues no tokens.")
)) }
#Preview("Empty") { PreviewFixtures.view(.init(serverURL: PreviewFixtures.serverURL, phase: .loaded)) }
#Preview("Tokens") { PreviewFixtures.view(.init(
    serverURL: PreviewFixtures.serverURL,
    phase: .loaded,
    tokens: PreviewFixtures.tokens
)) }
#Preview("At the limit") {
    PreviewFixtures.view(.init(
        serverURL: PreviewFixtures.serverURL,
        phase: .loaded,
        tokens: (0 ..< APITokenLimits.maxTokensPerAccount).map { APIToken(
            id: "t\($0)",
            name: "token \($0)",
            scope: .read,
            createdAt: "2026-11-01T07:00:00.000Z"
        ) }
    ))
}

#Preview("Create form") {
    PreviewFixtures.view({
        var state = APITokensFeature.State(
            serverURL: PreviewFixtures.serverURL,
            phase: .loaded,
            tokens: PreviewFixtures.tokens
        )
        state.createForm = .init(name: "ci runner", scope: .write)
        return state
    }())
}

#Preview("Create form, wrong password") {
    PreviewFixtures.view({
        var state = APITokensFeature.State(
            serverURL: PreviewFixtures.serverURL,
            phase: .loaded,
            tokens: PreviewFixtures.tokens
        )
        state.createForm = .init(name: "ci runner")
        state.errorMessage = SampleName.wrongPassword
        return state
    }())
}

#Preview("Create form, no password") {
    PreviewFixtures.view({
        var state = APITokensFeature.State(
            serverURL: PreviewFixtures.serverURL,
            isPasswordRequired: false,
            phase: .loaded
        )
        state.createForm = .init(name: "ci runner")
        return state
    }())
}

#Preview("Secret") {
    PreviewFixtures.view({
        var state = APITokensFeature.State(
            serverURL: PreviewFixtures.serverURL,
            phase: .loaded,
            tokens: PreviewFixtures.tokens
        )
        state.issued = IssuedAPIToken(
            token: PreviewFixtures.tokens[0],
            secret: "nxt_0123456789abcdef.0123456789abcdef0123456789abcdef"
        )
        return state
    }())
}

#Preview("Revoke") {
    PreviewFixtures.view({
        var state = APITokensFeature.State(
            serverURL: PreviewFixtures.serverURL,
            phase: .loaded,
            tokens: PreviewFixtures.tokens
        )
        state.tokenPendingRevoke = PreviewFixtures.tokens[0]
        return state
    }())
}
