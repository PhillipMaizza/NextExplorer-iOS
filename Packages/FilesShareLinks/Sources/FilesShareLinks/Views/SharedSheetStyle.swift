import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct ShareFieldSection<Field: View>: View {
    let label: String
    @ViewBuilder let field: Field

    var body: some View {
        Section {} header: {
            VStack(alignment: .leading, spacing: .space8) {
                DSFieldLabel(label).cardTitleEdge()
                field
                    .environment(\.hasOuterFieldLabel, true)
                    .padding(.horizontal, ListSectionMetrics.headerInset - ListSectionMetrics.sheetHeaderInset)
            }
            .textCase(nil)
            .padding(.horizontal, -ListSectionMetrics.headerInset)
        }
    }
}

private struct SharedSheetList: ViewModifier {
    @Environment(\.screen) private var screen

    func body(content: Content) -> some View {
        content
            .listStyle(.insetGrouped)
            .safeAreaPadding(.horizontal, screen == .phone ? .space8 : .zero)
            .scrollContentBackground(.hidden)
            .background(Color.backgroundPrimary)
    }
}

public extension View {
    /// The grouped look every page of the Shared sheet uses: inset cards on the app background.
    func sharedSheetList() -> some View {
        modifier(SharedSheetList())
    }

    /// A list row with no card behind it, for content that draws its own surface.
    func clearRow() -> some View {
        listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

#Preview("Field and section") {
    List {
        ShareFieldSection(label: L10n.CreateShare.sectionLabel) {
            DSTextField(L10n.CreateShare.sectionLabel, text: .constant(SampleName.photos))
        }
        Section {
            Text(L10n.Shared.anyoneWithLink)
        } header: {
            DSFieldLabel(L10n.CreateShare.sectionWhoCanAccess).listTitleEdge()
        }
    }
    .sharedSheetList()
}
