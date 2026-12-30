import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let visibleRows: CGFloat = 6.5
}

struct SharePeoplePage: View {
    let users: [User]
    let selectedUserIDs: Set<User.ID>
    let usersPhase: DataPhase
    let onToggleUser: (User.ID) -> Void
    let onClose: () -> Void

    var body: some View {
        FormSheet(
            title: L10n.Shared.people,
            titleAccessory: AnyView(backButton),
            confirmTitle: L10n.Common.done,
            errorMessage: usersPhase.errorMessage,
            cancelTitle: nil,
            width: ShareFormMetrics.sheetWidth,
            layout: .stacked,
            onCancel: onClose,
            onConfirm: onClose
        ) {
            FormGroup {
                ShareUserSearch(
                    users: users,
                    selectedUserIDs: selectedUserIDs,
                    usersPhase: usersPhase,
                    visibleRows: Metrics.visibleRows,
                    onToggleUser: onToggleUser
                )
                .padding(.space12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } below: {
            EmptyView()
        }
    }

    private var backButton: some View {
        Button(action: onClose) {
            IconKit.back
                .iconFrame(.size16)
                .foregroundStyle(Color.primaryDS)
                .frame(width: .size36, height: .size36)
                .background(Color.buttonFill, in: Circle())
                .dsMinimumHitTarget()
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityLabel(L10n.Common.back)
    }
}

#Preview("Some picked") {
    SharePeoplePage(
        users: Share.previewShareableUsers,
        selectedUserIDs: [Share.previewShareableUsers[0].id],
        usersPhase: .loaded,
        onToggleUser: { _ in },
        onClose: {}
    )
}

#Preview("Loading") {
    SharePeoplePage(users: [], selectedUserIDs: [], usersPhase: .loading, onToggleUser: { _ in }, onClose: {})
}
