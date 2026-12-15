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
/// labelled field and section across the app reads the same. Uppercased by default for
/// section headers; pass `uppercased: false` for a form whose labels would otherwise shout.
public struct DSFieldLabel: View {
    private let text: String
    private let hint: String?
    private let isUppercased: Bool
    @Environment(\.isGroupedListNativeForm) private var isNativeForm

    public init(_ text: String, hint: String? = nil, uppercased: Bool = true) {
        self.text = text
        self.hint = hint
        isUppercased = uppercased
    }

    public var body: some View {
        HStack(spacing: 0) {
            label
            if let hint {
                Text(verbatim: InspectorMetrics.separator).type(.body3(.regular), style: .tertiary)
                Text(verbatim: hint).type(.body3(.regular), style: .tertiary)
            }
        }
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
                .textCase(isUppercased ? .uppercase : nil)
        }
    }
}

public struct DSFieldSection<Content: View>: View {
    private let title: String
    private let error: String?
    private let content: Content

    public init(_ title: String, error: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.error = error
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            DSFieldLabel(title)
            content.environment(\.hasOuterFieldLabel, true)
            if let error {
                DSNote(error, kind: .error)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The standard single line text field, shared by every platform: the Mac field chrome (focus
/// glow, red border while `isInvalid`), sized by the `fieldSize` environment. Keyboard type,
/// autocapitalization, submit label, content type and the rest still propagate from the call
/// site through the environment; pass `focused:` for a focus binding, which has to reach the
/// field directly.
public struct DSTextField: View {
    private let title: String
    @Binding private var text: String
    private let prompt: Text?
    private let isInvalid: Bool
    private let focus: FocusState<Bool>.Binding?
    @FocusState private var isOwnFocused: Bool
    @Environment(\.fieldSize) private var fieldSize
    @Environment(\.hasOuterFieldLabel) private var hasOuterLabel

    public init(
        _ title: String,
        text: Binding<String>,
        prompt: Text? = nil,
        isInvalid: Bool = false,
        focused focus: FocusState<Bool>.Binding? = nil
    ) {
        self.title = title
        _text = text
        self.prompt = prompt.map { $0.foregroundStyle(Color.regularChromeSecondary) }
        self.isInvalid = isInvalid
        self.focus = focus
    }

    public init(_ title: String, text: Binding<String>, prompt: String, isInvalid: Bool = false) {
        self.init(title, text: text, prompt: Text(prompt), isInvalid: isInvalid)
    }

    private var isFocused: Bool { focus?.wrappedValue ?? isOwnFocused }

    private var isPhoneField: Bool { fieldSize == .touch && Device.isPhone }

    public var body: some View {
        if isPhoneField {
            VStack(alignment: .leading, spacing: .space4) {
                if hasOuterLabel {
                    hint
                } else {
                    HStack(spacing: 0) {
                        Text(title).type(.body3(.semibold), style: .secondary)
                        if prompt != nil {
                            Text(verbatim: InspectorMetrics.separator).type(.body3(.regular), style: .tertiary)
                            hint
                        }
                    }
                    .accessibilityHidden(true)
                }
                box(prompt: nil)
            }
        } else {
            box(prompt: prompt)
        }
    }

    @ViewBuilder
    private var hint: some View {
        if let prompt {
            prompt.type(.body3(.regular), style: .tertiary)
        }
    }

    private func box(prompt: Text?) -> some View {
        field(prompt: prompt)
            .textFieldStyle(.plain)
            .labelsHidden()
            .type(.body2(.regular))
            .foregroundStyle(Color.primaryDS)
            .padding(.horizontal, .space12)
            .regularFieldChrome(isFocused: isFocused, isInvalid: isInvalid, size: fieldSize)
    }

    @ViewBuilder
    private func field(prompt: Text?) -> some View {
        if let focus {
            TextField(title, text: $text, prompt: prompt).focused(focus)
        } else {
            TextField(title, text: $text, prompt: prompt).focused($isOwnFocused)
        }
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
                VStack(alignment: .leading, spacing: .space4) {
                    DSFieldLabel("Folder name")
                    DSTextField("Folder name", text: $name)
                }
                VStack(alignment: .leading, spacing: .space4) {
                    DSFieldLabel("Label")
                    DSTextField("Label", text: $filled)
                }
                VStack(alignment: .leading, spacing: .space4) {
                    DSFieldLabel("Search")
                    DSTextField("Search", text: $name, focused: $isFocused)
                        .task { isFocused = true }
                }
                VStack(alignment: .leading, spacing: .space4) {
                    DSFieldLabel("Password")
                    DSSecureField("Password", text: $secret)
                }
            }
            .padding(.space24)
        }
    }
    return Demo()
}
