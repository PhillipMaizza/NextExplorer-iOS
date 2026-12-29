import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let fadeHeight: CGFloat = .space8
    static let titleMinimumScale: CGFloat = 0.7
}

public enum PinnedTitleMetrics {
    /// `.size44` aligns on iOS 18 through 25; iOS 26's taller glass nav bar reserves ~10pt more,
    /// measured against the Downloads tab title.
    public static var missingToolbar: CGFloat {
        if #available(iOS 26.0, macOS 26.0, *) {
            .size44 + .space8 + .space2
        } else {
            .size44
        }
    }
}

/// A large title and an always visible search field pinned ABOVE the scrolling list, instead of
/// in the navigation bar. A system large title only stays large while the scroll offset is 0 and
/// collapses to inline the instant the content settles below an always on `.searchable` drawer
/// (or a fresh scroll container lands its offset there on load). Rendering the title and search
/// as ordinary pinned content sidesteps that entirely: the title never collapses and the search
/// field never scrolls away.
///
/// The host keeps its navigation bar for the back button and toolbar actions, but with the
/// system title hidden (`.navigationBarTitleDisplayMode(.inline)` + no title text).
public struct PinnedTitleSearchHeader<Accessory: View>: View {
    let title: String
    /// The selection count shown in place of `title` while selecting (`nil` otherwise). It swaps in
    /// and out with the selection circles, in the same step and motion, not when select mode flips.
    var selectionTitle: String?
    var subtitle: String?
    var crumbs: [PathCrumb] = []
    var onCrumbTapped: (PathCrumb) -> Void = { _ in }
    @Binding var searchText: String
    var prompt: String = L10n.Common.search
    /// Extra padding above the title. A screen whose nav bar carries no toolbar actions (e.g.
    /// Settings) sits higher than one that does; pass the actions' height here so every tab's
    /// title lines up.
    var extraTopPadding: CGFloat = 0
    /// Whether to render the search field. A screen that only needs the pinned large title
    /// without filtering (Settings) passes `false`.
    var shouldShowSearchField: Bool = true
    /// Whether the short fade below the header melts into scrolling content. A Mac table keeps
    /// its column headers pinned right below, where the fade would only tint them.
    var shouldFadeIntoContent: Bool = true
    /// A search for the typed text is waiting or running: the field's magnifier turns into a
    /// spinner (a thin bar under the header on the Mac, whose field is in the toolbar), so a list
    /// already on screen still says a newer answer is coming.
    var isSearchPending: Bool = false
    var inspector: InspectorToggle?
    var titleBadges: [TitleBadge]
    /// Rendered below the search field, e.g. a search scope segmented control plus type filter
    /// chips while searching.
    @ViewBuilder var accessory: () -> Accessory

    public init(
        title: String,
        selectionTitle: String? = nil,
        subtitle: String? = nil,
        crumbs: [PathCrumb] = [],
        onCrumbTapped: @escaping (PathCrumb) -> Void = { _ in },
        searchText: Binding<String>,
        prompt: String = L10n.Common.search,
        extraTopPadding: CGFloat = 0,
        shouldShowSearchField: Bool = true,
        shouldFadeIntoContent: Bool = true,
        isSearchPending: Bool = false,
        inspector: InspectorToggle? = nil,
        titleBadges: [TitleBadge] = [],
        @ViewBuilder accessory: @escaping () -> Accessory
    ) {
        self.title = title
        self.selectionTitle = selectionTitle
        self.subtitle = subtitle
        self.crumbs = crumbs
        self.onCrumbTapped = onCrumbTapped
        _searchText = searchText
        self.prompt = prompt
        self.extraTopPadding = extraTopPadding
        self.shouldShowSearchField = shouldShowSearchField
        self.shouldFadeIntoContent = shouldFadeIntoContent
        self.isSearchPending = isSearchPending
        self.inspector = inspector
        self.titleBadges = titleBadges
        self.accessory = accessory
    }

    @FocusState private var isFocused: Bool
    #if os(iOS)
        @Shared(.inMemory(SearchFocusRequest.key)) private var searchFocusRequests = 0
        @State private var isOnScreen = false
    #endif
    @Environment(\.areSelectionIndicatorsShown) private var areSelectionIndicatorsShown
    @Environment(\.isRegularLayout) private var isRegularLayout

    #if os(iOS)
        /// The selection count is up on the screen on show: the moment slide to select can be tried.
        private var shouldShowSlideTip: Bool {
            isOnScreen && selectionTitle != nil && (areSelectionIndicatorsShown ?? true)
        }
    #endif

    private var shownTitle: String {
        guard let selectionTitle, areSelectionIndicatorsShown ?? true else { return title }
        return selectionTitle
    }

    public var body: some View {
        if isRegularLayout {
            regularHeader
        } else {
            #if os(iOS)
                header
                    .onAppear { isOnScreen = true }
                    .onDisappear { isOnScreen = false }
                    // ⌘F from a keyboard focuses the field of the screen on show.
                    .onChange(of: searchFocusRequests) {
                        if isOnScreen, shouldShowSearchField {
                            isFocused = true
                        }
                    }
            #endif
        }
    }

    private var regularHeader: some View {
        VStack(alignment: .leading, spacing: 0) {
            PaneHeader(
                title: shownTitle,
                subtitle: subtitle,
                crumbs: crumbs,
                onCrumbTapped: onCrumbTapped,
                inset: PaneInset.sectionHeader,
                bottom: PaneInset.listGap
            )
            accessory()
        }
        .frame(maxWidth: .infinity)
        .background(Color.regularCard)
        .overlay(alignment: .bottom) {
            if isSearchPending {
                DSProgressBar(value: nil)
                    .accessibilityLabel(L10n.Common.loading)
                    .allowsHitTesting(false)
            }
        }
        .paneSearch(shouldShowSearchField ? $searchText : nil, prompt: prompt, inspector: inspector)
        #if os(iOS)
            .reservingToolbarHeight()
        #endif
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: .space12) {
            HStack(alignment: .lastTextBaseline, spacing: .space8) {
                Text(shownTitle)
                    .type(.headline2, style: .primaryOnSurface)
                    .contentTransition(.numericText())
                    .animation(DSMotion.selectModeStep, value: shownTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(Constants.titleMinimumScale)
                #if os(iOS)
                    .popoverTip(shouldShowSlideTip ? SlideToSelectTip() : nil, arrowEdge: .top)
                    .tipImageStyle(Color.accent)
                #endif
                    .truncationMode(.tail)
                    .accessibilityAddTraits(.isHeader)
                if selectionTitle == nil {
                    ForEach(titleBadges, id: \.label, content: TitleBadgeButton.init)
                }
                Spacer(minLength: 0)
            }

            if shouldShowSearchField {
                searchField
            }
            accessory()
        }
        .padding(.horizontal, .space16)
        .padding(.top, .space8 + extraTopPadding)
        .padding(.bottom, .space4)
        // Solid top color behind the title/search (matches the `backgroundGradient()` top stop,
        // so it reads seamless) so scrolled rows never bleed through the header. A short fade
        // tail sits just below the header edge to melt into the list gradient instead of ending
        // on a hard band. The tail's height is reserved as bottom padding, so at rest the content
        // starts below the fade and only rows scrolled up pass under it.
        .background(Color.backgroundPrimary.ignoresSafeArea(edges: .top))
        .background(alignment: .bottom) {
            if shouldFadeIntoContent {
                LinearGradient(
                    colors: [Color.backgroundPrimary, Color.backgroundPrimary.opacity(0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: Constants.fadeHeight)
                .offset(y: Constants.fadeHeight)
                .allowsHitTesting(false)
            }
        }
        .padding(.bottom, shouldFadeIntoContent ? Constants.fadeHeight : 0)
    }

    private var searchField: some View {
        SearchPill(text: $searchText, prompt: prompt, isPending: isSearchPending, isFocused: $isFocused)
    }
}

public extension PinnedTitleSearchHeader where Accessory == EmptyView {
    init(
        title: String,
        selectionTitle: String? = nil,
        subtitle: String? = nil,
        searchText: Binding<String>,
        prompt: String = L10n.Common.search,
        extraTopPadding: CGFloat = 0,
        shouldShowSearchField: Bool = true,
        shouldFadeIntoContent: Bool = true,
        isSearchPending: Bool = false,
        inspector: InspectorToggle? = nil
    ) {
        self.init(
            title: title,
            selectionTitle: selectionTitle,
            subtitle: subtitle,
            searchText: searchText,
            prompt: prompt,
            extraTopPadding: extraTopPadding,
            shouldShowSearchField: shouldShowSearchField,
            shouldFadeIntoContent: shouldFadeIntoContent,
            isSearchPending: isSearchPending,
            inspector: inspector
        ) { EmptyView() }
    }
}

public struct FocusSearchAction {
    public init(perform: @escaping () -> Void) {
        self.perform = perform
    }

    let perform: () -> Void

    public func callAsFunction() {
        perform()
    }
}

public extension FocusedValues {
    @Entry var focusSearchField: FocusSearchAction?
}

#if os(iOS)
    /// ⌘F on an iPad keyboard: the screen on show focuses its search field.
    public enum SearchFocusRequest {
        static let key = "searchFocusRequest"

        @MainActor
        public static func post() {
            @Shared(.inMemory(key)) var requests = 0
            $requests.withLock { $0 += 1 }
        }
    }
#endif

#Preview("Empty") {
    PinnedTitleSearchHeader(title: "Files", searchText: .constant(""))
        .previewCanvasWidth(.sheet)
}

#Preview("Typed") {
    PinnedTitleSearchHeader(title: "Files", searchText: .constant("report"))
        .previewCanvasWidth(.sheet)
}

#Preview("Search pending") {
    PinnedTitleSearchHeader(title: "Files", searchText: .constant("report"), isSearchPending: true)
        .previewCanvasWidth(.sheet)
}
