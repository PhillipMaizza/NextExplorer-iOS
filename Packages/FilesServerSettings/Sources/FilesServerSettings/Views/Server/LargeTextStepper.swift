import DesignSystem
import SwiftUI

struct LargeTextStepper<Label: View>: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step = 1
    @ViewBuilder let label: Label
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .trailing, spacing: .space8) {
                label
                    .accessibilityHidden(true)
                Stepper(value: $value, in: range, step: step) { label }
                    .labelsHidden()
            }
        } else {
            Stepper(value: $value, in: range, step: step) { label }
        }
    }
}

#Preview("Largest text") {
    @Previewable @State var value = 200
    LargeTextStepper(value: $value, range: 100 ... 400, step: 50) {
        Text("Max size \(value)")
    }
    .padding()
    .environment(\.dynamicTypeSize, .accessibility2)
}
