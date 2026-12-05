import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

/// The admin user list (web `UserList`). Pushed from Settings; a tap pushes `UserDetailView`
/// onto the same navigation stack.
struct UserManagementView: View {
    @Bindable var store: StoreOf<UserManagementFeature>

    var body: some View {
        DSGroupedList {
            Section {
                ForEach(store.displayedUsers) { user in
                    Button {
                        store.send(.userTapped(user.id))
                    } label: {
                        UserRow(user: user)
                    }
                    .buttonStyle(DSPressableButtonStyle())
                    .listRowBackground(Color.backgroundSecondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .backgroundGradient()
        .dismissKeyboardOnTap()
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
                        directions: BrowseFeature.SortDirection.allCases,
                        sortOption: store.sortOption,
                        sortDirection: store.sortDirection,
                        optionTitle: { $0.title },
                        directionTitle: { $0.title },
                        onSelectOption: { store.send(.sortOptionChanged($0)) },
                        onSelectDirection: { store.send(.sortDirectionChanged($0)) },
                        isDisabled: store.users.isEmpty
                    )
                #else
                    SortToolbarButton(isDisabled: store.users.isEmpty) { store.send(.sortSheetTapped) }
                #endif
            }
            if #available(iOS 26.0, macOS 26.0, *) {
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { store.send(.createUserTapped) } label: {
                    IconKit.plus.foregroundStyle(Color.primaryDS)
                }
                .accessibilityLabel(L10n.UserManagement.createUser)
            }
        }
        .overlay { overlay }
        .refreshable { await store.send(.refreshRequested).finish() }
        .navigationDestination(isPresented: detailPresented) {
            UserDetailView(store: store)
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
                directions: BrowseFeature.SortDirection.allCases,
                sortOption: store.sortOption,
                sortDirection: store.sortDirection,
                optionIcon: { $0.icon },
                optionTitle: { $0.title },
                directionIcon: { $0.icon },
                directionTitle: { $0.title },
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
            EmptyStateView(
                icon: IconKit.warning,
                message: error
            ) {
                store.send(.refreshRequested)
            }
        } else if store.users.isEmpty {
            EmptyStateView(icon: IconKit.people, message: L10n.UserManagement.emptyList)
        } else if store.isSearchWithoutResults {
            EmptyStateView(icon: IconKit.search, message: L10n.UserManagement.noSearchMatches(store.searchQuery))
        }
    }

    // MARK: Bindings

    private var detailPresented: Binding<Bool> {
        Binding(get: { store.detailUserID != nil }, set: {
            if !$0 {
                store.send(.detailDismissed)
            }
        })
    }

    private var sortSheetPresented: Binding<Bool> {
        Binding(get: { store.sortSheet == .shown }, set: {
            if !$0 {
                store.send(.sortSheetDismissed)
            }
        })
    }

    private var createSheetPresented: Binding<Bool> {
        Binding(get: { store.createSheet != nil }, set: {
            if !$0 {
                store.send(.createSheetDismissed)
            }
        })
    }

    private var passwordSheetPresented: Binding<Bool> {
        Binding(get: { store.passwordSheet != nil }, set: {
            if !$0 {
                store.send(.passwordSheetDismissed)
            }
        })
    }
}

// MARK: Shared sheet chrome

/// A label, a `DSTextField`/`DSSecureField` and an optional inline error: the repeating form
/// row shared by the user management sheets and the detail Profile tab.
struct LabeledField<Content: View>: View {
    let title: String
    var error: String?
    var isUppercased = true
    @ViewBuilder let content: Content

    init(_ title: String, error: String? = nil, uppercased: Bool = true, @ViewBuilder content: () -> Content) {
        self.title = title
        self.error = error
        isUppercased = uppercased
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .space4) {
            DSFieldLabel(title, uppercased: isUppercased)
            content
            if let error {
                Text(error).type(.body3(.semibold), style: .error)
            }
        }
    }
}

#Preview("List") {
    NavigationStack {
        UserManagementView(
            store: Store(
                initialState: UserManagementFeature.State(
                    serverURL: URL(string: "https://nextexplorer.example.com")!,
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
                    serverURL: URL(string: "https://nextexplorer.example.com")!,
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
        serverURL: URL(string: "https://nextexplorer.example.com")!,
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
            initialState: previewListState { $0.phase = .failed("Couldn't reach the server.") }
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
