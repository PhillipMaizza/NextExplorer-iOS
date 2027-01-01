import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesShareLinks
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

private enum Constants {
    static let segmentedControlHorizontalPadding: CGFloat = .space16
    static let segmentedControlTopPadding: CGFloat = .space8
    static let segmentedControlBottomPadding: CGFloat = .space12
}

#if os(macOS)
    public extension FocusedValues {
        /// Shared's By me or With me, published while Shared is on show.
        @Entry var sharedSegment: Binding<SharedFeature.Segment>?
    }
#endif

public struct SharedView<FolderStack: ViewModifier, Peek: ViewModifier>: View {
    @Bindable var store: StoreOf<SharedFeature>
    private let isFolderRootVisible: Bool
    private let folderStack: FolderStack
    private let filePreview: SharedFilePreview
    private let peek: @MainActor (SharedPeekRequest) -> Peek
    @State private var toastMessage: DSToastMessage?
    @State private var isSortSheetPresented = false
    @State private var loadingStage = LoadingStage.initial
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.transferRing) private var transferRing

    public init(
        store: StoreOf<SharedFeature>,
        isFolderRootVisible: Bool,
        folderStack: FolderStack,
        filePreview: @escaping SharedFilePreview,
        peek: @escaping @MainActor (SharedPeekRequest) -> Peek
    ) {
        self.store = store
        self.isFolderRootVisible = isFolderRootVisible
        self.folderStack = folderStack
        self.filePreview = filePreview
        self.peek = peek
    }

    /// Drives both the segmented control and the paged `TabView`. A tap on the control and a
    /// swipe between pages land on the same reducer action; `withAnimation` gives the tap the
    /// same slide the swipe gets for free. The Mac swaps tables instead, with no animation, so the
    /// new table never lays out mid transition.
    private var segment: Binding<SharedFeature.Segment> {
        Binding(
            get: { store.segment },
            set: { newValue in
                if isRegularLayout {
                    withTransaction(\.disablesAnimations, true) { _ = store.send(.segmentChanged(newValue)) }
                } else {
                    withAnimation(DSMotion.disclosure) { _ = store.send(.segmentChanged(newValue)) }
                }
            }
        )
    }

    private var isLoading: Bool {
        !store.phase.hasLoaded && store.isCurrentSegmentEmpty
    }

    private var showsSearch: Bool {
        !store.isCurrentSegmentEmpty || !store.searchQuery.isEmpty || isLoading
    }

    public var body: some View {
        page
            .trackingLoading($loadingStage, isLoading: isLoading, showsSearch: showsSearch)
            .paneContentInset()
            .modifier(folderStack)
        #if os(iOS)
            .modifier(SharedDetailPresentation(
                store: store,
                toast: $toastMessage,
                isRootVisible: isFolderRootVisible,
                filePreview: filePreview
            ))
        #endif
            .tint(Color.accent)
    }

    private var paneHeader: some View {
        PaneHeader(
            title: L10n.Shared.navigationTitle,
            inset: PaneInset.sectionHeader,
            bottom: PaneInset.listGap
        ) {
            DSSegmentedControl(
                L10n.Shared.navigationTitle,
                options: SharedFeature.Segment.allCases,
                selection: segment,
                label: { $0.title }
            )
        }
    }

    private var hasToolbarButton: Bool {
        !store.isCurrentSegmentEmpty || transferRing != nil
    }

    private var page: some View {
        VStack(spacing: 0) {
            #if os(macOS)
                MacSharedContent(store: store, filePreview: filePreview, peek: peek, onToast: { toastMessage = $0 }) {
                    paneHeader
                }
            #else
                if isRegularLayout {
                    paneHeader
                    SharedFilterStrip(store: store, segment: store.segment)
                    SharedPadTable(store: store, segment: store.segment)
                        .id(store.segment)
                } else {
                    DSSegmentedControl(
                        options: SharedFeature.Segment.allCases,
                        selection: segment,
                        label: { $0.title }
                    )
                    .padding(.horizontal, Constants.segmentedControlHorizontalPadding)
                    .padding(.top, Constants.segmentedControlTopPadding)
                    .padding(.bottom, Constants.segmentedControlBottomPadding)
                    TabView(selection: segment) {
                        ForEach(SharedFeature.Segment.allCases, id: \.self) { pageSegment in
                            SharedSegmentList(store: store, segment: pageSegment)
                                .tag(pageSegment)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .ignoresSafeArea(.container, edges: .bottom)
                }
            #endif
        }
        .backgroundGradient()
        // Title lives in the pinned header (see `PinnedTitleSearchHeader`), which also keeps
        // the search field visible above the paged By me/With me lists.
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        #if os(iOS)
            .safeAreaInset(edge: .top, spacing: 0) {
                if !isRegularLayout {
                    PinnedTitleSearchHeader(
                        title: L10n.Shared.navigationTitle,
                        searchText: $store.searchQuery.sending(\.searchQueryChanged),
                        extraTopPadding: hasToolbarButton ? .zero : PinnedTitleMetrics.missingToolbar,
                        shouldShowSearchField: loadingStage.showsSearch(showsSearch, isLoading: isLoading)
                    ) {
                        if case let .cached(fetchedAt) = store.dataSources[store.segment] ?? .live {
                            SavedCopyBanner(fetchedAt: fetchedAt) { store.send(.refreshRequested) }
                                .transition(.opacity)
                        }
                    }
                }
            }
        #endif
            .paneSearch(
                store.isCurrentSegmentEmpty && store.searchQuery.isEmpty
                    ? nil
                    : $store.searchQuery.sending(\.searchQueryChanged),
                prompt: L10n.Shared.searchPrompt,
                inspector: InspectorToggle(isShown: store.isInspectorOpen, isOpen: store.isInspectorOpen) {
                    store.send(.detailDismissed)
                }
            )
            .safeAreaInset(edge: .top, spacing: 0) {
                if isRegularLayout, case let .cached(fetchedAt) = store.dataSources[store.segment] ?? .live {
                    SavedCopyBanner(fetchedAt: fetchedAt) { store.send(.refreshRequested) }
                        .transition(.opacity)
                }
            }
            .animation(DSMotion.stateFade, value: store.dataSources[store.segment])
            .prefersToolbarItemsInVerticalBar()
            .transferRingToolbar()
        #if os(iOS)
            .toolbar {
                if !isRegularLayout, !store.isCurrentSegmentEmpty {
                    ToolbarItem(placement: .sortControl) {
                        SortToolbarButton(isDisabled: false) { isSortSheetPresented = true }
                    }
                }
            }
            .toolbarBackground(isRegularLayout ? .hidden : .automatic, for: .navigationBar)
        #elseif os(macOS)
            .focusedSceneValue(\.sharedSegment, segment)
        #endif
            .dsSheet(isPresented: $isSortSheetPresented) {
                SortSheet(
                    options: SharedFeature.SortOption.allCases,
                    sortOption: store.sortOption,
                    sortDirection: store.sortDirection,
                    onSelectOption: { store.send(.sortOptionChanged($0)) },
                    onSelectDirection: { store.send(.sortDirectionChanged($0)) },
                    onDismiss: { isSortSheetPresented = false }
                )
            }
        #if os(macOS)
            .modifier(SharedActionPresentations(store: store, toast: $toastMessage))
        #endif
            .dsToast($toastMessage)
            .task { store.send(.onAppear) }
            .task { await store.send(.expiryClockStarted).finish() }
            .onChange(of: store.externalRevision) { _, _ in store.send(.externalRevisionChanged) }
    }
}

private struct PreviewFolderStack: ViewModifier {
    func body(content: Content) -> some View {
        NavigationStack { content }
    }
}

@MainActor
private func sharedPreview(
    configureClient: (inout FilesClient) -> Void = { _ in },
    mutateState: (inout SharedFeature.State) -> Void = { _ in }
) -> some View {
    var state = SharedFeature.State(
        serverURL: sharedPreviewServerURL
    )
    mutateState(&state)
    var client = FilesClient.previewValue
    configureClient(&client)
    return SharedView(
        store: Store(initialState: state) { SharedFeature() } withDependencies: {
            $0.filesClient = client
        },
        isFolderRootVisible: true,
        folderStack: PreviewFolderStack(),
        filePreview: { _, _ in nil },
        peek: { _ in EmptyModifier() }
    )
}

#Preview("By me: content") {
    sharedPreview()
}

#Preview("Empty: With me") {
    sharedPreview(configureClient: { $0.sharedWithMeLinks = { _ in [] } })
}

#Preview("Loading") {
    sharedPreview(mutateState: { $0.phases[.byMe] = .loading })
}

#Preview("Error") {
    sharedPreview(mutateState: {
        $0.phases[.byMe] = .failed(L10n.EmptyState.loadFailed)
    })
}
