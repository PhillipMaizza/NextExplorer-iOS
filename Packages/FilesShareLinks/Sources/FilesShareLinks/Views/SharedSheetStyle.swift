import DesignSystem
import SwiftUI

public enum SharedSheetMetrics {
    public static let headerInset: CGFloat = .space16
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
