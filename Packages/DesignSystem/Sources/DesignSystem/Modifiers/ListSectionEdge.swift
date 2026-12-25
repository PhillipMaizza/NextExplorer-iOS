import Localization
import SwiftUI

public enum ListSectionMetrics {
    public static let headerInset: CGFloat = .space16 + .space4
}

public extension View {
    func listTitleEdge() -> some View {
        padding(.leading, Device.isPhone ? -ListSectionMetrics.headerInset : .zero)
    }

    func listCardWidth() -> some View {
        padding(.trailing, Device.isPhone ? -ListSectionMetrics.headerInset : .zero)
    }

    func listFooterEdge() -> some View {
        padding(.leading, Device.isPhone ? .space4 - ListSectionMetrics.headerInset : .zero)
    }
}

#Preview("Title and footer") {
    DSGroupedList {
        Section {
            Text(L10n.Settings.rowDefaultSort)
        } header: {
            DSFieldLabel(L10n.Settings.sectionStorage).listTitleEdge()
        } footer: {
            Text(L10n.Settings.defaultSortFooter)
                .type(.body3(.regular), style: .secondary)
                .listFooterEdge()
        }
    }
}
