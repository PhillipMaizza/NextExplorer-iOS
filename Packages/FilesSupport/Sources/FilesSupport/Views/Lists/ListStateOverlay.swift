import CoreModels
import DesignSystem
import Localization
import SwiftUI

public enum ListGuide: Equatable, Sendable {
    case favorites, sharedByMe, sharedWithMe, offline
    case browseRootUnassigned, browseRootNoVolumes
    case readOnlyFolder(canDownload: Bool)
    case trash(retentionDays: Int?)
    case folderMissing
    case serverProblem(statusCode: Int)

    var refreshStyle: DSButtonStyle {
        switch self {
        case .browseRootUnassigned: .secondary
        case .favorites, .sharedByMe, .sharedWithMe, .offline, .browseRootNoVolumes, .readOnlyFolder, .trash,
             .folderMissing,
             .serverProblem: .primary
        }
    }
}

public enum ListPhase: Equatable, Sendable {
    case loading, error, empty, noResults, content

    /// The non content, non loading states that show a placeholder instead of rows.
    var isPlaceholder: Bool {
        self == .error || self == .empty || self == .noResults
    }

    public var rowAnimation: Animation? {
        switch self {
        case .content: DSMotion.listDiff
        case .loading, .error, .empty, .noResults: nil
        }
    }

    public var subtitleRedaction: RedactionReasons {
        switch self {
        case .loading: .placeholder
        case .error, .empty, .noResults, .content: []
        }
    }

    public var showsChrome: Bool {
        self != .empty
    }

    public var showsSearch: Bool {
        self != .empty && self != .error
    }

    /// The one screen state precedence every listing tab shares: a first load error wins, then
    /// the skeleton until the first response lands, then the empty state, then a search that
    /// matched nothing, else the list. Callers pass the four predicates their store derives, so
    /// the ordering lives here once instead of being respelled (and drifting) per view. A tab
    /// with a bespoke branch (e.g. Favorites' search results mode) computes that itself and
    /// falls back to this for the ordinary path.
    public static func derive(hasError: Bool, hasLoaded: Bool, isEmpty: Bool, hasNoResults: Bool) -> ListPhase {
        if hasError {
            return .error
        }
        if !hasLoaded, isEmpty {
            return .loading
        }
        if isEmpty {
            return .empty
        }
        if hasNoResults {
            return .noResults
        }
        return .content
    }
}

/// The centred message for a list's `.error` / `.empty` / `.noResults` states. Rendered as an
/// `.overlay` on the list, but fed the list's live pull to refresh drag (`pullOffset`) so it
/// translates with the rubber band instead of staying pinned while the list stretches under
/// it. Each message stays mounted at zero opacity: a phase flip that lands mid layout can't
/// then drag one in from a corner. The caller owns the cross fade
/// (`.animation(_:value: listPhase)` around the `Group { list }.overlay { … }`).
public struct ListStateOverlay: View {
    public init(
        phase: ListPhase,
        loadPhase: DataPhase,
        emptyIcon: Image,
        emptyMessage: String,
        noResultsMessage: String,
        pullOffset: CGFloat = 0,
        guide: ListGuide? = nil,
        failureDetails: FailureDetails = .hidden,
        onFailureDetailsTapped: @escaping () -> Void = {},
        onClearSearch: (() -> Void)? = nil,
        onRetry: @escaping () -> Void
    ) {
        self.phase = phase
        self.loadPhase = loadPhase
        self.emptyIcon = emptyIcon
        self.emptyMessage = emptyMessage
        self.noResultsMessage = noResultsMessage
        self.pullOffset = pullOffset
        self.guide = guide
        self.failureDetails = failureDetails
        self.onFailureDetailsTapped = onFailureDetailsTapped
        self.onClearSearch = onClearSearch
        self.onRetry = onRetry
    }

    @Environment(\.isRegularLayout) private var isRegularLayout
    let phase: ListPhase
    let loadPhase: DataPhase
    let emptyIcon: Image
    let emptyMessage: String
    let noResultsMessage: String
    var pullOffset: CGFloat = 0
    var guide: ListGuide?
    let failureDetails: FailureDetails
    let onFailureDetailsTapped: () -> Void
    let onClearSearch: (() -> Void)?
    let onRetry: () -> Void

    public var body: some View {
        ZStack {
            // Each state stays mounted so the swap crossfades; a hidden one is also hidden from
            // VoiceOver, which otherwise reads every message over the loaded list.
            ListingFailedGuide(
                message: loadPhase.errorMessage ?? "",
                reason: loadPhase.failure ?? .other,
                details: failureDetails,
                onDetailsTapped: onFailureDetailsTapped,
                onRetry: onRetry
            )
            .shown(phase == .error && loadPhase.errorMessage != nil)

            emptyState
                .shown(phase == .empty)

            SearchMissGuide(message: noResultsMessage, onClear: onClearSearch)
                .shown(phase == .noResults)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .offset(y: pullOffset)
        // Let list row taps through whenever the list itself is on screen; capture them (and
        // keep the retry button live) only while a placeholder is up.
        .allowsHitTesting(phase.isPlaceholder)
    }

    @ViewBuilder
    private var emptyState: some View {
        if let guide {
            #if os(macOS)
                Color.clear.macEmptyGuide(phase == .empty ? guide : nil)
            #else
                if isRegularLayout {
                    ListGuideView(guide: guide)
                } else {
                    ScrollOrCentreGuide { ListGuideView(guide: guide) }
                }
            #endif
        } else {
            EmptyStateView(icon: emptyIcon, message: emptyMessage)
        }
    }
}

private extension View {
    func shown(_ isShown: Bool) -> some View {
        opacity(isShown ? 1 : 0)
            .accessibilityHidden(!isShown)
    }
}

/// Tracks how far a scroll view has been pulled below its resting offset (0 at rest or when
/// scrolled up), for feeding an `.overlay` that should follow a pull to refresh rubber band.
/// Keyed off `contentOffset + contentInset`, which is 0 at rest regardless of how far the
/// large title has collapsed and only goes negative on an over pull.
struct ScrollPullOffset: ViewModifier {
    @Binding var pull: CGFloat

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: CGFloat.self) {
            $0.contentOffset.y + $0.contentInsets.top
        } action: { _, overscroll in
            pull = max(0, -overscroll)
        }
    }
}

public extension View {
    func scrollPullOffset(_ pull: Binding<CGFloat>) -> some View {
        modifier(ScrollPullOffset(pull: pull))
    }
}

#Preview("Error") {
    Color.backgroundPrimary.overlay {
        ListStateOverlay(
            phase: .error, loadPhase: .failed(L10n.Error.network, reason: .unreachable),
            emptyIcon: IconKit.star, emptyMessage: "", noResultsMessage: "", onRetry: {}
        )
    }
}

#Preview("Empty") {
    Color.backgroundPrimary.overlay {
        ListStateOverlay(
            phase: .empty, loadPhase: .loaded,
            emptyIcon: IconKit.star, emptyMessage: "Star folders in Browse to see them here.",
            noResultsMessage: "", onRetry: {}
        )
    }
}
