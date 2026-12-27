import Localization
import SwiftUI

private struct PinnedSearch: ViewModifier {
    @Binding var text: String
    let prompt: String
    let isPending: Bool
    let inset: CGFloat
    @Environment(\.screen) private var screen
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        if screen == .phone {
            content.safeAreaInset(edge: .top, spacing: .zero) {
                SearchPill(text: $text, prompt: prompt, isPending: isPending, isFocused: $isFocused)
                    .padding(.horizontal, inset)
                    .padding(.vertical, .space8)
                    .background(Color.backgroundPrimary)
            }
        } else {
            content.searchable(text: $text, placement: .pinned, prompt: prompt)
        }
    }
}

public extension View {
    func pinnedSearch(
        text: Binding<String>,
        prompt: String = L10n.Common.search,
        isPending: Bool = false,
        inset: CGFloat = .space16
    ) -> some View {
        modifier(PinnedSearch(text: text, prompt: prompt, isPending: isPending, inset: inset))
    }
}

#Preview {
    @Previewable @State var text = ""
    NavigationStack {
        List { Text(L10n.Shared.people) }
            .pinnedSearch(text: $text)
            .navigationTitle(L10n.Shared.people)
    }
}
