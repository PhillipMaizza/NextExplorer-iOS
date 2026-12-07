import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

private enum Constants {
    static let segmentedControlHorizontalPadding: CGFloat = .space16
    static let segmentedControlTopPadding: CGFloat = .space8
    static let segmentedControlBottomPadding: CGFloat = .space12
    /// How often the view rechecks whether an open link has crossed its expiry.
    static let expiryCheckInterval: TimeInterval = 30
}

struct SharedView: View {
    @Bindable var store: StoreOf<SharedFeature>
    var folders: StoreOf<BrowseTabFeature>?
    @State private var toastMessage: DSToastMessage?
    @State private var isSortSheetPresented = false
    @Environment(\.isRegularLayout) private var isRegularLayout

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

    var body: some View {
        stack
        #if os(iOS)
            .modifier(SharedDetailPresentation(
                store: store,
                toast: $toastMessage,
                isRootVisible: folders?.path.isEmpty ?? true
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

    @ViewBuilder
    private var stack: some View {
        if let folders {
            SharedFolderStack(store: folders) { page.paneContentInset() }
        } else {
            NavigationStack { page.paneContentInset() }
        }
    }

    private var page: some View {
        VStack(spacing: 0) {
            #if os(macOS)
                MacSharedContent(store: store, onToast: { toastMessage = $0 }) { paneHeader }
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
                        searchText: $store.searchQuery.sending(\.searchQueryChanged)
                    )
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
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !isRegularLayout, case let .cached(fetchedAt) = store.dataSources[store.segment] ?? .live {
                    DSNote(L10n.Browse.offlineBannerDetail(OfflineRelativeTime.string(from: fetchedAt)), kind: .warning)
                        .padding(.horizontal, .space16)
                        .padding(.vertical, .space8)
                        .background(Color.backgroundPrimary, ignoresSafeAreaEdges: .bottom)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(DSMotion.stateFade, value: store.dataSources[store.segment])
            .prefersToolbarItemsInVerticalBar()
        #if os(iOS)
            .toolbar {
                if !isRegularLayout {
                    ToolbarItem(placement: .sortControl) {
                        SortToolbarButton(isDisabled: store.isCurrentSegmentEmpty) { isSortSheetPresented = true }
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
                    directions: BrowseFeature.SortDirection.allCases,
                    sortOption: store.sortOption,
                    sortDirection: store.sortDirection,
                    optionIcon: { $0.icon },
                    optionTitle: { $0.title },
                    directionIcon: { $0.icon },
                    directionTitle: { $0.title },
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
            .task {
                while !Task.isCancelled {
                    store.send(.expiryTick(Date()))
                    try? await Task.sleep(for: .seconds(Constants.expiryCheckInterval))
                }
            }
            .onChange(of: store.externalRevision) { _, _ in store.send(.externalRevisionChanged) }
    }
}

private struct SharedFolderStack<Root: View>: View {
    @Bindable var store: StoreOf<BrowseTabFeature>
    @ViewBuilder let root: () -> Root

    var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            root()
        } destination: { screen in
            BrowseContentView(store: screen)
                .hidesSystemBackOnMac()
        }
        .platformAccentTint()
        .instantPushOnMac(depth: store.path.count)
        #if os(iOS)
            .modifier(PadFolderInspector(screen: store.pushedFolder))
        #endif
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
    return SharedView(store: Store(initialState: state) { SharedFeature() } withDependencies: {
        $0.filesClient = client
    })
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
