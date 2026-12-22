#if os(macOS)
    import AppKit
#endif
import Localization
import SwiftUI

public struct DSSecureField: View {
    private let title: String
    @Binding private var text: String
    private let prompt: Text?
    private let error: String?
    private let textType: Typography.TextType
    @State private var reveal = PasswordReveal.hidden
    @FocusState private var isFocused: Bool
    @Environment(\.fieldSize) private var fieldSize
    @Environment(\.hasOuterFieldLabel) private var hasOuterLabel

    public init(
        _ title: String,
        text: Binding<String>,
        prompt: Text? = nil,
        error: String? = nil,
        textType: Typography.TextType = .body2(.regular)
    ) {
        self.title = title
        _text = text
        self.prompt = prompt
        self.error = error
        self.textType = textType
    }

    public var body: some View {
        HStack(spacing: .space8) {
            Group {
                if reveal.isRevealed {
                    TextField(title, text: $text, prompt: hint)
                        .autocorrectionDisabled()
                } else {
                    SecureField(title, text: $text, prompt: hint)
                }
            }
            .textFieldStyle(.plain)
            .labelsHidden()
            #if os(iOS)
                .accessibilityLabel(title)
            #endif
            #if os(iOS)
            .accessibilityLabel(title)
            #endif
            .type(textType)
            .focused($isFocused)
            Button {
                reveal.toggle()
                isFocused = true
            } label: {
                reveal.icon
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Color.regularChromeSecondary)
                    .regularSquare(.size20)
            }
            .buttonStyle(.borderless)
            .dsMinimumHitTarget()
            .help(revealLabel)
            .accessibilityLabel(revealLabel)
        }
        .padding(.leading, .space12)
        .padding(.trailing, .space12)
        .regularFieldChrome(isFocused: isFocused, isInvalid: error != nil, size: fieldSize)
        .regularAccentCaret(isFocused: isFocused, isRevealed: reveal.isRevealed)
        .fieldErrorBelow(error)
    }

    private var hint: Text {
        .fieldHint(prompt, title: title, isLabelled: hasOuterLabel)
    }

    private var revealLabel: String {
        reveal.toggleLabel
    }
}

#if os(macOS)
    private struct RegularAccentCaret: NSViewRepresentable {
        let isFocused: Bool
        let isRevealed: Bool

        func makeNSView(context _: Context) -> NSView {
            NSView()
        }

        func updateNSView(_ view: NSView, context _: Context) {
            guard isFocused else { return }
            Task { @MainActor in
                (view.window?.firstResponder as? NSTextView)?.insertionPointColor = NSColor(Color.accent)
            }
        }
    }
#endif

struct RegularPathField: View {
    private let path: String?
    private let placeholder: String
    private let onChoose: () -> Void

    init(path: String?, placeholder: String, onChoose: @escaping () -> Void) {
        self.path = path
        self.placeholder = placeholder
        self.onChoose = onChoose
    }

    var body: some View {
        HStack(spacing: .space8) {
            Text(path ?? placeholder)
                .type(.body2(.regular), style: path == nil ? .secondary : .primaryOnSurface)
                .lineLimit(1)
                .truncationMode(.head)
            Spacer(minLength: .space8)
            Button(L10n.MacSettings.choose, action: onChoose)
                .buttonStyle(.regularDS(.secondary, size: .small))
        }
    }
}

public extension View {
    func regularAccentCaret(isFocused: Bool, isRevealed: Bool) -> some View {
        #if os(macOS)
            background(RegularAccentCaret(isFocused: isFocused, isRevealed: isRevealed))
        #else
            tint(Color.accent)
        #endif
    }
}

#Preview("Secure field") {
    struct Demo: View {
        @State private var empty = ""
        @State private var filled = "hunter2"

        var body: some View {
            Form {
                LabeledContent(L10n.Common.password) {
                    DSSecureField(L10n.Common.password, text: $empty)
                }
                LabeledContent(L10n.Common.password) {
                    DSSecureField(L10n.Common.password, text: $filled)
                }
                LabeledContent(L10n.Common.password) {
                    DSSecureField(L10n.Common.password, text: $filled).disabled(true)
                }
            }
            .formStyle(.columns)
            .padding(.space24)
            .frame(width: FormSheetMetrics.width)
        }
    }
    return Demo()
}

#Preview("Large field") {
    VStack(spacing: .space12) {
        TextField("", text: .constant(""), prompt: Text(L10n.Login.identifierField)).regularLargeField(isFocused: false)
        TextField("", text: .constant("phillip")).regularLargeField(isFocused: true)
        TextField("", text: .constant("phillip")).regularLargeField(isFocused: false, isInvalid: true)
    }
    .padding(.space24)
    .frame(width: FormSheetMetrics.width)
    .regularCard()
}

#Preview("Path field") {
    Form {
        LabeledContent(L10n.Uploads.reviewSectionPath) {
            RegularPathField(path: nil, placeholder: L10n.Uploads.reviewChooseFolder) {}
        }
        LabeledContent(L10n.Uploads.reviewSectionPath) {
            RegularPathField(path: "/Documents/Invoices/2026", placeholder: L10n.Uploads.reviewChooseFolder) {}
        }
    }
    .formStyle(.columns)
    .padding(.space24)
    .frame(width: FormSheetMetrics.width)
}
