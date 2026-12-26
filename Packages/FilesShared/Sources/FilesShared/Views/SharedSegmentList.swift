import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import Localization
import SwiftUI

/// One page of the Shared tab's paged `TabView`: the people row and the list of shared items
/// for a single segment, with its own skeleton, empty or error overlay and pull to refresh. Reads
/// only its segment's slice of the store so a swipe reveals real content, not the active segment's.
struct SharedSegmentList: View {
    let store: StoreOf<SharedFeature>
    let segment: SharedFeature.Segment

    private enum Constants {
        /// Redacted skeleton rows, keyed by the placeholder name length. Uneven so the skeleton
        /// doesn't line up as flat columns.
        static let skeletonNameLengths = [9, 14, 6, 11, 8, 13, 7, 10]
        static let skeletonSharerLengths = [10, 13, 7, 12, 9, 14, 8, 11]
        static let skeletonPersonLength = 8
        static let skeletonPeopleCount = 5
    }

    /// How far the list is pulled below rest, fed to the empty/error overlay so it follows the
    /// pull to refresh rubber band instead of staying pinned.
    @State private var pullOffset: CGFloat = 0

    private var phase: DataPhase {
        store.state.phase(for: segment)
    }

    private var isEmpty: Bool {
        store.state.isEmpty(for: segment)
    }

    /// The card skeleton until this segment has been fetched once, then error / empty /
    /// no results / list.
    private var listPhase: ListPhase {
        .derive(
            hasError: phase.errorMessage != nil,
            hasLoaded: phase.hasLoaded,
            isEmpty: isEmpty,
            hasNoResults: store.state.isSearchWithoutResults(for: segment)
        )
    }

    /// The people row rides the list's scroll offset from above the first row instead of being
    /// a row itself, so it scrolls with the items yet runs edge to edge past the inset cards.
    @State private var scrollOffset: CGFloat = 0
    @State private var railHeight: CGFloat = 0
    @State private var loadingStage = LoadingStage.initial

    private var isRailShown: Bool {
        listPhase == .loading ? loadingStage == .due : store.state.isFilterRowVisible(for: segment)
    }

    var body: some View {
        let showsRail = isRailShown
        list(showsRail: showsRail)
            .trackingLoading($loadingStage, isLoading: listPhase == .loading)
            .overlay(alignment: .top) {
                if showsRail {
                    SharedScrollFollower(offset: $scrollOffset) {
                        railCard.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { railHeight = $0 }
                    }
                }
            }
    }

    private func list(showsRail: Bool) -> some View {
        let sections = store.state.itemSections(for: segment)
        return DSGroupedList {
            if listPhase == .loading {
                if loadingStage == .due {
                    skeletonRows
                }
            } else {
                section(for: sections.active, header: nil)
                if !sections.expired.isEmpty {
                    section(for: sections.expired, header: L10n.Shared.sectionExpired)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .contentMargins(.horizontal, .space16, for: .scrollContent)
        .contentMargins(.top, (showsRail ? railHeight : 0) + .space4, for: .scrollContent)
        .onScrollGeometryChange(for: CGFloat.self) {
            $0.contentOffset.y + $0.contentInsets.top
        } action: { _, offset in
            scrollOffset = offset
        }
        .backgroundGradient(bottomEdge: .faded)
        .scrollPullOffset($pullOffset)
        .dismissKeyboardOnTap()
        .overlay { stateOverlay(showsRail: showsRail) }
        .syncRefreshFeedback(errorMessage: phase.errorMessage, shouldSignalErrorHaptic: false) {
            await store.send(.refreshRequested).finish()
        }
    }

    private func stateOverlay(showsRail: Bool) -> some View {
        ListStateOverlay(
            phase: listPhase,
            loadPhase: phase,
            emptyIcon: IconKit.link,
            emptyMessage: store.state.emptyMessage(for: segment),
            noResultsMessage: store.state.noResultsMessage(for: segment),
            pullOffset: pullOffset,
            guide: segment.guide,
            failureDetails: store.failureDetails,
            onFailureDetailsTapped: { store.send(.failureDetailsButtonTapped) },
            onClearSearch: { store.send(.searchQueryChanged("")) },
            onRetry: { store.send(.refreshRequested) }
        )
        .padding(.top, showsRail ? railHeight : 0)
        .animation(DSMotion.contentReveal, value: listPhase)
    }

    /// Redacted stand ins that sit in the same grouped `List` as the real rows (and the Mac
    /// table's skeleton rows). Shine suppressed under Reduce Motion.
    static let placeholderShares: [Share] = Constants.skeletonNameLengths.enumerated().map { index, length in
        Share(
            id: "skeleton/\(index)", shareToken: "MMMMMMMMMM", ownerId: "skeleton",
            sourcePath: String(repeating: "M", count: length), isDirectory: index.isMultiple(of: 2),
            accessMode: .readonly, sharingType: .anyone, hasPassword: false,
            createdAt: .distantPast, updatedAt: .distantPast
        )
    }

    private var skeletonRows: some View {
        Section {
            let items = segment == .byMe ? Self.placeholderItems : Self.receivedPlaceholderItems
            ForEach(items) { item in
                SharedItemRow(
                    item: item,
                    serverURL: store.serverURL,
                    isByMe: segment == .byMe,
                    isDeleting: false,
                    shouldShowDivider: item.id != items.first?.id,
                    onTap: {}
                )
                .redacted(reason: .placeholder)
                .shimmering()
                .allowsHitTesting(false)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.backgroundSecondary)
                .listRowSeparator(.hidden)
            }
        }
    }

    static let placeholderItems: [SharedFeature.Item] = placeholderShares.map { share in
        SharedFeature.Item(
            id: share.id,
            name: share.displayName,
            location: share.displayName,
            shares: [share],
            badges: [ShareBadge(
                id: share.id,
                isAnyone: true,
                people: [],
                unnamedCount: 0,
                expiry: nil
            )],
            isExpired: false
        )
    }

    static let receivedPlaceholderItems: [SharedFeature.Item] = zip(
        placeholderShares,
        Constants.skeletonSharerLengths
    ).map { share, sharerLength in
        SharedFeature.Item(
            id: share.id,
            name: share.displayName,
            location: nil,
            shares: [share],
            badges: [ShareBadge(
                id: share.id,
                isAnyone: false,
                people: [SharePerson(id: share.id, name: SkeletonEntry.text(sharerLength))],
                unnamedCount: 0,
                expiry: nil
            )],
            isExpired: false
        )
    }

    private static let placeholderPeople: [SharedFeature.FilterOption] = placeholderShares
        .prefix(Constants.skeletonPeopleCount)
        .map { SharedFeature.FilterOption(
            filter: .people([$0.id]),
            name: SkeletonEntry.text(Constants.skeletonPersonLength),
            count: 0
        ) }

    @ViewBuilder
    private var railCard: some View {
        if listPhase == .loading {
            SharedPeopleRail(options: Self.placeholderPeople, selection: .all, onSelect: { _ in })
                .redacted(reason: .placeholder)
                .shimmering()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .railCard()
        } else {
            rail
        }
    }

    private var rail: some View {
        let picked = store.state.pickedPeople(for: segment).count
        return VStack(spacing: .space8) {
            SharedPeopleRail(
                options: store.state.filterOptions(for: segment),
                selection: store.state.filter(for: segment),
                onSelect: select
            )
            if picked > 0 {
                HStack {
                    Text(L10n.Shared.filteredByPeople(picked)).type(.body3(.regular), style: .secondary)
                    Spacer(minLength: .space8)
                    Button(L10n.Common.clear) { select(.all) }
                        .buttonStyle(.ds(.ghost, size: .small))
                }
                .padding(.horizontal, .space16)
            }
        }
        .railCard()
    }

    private func select(_ filter: SharedFeature.Filter) {
        withAnimation(DSMotion.listDiff) { _ = store.send(.filterChanged(segment, filter)) }
    }

    private func section(for items: [SharedFeature.Item], header: String?) -> some View {
        let firstID = items.first?.id
        return Section {
            // The row draws its own divider on top of every item but the first.
            ForEach(items) { item in
                SharedItemRow(
                    item: item,
                    serverURL: store.serverURL,
                    isByMe: segment == .byMe,
                    isDeleting: item.shares.allSatisfy(store.state.isDeleting),
                    shouldShowDivider: item.id != firstID,
                    onTap: { store.send(.detailOpened(segment, item.id)) }
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.backgroundSecondary)
                .listRowSeparator(.hidden)
            }
        } header: {
            if let header {
                DSFieldLabel(header).listTitleEdge()
            }
        }
    }
}

private extension View {
    func railCard() -> some View {
        padding(.vertical, .space12)
            .background(Color.backgroundSecondary)
            .clipShape(RoundedRectangle(cornerRadius: .radiusCard, style: .continuous))
            .padding(.horizontal, .space16)
            .padding(.top, .space4)
            .padding(.bottom, .space12)
    }
}

@MainActor
private func segmentListPreview(
    _ mutate: (inout SharedFeature.State) -> Void
) -> some View {
    var state = SharedFeature.State(
        serverURL: sharedPreviewServerURL
    )
    state.now = Date()
    state.userNames = Dictionary(uniqueKeysWithValues: Share.previewShareableUsers.map { (
        $0.id,
        $0.displayLabel
    ) })
    mutate(&state)
    let store = Store(initialState: state) { SharedFeature() } withDependencies: {
        $0.filesClient = .previewValue
    }
    return SharedSegmentList(store: store, segment: .byMe)
        .backgroundGradient()
}

/// Shifts its content up by the list's scroll offset. The offset is read here, not in the list's
/// body, so scrolling redraws only the people row instead of rebuilding every item each frame.
private struct SharedScrollFollower<Content: View>: View {
    @Binding var offset: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        content.offset(y: -offset)
    }
}

#Preview("Segment: content") {
    segmentListPreview {
        $0.byMe = IdentifiedArray(uniqueElements: Share.previewSharedByMe)
        $0.phases[.byMe] = .loaded
    }
}

#Preview("Segment: filtered to a person") {
    segmentListPreview {
        $0.byMe = IdentifiedArray(uniqueElements: Share.previewSharedByMe)
        $0.phases[.byMe] = .loaded
        $0.filters[.byMe] = .people(["u6"])
    }
}

#Preview("Segment: loading") {
    segmentListPreview { $0.phases[.byMe] = .loading }
}

#Preview("Segment: empty") {
    segmentListPreview { $0.phases[.byMe] = .loaded }
}

#Preview("Segment: error") {
    segmentListPreview { $0.phases[.byMe] = .failed(L10n.EmptyState.loadFailed) }
}

#Preview("Segment: no search results") {
    segmentListPreview {
        $0.byMe = IdentifiedArray(uniqueElements: Share.previewSharedByMe)
        $0.phases[.byMe] = .loaded
        $0.searchQuery = "zzzznomatch"
    }
}
