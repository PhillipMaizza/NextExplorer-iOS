import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct RegularFolderField: View {
    let path: String
    var buttonTitle: String?
    var onChoose: () -> Void = {}

    var body: some View {
        HStack(spacing: .space12) {
            ItemTile(name: "", isDirectory: true)
            Text(path.isEmpty ? L10n.Uploads.reviewChooseFolder : path)
                .type(.body2(.regular), style: path.isEmpty ? .secondary : .primaryOnSurface)
                .lineLimit(1)
                .truncationMode(.head)
                .textSelection(.enabled)
            Spacer(minLength: .zero)
            if let buttonTitle {
                Button(buttonTitle, action: onChoose)
                    .buttonStyle(.ds(.secondary, size: .small))
            }
        }
        .padding(.space12)
        .regularGroupedRows()
    }
}

#Preview("Folder field") {
    VStack {
        RegularFolderField(path: "", buttonTitle: L10n.MacSettings.choose)
        RegularFolderField(path: "Documents/Reports", buttonTitle: L10n.Common.change)
        RegularFolderField(path: "Documents/Reports")
    }
    .padding()
}
