import DesignSystem
import NXTSwiftUI
import SwiftUI

private enum Metrics {
    static let rowSpacing: CGFloat = .space8
    static let iconSpacing: CGFloat = .space12
    static let iconSize: CGFloat = .size20
}

struct SettingsStepperRow: View {
    let title: String
    var footer: String?
    var icon: Image?
    var unit: String?
    let range: ClosedRange<Int>
    var step = 1
    let value: Int
    let onChange: @MainActor (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.rowSpacing) {
            LargeTextStepper(value: .forwarding(value, to: onChange), range: range, step: step) {
                HStack(spacing: Metrics.iconSpacing) {
                    if let icon {
                        icon
                            .resizable().scaledToFit()
                            .foregroundStyle(Color.secondaryDS)
                            .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                    }
                    Text(title).type(.body2(.regular), style: .primaryOnSurface)
                    Spacer(minLength: Metrics.iconSpacing)
                    Text(unit.map { "\(value) \($0)" } ?? "\(value)")
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .monospacedDigit()
                        .rollingNumber(value)
                }
            }
            if let footer {
                Text(footer)
                    .type(.body3(.regular), style: .secondary)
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
            range: 1 ... 90,
            value: 10
        ) { _ in }
    }
    .padding()
}
