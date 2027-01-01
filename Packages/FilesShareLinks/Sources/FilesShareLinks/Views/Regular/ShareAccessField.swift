import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct ShareAccessField: View {
    let isDirectory: Bool
    var isWritable = true
    let choice: Binding<ShareAccessChoice>
    let permissions: Binding<SharePermissions>

    var body: some View {
        DialogField(L10n.CreateShare.peopleCan) {
            FormGroup {
                ForEach(
                    ShareAccessChoice.options(
                        isDirectory: isDirectory,
                        current: choice.wrappedValue,
                        isWritable: isWritable
                    ),
                    id: \.self
                ) {
                    option in
                    DialogChoiceRow(
                        option.title,
                        subtitle: option.hint(isDirectory: isDirectory),
                        icon: option.icon,
                        isSelected: option == choice.wrappedValue
                    ) { choice.wrappedValue = option }
                }
                if choice.wrappedValue == .custom {
                    ForEach(SharePermissionSwitch.options(isDirectory: isDirectory), id: \.self) { item in
                        ToggleOption(item.title, icon: item.icon, isOn: permissions[dynamicMember: item.keyPath])
                            .padding(.leading, DialogChoiceRow.nestedIndent)
                    }
                }
            }
        }
    }
}

struct ShareVersionsOptions: View {
    let permissions: Binding<SharePermissions>

    var body: some View {
        ToggleOption(
            L10n.CreateShare.versionsVisible,
            info: L10n.CreateShare.versionsVisibleHint,
            isOn: permissions.showsVersions
        )
        ToggleOption(
            L10n.CreateShare.versionsDownload,
            icon: IconKit.versions,
            isOn: permissions.canDownloadVersions
        )
        .disabled(!permissions.wrappedValue.showsVersions)
        .opacity(permissions.wrappedValue.showsVersions ? 1 : .opacityHalf)
    }
}

private struct AccessFieldPreview: View {
    @State var choice: ShareAccessChoice
    @State var permissions = SharePermissions(canDelete: false)
    let isDirectory: Bool
    var isWritable = true

    var body: some View {
        VStack(alignment: .leading, spacing: .space16) {
            ShareAccessField(
                isDirectory: isDirectory,
                isWritable: isWritable,
                choice: $choice,
                permissions: $permissions
            )
            FormGroup { ShareVersionsOptions(permissions: $permissions) }
        }
        .padding(.space24)
        .previewCanvasWidth(.sheet)
        .background(Color.regularCard)
    }
}

#Preview("Folder, Custom") {
    AccessFieldPreview(choice: .custom, isDirectory: true)
}

#Preview("File, dark") {
    AccessFieldPreview(choice: .canDownload, isDirectory: false)
        .preferredColorScheme(.dark)
}

#Preview("Folder, read only path") {
    AccessFieldPreview(choice: .canDownload, isDirectory: true, isWritable: false)
}
