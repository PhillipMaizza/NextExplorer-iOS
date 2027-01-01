import CoreModels
import DesignSystem
import SwiftUI

struct DividedCardList<Item: Identifiable, Row: View>: View {
    let items: [Item]
    let dividerInset: CGFloat
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        VStack(spacing: .zero) {
            ForEach(items) { item in
                row(item)
                if item.id != items.last?.id {
                    Divider().padding(.leading, dividerInset)
                }
            }
        }
        .shimmersWhenRedacted()
        .padding(.horizontal, .space16)
        .dsCard(padding: .zero)
    }
}

#Preview {
    DividedCardList(
        items: ["Documents", "Private"].map {
            AccessRule(id: $0, path: $0, isRecursive: true, permission: .readOnly)
        },
        dividerInset: AccessRuleRow.textInset
    ) { rule in
        AccessRuleRow(rule: rule) {}
    }
    .padding()
}
