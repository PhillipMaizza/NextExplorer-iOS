import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesShareLinks
import FilesSupport
import Foundation
import Localization
import SwiftUI

/// The "Shared" tab: a segmented view over share links the user created ("By me") and
/// links others granted them ("With me"). Backed by `GET /api/shares` and
/// its shared with me variant. Deleting is owner only, so
/// it's offered on a "By me" share page only.
@Reducer
public struct SharedFeature {
    public enum Segment: String, Hashable, Sendable, CaseIterable {
        case byMe
        case withMe

        var title: String {
            switch self {
            case .byMe: L10n.Shared.segmentByMe
            case .withMe: L10n.Shared.segmentWithMe
            }
        }
    }

    public enum SortOption: String, Hashable, Sendable, CaseIterable {
        case dateShared
        case name
        case expiration

        public var title: String {
            switch self {
            case .dateShared: L10n.Sort.dateShared
            case .name: L10n.Sort.name
            case .expiration: L10n.Sort.expiration
            }
        }

        public var icon: Image {
            switch self {
            case .dateShared: IconKit.calendar
            case .name: IconKit.textformat
            case .expiration: IconKit.calendar
            }
        }
    }

    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        /// The account scope the saved lists are filed under, captured when this state was created.
        let cacheScope: String
        var segment: Segment = .byMe
        var byMe: IdentifiedArrayOf<Share> = []
        public var withMe: IdentifiedArrayOf<Share> = []
        /// Per segment load lifecycle. Each segment loads once on first view (`.loaded`);
        /// switching back doesn't rehit the server unless the user pulls to refresh or the
        /// last attempt `.failed`.
        var phases: [Segment: DataPhase] = [:]
        /// Per segment: `.cached` while that segment shows an offline copy, `.live` once a fetch
        /// lands. Absent means `.live`.
        var dataSources: [Segment: CachedListSource] = [:]
        var refreshFailures: [Segment: RefreshFailure] = [:]
        /// A failed delete, shown as a toast. Cleared once shown, so the same failure twice toasts
        /// twice.
        var actionErrorMessage: String?
        /// A saved edit, confirmed with a toast once and then cleared like `actionErrorMessage`.
        var actionSuccessMessage: String?
        var deleteConfirmationShare: Share?
        var deletingIDs: Set<Share.ID> = []
        /// The share being edited and where it shows: a pushed page, a sheet, or a detail popover.
        @Presents var edit: EditShareFeature.State?
        var customShareID: Share.ID?
        var detail: Detail?
        var searchQuery = ""
        /// The people row's pick per segment; absent means `.all`.
        var filters: [Segment: Filter] = [:]
        var sortOption: SortOption = .dateShared
        var sortDirection: SortDirection = .descending
        /// `userId -> display name`, resolved from `GET /api/users/shareable` so a
        /// user specific share can name its recipients instead of just "Specific users".
        var userNames: [String: String] = [:]
        var userEmails: [String: String] = [:]
        var shareFiles: [Share.ID: FileItem] = [:]
        var requestedShareFileIDs: Set<Share.ID> = []
        /// Ticked on a timer (`expiryTick`) so a link that expires, or whose day countdown
        /// changes, while the tab is open updates on its own. Starts at `.distantPast`, so nothing
        /// reads as expired until the view's `TimelineView` sends the first real `now`, which
        /// it does immediately on appear. A non `Date()` default keeps `State()` deterministic.
        var now: Date = .distantPast
        @Shared(.inMemory(ShareLinksRevision.key)) var externalRevision = 0

        public init(serverURL: URL) {
            self.serverURL = serverURL
            @Dependency(\.cacheScope) var cacheScopeSource
            cacheScope = cacheScopeSource.current()
        }

        var failureDetails = FailureDetails.hidden

        var phase: DataPhase {
            phase(for: segment)
        }

        func phase(for segment: Segment) -> DataPhase {
            phases[segment] ?? .idle
        }

        /// The current segment's first load failure text, if that's still its state.
        var errorMessage: String? {
            phase.errorMessage
        }

        func isExpired(_ share: Share) -> Bool {
            share.isExpired(now: now)
        }

        func shares(for segment: Segment) -> IdentifiedArrayOf<Share> {
            switch segment {
            case .byMe: byMe
            case .withMe: withMe
            }
        }

        mutating func setShares(_ shares: [Share], for segment: Segment) {
            switch segment {
            case .byMe: byMe = .firstWins(shares)
            case .withMe: withMe = .firstWins(shares)
            }
        }

        private func peopleNames(of share: Share) -> [String] {
            ([share.ownerId] + (share.permittedUserIds ?? [])).compactMap { userNames[$0] }
        }

        var isSearching: Bool {
            !searchQuery.isEmpty
        }

        var displayedShares: IdentifiedArrayOf<Share> {
            displayedShares(for: segment)
        }

        func displayedShares(for segment: Segment) -> IdentifiedArrayOf<Share> {
            let term = SearchTerm(searchQuery)
            let base = isSearching
                ? shares(for: segment).filter { share in
                    term.matches(share.displayName)
                        || term.matches(share.sourcePath ?? "")
                        || term.matches(share.sourceName ?? "")
                        || peopleNames(of: share).contains { term.matches($0) }
                }
                : shares(for: segment)
            let sorted = base.sorted { lhs, rhs in
                switch sortOption {
                case .name:
                    lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
                case .dateShared:
                    lhs.createdAt < rhs.createdAt
                case .expiration:
                    (lhs.expiresAt ?? .distantFuture) < (rhs.expiresAt ?? .distantFuture)
                }
            }
            return IdentifiedArrayOf.firstWins(sortDirection.ordered(sorted))
        }

        /// No shares in the current segment at all (before search): drives the empty state.
        var isCurrentSegmentEmpty: Bool {
            isEmpty(for: segment)
        }

        func isEmpty(for segment: Segment) -> Bool {
            shares(for: segment).isEmpty
        }

        /// A search that, with the people row's filter, left nothing to show.
        func isLoadingFirstPeople(for segment: Segment) -> Bool {
            segment == .byMe && phase(for: segment) == .loading && isEmpty(for: segment)
        }

        func isSearchWithoutResults(for segment: Segment) -> Bool {
            isSearching && !shares(for: segment).isEmpty && items(for: segment).isEmpty
        }

        func noResultsMessage(for segment: Segment) -> String {
            filters[segment] != nil && !displayedShares(for: segment).isEmpty
                ? L10n.Shared.noSearchMatchesFiltered(searchQuery)
                : L10n.Shared.noSearchMatches(searchQuery)
        }

        func emptyMessage(for segment: Segment) -> String {
            segment.emptyMessage
        }

        /// Owner display name for a "With me" share: the recipient payload only carries
        /// `ownerId`, resolved against the shareable users list.
        func sharedByLabel(for share: Share) -> String {
            userNames[share.ownerId] ?? L10n.Shared.sharedByUnknown
        }

        public var isInspectorOpen: Bool {
            detail.flatMap(item(for:)) != nil
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case expiryClockStarted
        case expiryTick(Date)
        case externalRevisionChanged
        case segmentChanged(Segment)
        case reopened
        case searchQueryChanged(String)
        case filterChanged(Segment, Filter)
        case refreshRequested
        case failureDetailsButtonTapped
        case byMeRefreshRequested
        case sortOptionChanged(SortOption)
        case sortDirectionChanged(SortDirection)
        case sharesResponse(Segment, Result<[Share], FilesClientError>)
        /// A segment's saved list read off the main actor after an offline failure, `nil` when none is stored.
        case offlineSharesResolved(Segment, cached: [Share]?, fetchedAt: Date?, error: FilesClientError)
        /// A segment's saved list read off the main actor to paint a first load.
        case cachedSharesPainted(Segment, [Share])
        case usersResponse([User])
        case shareFileNeeded(Share)
        case shareFileResponse(Share.ID, FileMetadata)
        case shareFileFailed(Share.ID)
        case deleteButtonTapped(Share)
        case deleteConfirmed
        case deleteCancelled
        case deleteResponse(Share.ID, Result<Bool, FilesClientError>)
        case editButtonTapped(Share)
        case editPopoverButtonTapped(Share, ShareEditKind)
        case editPopoverDismissed
        case accessChoiceChosen(Share, ShareAccessChoice)
        case permissionsChosen(Share, SharePermissions)
        case edit(PresentationAction<EditShareFeature.Action>)
        case actionToastShown
        case detailOpened(Segment, Item.ID)
        case detailDismissed
        case detailShareSelected(Share.ID?)
        case openButtonTapped(Share)
        case downloadButtonTapped(Share)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case openFolder(path: String, title: String)
            case downloadRequested([FileItem])
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.jsonCacheStore) var jsonCacheStore
    @Dependency(\.date) var date
    @Dependency(\.continuousClock) var clock

    static func cacheNamespace(_ segment: Segment) -> String {
        "shares.\(segment.rawValue)"
    }

    /// Per segment, so a spammed pull to refresh (or a fast segment reselect) supersedes the
    /// previous same segment load instead of racing it, while the other segment keeps loading.
    enum CancelID: Hashable {
        case load(Segment)
        case expiryClock
        case users
    }

    static let expiryCheckInterval: Duration = .seconds(30)

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceShared)
            .ifLet(\.$edit, action: \.edit) {
                EditShareFeature()
            }
    }
}
