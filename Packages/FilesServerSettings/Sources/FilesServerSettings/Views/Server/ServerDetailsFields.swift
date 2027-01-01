import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct ServerDetailsFields: View {
    let serverURL: URL
    let name: Binding<String>
    let nameError: String?
    let onSubmit: () -> Void

    var body: some View {
        Text(serverURL.serverHost)
            .type(.body2(.regular), style: .secondary)
            .lineLimit(1)
            .truncationMode(.middle)
            .leftToRightText()
            .textSelection(.enabled)
            .accessibilityLabel(L10n.Common.pair(L10n.ServerDetails.urlLabel, serverURL.serverHost))
            .frame(maxWidth: .infinity)
            .padding(.top, ServerLogoPicker.edgeOverlap)
            .padding(.bottom, .space12)
        LabeledField(L10n.ServerDetails.nameLabel, help: L10n.ServerDetails.nameHelp) {
            DSTextField(
                L10n.ServerDetails.nameLabel,
                text: name,
                prompt: Text(L10n.ServerDetails.namePlaceholder),
                error: nameError
            )
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .onSubmit(onSubmit)
        }
    }
}

#Preview("Name and empty name") {
    VStack(spacing: .space24) {
        ServerDetailsFields(
            serverURL: ServerSettingsPreview.serverURL,
            name: .constant("Imladris"),
            nameError: nil,
            onSubmit: {}
        )
        ServerDetailsFields(
            serverURL: ServerSettingsPreview.serverURL,
            name: .constant(""),
            nameError: L10n.ServerDetails.nameErrorEmpty,
            onSubmit: {}
        )
    }
    .padding(.space24)
}
