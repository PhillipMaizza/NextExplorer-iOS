import Localization
import SwiftUI

private enum Metrics {
    static let height: CGFloat = .size40
    static let glyph: CGFloat = .size16
    static let clearSize: CGFloat = .size24
}

public struct RegularSearchPill<Content: View, Trailing: View>: View {
    private let isFocused: Bool
    private let content: () -> Content
    private let trailing: () -> Trailing

    public init(
        isFocused: Bool,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.isFocused = isFocused
        self.content = content
        self.trailing = trailing
    }

    public var body: some View {
        HStack(spacing: .space8) {
            IconKit.search
                .iconFrame(Metrics.glyph)
                .accessibilityHidden(true)
            content()
            trailing()
        }
        .foregroundStyle(Color.secondaryDS)
        .padding(.leading, .space16)
        .padding(.trailing, .space8)
        .frame(maxWidth: .infinity)
        .regularMinHeight(points: Metrics.height)
        .background(Capsule().fill(Color.regularChromeButton))
        .contentShape(Capsule())
        .searchFocusLine(isFocused: isFocused)
    }
}

public extension View {
    func searchFocusLine(isFocused: Bool) -> some View {
        focusEffectDisabled()
            .overlay {
                Capsule()
                    .strokeBorder(Color.accent, lineWidth: .borderWidthFocused)
                    .opacity(isFocused ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .animation(DSMotion.quickFade, value: isFocused)
    }
}

public struct RegularSearchClearButton: View {
    private let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            IconKit.closeCircle
                .foregroundStyle(Color.secondaryDS)
                .frame(width: Metrics.clearSize, height: Metrics.clearSize)
                .contentShape(Rectangle())
                .dsMinimumHitTarget()
        }
        .buttonStyle(.plain)
        .accessibilityLabelWithTooltip(L10n.Common.clear)
        .transition(.opacity)
    }
}

public struct RegularSearchField<Accessory: View>: View {
    private let prompt: String
    @Binding private var text: String
    private let focus: FocusState<Bool>.Binding?
    private let accessory: () -> Accessory
    @FocusState private var isOwnFocused: Bool

    public init(
        _ prompt: String,
        text: Binding<String>,
        focus: FocusState<Bool>.Binding? = nil,
        @ViewBuilder accessory: @escaping () -> Accessory = { EmptyView() }
    ) {
        self.prompt = prompt
        _text = text
        self.focus = focus
        self.accessory = accessory
    }

    private var isFocused: FocusState<Bool>.Binding {
        focus ?? $isOwnFocused
    }

    public var body: some View {
        RegularSearchPill(isFocused: isFocused.wrappedValue) {
            TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Color.tertiaryText))
                .textFieldStyle(.plain)
                .labelsHidden()
                .type(.body2(.regular))
                .foregroundStyle(Color.regularChromeText)
                .tint(Color.accent)
                .autocorrectionDisabled()
                .focused(isFocused)
            #if os(iOS)
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            #endif
        } trailing: {
            if !text.isEmpty {
                RegularSearchClearButton { text = "" }
            }
            accessory()
        }
        .onTapGesture { isFocused.wrappedValue = true }
        .animation(DSMotion.quickFade, value: text.isEmpty)
    }
}

#Preview("Search fields") {
    @Previewable @State var typed = "report"
    VStack(spacing: .space16) {
        RegularSearchField(L10n.Common.search, text: .constant(""))
        RegularSearchField(L10n.Common.search, text: $typed)
    }
    .padding(.space24)
    .previewCanvasWidth(.sheet)
    .background(Color.regularCard)
}
