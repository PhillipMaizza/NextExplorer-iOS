import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let avatarSize: CGFloat = .size32
    static let rowHeight: CGFloat = .size56
    static let separatorInset: CGFloat = .space12 + .size32 + .space12
    static let emailMinimumScale: CGFloat = 0.7
}

#if os(iOS)
    private struct GroupedUserRows: ViewModifier {
        let isGrouped: Bool

        func body(content: Content) -> some View {
            if isGrouped {
                content
                    .padding(.space8)
                    .regularGroupedRows()
            } else {
                content
            }
        }
    }
#endif

struct RegularUsersList: View {
    static let width: CGFloat = 300
    @Bindable var store: StoreOf<UserManagementFeature>

    var body: some View {
        VStack(spacing: .zero) {
            HStack(spacing: .space8) {
                RegularSearchField(
                    L10n.UserManagement.searchPrompt,
                    text: $store.searchQuery.sending(\.searchQueryChanged)
                )
                sortMenu
            }
            .padding(.space12)
            if showsGuide {
                #if os(iOS)
                    emptyGuide
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                #endif
            } else {
                ScrollView {
                    LazyVStack(spacing: .zero) {
                        content
                    }
                    #if os(iOS)
                    .modifier(GroupedUserRows(isGrouped: hasRows))
                    .padding(.horizontal, .space12)
                    .padding(.bottom, .space12)
                    #else
                    .padding(.horizontal, .space8)
                    .padding(.bottom, .space8)
                    #endif
                }
            }
        }
    }

    private var sortMenu: some View {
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
        .menuStyle(.button)
        .buttonStyle(.regularToolbar)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    #if os(iOS)
        @ViewBuilder private var emptyGuide: some View {
            if store.isSearchWithoutResults {
                EmptyGuide(title: L10n.UserManagement.noSearchMatches(store.searchQuery)) {
                    EmptyGuideTile(icon: IconKit.search)
                } detail: {
                    Button(L10n.UserManagement.clearSearch) { store.send(.searchQueryChanged("")) }
                        .buttonStyle(.ds(.secondary))
                        .padding(.top, .space16)
                }
            } else if store.users.isEmpty, store.phase.errorMessage == nil, store.phase != .loading {
                EmptyGuide(title: L10n.UserManagement.emptyList) {
                    EmptyGuideTile(icon: IconKit.plus)
                } detail: {
                    Button(L10n.UserManagement.createUser) { store.send(.createUserButtonTapped) }
                        .buttonStyle(.ds(.primary))
                        .padding(.top, .space16)
                }
            }
        }
    #endif

    private var showsGuide: Bool {
        #if os(iOS)
            store.isSearchWithoutResults
                || (store.users.isEmpty && store.phase.errorMessage == nil && store.phase != .loading)
        #else
            false
        #endif
    }

    private var hasRows: Bool {
        (!store.users.isEmpty || store.phase == .loading) && !store.isSearchWithoutResults
    }

    @ViewBuilder private var content: some View {
        if store.phase == .loading, store.users.isEmpty {
            VStack(alignment: .leading, spacing: .zero) {
                ForEach(ServerSettingsPlaceholder.users) { RegularUserListRow(user: $0, isSelected: false) {} }
            }
            .skeletonPage()
        } else if let error = store.phase.errorMessage, store.users.isEmpty {
            DSNote(error, kind: .error, actionTitle: L10n.Common.retry) { store.send(.refreshRequested) }
                .padding(.horizontal, .space4)
        } else if store.isSearchWithoutResults {
            DSTableEmptyLine(L10n.UserManagement.noSearchMatches(store.searchQuery))
        } else if store.users.isEmpty {
            DSTableEmptyLine(L10n.UserManagement.emptyList)
        } else {
            let users = store.displayedUsers
            ForEach(Array(users.enumerated()), id: \.element.id) { index, user in
                let isSelected = user.id == store.detailUserID
                RegularUserListRow(user: user, isSelected: isSelected) {
                    if !isSelected {
                        store.send(.userButtonTapped(user.id))
                    }
                }
                if index < users.count - 1 {
                    Rectangle()
                        .fill(Color.regularLine)
                        .frame(height: .borderWidthHairline)
                        .padding(.leading, Metrics.separatorInset)
                        .padding(.trailing, .space12)
                        .opacity(isSelected || users[index + 1].id == store.detailUserID ? 0 : 1)
                }
            }
        }
    }
}

private struct RegularUserListRow: View {
    let user: User
    let isSelected: Bool
    let onSelect: () -> Void
    @State private var isHovered = false
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: .space12) {
                AvatarView.person(user.displayLabel, size: Metrics.avatarSize)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(user.displayLabel)
                        .type(.body2(.semibold))
                    Text(user.email ?? "")
                        .type(.body3(.regular), style: .secondary)
                        .minimumScaleFactor(Metrics.emailMinimumScale)
                        .truncationMode(.middle)
                }
                .lineLimit(1)
                Spacer(minLength: .space8)
                if user.isAdmin {
                    if isRegularLayout {
                        DSChip.admin(size: .regular)
                    } else {
                        IconKit.shield
                            .iconFrame(.size12)
                            .foregroundStyle(Color.accentText)
                            .accessibilityLabel(L10n.UserManagement.badgeAdmin)
                    }
                }
                #if os(iOS)
                    DSChevron()
                #endif
            }
            .foregroundStyle(Color.regularChromeText)
            .padding(.horizontal, .space12)
            .frame(maxWidth: .infinity, minHeight: Metrics.rowHeight, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                    .fill(fill)
                    .cardShadow(color: isSelected ? .regularCardShadow : .clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(DSMotion.quickFade, value: isHovered)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var fill: Color {
        if isSelected {
            return .regularSelection
        }
        return isHovered ? .regularChromeHover : .clear
    }
}

@MainActor
private func usersListPreview(_ mutate: (inout UserManagementFeature.State) -> Void) -> some View {
    var state = UserManagementFeature.State(
        serverURL: SampleServer.url,
        currentUserID: "u1"
    )
    mutate(&state)
    return RegularUsersList(store: Store(initialState: state) { EmptyReducer() })
        .frame(width: RegularUsersList.width)
        .background(Color.regularRow)
}

#Preview("Users list") {
    usersListPreview {
        $0.users = IdentifiedArray(uniqueElements: User.previewManagedUsers)
        $0.phase = .loaded
        $0.detail = previewDetailState(userID: User.previewManagedUsers.last?.id ?? "u2")
    }
}

#Preview("Users list loading") {
    usersListPreview { $0.phase = .loading }
}

#Preview("Users list failed") {
    usersListPreview { $0.phase = .failed(L10n.Common.retry) }
}

#Preview("Users list no matches") {
    usersListPreview {
        $0.users = IdentifiedArray(uniqueElements: User.previewManagedUsers)
        $0.phase = .loaded
        $0.searchQuery = "zzz"
    }
}
