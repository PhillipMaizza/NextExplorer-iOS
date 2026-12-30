import SwiftUI

/// Chrome shared by the sign in fields: the large field box, its label read by VoiceOver, an
/// optional shake on error and a red border while `isInvalid` is set. The actual `TextField`/`SecureField` (focus,
/// content type,
/// autocorrection, etc. all stay call site concerns) is supplied via `content`.
public struct DSFieldContainer<Content: View>: View {
    private let label: String
    private let shakeTrigger: CGFloat
    private let isInvalid: Bool
    private let isFocused: Bool
    private let content: Content

    public init(
        label: String,
        shakeTrigger: CGFloat = 0,
        isInvalid: Bool = false,
        isFocused: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.label = label
        self.shakeTrigger = shakeTrigger
        self.isInvalid = isInvalid
        self.isFocused = isFocused
        self.content = content()
    }

    public var body: some View {
        content
            .regularLargeField(isFocused: isFocused, isInvalid: isInvalid)
        #if os(macOS)
            .accessibilityLabel(label)
        #endif
            .shake(trigger: shakeTrigger)
    }
}

/// The label above a form field or section, small, semibold, `secondaryDS`, so every
/// labelled field and section across the app reads the same.
public struct DSFieldLabel: View {
    private let text: String
    @Environment(\.isGroupedListNativeForm) private var isNativeForm
    @Environment(\.isRegularLayout) private var isRegularLayout

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        label
            .textCase(nil)
            .padding(.leading, isRegularLayout ? .zero : .space4)
    }

    @ViewBuilder
    private var label: some View {
        if isNativeForm {
            // A native grouped form's header: the app's type, in sentence case.
            Text(text)
                .type(.body2(.semibold), style: .secondary)
        } else {
            Text(text)
                .type(.body3(.semibold), style: .secondary)
        }
    }
}

public struct DSFieldSection<Content: View>: View {
    private let title: String
    private let content: Content
    @Environment(\.isRegularLayout) private var isRegularLayout

    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: isRegularLayout ? .space8 : .space12) {
            DSFieldLabel(title).accessibilityAddTraits(.isHeader)
            content.environment(\.hasOuterFieldLabel, true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The standard single line text field, shared by every platform: the Mac field chrome (focus
/// line, red border while `isInvalid`), sized by the `fieldSize` environment. Keyboard type,
/// autocapitalization, submit label, content type and the rest still propagate from the call
/// site through the environment; pass `focused:` for a focus binding, which has to reach the
/// field directly.
public struct DSTextField: View {
    private let title: String
    @Binding private var text: String
    private let prompt: Text?
    private let error: String?
    private let focus: FocusState<Bool>.Binding?
    private let selection: Binding<TextSelection?>?
    @FocusState private var isOwnFocused: Bool
    @Environment(\.fieldSize) private var fieldSize
    @Environment(\.hasOuterFieldLabel) private var hasOuterLabel

    public init(
        _ title: String,
        text: Binding<String>,
        prompt: Text? = nil,
        error: String? = nil,
        focused focus: FocusState<Bool>.Binding? = nil,
        selection: Binding<TextSelection?>? = nil
    ) {
        self.title = title
        _text = text
        self.prompt = prompt
        self.error = error
        self.focus = focus
        self.selection = selection
    }

    public init(_ title: String, text: Binding<String>, prompt: String, error: String? = nil) {
        self.init(title, text: text, prompt: prompt == title ? nil : Text(prompt), error: error)
    }

    private var isFocused: Bool { focus?.wrappedValue ?? isOwnFocused }

    private var isPhoneField: Bool { fieldSize == .touch }

    public var body: some View {
        if isPhoneField {
            VStack(alignment: .leading, spacing: .space8) {
                if !hasOuterLabel {
                    Text(title).type(.body3(.semibold), style: .secondary)
                        .padding(.leading, .space4)
                        .accessibilityHidden(true)
                }
                box(prompt: .fieldHint(prompt, title: title, isLabelled: true))
            }
        } else {
            box(prompt: .fieldHint(prompt, title: title, isLabelled: hasOuterLabel))
        }
    }

    private func box(prompt: Text) -> some View {
        field(prompt: prompt)
            .textFieldStyle(.plain)
            .labelsHidden()
        #if os(iOS)
            .accessibilityLabel(title)
        #endif
            .type(.body2(.regular))
            .foregroundStyle(Color.primaryDS)
            .padding(.horizontal, .space12)
            .regularFieldChrome(isFocused: isFocused, isInvalid: error != nil, size: fieldSize)
            .fieldErrorBelow(error)
    }

    @ViewBuilder
    private func field(prompt: Text) -> some View {
        if let focus {
            input(prompt: prompt).focused(focus)
        } else {
            input(prompt: prompt).focused($isOwnFocused)
        }
    }

    @ViewBuilder
    private func input(prompt: Text) -> some View {
        if let selection {
            TextField(title, text: $text, selection: selection, prompt: prompt)
        } else {
            TextField(title, text: $text, prompt: prompt)
        }
    }
}

extension Text {
    static func fieldHint(_ hint: Text?, title: String, isLabelled: Bool) -> Text {
        (hint ?? Text(isLabelled ? "" : title)).foregroundStyle(Color.tertiaryText)
    }
}

public extension EnvironmentValues {
    @Entry var hasOuterFieldLabel = false
}

#Preview("DSTextField / DSSecureField") {
    struct Demo: View {
        @State private var name = ""
        @State private var filled = "Marketing budget"
        @State private var secret = "hunter2"
        @FocusState private var isFocused: Bool

        var body: some View {
            VStack(alignment: .leading, spacing: .space16) {
                DSFieldSection("Folder name") {
                    DSTextField("Folder name", text: $name)
                }
                DSFieldSection("Label") {
                    DSTextField("Label", text: $filled)
                }
                DSFieldSection("Search") {
                    DSTextField("Search", text: $name, focused: $isFocused)
                        .task { isFocused = true }
                }
                DSFieldSection("Password") {
                    DSSecureField("Password", text: $secret)
                }
            }
            .padding(.space24)
        }
    }
    return Demo()
}
