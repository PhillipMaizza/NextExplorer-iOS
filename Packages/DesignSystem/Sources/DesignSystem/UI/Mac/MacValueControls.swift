import Localization
import SwiftUI

private enum Constants {
    static let sliderWidth: CGFloat = 220
    #if os(iOS)
        static let sliderHitInset = -DSHitTarget.expansion(for: CGSize(width: sliderWidth, height: .size18)).height
    #else
        static let sliderHitInset: CGFloat = .zero
    #endif
    static let stepperButtonWidth: CGFloat = 30
    static let stepperValueWidth: CGFloat = .size56
    static let stepperGlyph: CGFloat = 13
    static let stepperShape = RoundedRectangle(cornerRadius: 9, style: .continuous)
}

public struct RegularSlider: View {
    private let label: String
    private let value: Int
    private let range: ClosedRange<Int>
    private let step: Int
    private let onChange: (Int) -> Void

    public init(
        label: String,
        value: Int,
        range: ClosedRange<Int>,
        step: Int,
        onChange: @escaping (Int) -> Void
    ) {
        self.label = label
        self.value = value
        self.range = range
        self.step = step
        self.onChange = onChange
    }

    public var body: some View {
        GeometryReader { proxy in
            let travel = proxy.size.width
            let knobX = travel * fraction
            ZStack(alignment: .leading) {
                Capsule().fill(Color.regularSegment).frame(height: .size6)
                Capsule().fill(Color.accent).frame(width: knobX, height: .size6)
                Circle()
                    .fill(Color.white)
                    .elevation(.level1)
                    .frame(width: .size18, height: .size18)
                    .offset(x: knobX - .size18 / 2)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle().inset(by: Constants.sliderHitInset))
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                commit(fraction: drag.location.x / max(travel, 1))
            })
        }
        .frame(width: Constants.sliderWidth, height: .size18)
        .focusable()
        .onKeyPress(.leftArrow) { step(by: -1) }
        .onKeyPress(.rightArrow) { step(by: 1) }
        .environment(\.layoutDirection, .leftToRight)
        .capsuleWhenRedacted()
        .regularDisabledDim()
        .accessibilityRepresentation {
            Slider(
                value: Binding(get: { Double(value) }, set: { onChange(ValueRange.sliderValue($0)) }),
                in: Double(range.lowerBound) ... Double(range.upperBound),
                step: Double(step)
            ) {
                Text(label)
            }
        }
    }

    private var valueRange: ValueRange {
        ValueRange(bounds: range, step: step)
    }

    private var fraction: CGFloat {
        CGFloat(valueRange.fraction(of: value))
    }

    private func step(by direction: Int) -> KeyPress.Result {
        let next = valueRange.stepped(from: value, direction: direction)
        if next != value {
            onChange(next)
        }
        return .handled
    }

    private func commit(fraction: CGFloat) {
        let next = valueRange.snapped(fraction: Double(fraction))
        if next != value {
            onChange(next)
        }
    }
}

public struct RegularStepper: View {
    private let label: String
    private let value: Int
    private let range: ClosedRange<Int>
    private let step: Int
    private let onChange: (Int) -> Void
    @FocusState private var isValueFocused: Bool
    @State private var text = ""

    public init(
        label: String,
        value: Int,
        range: ClosedRange<Int>,
        step: Int,
        onChange: @escaping (Int) -> Void
    ) {
        self.label = label
        self.value = value
        self.range = range
        self.step = step
        self.onChange = onChange
    }

    public var body: some View {
        HStack(spacing: .zero) {
            stepButton(IconKit.minus, label: L10n.Common.decrease, isEnabled: value > range.lowerBound) {
                onChange(valueRange.stepped(from: value, direction: -1))
            }
            TextField(label, text: $text)
                .textFieldStyle(.plain)
                .labelsHidden()
                .type(.body2(.semibold))
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .tint(Color.accent)
                .focused($isValueFocused)
                .focusEffectDisabled()
                .accessibilityLabel(label)
            #if os(iOS)
                .keyboardType(.numberPad)
            #endif
                .onChange(of: text) { _, typed in
                    let digits = ValueRange.typedDigits(typed)
                    if digits != typed {
                        text = digits
                    }
                    if isValueFocused, let number = valueRange.accepted(digits), number != value {
                        onChange(number)
                    }
                }
                .onSubmit(commit)
                .onChange(of: isValueFocused) { _, isFocused in
                    if !isFocused {
                        commit()
                    }
                }
                .onChange(of: value, initial: true) { _, newValue in
                    text = String(newValue)
                }
                .regularWidth(Constants.stepperValueWidth)
                .padding(.horizontal, .space4)
            stepButton(IconKit.plus, label: L10n.Common.increase, isEnabled: value < range.upperBound) {
                onChange(valueRange.stepped(from: value, direction: 1))
            }
        }
        .regularMinHeight(.regular)
        .fieldSurface(isValueFocused ? .focused : .idle, in: Constants.stepperShape)
        .regularDisabledDim()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private var valueRange: ValueRange {
        ValueRange(bounds: range, step: step)
    }

    private func commit() {
        let committed = valueRange.committed(text, from: value)
        text = String(committed)
        if committed != value {
            onChange(committed)
        }
    }

    private func stepButton(
        _ icon: Image,
        label: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            icon
                .resizable()
                .scaledToFit()
                .regularSquare(Constants.stepperGlyph)
                .foregroundStyle(Color.regularChromeText)
                .regularWidth(Constants.stepperButtonWidth)
                .regularMinHeight(.regular)
                .contentShape(Rectangle())
                .dsMinimumHitTarget()
        }
        .buttonStyle(DSPressableButtonStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : .opacityDim)
        .accessibilityLabel(label)
    }
}

#Preview("Slider and stepper") {
    @Previewable @State var quality = 70
    @Previewable @State var size = 400
    VStack(alignment: .leading, spacing: .space24) {
        HStack(spacing: .space12) {
            RegularSlider(label: "Quality", value: quality, range: 1 ... 100, step: 5) { quality = $0 }
            Text(verbatim: "\(quality)")
        }
        RegularStepper(label: "Max Dimension", value: size, range: 64 ... 2048, step: 8) { size = $0 }
        RegularStepper(label: "Max Dimension", value: size, range: 64 ... 2048, step: 8) { size = $0 }
            .disabled(true)
    }
    .padding(.space24)
    .background(Color.regularCard)
}
