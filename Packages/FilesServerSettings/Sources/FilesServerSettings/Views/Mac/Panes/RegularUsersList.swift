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

struct RegularUsersList: View {
    static let width: CGFloat = 300
    @Bindable var store: StoreOf<UserManagementFeature>

    var body: some View {
        VStack(spacing: .zero) {
            #if os(macOS)
                searchBar
                list { content }
            #else
                switch store.listDisplay {
                case .users, .noMatches: searchBar
                case .loading, .empty, .failed: EmptyView()
                }
                switch store.listDisplay {
                case .loading:
                    searchBar
                        .hidden()
                        .background(Capsule().fill(Color.regularSegment).glowing().padding(.space12))
                        .skeletonRow(isFirst: false)
                    list { userRows(ServerSettingsPlaceholder.users) }
                        .skeletonPage()
                case .users:
                    refreshNote.padding(.horizontal, .space12)
                    list { userRows(store.displayedUsers) }
                case .noMatches:
                    noMatchesGuide
                case .empty:
                    emptyGuide
                case let .failed(message):
                    RegularSettingsFailedPage(message: message) { store.send(.refreshRequested) }
                }
            #endif
        }
    }

    private var searchBar: some View {
        HStack(spacing: .space8) {
            RegularSearchField(
                L10n.UserManagement.searchPrompt,
                text: $store.searchQuery.sending(\.searchQueryChanged)
            )
            sortMenu
        }
        .padding(.space12)
    }

    @ViewBuilder
    private var refreshNote: some View {
        if let error = store.refreshError {
            DSNote(error, kind: .error, actionTitle: L10n.Common.retry) { store.send(.refreshRequested) }
        }
    }

    private func list(@ViewBuilder rows: () -> some View) -> some View {
        ScrollView {
            LazyVStack(spacing: .zero, content: rows)
            #if os(iOS)
                .padding(.space8)
                .regularGroupedRows()
                .padding([.horizontal, .bottom], .space12)
            #else
                .padding([.horizontal, .bottom], .space8)
            #endif
        }
    }

    private var sortMenu: some View {
        SortMenu(
            options: UserManagementFeature.SortOption.allCases,
            sortOption: store.sortOption,
            sortDirection: store.sortDirection,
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
        private var noMatchesGuide: some View {
            EmptyGuide(title: L10n.UserManagement.noSearchMatches(store.searchQuery)) {
                EmptyGuideTile(icon: IconKit.search)
            } detail: {
                Button(L10n.UserManagement.clearSearch) { store.send(.searchQueryChanged("")) }
                    .buttonStyle(.ds(.secondary))
                    .padding(.top, .space16)
            }
        }

        private var emptyGuide: some View {
            EmptyGuide(title: L10n.UserManagement.emptyList) {
                EmptyGuideTile(icon: IconKit.people)
            } detail: {
                GuideBody(L10n.UserManagement.emptyListHint)
            } actions: {
                GuideButton(L10n.UserManagement.createUser) { store.send(.createUserButtonTapped) }
            }
        }
    #else
        @ViewBuilder private var content: some View {
            switch store.listDisplay {
            case .loading:
                userRows(ServerSettingsPlaceholder.users).skeletonPage()
            case let .failed(message):
                DSNote(message, kind: .error, actionTitle: L10n.Common.retry) { store.send(.refreshRequested) }
                    .padding(.horizontal, .space4)
            case .noMatches:
                DSTableEmptyLine(L10n.UserManagement.noSearchMatches(store.searchQuery))
            case .empty:
                DSTableEmptyLine(L10n.UserManagement.emptyList)
            case .users:
                refreshNote.padding([.horizontal, .bottom], .space4)
                userRows(store.displayedUsers)
            }
        }
    #endif

    private func userRows(_ users: [User]) -> some View {
        ForEach(Array(users.enumerated()), id: \.element.id) { index, user in
            let isSelected = user.id == store.detailUserID
            RegularUserListRow(user: user, isSelected: isSelected) {
                if !isSelected {
                    store.send(.userButtonTapped(user.id))
                }
            }
            .glowsWhenRedacted()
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
            .background {
                let shape = RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                if isSelected {
                    shape.fill(Color.regularSegment)
                } else {
                    shape.fill(isHovered ? Color.regularChromeHover : .clear)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(DSMotion.quickFade, value: isHovered)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
