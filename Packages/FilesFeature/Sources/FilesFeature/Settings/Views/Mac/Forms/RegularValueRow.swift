import DesignSystem
import SwiftUI

struct RegularValueRow: View {
    let title: String
    let value: String

    init(_ title: String, _ value: String) {
        self.title = title
        self.value = value
    }

    var body: some View {
        FormRow(title) {
            Text(value)
                .type(.body2(.regular), style: .secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .layoutPriority(1)
        }
    }
}

#Preview("Value row") {
    FormGroup {
        RegularValueRow("Server", "files.example.com")
    }
    .padding()
    .previewCanvasWidth(.settingsPane)
}
