import SwiftUI

private enum Constants {
    static let inset: CGFloat = 3
    static let pillID = "pill"
    static let pillShadowAlpha: Double = 0.18
}

public struct DSSegmentedControl<Value: Hashable>: View {
    private let title: String
    private let options: [Value]
    private let label: (Value) -> String
    private let isFullWidth: Bool
    private let selection: Value
    private let onSelect: (Value) -> Void
    @Namespace private var pill
    @Environment(\.colorScheme) private var colorScheme

    public init(
        _ title: String,
        options: [Value],
        selection: Binding<Value>,
        isFullWidth: Bool = false,
        label: @escaping (Value) -> String
    ) {
        self.init(
            title,
            options: options,
            selection: selection.wrappedValue,
            isFullWidth: isFullWidth,
            onSelect: { selection.wrappedValue = $0 },
            label: label
        )
    }

    public init(
        _ title: String,
        options: [Value],
        selection: Value,
        isFullWidth: Bool = false,
        onSelect: @escaping (Value) -> Void,
        label: @escaping (Value) -> String
    ) {
        self.title = title
        self.options = options
        self.selection = selection
        self.onSelect = onSelect
        self.isFullWidth = isFullWidth
        self.label = label
    }

    public init(
        options: [Value],
        selection: Binding<Value>,
        label: @escaping (Value) -> String
    ) {
        self.init("", options: options, selection: selection, isFullWidth: true, label: label)
    }

    public var body: some View {
        Group {
            if isFullWidth {
                ViewThatFits(in: .horizontal) {
                    row
                    stack
                }
            } else {
                row
            }
        }
        .fixedSize(horizontal: !isFullWidth, vertical: true)
        .regularDisabledDim()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var row: some View {
        HStack(spacing: .space2) { segments }
            .modifier(SegmentTrack(shape: Capsule()))
    }

    private var stack: some View {
        VStack(spacing: .space2) { segments }
            .modifier(SegmentTrack(shape: RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)))
    }

    private var segments: some View {
        ForEach(options, id: \.self, content: segment)
    }

    private var pillFill: Color {
        colorScheme == .dark ? Color.regularChromeText.opacity(.opacitySelection) : .regularCard
    }

    private func segment(_ option: Value) -> some View {
        let isSelected = option == selection
        return Button {
            withAnimation(DSMotion.listDiff) { onSelect(option) }
        } label: {
            Text(label(option))
                .type(.body3(isSelected ? .semibold : .regular))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(Color.regularChromeText)
                .padding(.horizontal, .space12)
                .frame(maxWidth: isFullWidth ? .infinity : nil)
                .regularMinHeight(.regular)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(pillFill)
                            .elevation(colorScheme == .dark ? .level0 : .level1, alpha: Constants.pillShadowAlpha)
                            .matchedGeometryEffect(id: Constants.pillID, in: pill)
                    }
                }
                .contentShape(Capsule())
                .dsMinimumHitTarget()
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct SegmentTrack<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.colorScheme) private var colorScheme

    private var lineOpacity: Double {
        colorScheme == .dark ? .opacityFaint : .opacityDim
    }

    func body(content: Content) -> some View {
        content
            .padding(Constants.inset)
            .background(shape.fill(Color.regularSegment))
            .overlay(shape.stroke(Color.secondaryDS.opacity(lineOpacity), lineWidth: .borderWidthHairline))
    }
}

#Preview("Segmented control") {
    @Previewable @State var selection = 0
    VStack(spacing: .space16) {
        DSSegmentedControl("Access", options: [0, 1], selection: $selection) { $0 == 0
            ? "Read only"
            : "Read and write"
        }
        DSSegmentedControl("Access", options: [0, 1], selection: $selection) { $0 == 0
            ? "Read only"
            : "Read and write"
        }
        .disabled(true)
        DSSegmentedControl("Mode", options: [0, 1, 2], selection: $selection, isFullWidth: true) {
            "Option \($0 + 1)"
        }
    }
    .padding(.space24)
    .background(Color.regularCard)
}
