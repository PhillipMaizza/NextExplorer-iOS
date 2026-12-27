import DesignSystem
import NXTSwiftUI
import SwiftUI

private enum Metrics {
    static let iconSize: CGFloat = .size20
    static let fieldWidth: CGFloat = .size64
}

struct SettingsStepperRow: View {
    let title: String
    var footer: String?
    var icon: Image?
    var unit: SettingsUnit?
    let range: ClosedRange<Int>
    var step = 1
    let value: Int
    let onChange: @MainActor (Int) -> Void

    private var footerInset: CGFloat {
        icon == nil ? .zero : RowMetrics.iconColumn + RowMetrics.iconSpacing
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .space4) {
            stepper
            if let footer {
                Text(footer)
                    .type(.body3(.regular), style: .secondary)
                    .padding(.leading, footerInset)
            }
        }
    }

    private var stepper: some View {
        LargeTextStepper(value: .forwarding(value, to: onChange), range: range, step: step) {
            HStack(spacing: RowMetrics.iconSpacing) {
                if let icon {
                    icon
                        .resizable().scaledToFit()
                        .foregroundStyle(Color.secondaryDS)
                        .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                        .frame(minWidth: RowMetrics.iconColumn)
                }
                Text(title).type(.body2(.regular), style: .primaryOnSurface)
                Spacer(minLength: RowMetrics.iconSpacing)
                SettingsNumberField(title: title, unit: unit, range: range, value: value, onChange: onChange)
            }
        }
    }
}

private struct SettingsNumberField: View {
    let title: String
    let unit: SettingsUnit?
    let range: ClosedRange<Int>
    let value: Int
    let onChange: @MainActor (Int) -> Void
    @State private var text = ""
    @FocusState private var isFocused: Bool
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .body) private var fieldWidth = Metrics.fieldWidth

    var body: some View {
        HStack(spacing: .space4) {
            TextField(title, text: $text)
                .labelsHidden()
                .textFieldStyle(.plain)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .type(.body2(.semibold), style: .primaryOnSurface)
                .monospacedDigit()
                .focused($isFocused)
                .padding(.horizontal, .space8)
                .padding(.vertical, .space4)
                .frame(width: fieldWidth)
                .background(Color.regularField, in: RoundedRectangle(cornerRadius: .radiusSmall))
                .overlay(
                    RoundedRectangle(cornerRadius: .radiusSmall)
                        .strokeBorder(isFocused ? Color.accent : Color.fieldBorder, lineWidth: .borderWidthHairline)
                )
            if let unit {
                Text(unit.text(for: value, locale: locale))
                    .type(.body3(.regular), style: .secondary)
                    .fixedSize()
            }
        }
        .onAppear { text = String(value) }
        .onChange(of: value) { _, value in
            if Int(text) != value {
                text = String(value)
            }
        }
        .onChange(of: text) { _, text in
            if let typed = Int(text), range.contains(typed), typed != value {
                onChange(typed)
            }
        }
        .onChange(of: isFocused) { _, isFocused in
            if !isFocused {
                text = String(value)
            }
        }
    }
}

#Preview {
    Card {
        SettingsStepperRow(
            title: "Max size",
            footer: "In pixels.",
            icon: IconKit.resize,
            unit: .pixels,
            range: 1 ... 90,
            value: 10
        ) { _ in }
    }
    .padding()
}
