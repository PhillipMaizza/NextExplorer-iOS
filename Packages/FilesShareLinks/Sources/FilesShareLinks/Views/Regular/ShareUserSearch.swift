import CoreModels
import DesignSystem
import Localization
import SwiftUI

enum ShareUserListMetrics {
    static let visibleRows: CGFloat = 3.5
}

struct ShareUserSearch: View {
    let users: [User]
    let selectedUserIDs: Set<User.ID>
    let usersPhase: DataPhase
    var visibleRows = ShareUserListMetrics.visibleRows
    var shouldFocusSearch = false
    let onRetry: () -> Void
    let onToggleUser: (User.ID) -> Void

    var body: some View {
        if usersPhase == .loading {
            HStack(spacing: .space8) {
                DSSpinner(size: .small)
                Text(L10n.CreateShare.loadingUsers).type(.body3(.regular), style: .secondary)
            }
        } else if let message = usersPhase.errorMessage {
            DSFieldError(message: message, onRetry: onRetry)
        } else if users.isEmpty {
            Text(L10n.CreateShare.noOtherUsers).type(.body3(.regular), style: .secondary)
        } else {
            #if os(iOS)
                ShareUserChecklist(
                    users: users,
                    selectedUserIDs: selectedUserIDs,
                    visibleRows: visibleRows,
                    shouldFocusSearch: shouldFocusSearch,
                    onToggleUser: onToggleUser
                )
            #else
                ShareUserTokenField(
                    users: users,
                    selectedUserIDs: selectedUserIDs,
                    onToggleUser: onToggleUser
                )
            #endif
        }
    }
}

#Preview("Loading") {
    ShareUserSearch(users: [], selectedUserIDs: [], usersPhase: .loading, onRetry: {}, onToggleUser: { _ in })
        .padding(InspectorMetrics.padding)
        .frame(width: InspectorMetrics.width)
}

#Preview("No other users") {
    ShareUserSearch(users: [], selectedUserIDs: [], usersPhase: .loaded, onRetry: {}, onToggleUser: { _ in })
        .padding(InspectorMetrics.padding)
        .frame(width: InspectorMetrics.width)
}

#Preview("User picker") {
    ShareUserSearch(
        users: Share.previewShareableUsers,
        selectedUserIDs: [Share.previewShareableUsers[0].id],
        usersPhase: .loaded,
        onRetry: {},
        onToggleUser: { _ in }
    )
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
}
