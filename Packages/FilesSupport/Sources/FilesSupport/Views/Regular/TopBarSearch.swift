import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    #if os(macOS)
        static let height: CGFloat = .size40
    #else
        static let height: CGFloat = .size44
    #endif
    static let clearSize: CGFloat = .size24
    static let focusWidth: CGFloat = 3
    static let focusOpacity: Double = .opacityDim
}

public struct TopBarSearch: View {
    public init(
        text: Binding<String>?,
        prompt: String = L10n.Spotlight.placeholder,
        onDismiss: (() -> Void)? = nil,
        openSpotlight: @escaping () -> Void
    ) {
        self.text = text
        self.prompt = prompt

        self.onDismiss = onDismiss

        self.openSpotlight = openSpotlight
    }

    let text: Binding<String>?
    var prompt = L10n.Spotlight.placeholder
    var onDismiss: (() -> Void)?
    let openSpotlight: () -> Void

    @FocusState private var isFocused: Bool
    @State private var typedText = ""
    #if os(iOS)
        @Shared(.inMemory(SearchFocusRequest.key)) private var searchFocusRequests = 0
    #endif

    public var body: some View {
        Group {
            if let text {
                field(text)
            } else {
                #if os(macOS)
                    Button(action: openSpotlight) { pill(trailing: RegularKeyHint(MacShortcutHint.search)) {
                        Text(L10n.Spotlight.placeholder)
                            .type(.body1(.regular))
                            .lineLimit(1)
                        Spacer(minLength: .zero)
                    } }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.Common.search)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Search.field)
                #else
                    Spacer(minLength: .zero)
                #endif
            }
        }
        .focusedSceneValue(\.focusSearchField, text == nil ? nil : FocusSearchAction { isFocused = true })
        #if os(iOS)
            .onChange(of: searchFocusRequests) {
                if text != nil {
                    isFocused = true
                }
            }
        #endif
    }

    private func textField(_ text: Binding<String>) -> some View {
        TextField(
            L10n.Common.search,
            text: Binding(
                get: { text.wrappedValue },
                set: {
                    typedText = $0
                    text.wrappedValue = $0
                }
            ),
            prompt: Text(prompt).foregroundStyle(Color.tertiaryText)
                .foregroundStyle(Color.regularChromeSecondary)
        )
        .textFieldStyle(.plain)
        .type(.body1(.regular))
        .foregroundStyle(Color.regularChromeText)
        .tint(Color.accent)
        .autocorrectionDisabled()
        .focused($isFocused)
        #if os(macOS)
            .onExitCommand {
                text.wrappedValue = ""
                isFocused = false
            }
        #else
            .submitLabel(.search)
        #endif
            .accessibilityIdentifier(AccessibilityIdentifiers.Search.field)
    }

    private func field(_ text: Binding<String>) -> some View {
        pill(trailing: trailing(text)) {
            textField(text)
        }
        .contentShape(Capsule())
        .onTapGesture { isFocused = true }
        .onChange(of: text.wrappedValue) { _, newText in
            guard newText != typedText else { return }
            typedText = newText
            isFocused = false
        }
        .focusEffectDisabled()
        .overlay {
            Capsule()
                .strokeBorder(Color.accent.opacity(Metrics.focusOpacity), lineWidth: Metrics.focusWidth)
                .padding(-Metrics.focusWidth)
                .opacity(isFocused ? 1 : 0)
                .allowsHitTesting(false)
        }
        .animation(DSMotion.quickFade, value: text.wrappedValue.isEmpty)
        .animation(DSMotion.quickFade, value: isFocused)
        .onAppear {
            if onDismiss != nil {
                isFocused = true
            }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused, text.wrappedValue.isEmpty {
                onDismiss?()
            }
        }
    }

    @ViewBuilder
    private func trailing(_ text: Binding<String>) -> some View {
        if !text.wrappedValue.isEmpty || onDismiss != nil {
            Button {
                typedText = ""
                text.wrappedValue = ""
                onDismiss?()
            } label: {
                IconKit.closeCircle
                    .foregroundStyle(Color.regularChromeSecondary)
                    .frame(width: Metrics.clearSize, height: Metrics.clearSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabelWithTooltip(L10n.Common.clear)
            .transition(.opacity)
        } else {
            #if os(macOS)
                RegularKeyHint(isFocused ? MacShortcutHint.escape : MacShortcutHint.find)
                    .accessibilityHidden(true)
            #endif
        }
    }

    private func pill(
        trailing: some View,
        @ViewBuilder content: () -> some View
    ) -> some View {
        HStack(spacing: .space8) {
            IconKit.search.toolbarGlyph()
            content()
            trailing
        }
        .foregroundStyle(Color.regularChromeSecondary)
        .padding(.leading, .space16)
        .padding(.trailing, .space8)
        .frame(maxWidth: .infinity, minHeight: Metrics.height)
        .background(Capsule().fill(Color.regularChromeButton))
        .contentShape(Capsule())
    }
}

public extension FocusedValues {
    @Entry var topBarSearchText: Binding<String>?
}

#Preview("Search, idle") {
    TopBarSearch(text: .constant("")) {}
        .padding()
        .previewCanvasWidth(.dialog)
        .background(Color.regularChrome)
}

#Preview("Search, typed") {
    TopBarSearch(text: .constant("notes")) {}
        .padding()
        .previewCanvasWidth(.dialog)
        .background(Color.regularChrome)
}

#Preview("Search, shares") {
    TopBarSearch(text: .constant(""), prompt: L10n.Shared.searchPrompt) {}
        .padding()
        .previewCanvasWidth(.dialog)
        .background(Color.regularChrome)
}

#Preview("Search, no field") {
    TopBarSearch(text: nil) {}
        .padding()
        .previewCanvasWidth(.dialog)
        .background(Color.regularChrome)
}
