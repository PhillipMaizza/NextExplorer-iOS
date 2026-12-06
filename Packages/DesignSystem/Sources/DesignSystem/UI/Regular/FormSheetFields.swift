import SwiftUI

public enum FormSheetLayout: Sendable {
    case columns
    case stacked

    public static var platformDefault: FormSheetLayout {
        #if os(iOS)
            .stacked
        #else
            .columns
        #endif
    }
}

public extension EnvironmentValues {
    @Entry var formSheetLayout = FormSheetLayout.columns
}

public struct FormSheetFields<Content: View>: View {
    private let layout: FormSheetLayout
    private let content: () -> Content

    public init(layout: FormSheetLayout, @ViewBuilder content: @escaping () -> Content) {
        self.layout = layout
        self.content = content
    }

    public var body: some View {
        switch layout {
        case .columns:
            Form {
                content()
            }
            .formStyle(.columns)
            .type(.body2(.regular))
        case .stacked:
            VStack(alignment: .leading, spacing: FormSheetMetrics.spacing) {
                content()
            }
            .toggleStyle(.macSwitch)
            .environment(\.formSheetLayout, .stacked)
            .environment(\.fieldSize, FieldSize.stackedDialog)
        }
    }
}

#Preview("Form sheet, stacked") {
    FormSheet(
        title: "Change Password",
        message: "You'll stay signed in on this device.",
        confirmTitle: "Update Password",
        layout: .stacked,
        onCancel: {},
        onConfirm: {}
    ) {
        FormSheetRow("Current Password") { RegularSecureField("Current Password", text: .constant("")) }
        FormSheetRow("New Password") { RegularSecureField("New Password", text: .constant("hunter22")) }
    }
}
