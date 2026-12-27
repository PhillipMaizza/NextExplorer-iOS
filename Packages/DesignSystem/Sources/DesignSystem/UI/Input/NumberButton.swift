import Localization
import SwiftUI

private enum Metrics {
    static let stepWidth: CGFloat = .size56
    static let numberWidth: CGFloat = 100
    static let glyph: CGFloat = .size16
    static let roomBelow: CGFloat = 0.4
}

public struct NumberButton: View {
    private let label: String
    private let value: Int
    private let unit: String?
    private let valueText: String
    private let limits: String
    private let range: ValueRange
    private let onChange: (Int) -> Void
    @State private var isPresented = false
    @State private var arrowEdge = Edge.top
    @State private var text = ""

    public init(
        label: String,
        value: Int,
        unit: String? = nil,
        valueText: String,
        limits: String,
        range: ClosedRange<Int>,
        step: Int = 1,
        onChange: @escaping (Int) -> Void
    ) {
        self.label = label
        self.value = value
        self.unit = unit
        self.valueText = valueText
        self.limits = limits
        self.range = ValueRange(bounds: range, step: step)
        self.onChange = onChange
    }

    public var body: some View {
        Button { isPresented = true } label: {
            HStack(spacing: .space4) {
                Text(verbatim: String(value))
                    .type(.body2(.semibold), style: .primaryOnSurface)
                    .monospacedDigit()
                if let unit {
                    Text(unit).type(.body2(.regular), style: .secondary)
                }
            }
            .fixedSize()
            .padding(.horizontal, .space12)
            .padding(.vertical, .space4)
            .frame(minHeight: .size36)
            .background(Color.buttonFill, in: Capsule())
            .contentShape(Capsule())
            .dsMinimumHitTarget()
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityLabel(label)
        .accessibilityValue(valueText)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(to: range.stepped(from: value, direction: 1))
            case .decrement: change(to: range.stepped(from: value, direction: -1))
            @unknown default: break
            }
        }
        .onGeometryChange(for: Edge.self) { proxy in
            let visible = proxy.bounds(of: .scrollView)?.height ?? .infinity
            return proxy.frame(in: .scrollView).midY > visible * Metrics.roomBelow ? .bottom : .top
        } action: { edge in
            if !isPresented {
                arrowEdge = edge
            }
        }
        .popover(isPresented: $isPresented, arrowEdge: arrowEdge) {
            NumberCard(label: label, limits: limits, range: range, value: value, text: $text, onChange: change)
                .presentationCompactAdaptation(.popover)
                .presentationBackground {
                    Color.regularRaisedSurface.overlay(Color.regularButtonRaised.opacity(.opacityHalf))
                }
        }
        .onChange(of: isPresented) { _, isPresented in
            if isPresented {
                text = String(value)
            } else {
                change(to: range.committed(text, from: value))
            }
        }
    }

    private func change(to next: Int) {
        if next != value {
            onChange(next)
        }
    }
}

private struct NumberCard: View {
    let label: String
    let limits: String
    let range: ValueRange
    let value: Int
    @Binding var text: String
    let onChange: (Int) -> Void
    @State private var selection: TextSelection?
    @FocusState private var isFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title2) private var numberWidth = Metrics.numberWidth

    var body: some View {
        VStack(spacing: .space8) {
            if dynamicTypeSize.isAccessibilitySize {
                Text(label)
                    .type(.body2(.semibold), style: .primaryOnSurface)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: .zero) {
                stepButton(IconKit.minus, label: L10n.Common.decrease, direction: -1)
                TextField(label, text: $text, selection: $selection)
                    .textFieldStyle(.plain)
                    .labelsHidden()
                    .type(.headline3, style: .primaryOnSurface)
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .tint(Color.accent)
                    .keyboardType(.numberPad)
                    .focused($isFocused)
                    .onChange(of: isFocused) { _, isFocused in
                        if isFocused {
                            selection = TextSelection(range: text.startIndex ..< text.endIndex)
                        }
                    }
                    .accessibilityLabel(label)
                    .frame(width: numberWidth)
                    .onChange(of: text) { _, typed in
                        let digits = ValueRange.typedDigits(typed)
                        if digits != typed {
                            text = digits
                        }
                    }
                stepButton(IconKit.plus, label: L10n.Common.increase, direction: 1)
            }
            .frame(minHeight: .size48)
            .background(Color.buttonFill, in: Capsule())
            Text(limits)
                .type(.body3(.regular), style: .secondary)
        }
        .padding(.space16)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func stepped(_ direction: Int) -> Int {
        range.stepped(from: range.committed(text, from: value), direction: direction)
    }

    private func stepButton(_ icon: Image, label: String, direction: Int) -> some View {
        Button {
            let next = stepped(direction)
            text = String(next)
            onChange(next)
        } label: {
            icon
                .resizable()
                .scaledToFit()
                .frame(width: Metrics.glyph, height: Metrics.glyph)
                .foregroundStyle(Color.primaryDS)
                .frame(width: Metrics.stepWidth)
                .frame(minHeight: .size48)
                .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .buttonRepeatBehavior(.enabled)
        .disabled(stepped(direction) == range.committed(text, from: value))
        .accessibilityLabel(label)
    }
}

#Preview("Closed") {
    @Previewable @State var value = 24
    NumberButton(
        label: "Keep every version",
        value: value,
        unit: "hours",
        valueText: "\(value) hours",
        limits: "1 to 720 hours",
        range: 1 ... 720
    ) { value = $0 }
        .padding()
}

#Preview("Card") {
    @Previewable @State var text = "24"
    NumberCard(
        label: "Keep every version",
        limits: "1 to 720 hours",
        range: ValueRange(bounds: 1 ... 720, step: 1),
        value: 24,
        text: $text
    ) { _ in }
}
