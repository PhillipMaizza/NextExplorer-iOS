import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let searchIcon: CGFloat = .iconXSmall
}

struct ShareUserSearchField: View {
    @Binding var query: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: .space8) {
            IconKit.search
                .resizable()
                .scaledToFit()
                .frame(width: Metrics.searchIcon, height: Metrics.searchIcon)
                .foregroundStyle(Color.regularChromeSecondary)
                .accessibilityHidden(true)
            TextField(
                L10n.CreateShare.addPeople,
                text: $query,
                prompt: Text(L10n.Common.search).foregroundStyle(Color.regularChromeSecondary)
            )
            .textFieldStyle(.plain)
            .labelsHidden()
            .type(.body2(.regular))
            .focused(isFocused)
        }
        .padding(.horizontal, .space8)
        .regularFieldChrome(isFocused: isFocused.wrappedValue)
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
