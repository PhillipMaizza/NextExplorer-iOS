import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct ShareUserSearchField: View {
    @Binding var query: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        RegularSearchField(L10n.CreateShare.addPeople, text: $query, focus: isFocused)
    }
}

private struct SearchFieldPreview: View {
    @State var query: String
    @FocusState private var isFocused: Bool

    var body: some View {
        ShareUserSearchField(query: $query, isFocused: $isFocused)
            .padding(InspectorMetrics.padding)
            .frame(width: InspectorMetrics.width)
    }
}

#Preview("Empty") {
    SearchFieldPreview(query: "")
}

#Preview("Typed, dark") {
    SearchFieldPreview(query: "demo")
        .preferredColorScheme(.dark)
}
