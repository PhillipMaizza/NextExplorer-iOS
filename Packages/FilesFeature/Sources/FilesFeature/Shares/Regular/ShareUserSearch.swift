import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct ShareUserSearch: View {
    let users: [User]
    let selectedUserIDs: Set<User.ID>
    let usersPhase: DataPhase
    let onToggleUser: (User.ID) -> Void

    var body: some View {
        if usersPhase == .loading {
            HStack(spacing: .space8) {
                DSSpinner(size: .small)
                Text(L10n.CreateShare.loadingUsers).type(.body3(.regular), style: .secondary)
            }
        } else if users.isEmpty {
            Text(L10n.CreateShare.noOtherUsers).type(.body3(.regular), style: .secondary)
        } else {
            #if os(iOS)
                ShareUserChecklist(
                    users: users,
                    selectedUserIDs: selectedUserIDs,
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
    ShareUserSearch(users: [], selectedUserIDs: [], usersPhase: .loading, onToggleUser: { _ in })
        .padding(InspectorMetrics.padding)
        .frame(width: InspectorMetrics.width)
}

#Preview("No other users") {
    ShareUserSearch(users: [], selectedUserIDs: [], usersPhase: .loaded, onToggleUser: { _ in })
        .padding(InspectorMetrics.padding)
        .frame(width: InspectorMetrics.width)
}

#Preview("User picker") {
    ShareUserSearch(
        users: Share.previewShareableUsers,
        selectedUserIDs: [Share.previewShareableUsers[0].id],
        usersPhase: .loaded,
        onToggleUser: { _ in }
    )
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
}
