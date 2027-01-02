import CoreModels
import Localization
import SwiftUI

private enum SearchPillMetrics {
    static let textLift: CGFloat = 1
}

public struct SearchPill<Trailing: View>: View {
    @Binding var text: String
    let prompt: String
    let isPending: Bool
    let isFocused: FocusState<Bool>.Binding
    let trailing: Trailing

    public init(
        text: Binding<String>,
        prompt: String,
        isPending: Bool = false,
        isFocused: FocusState<Bool>.Binding,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        _text = text
        self.prompt = prompt
        self.isPending = isPending
        self.isFocused = isFocused
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: .space8) {
            IconKit.search
                .foregroundStyle(Color.secondaryDS)
                .opacity(isPending ? 0 : 1)
                .accessibilityHidden(true)
                .overlay {
                    if isPending {
                        DSSpinner(size: .tiny)
                    }
                }
            TextField(
                text: $text,
                prompt: Text(prompt).foregroundStyle(Color.tertiaryText)
            ) { EmptyView() }
                .focused(isFocused)
                .type(.body1(.regular))
                .offset(y: -SearchPillMetrics.textLift)
                .tint(Color.accent)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .accessibilityIdentifier(AccessibilityIdentifiers.Search.field)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    IconKit.closeCircle
                        .foregroundStyle(Color.secondaryDS)
                        .frame(minWidth: .size44, minHeight: .size44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.Common.clear)
                .transition(.opacity)
            }
            trailing
        }
        .glowsWhenRedacted()
        .animation(DSMotion.quickFade, value: text.isEmpty)
        .animation(DSMotion.quickFade, value: isPending)
        .textFieldStyle(.plain)
        .padding(.horizontal, .space12)
        .frame(minHeight: .size48)
        .background(Color.backgroundSecondary, in: RoundedRectangle(cornerRadius: .radiusSearchField))
    }
}

#Preview("With a trailing button") {
    @Previewable @FocusState var isFocused: Bool
    SearchPill(text: .constant("report"), prompt: L10n.Common.search, isPending: true, isFocused: $isFocused) {
        IconKit.funnel.iconFrame(.size20)
    }
    .padding()
    .background(Color.backgroundPrimary)
}
