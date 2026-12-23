import CoreModels
import DesignSystem
import Localization
import SwiftUI

public enum SharedSheetMetrics {
    public static let headerInset: CGFloat = .space16 + .space4
}

public struct ShareSectionLabel: View {
    private let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        DSFieldLabel(text).padding(.leading, -SharedSheetMetrics.headerInset)
    }
}

struct ShareFieldSection<Field: View>: View {
    let label: String
    @ViewBuilder let field: Field

    var body: some View {
        Section {} header: {
            VStack(alignment: .leading, spacing: .space8) {
                DSFieldLabel(label)
                field.environment(\.hasOuterFieldLabel, true)
            }
            .textCase(nil)
            .padding(.horizontal, -SharedSheetMetrics.headerInset)
        }
    }
}

public extension View {
    /// The grouped look every page of the Shared sheet uses: inset cards on the app background.
    func sharedSheetList() -> some View {
        listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.backgroundPrimary)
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
            ShareSectionLabel(L10n.CreateShare.sectionWhoCanAccess)
        }
    }
    .sharedSheetList()
}
