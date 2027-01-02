import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import NXTFoundation
import SampleData
import SwiftUI

enum APITokensMetrics {
    static let sectionSpacing: CGFloat = .space16
    static let rowIconSize: CGFloat = .size20
    static let iconFillOpacity: Double = .opacityFaint
    static let horizontalPadding: CGFloat = .space16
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

    static let expiresSoonWindow: TimeInterval = 7 * .day

    enum Status: Equatable {
        case active, expiresSoon, expired

        var title: String {
            switch self {
            case .active: L10n.ApiTokens.badgeActive
            case .expiresSoon: L10n.ApiTokens.badgeExpiresSoon
            case .expired: L10n.ApiTokens.badgeExpired
            }
        }

        var tone: DSChip.Tone {
            switch self {
            case .active: .green
            case .expiresSoon: .amber
            case .expired: .red
            }
        }
    }

    static func status(_ iso: String?, now: Date) -> Status {
        guard let iso, let date = parse(iso) else { return .active }
        if date <= now { return .expired }
        return date.timeIntervalSince(now) <= expiresSoonWindow ? .expiresSoon : .active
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
                    tokenList(ServerSettingsPlaceholder.tokens).skeletonPage()
                case let .failed(message):
                    EmptyGuide(title: L10n.Common.loadFailedTitle, isEmbedded: true) {
                        EmptyGuideTile(icon: IconKit.error, tone: .negative)
                    } detail: {
                        GuideBody(message)
                    } actions: {
                        GuideButton(L10n.Common.retry) { store.send(.retryButtonTapped) }
                    }
                case .loaded:
                    loadedContent
                }
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.sectionSpacing)
        }
        .guideAlignment(isGuideShown: store.isGuideShown)
        .backgroundGradient(bottomEdge: .faded)
        .navigationTitle(L10n.ApiTokens.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                InfoSheetButton(title: L10n.ApiTokens.navigationTitle, message: L10n.ApiTokens.intro)
            }
            if !store.tokens.isEmpty {
                if #available(iOS 26.0, macOS 26.0, *) {
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { store.send(.newTokenButtonTapped) } label: {
                        IconKit.plus.foregroundStyle(Color.primaryDS)
                    }
                    .disabled(store.hasReachedLimit || store.isWorking)
                    .accessibilityLabel(L10n.ApiTokens.newButton)
                }
            }
        }
        .task { store.send(.task) }
        .apiTokensPresentations(store)
    }

    // MARK: - Loaded

    @ViewBuilder
    private var loadedContent: some View {
        if let message = store.errorMessage, store.dialog?.create == nil, store.openToken == nil {
            DSNote(message, kind: .error)
        }
        if store.tokens.isEmpty {
            EmptyGuide(title: L10n.ApiTokens.emptyTitle, isEmbedded: true) {
                EmptyGuideTile(icon: IconKit.key)
            } detail: {
                GuideBody(L10n.ApiTokens.emptyMessage)
            } actions: {
                GuideButton(L10n.ApiTokens.newButton) { store.send(.newTokenButtonTapped) }
            }
        } else {
            let sections = store.tokenSections
            if !sections.usable.isEmpty {
                tokenList(sections.usable)
            }
            if !sections.expired.isEmpty {
                VStack(alignment: .leading, spacing: UserDetailMetrics.cardTitleSpacing) {
                    DSFieldLabel(L10n.ApiTokens.badgeExpired)
                        .cardTitleEdge()
                        .accessibilityAddTraits(.isHeader)
                    tokenList(sections.expired)
                }
            }
        }
        if store.hasReachedLimit {
            Text(L10n.ApiTokens.limitReached(APITokenLimits.maxTokensPerAccount))
                .type(.body3(.regular), style: .secondary)
        }
    }

    private func tokenList(_ tokens: [APIToken]) -> some View {
        DividedCardList(items: tokens, dividerInset: APITokenRow.textInset) { token in
            APITokenRow(token: token, now: store.now) { store.send(.tokenTapped(token)) }
        }
    }
}

private struct APITokenRow: View {
    static let textInset: CGFloat = .size36 + .space12

    let token: APIToken
    let now: Date
    let onTap: () -> Void

    private var status: APITokenDates.Status {
        token.status(now: now)
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: .space12) {
                APITokenIcon()
                VStack(alignment: .leading, spacing: .space2) {
                    HStack(spacing: .space8) {
                        Text(token.name).type(.body2(.semibold), style: .primaryOnSurface)
                        if status == .expiresSoon {
                            DSChip(text: status.title, tone: status.tone, size: .small)
                        }
                    }
                    Text(L10n.Shared.statusStep(token.scope.title, token.expiryLine(now: now))).type(
                        .body3(.regular),
                        style: .secondary
                    )
                }
                Spacer(minLength: .zero)
                DSChevron()
            }
            .padding(.vertical, .space16)
            .opacity(status.rowOpacity)
            .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityElement(children: .combine)
    }
}

private extension APITokenDates.Status {
    var rowOpacity: Double {
        switch self {
        case .expired: .opacityMuted
        case .active, .expiresSoon: 1
        }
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

struct APITokenIcon: View {
    var body: some View {
        IconKit.key
            .resizable()
            .scaledToFit()
            .regularSquare(.size16)
            .foregroundStyle(Color.accentText)
            .frame(width: .size36, height: .size36)
            .background(
                RoundedRectangle(cornerRadius: .radiusControl)
                    .fill(Color.accent.opacity(APITokensMetrics.iconFillOpacity))
            )
            .accessibilityHidden(true)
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
        state.dialog = .create(.init(name: "ci runner", scope: .write))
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
        state.dialog = .create(.init(name: "ci runner"))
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
        state.dialog = .create(.init(name: "ci runner"))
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
        state.dialog = .issued(IssuedAPIToken(
            token: PreviewFixtures.tokens[0],
            secret: "nxt_0123456789abcdef.0123456789abcdef0123456789abcdef"
        ))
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
        state.dialog = .revoke(PreviewFixtures.tokens[0])
        return state
    }())
}
