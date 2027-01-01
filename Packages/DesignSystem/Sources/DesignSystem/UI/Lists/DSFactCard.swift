import SwiftUI

public struct DSFactCard<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .space16) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id {
                        Divider()
                    }
                    row
                }
            }
        }
        .dsCard(padding: .space24)
    }
}

public struct DSFactRow<Value: View>: View {
    private let label: String
    private let value: Value

    public init(_ label: String, @ViewBuilder value: () -> Value) {
        self.label = label
        self.value = value()
    }

    public var body: some View {
        DSTitleValueStack {
            Text(label)
                .type(.body2(.regular), style: .secondary)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
        } value: {
            value
        }
        .accessibilityElement(children: .combine)
    }
}

public extension DSFactRow where Value == DSFactValue {
    init(_ label: String, _ value: String, style: Typography.TextStyle = .primaryOnSurface) {
        self.init(label) { DSFactValue(text: value, style: style) }
    }
}

public struct DSFactValue: View {
    let text: String
    let style: Typography.TextStyle

    public var body: some View {
        Text(text)
            .type(.body2(.regular), style: style)
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }
}

#Preview("Facts") {
    DSFactCard {
        DSFactRow("Files", "28")
        DSFactRow("Kind", "Office Open XML spreadsheet document")
        DSFactRow("Status") { DSChip(text: "Active", tone: .green, size: .small) }
    }
    .padding(.space24)
    .background(Color.backgroundPrimary)
}

#Preview("Facts, largest text, dark") {
    DSFactCard {
        DSFactRow("Files", "28")
        DSFactRow("Total size", "61,9 MB")
    }
    .padding(.space24)
    .background(Color.backgroundPrimary)
    .environment(\.dynamicTypeSize, .accessibility5)
    .preferredColorScheme(.dark)
}
