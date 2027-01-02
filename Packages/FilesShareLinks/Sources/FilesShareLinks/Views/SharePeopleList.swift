#if os(iOS)
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import NXTFoundation
    import SwiftUI

    private enum Constants {
        static let avatarSize: CGFloat = .size32
        static let indicatorSize: CGFloat = .size24
    }

    struct SharePeopleList: View {
        let users: [User]
        let selectedUserIDs: Set<User.ID>
        let usersPhase: DataPhase
        let onRetry: () -> Void
        let onToggleUser: (User.ID) -> Void
        @State private var query = ""

        private var shownUsers: [User] {
            let trimmed = query.trimmed
            guard !trimmed.isEmpty else { return users }
            return users.filter { user in
                [user.displayName, user.username, user.email]
                    .compactMap(\.self)
                    .contains { $0.localizedStandardContains(trimmed) }
            }
        }

        var body: some View {
            DSGroupedList {
                Section {
                    content
                }
            }
            .sharedSheetList()
            .pinnedSearch(text: $query, inset: .space24)
        }

        @ViewBuilder
        private var content: some View {
            if usersPhase == .loading {
                HStack(spacing: .space8) {
                    DSSpinner()
                    Text(L10n.CreateShare.loadingUsers).type(.body3(.regular), style: .secondary)
                }
            } else if let errorMessage = usersPhase.errorMessage {
                DSNote(errorMessage, kind: .error, actionTitle: L10n.Common.retry, action: onRetry)
            } else if shownUsers.isEmpty {
                Text(users.isEmpty ? L10n.CreateShare.noOtherUsers : L10n.EmptyState.noSearchMatches(query)).type(
                    .body3(.regular),
                    style: .secondary
                )
            } else {
                ForEach(shownUsers) { user in
                    row(user)
                }
            }
        }

        private func row(_ user: User) -> some View {
            let isSelected = selectedUserIDs.contains(user.id)
            let name = user.displayLabel
            return Button {
                withAnimation(DSMotion.stateFade) { onToggleUser(user.id) }
            } label: {
                HStack(spacing: .space12) {
                    AvatarView.person(name, size: Constants.avatarSize)
                    VStack(alignment: .leading, spacing: .space2) {
                        Text(name)
                            .type(.body2(.semibold), style: .primaryOnSurface)
                            .lineLimit(1)
                        if let email = user.email {
                            Text(email).type(.caption(.regular), style: .secondary).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    DSSelectionIndicator(isSelected: isSelected, size: Constants.indicatorSize)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .hapticFeedback(.selection, trigger: isSelected)
        }
    }

    struct SharePeopleRow: View {
        let count: Int
        let isLoading: Bool
        let onOpen: () -> Void

        var body: some View {
            Button(action: onOpen) {
                HStack(spacing: .space8) {
                    Text(L10n.Shared.people).type(.body2(.regular), style: .primaryOnSurface)
                    Spacer(minLength: .space8)
                    if isLoading {
                        DSSpinner()
                    } else {
                        Text(count == 0 ? L10n.Common.none : L10n.Shared.peopleCount(count))
                            .type(.body2(.regular), style: .secondary)
                    }
                    DSChevron()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(AccessibilityIdentifiers.Shared.editPeople)
        }
    }

    @MainActor
    private func peoplePreview(_ phase: DataPhase, users: [User] = [], selected: Set<User.ID> = []) -> some View {
        SharePeopleList(users: users, selectedUserIDs: selected, usersPhase: phase, onRetry: {}, onToggleUser: { _ in })
    }

    #Preview("Loaded, some picked") {
        peoplePreview(.loaded, users: Share.previewShareableUsers, selected: ["u4", "u5", "u6"])
    }

    #Preview("Loading, dark") {
        peoplePreview(.loading)
            .preferredColorScheme(.dark)
    }

    #Preview("Nobody to pick") {
        peoplePreview(.loaded)
    }

    #Preview("Large type") {
        peoplePreview(.loaded, users: Share.previewShareableUsers, selected: ["u4"])
            .dynamicTypeSize(.accessibility2)
    }
#endif
