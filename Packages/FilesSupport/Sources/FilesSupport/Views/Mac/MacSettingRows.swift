import CoreModels
import DesignSystem
import SwiftUI

private enum Metrics {
    static let unitWidth: CGFloat = .size56
}

public struct RegularSwitchRow<Label: View>: View {
    let title: String
    let isOn: Binding<Bool>
    @ViewBuilder let label: () -> Label

    public init(title: String, isOn: Binding<Bool>, @ViewBuilder label: @escaping () -> Label) {
        self.title = title
        self.isOn = isOn
        self.label = label
    }

    public var body: some View {
        FormRow(label: label) {
            Toggle(title, isOn: isOn).labelsHidden()
        }
    }
}

public extension RegularSwitchRow where Label == Text {
    init(_ title: String, isOn: Binding<Bool>) {
        self.init(title: title, isOn: isOn) { Text(title) }
    }
}

public extension RegularSwitchRow where Label == FormRowTitle {
    init(_ title: String, help: String, isOn: Binding<Bool>) {
        self.init(title: title, isOn: isOn) { FormRowTitle(title: title, subtitle: help) }
    }
}

public struct RegularStepperRow<Label: View>: View {
    let title: String
    let value: Int
    let range: ClosedRange<Int>
    var step = 1
    var unit: String?
    var error: String?
    let onChange: (Int) -> Void
    @ViewBuilder let label: () -> Label

    public init(
        title: String,
        value: Int,
        range: ClosedRange<Int>,
        step: Int = 1,
        unit: String? = nil,
        error: String? = nil,
        onChange: @escaping (Int) -> Void,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.title = title
        self.value = value
        self.range = range
        self.step = step
        self.unit = unit
        self.error = error
        self.onChange = onChange
        self.label = label
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            FormRow(label: label) {
                HStack(spacing: .space8) {
                    RegularStepper(label: title, value: value, range: range, step: step, onChange: onChange)
                    if let unit {
                        Text(unit)
                            .type(.body2(.regular), style: .secondary)
                            .frame(minWidth: Metrics.unitWidth, alignment: .leading)
                    }
                }
            }
            if let error {
                DSNote(error, kind: .error)
                    .padding([.horizontal, .bottom], .space16)
            }
        }
    }
}

extension RegularStepperRow where Label == Text {
    init(_ title: String, value: Int, range: ClosedRange<Int>, onChange: @escaping (Int) -> Void) {
        self.init(title: title, value: value, range: range, onChange: onChange) { Text(title) }
    }
}

public extension RegularStepperRow where Label == FormRowTitle {
    init(
        _ title: String,
        help: String,
        value: Int,
        range: ClosedRange<Int>,
        step: Int = 1,
        onChange: @escaping (Int) -> Void
    ) {
        self.init(title: title, value: value, range: range, step: step, onChange: onChange) {
            FormRowTitle(title: title, subtitle: help)
        }
    }
}

#Preview("Setting rows") {
    FormPage {
        FormGroup {
            RegularSwitchRow(SampleName.showHiddenFiles, isOn: .constant(true))
            RegularSwitchRow("Enable Thumbnails", help: "Generates previews on the server.", isOn: .constant(false))
            RegularStepperRow("Retention (days)", value: 30, range: 1 ... 3650) { _ in }
            RegularStepperRow("Quality", help: "From 1 to 100.", value: 70, range: 1 ... 100, step: 5) { _ in }
            RegularSwitchRow(title: "Send to Trash", isOn: .constant(true)) {
                InfoLabel("Send to Trash", info: "Items expire after the retention.")
            }
        }
    }
    .previewCanvas(.settingsPane)
    .background(Color.regularCard)
}
