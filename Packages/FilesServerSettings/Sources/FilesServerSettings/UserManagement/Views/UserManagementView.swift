import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

/// The admin user list (web `UserList`). Pushed from Settings; a tap pushes `UserDetailView`
/// onto the same navigation stack.
public struct UserManagementView: View {
    @Bindable var store: StoreOf<UserManagementFeature>

    public init(store: StoreOf<UserManagementFeature>) {
        self.store = store
    }

    public var body: some View {
        DSGroupedList {
            Section {
                ForEach(store.displayedUsers) { user in
                    Button {
                        store.send(.userButtonTapped(user.id))
                    } label: {
                        UserRow(user: user)
                    }
                    .buttonStyle(DSPressableButtonStyle())
                    .listRowBackground(Color.backgroundSecondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, .space4, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .backgroundGradient(bottomEdge: .faded)
        .dismissKeyboardOnTap()
        .overlay { overlay }
        .safeAreaInset(edge: .top, spacing: 0) {
            PinnedTitleSearchHeader(
                title: L10n.UserManagement.navigationTitle,
                searchText: $store.searchQuery.sending(\.searchQueryChanged),
                prompt: L10n.UserManagement.searchPrompt
            )
        }
        // Title lives in the pinned header (see `PinnedTitleSearchHeader`).
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .prefersToolbarItemsInVerticalBar()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                #if os(macOS)
                    SortMenu(
                        options: UserManagementFeature.SortOption.allCases,
                        directions: SortDirection.allCases,
                        sortOption: store.sortOption,
                        sortDirection: store.sortDirection,
                        optionTitle: { $0.title },
                        directionTitle: { $0.title },
                        onSelectOption: { store.send(.sortOptionChanged($0)) },
                        onSelectDirection: { store.send(.sortDirectionChanged($0)) },
                        isDisabled: store.users.isEmpty
                    )
                #else
                    SortToolbarButton(isDisabled: store.users.isEmpty) { store.send(.sortSheetButtonTapped) }
                #endif
            }
            if #available(iOS 26.0, macOS 26.0, *) {
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { store.send(.createUserButtonTapped) } label: {
                    IconKit.plus.foregroundStyle(Color.primaryDS)
                }
                .accessibilityLabel(L10n.UserManagement.createUser)
            }
        }
        .refreshable { await store.send(.refreshRequested).finish() }
        .navigationDestination(item: $store.scope(state: \.detail, action: \.detail)) { detailStore in
            UserDetailView(hasVolumesTab: store.isUserVolumesEnabled == true, store: detailStore)
        }
        .dsSheet(isPresented: createSheetPresented) {
            CreateUserSheet(store: store)
        }
        .dsSheet(isPresented: passwordSheetPresented) {
            SetPasswordSheet(store: store)
        }
        .dsSheet(isPresented: sortSheetPresented) {
            SortSheet(
                options: UserManagementFeature.SortOption.allCases,
                sortOption: store.sortOption,
                sortDirection: store.sortDirection,
                onSelectOption: { store.send(.sortOptionChanged($0)) },
                onSelectDirection: { store.send(.sortDirectionChanged($0)) },
                onDismiss: { store.send(.sortSheetDismissed) }
            )
        }
        .task { store.send(.onAppear) }
    }

    @ViewBuilder
    private var overlay: some View {
        if store.phase == .loading, store.users.isEmpty {
            DSSpinner()
        } else if let error = store.phase.errorMessage, store.users.isEmpty {
            EmptyGuide(title: L10n.Common.loadFailedTitle) {
                EmptyGuideTile(icon: IconKit.error, tone: .negative)
            } detail: {
                GuideBody(error)
                GuideButton(L10n.Common.retry) { store.send(.refreshRequested) }
                    .padding(.top, .space4)
            }
        } else if store.users.isEmpty {
            EmptyStateView(icon: IconKit.people, message: L10n.UserManagement.emptyList)
        } else if store.isSearchWithoutResults {
            EmptyStateView(icon: IconKit.search, message: L10n.UserManagement.noSearchMatches(store.searchQuery))
        }
    }

    // MARK: Bindings

    private var sortSheetPresented: Binding<Bool> {
        .shown(store.sortSheet == .shown, onDismiss: { store.send(.sortSheetDismissed) })
    }

    private var createSheetPresented: Binding<Bool> {
        .shown(store.createSheet != nil, onDismiss: { store.send(.createSheetDismissed) })
    }

    private var passwordSheetPresented: Binding<Bool> {
        .shown(store.passwordSheet != nil, onDismiss: { store.send(.passwordSheetDismissed) })
    }
}

// MARK: Shared sheet chrome

/// A label, a `DSTextField`/`DSSecureField` and an optional inline error: the repeating form
/// row shared by the user management sheets and the detail Profile tab.
struct LabeledField<Content: View>: View {
    let title: String
    let help: String?
    @ViewBuilder let content: Content
    @State private var isHelpShown = false

    init(_ title: String, help: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.help = help
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .space4) {
            if let help {
                Button { isHelpShown = true } label: {
                    HStack(spacing: .space4) {
                        DSFieldLabel(title)
                        IconKit.help
                            .iconFrame(.iconXSmall)
                            .foregroundStyle(Color.secondaryText)
                    }
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityHint(help)
                .popover(isPresented: $isHelpShown) {
                    Text(help)
                        .type(.body3(.regular), style: .primaryOnSurface)
                        .padding(.space16)
                        .presentationCompactAdaptation(.popover)
                        .presentationBackground(Color.regularRaisedSurface)
                }
            } else {
                DSFieldLabel(title)
            }
            content
        }
        .environment(\.hasOuterFieldLabel, true)
    }
}

#Preview("List") {
    NavigationStack {
        UserManagementView(
            store: Store(
                initialState: UserManagementFeature.State(
                    serverURL: SampleServer.url,
                    currentUserID: "u1"
                )
            ) {
                UserManagementFeature()
            } withDependencies: {
                $0.filesClient = .previewValue
            }
        )
    }
}

#Preview("Empty") {
    NavigationStack {
        UserManagementView(
            store: Store(
                initialState: UserManagementFeature.State(
                    serverURL: SampleServer.url,
                    currentUserID: "u1"
                )
            ) {
                UserManagementFeature()
            } withDependencies: {
                $0.filesClient.serverFeatures = { _ in ServerFeatures() }
                $0.filesClient.listUsers = { _ in [] }
            }
        )
    }
}

func previewListState(
    _ mutate: (inout UserManagementFeature.State) -> Void
) -> UserManagementFeature.State {
    var state = UserManagementFeature.State(
        serverURL: SampleServer.url,
        currentUserID: "u1"
    )
    mutate(&state)
    return state
}

#Preview("Loading") {
    NavigationStack {
        UserManagementView(store: Store(
            initialState: previewListState { $0.phase = .loading }
        ) { UserManagementFeature() } withDependencies: { $0.filesClient = .previewValue })
    }
}

#Preview("Load error") {
    NavigationStack {
        UserManagementView(store: Store(
            initialState: previewListState { $0.phase = .failed(SampleName.serverUnreachable) }
        ) { UserManagementFeature() } withDependencies: { $0.filesClient = .previewValue })
    }
}

#Preview("Search: no results") {
    NavigationStack {
        UserManagementView(store: Store(
            initialState: previewListState {
                $0.users = IdentifiedArray(uniqueElements: User.previewManagedUsers)
                $0.searchQuery = "nobody"
            }
        ) { UserManagementFeature() } withDependencies: { $0.filesClient = .previewValue })
    }
}
