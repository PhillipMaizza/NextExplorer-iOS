import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// One staged file in the upload review list: tappable thumbnail (opens the QuickLook batch
/// preview), name + size, and a remove button.
struct UploadFileRow: View {
    let file: PickedFile
    let isDuplicate: Bool
    let onPreview: () -> Void
    let onRename: () -> Void
    let onRemove: () -> Void

    private enum Metrics {
        static let rowHeight: CGFloat = .size72
        static let thumbnailSize: CGFloat = .size40
        static let rowSpacing: CGFloat = .space12
        static let rowTextSpacing: CGFloat = .space2
    }

    var body: some View {
        HStack(spacing: Metrics.rowSpacing) {
            Button(action: onPreview) {
                PickedFilePicture(file: file, size: Metrics.thumbnailSize) { kind in
                    FileTypeIcon(kind: kind)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Uploads.reviewPreviewFile(file.fileName))
            VStack(alignment: .leading, spacing: Metrics.rowTextSpacing) {
                Text(file.fileName)
                    .type(.body2(.semibold), style: .primaryOnSurface)
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: .space8) {
                    Text(FileSizeFormat.string(file.size))
                        .type(.body3(.regular), style: .secondary)
                    if isDuplicate {
                        DSChip(text: L10n.Uploads.reviewSameName, tone: .amber, size: .small)
                    }
                }
            }
            Spacer(minLength: Metrics.rowSpacing)
            if isDuplicate {
                Button(action: onRename) {
                    IconKit.rename
                        .iconFrame(.iconXSmall)
                        .foregroundStyle(Color.primaryDS)
                        .regularSquare(.size24)
                        .background(Color.buttonFill, in: Circle())
                        .dsMinimumHitTarget()
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabel(L10n.Browse.actionRename)
            }
            DSCloseButton(size: .small, accessibilityLabel: L10n.Common.remove, action: onRemove)
        }
        .frame(minHeight: Metrics.rowHeight)
        .contextMenu {
            MenuAction(L10n.Browse.actionRename, IconKit.rename, action: onRename)
            Button(role: .destructive, action: onRemove) { Label { Text(L10n.Common.remove) } icon: { IconKit.delete } }
        }
    }
}

#Preview {
    UploadFileRow(
        file: PickedFile(
            fileURL: URL(fileURLWithPath: "/tmp/holiday.jpg"),
            fileName: "holiday.jpg",
            size: 2_400_000
        ),
        isDuplicate: false,
        onPreview: {},
        onRename: {},
        onRemove: {}
    )
    .padding()
}
