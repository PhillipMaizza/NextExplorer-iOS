import SwiftUI

public struct DSSwitchToggleStyle: ToggleStyle {
    public func makeBody(configuration: Configuration) -> some View {
        DSSwitch(configuration: configuration)
    }
}

private struct DSSwitch: View {
    let configuration: ToggleStyleConfiguration

    var body: some View {
        Toggle(configuration)
            .toggleStyle(.switch)
            .tint(Color.accent)
            .capsuleWhenRedacted()
            .regularDisabledDim()
    }
}

public extension ToggleStyle where Self == DSSwitchToggleStyle {
    static var regularSwitch: Self {
        DSSwitchToggleStyle()
    }
}

#Preview("Switches, loading") {
    Toggle("On", isOn: .constant(true))
        .labelsHidden()
        .toggleStyle(.regularSwitch)
        .redacted(reason: .placeholder)
        .padding()
}

#Preview("Switches") {
    VStack(alignment: .leading) {
        Toggle("On", isOn: .constant(true))
        Toggle("Off", isOn: .constant(false))
        Toggle("Disabled", isOn: .constant(false)).disabled(true)
    }
    .toggleStyle(.regularSwitch)
    .padding()
}
