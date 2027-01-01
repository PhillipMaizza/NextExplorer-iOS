import SwiftUI

public struct DSTitleValueStack<Title: View, Value: View>: View {
    private let title: Title
    private let value: Value
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(@ViewBuilder title: () -> Title, @ViewBuilder value: () -> Value) {
        self.title = title()
        self.value = value()
    }

    public var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: .space4) {
                title
                value
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: .space8) {
                title
                Spacer(minLength: .space8)
                value
            }
        }
    }
}

private struct LargeTextLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: .space12) {
            configuration.icon
            configuration.title
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        }
    }
}

private struct LargeTextLabels: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            content.labelStyle(LargeTextLabelStyle())
        } else {
            content
        }
    }
}

extension View {
    func largeTextLabels() -> some View {
        modifier(LargeTextLabels())
    }
}

#Preview("Largest text") {
    DSGroupedList {
        DSNavigationRow(title: "Two-Factor Authentication", icon: .init(systemName: "key")) {}
        DSNavigationRow(title: "Default Folder", icon: .init(systemName: "folder"), accessory: .detail("Photos")) {}
    }
    .environment(\.dynamicTypeSize, .accessibility2)
}
