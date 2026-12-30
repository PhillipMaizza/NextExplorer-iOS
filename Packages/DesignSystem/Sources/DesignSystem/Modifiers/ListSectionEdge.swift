import Localization
import SwiftUI

public enum ListSectionMetrics {
    public static let headerInset: CGFloat = .space16 + .space4
    public static let sheetHeaderInset: CGFloat = .space16
    static let titleInset: CGFloat = .space8
}

private struct PhoneOnlyInset: ViewModifier {
    let edge: Edge.Set
    let inset: CGFloat
    @Environment(\.isRegularLayout) private var isRegularLayout

    func body(content: Content) -> some View {
        content.padding(edge, isRegularLayout ? .zero : inset)
    }
}

public extension View {
    func listTitleEdge() -> some View {
        modifier(PhoneOnlyInset(
            edge: .leading,
            inset: ListSectionMetrics.titleInset - ListSectionMetrics.headerInset
        ))
    }

    func cardTitleEdge() -> some View {
        modifier(PhoneOnlyInset(edge: .leading, inset: ListSectionMetrics.titleInset))
    }

    func listCardWidth() -> some View {
        modifier(PhoneOnlyInset(edge: .trailing, inset: -ListSectionMetrics.headerInset))
    }

    func listFooterEdge() -> some View {
        modifier(PhoneOnlyInset(edge: .leading, inset: .space12 - ListSectionMetrics.headerInset))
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
