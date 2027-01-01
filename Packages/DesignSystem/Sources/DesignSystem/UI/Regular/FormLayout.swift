import CoreModels
import SwiftUI

private enum Constants {
    static let groupShape = RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
}

public struct FormPage<Content: View>: View {
    private let spacing: CGFloat
    private let content: () -> Content

    public init(spacing: CGFloat = .space24, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) {
                content()
            }
            .padding(.horizontal, .space40)
            .padding(.top, .space24)
            .padding(.bottom, .space32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .type(.body2(.regular))
        .toggleStyle(.regularSwitch)
    }
}

public struct FormColumns<Leading: View, Trailing: View>: View {
    private let spacing: CGFloat
    private let minColumnWidth: CGFloat
    private let leading: () -> Leading
    private let trailing: () -> Trailing
    @State private var width: CGFloat = .zero

    public init(
        spacing: CGFloat = .space24,
        minColumnWidth: CGFloat = 340,
        @ViewBuilder leading: @escaping () -> Leading,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.spacing = spacing
        self.minColumnWidth = minColumnWidth
        self.leading = leading
        self.trailing = trailing
    }

    private var isWide: Bool {
        width >= 2 * minColumnWidth + spacing
    }

    public var body: some View {
        let layout = isWide
            ? AnyLayout(HStackLayout(alignment: .top, spacing: spacing))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
        layout {
            leading().frame(maxWidth: .infinity, alignment: .topLeading)
            trailing().frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
    }
}

public struct FormGroup<Content: View>: View {
    @Environment(\.regularInsetFill) private var fill
    private let title: String?
    private let info: [String]
    private let content: () -> Content

    public init(_ title: String? = nil, info: [String] = [], @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.info = info
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            if let title {
                HStack(spacing: .zero) {
                    FormGroupTitle(title)
                    if !info.isEmpty {
                        InfoButton(lines: info)
                    }
                }
            }
            FormRows(content: content)
                .background(Constants.groupShape.fill(fill))
                .clipShape(Constants.groupShape)
        }
    }
}

public struct FormRows<Content: View>: View {
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        VStack(spacing: .zero) {
            Group(subviews: content()) { subviews in
                ForEach(Array(subviews.enumerated()), id: \.element.id) { index, subview in
                    if index > 0 {
                        Rectangle()
                            .fill(Color.regularRaisedLine)
                            .frame(height: .borderWidthHairline)
                    }
                    subview.glowsWhenRedacted()
                }
            }
        }
    }
}

public struct FormGroupTitle: View {
    private let title: String

    public init(_ title: String) {
        self.title = title
    }

    public var body: some View {
        Text(title)
            .type(.body2(.semibold), style: .secondary)
            .padding(.horizontal, .space4)
            .accessibilityAddTraits(.isHeader)
    }
}

public struct FormFootnote: View {
    private let lines: [String]

    public init(_ lines: String...) {
        self.lines = lines
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .space4) {
            ForEach(lines, id: \.self) { line in
                Text(line)
                    .type(.body3(.regular), style: .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, .space4)
    }
}

public struct FormRow<Label: View, Control: View>: View {
    private let label: () -> Label
    private let control: () -> Control

    public init(@ViewBuilder label: @escaping () -> Label, @ViewBuilder control: @escaping () -> Control) {
        self.label = label
        self.control = control
    }

    public var body: some View {
        HStack(spacing: .space12) {
            label()
                .frame(maxWidth: .infinity, alignment: .leading)
            control()
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space16)
        .regularMinHeight(.formRow)
    }
}

public extension FormRow where Label == Text {
    init(_ title: String, @ViewBuilder control: @escaping () -> Control) {
        self.init(label: { Text(title) }, control: control)
    }
}

public struct FormRowTitle: View {
    private let title: String
    private let subtitle: String
    private let icon: Image?

    public init(title: String, subtitle: String, icon: Image? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: .space12) {
            if let icon {
                icon.iconFrame(.size16)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: .space2) {
                Text(title)
                Text(subtitle).type(.body3(.regular), style: .secondary)
            }
        }
    }
}

public struct FormSheetRow<Content: View>: View {
    private let title: String
    private let help: String?
    private let content: () -> Content
    @Environment(\.formSheetLayout) private var layout

    public init(_ title: String, help: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.help = help
        self.content = content
    }

    public var body: some View {
        switch layout {
        case .columns:
            LabeledContent {
                fields
            } label: {
                if let help {
                    DSHelpLabel(title, help: help)
                } else {
                    Text(title)
                }
            }
            .padding(.bottom, .space8)
        case .stacked:
            VStack(alignment: .leading, spacing: .space8) {
                if let help {
                    DSHelpLabel(title, help: help)
                } else {
                    Text(title).type(.body3(.semibold), style: .secondary)
                }
                fields.environment(\.hasOuterFieldLabel, true)
            }
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: .space8) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Form page") {
    FormPage {
        FormGroup("General") {
            FormRow(SampleName.showHiddenFiles) {
                Toggle(SampleName.showHiddenFiles, isOn: .constant(true)).labelsHidden()
            }
            FormRow("Language") {
                Text(verbatim: "System Default").foregroundStyle(Color.secondaryDS)
            }
        }
        FormFootnote("Applies to every window.", "Changes take effect at once.")
    }
    .background(Color.regularCard)
    .previewCanvas(.settingsPane)
}

#Preview("Sheet rows") {
    Form {
        FormSheetRow("Name") {
            DSTextField("Name", text: .constant(""), prompt: "A name")
        }
        FormSheetRow("Expiry") {
            FormRowTitle(title: "90 days", subtitle: "Renew any time.")
        }
    }
    .formStyle(.columns)
    .padding()
    .previewCanvasWidth(.dialog)
    .background(Color.regularCard)
}
