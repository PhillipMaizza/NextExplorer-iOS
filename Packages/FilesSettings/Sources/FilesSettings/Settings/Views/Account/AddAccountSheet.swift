import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

struct AddAccountSheet: View {
    let accounts: [AccountSummary]
    let onClose: () -> Void
    let choose: (URL?) -> Void

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction, isResizable: false) {
            VStack(spacing: .space16) {
                DSSheetHeader(
                    icon: IconKit.plus,
                    title: L10n.Settings.addAccount,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: onClose
                )
                AddAccountChoiceCard(servers: accounts.servers, add: choose)
            }
            .padding(.space24)
        }
    }
}

#Preview("Add account sheet") {
    let serverURL = SampleServer.url
    AddAccountSheet(
        accounts: [
            AccountSummary(
                id: "active",
                username: SampleName.janeDoe,
                serverURL: serverURL,
                isActive: true,
                isAdmin: true
            ),
        ],
        onClose: {},
        choose: { _ in }
    )
}
