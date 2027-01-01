import SwiftUI

public enum DSTableMetrics {
    public static let columnSpacing: CGFloat = .space12
    static let rowInset: CGFloat = .space12
    static let headerHeight: CGFloat = 30
    static let selectionOpacity: Double = .opacitySelection
    static let rowShape = RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
}

public struct DSTableEmptyLine: View {
    private let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text)
            .type(.body2(.regular), style: .secondary)
            .padding(.horizontal, DSTableMetrics.rowInset)
            .regularMinHeight(.large)
    }
}

public struct DSTableHeader<Content: View>: View {
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        HStack(spacing: DSTableMetrics.columnSpacing) {
            content()
        }
        .padding(.horizontal, DSTableMetrics.rowInset)
        .regularMinHeight(points: DSTableMetrics.headerHeight)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.regularLine)
                .frame(height: .borderWidthHairline)
        }
        .padding(.bottom, .space4)
    }
}

public struct DSTableColumnTitle: View {
    private let title: String

    public init(_ title: String) {
        self.title = title
    }

    public var body: some View {
        Text(title)
            .type(.body3(.semibold))
            .foregroundStyle(Color.regularChromeSecondary)
    }
}

public extension View {
    func regularTableRow(isShaded: Bool, isSelected: Bool = false) -> some View {
        padding(.horizontal, DSTableMetrics.rowInset)
            .regularMinHeight(.large)
            .background(
                DSTableMetrics.rowShape
                    .fill(
                        isSelected
                            ? Color.accent.opacity(DSTableMetrics.selectionOpacity)
                            : isShaded ? Color.regularRow : .clear
                    )
            )
            .contentShape(DSTableMetrics.rowShape)
    }

    func regularListBox() -> some View {
        let shape = RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
        return background(shape.fill(Color.regularField))
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline))
    }

    func regularListRow(isSelected: Bool) -> some View {
        padding(.horizontal, DSTableMetrics.rowInset)
            .regularMinHeight(.regular)
            .background(isSelected ? Color.accent.opacity(DSTableMetrics.selectionOpacity) : .clear)
            .contentShape(Rectangle())
    }

    func regularSelectable(
        isSelected: Bool,
        onSelect: @escaping () -> Void,
        open: (label: String, action: () -> Void)? = nil
    ) -> some View {
        modifier(SelectableRow(isSelected: isSelected, onSelect: onSelect, open: open))
    }
}

private struct SelectableRow: ViewModifier {
    let isSelected: Bool
    let onSelect: () -> Void
    let open: (label: String, action: () -> Void)?

    func body(content: Content) -> some View {
        gestures(content.contentShape(Rectangle()))
            .focusable(interactions: .activate)
            .onKeyPress(.space) {
                onSelect()
                return .handled
            }
            .onKeyPress(.return) {
                guard let open else { return .ignored }
                open.action()
                return .handled
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction(.default, onSelect)
    }

    @ViewBuilder
    private func gestures(_ view: some View) -> some View {
        if let open {
            view
                .onTapGesture(count: 2, perform: open.action)
                .onTapGesture(perform: onSelect)
                .accessibilityAction(named: open.label, open.action)
        } else {
            view.onTapGesture(perform: onSelect)
        }
    }
}

public struct DSTableRowButton<Label: View>: View {
    let isShaded: Bool
    let isSelected: Bool
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    public init(
        isShaded: Bool,
        isSelected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.isShaded = isShaded
        self.isSelected = isSelected
        self.action = action
        self.label = label
    }

    public var body: some View {
        Button(action: action) {
            label()
                .lineLimit(1)
                .foregroundStyle(Color.regularChromeText)
                .regularTableRow(isShaded: isShaded, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("Row buttons") {
    VStack(spacing: .zero) {
        DSTableRowButton(isShaded: false, isSelected: false, action: {}) { Text(verbatim: "Plain") }
        DSTableRowButton(isShaded: true, isSelected: false, action: {}) { Text(verbatim: "Shaded") }
        DSTableRowButton(isShaded: false, isSelected: true, action: {}) { Text(verbatim: "Selected") }
    }
    .padding(.space16)
    .frame(width: 420)
}

#Preview("Table") {
    VStack(spacing: .zero) {
        DSTableHeader {
            DSTableColumnTitle("Name")
                .frame(maxWidth: .infinity, alignment: .leading)
            DSTableColumnTitle("Email")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        ForEach(0 ..< 4) { index in
            HStack {
                Text(verbatim: "Row \(index + 1)")
                Spacer()
            }
            .foregroundStyle(Color.regularChromeText)
            .regularTableRow(isShaded: index.isMultiple(of: 2), isSelected: index == 1)
        }
    }
    .padding()
    .previewCanvasWidth(.dialog)
    .background(Color.regularCard)
}

#Preview("List box") {
    VStack(spacing: .zero) {
        ForEach(["archive", "projects", "media"], id: \.self) { name in
            HStack {
                Text(verbatim: name)
                Spacer()
            }
            .foregroundStyle(Color.regularChromeText)
            .regularListRow(isSelected: name == "projects")
            .regularSelectable(isSelected: name == "projects", onSelect: {}, open: (name, {}))
        }
    }
    .background(Color.regularField)
    .padding()
    .previewCanvasWidth(.control)
    .background(Color.regularCard)
}
