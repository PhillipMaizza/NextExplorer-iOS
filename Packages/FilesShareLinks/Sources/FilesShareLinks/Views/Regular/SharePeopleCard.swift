#if os(iOS)
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let width: CGFloat = 360
        static let visibleRows: CGFloat = 5.5
    }

    struct SharePeopleCardRow: View {
        let users: [User]
        let selectedUserIDs: Set<User.ID>
        let usersPhase: DataPhase
        let onRetry: () -> Void
        let onToggleUser: (User.ID) -> Void

        @State private var isCardShown = false

        var body: some View {
            SharePeopleRow(count: selectedUserIDs.count, isLoading: usersPhase == .loading) {
                isCardShown = true
            }
            .dsPopover(isPresented: $isCardShown, attachmentAnchor: .point(.trailing)) {
                SharePeopleCard(
                    users: users,
                    selectedUserIDs: selectedUserIDs,
                    usersPhase: usersPhase,
                    onRetry: onRetry,
                    onToggleUser: onToggleUser
                )
            }
        }
    }

    struct SharePeopleCard: View {
        let users: [User]
        let selectedUserIDs: Set<User.ID>
        let usersPhase: DataPhase
        let onRetry: () -> Void
        let onToggleUser: (User.ID) -> Void

        var body: some View {
            ShareUserSearch(
                users: users,
                selectedUserIDs: selectedUserIDs,
                usersPhase: usersPhase,
                visibleRows: Metrics.visibleRows,
                shouldFocusSearch: true,
                onRetry: onRetry,
                onToggleUser: onToggleUser
            )
            .padding(.space12)
            .frame(width: Metrics.width, alignment: .leading)
        }
    }

    @MainActor
    private func cardPreview(_ phase: DataPhase, users: [User] = Share.previewShareableUsers) -> some View {
        SharePeopleCard(
            users: users,
            selectedUserIDs: [Share.previewShareableUsers[0].id],
            usersPhase: phase,
            onRetry: {},
            onToggleUser: { _ in }
        )
        .background(Color.regularCard)
    }

    #Preview("Some picked") {
        cardPreview(.loaded)
    }

    #Preview("Loading") {
        cardPreview(.loading, users: [])
    }

    #Preview("Row") {
        SharePeopleCardRow(
            users: Share.previewShareableUsers,
            selectedUserIDs: [Share.previewShareableUsers[0].id],
            usersPhase: .loaded,
            onRetry: {},
            onToggleUser: { _ in }
        )
        .padding(.space24)
    }
#endif
