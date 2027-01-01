#if os(macOS)
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    private enum Metrics {
        static let dash: [CGFloat] = [6, 4]
        static let dashOpacity: Double = .opacityWash
        static let tileWidth: CGFloat = 128
        static let tileHeight: CGFloat = .size96
        static let zoneMaxWidth: CGFloat = 480
    }

    struct MacBrowseDropZone: View {
        let canCreateFolder: Bool
        let onCreateFolder: () -> Void
        let onUpload: () -> Void

        var body: some View {
            VStack(spacing: .space12) {
                EmptyGuideTile(icon: IconKit.upload, size: .size64)
                Text(L10n.EmptyGuide.browseDropTitle)
                    .type(.headline2)
                    .foregroundStyle(Color.primaryDS)
                    .padding(.top, .space4)
                Text(L10n.EmptyState.folderEmpty)
                    .type(.body1(.regular), style: .secondary)
                HStack(spacing: .space12) {
                    if canCreateFolder {
                        ZoneTile(
                            title: L10n.Browse.actionNewFolder,
                            icon: MenuIcon.newFolder.image,
                            action: onCreateFolder
                        )
                    }
                    ZoneTile(title: L10n.Uploads.actionUploadFromFiles, icon: MenuIcon.upload.image, action: onUpload)
                }
                .padding(.top, .space16)
            }
            .frame(maxWidth: Metrics.zoneMaxWidth)
            .multilineTextAlignment(.center)
            .padding(.horizontal, .space32)
            .padding(.vertical, .size56)
            .overlay {
                RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous)
                    .strokeBorder(
                        Color.primaryDS.opacity(Metrics.dashOpacity),
                        style: StrokeStyle(lineWidth: .borderWidthFocused, dash: Metrics.dash)
                    )
            }
            .padding(.space24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private struct ZoneTile: View {
        let title: String
        let icon: Image
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                VStack(spacing: .space8) {
                    icon
                        .resizable()
                        .scaledToFit()
                        .regularSquare(.iconMedium)
                    Text(title)
                        .type(.body2(.semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Color.primaryDS)
                .frame(minWidth: Metrics.tileWidth, minHeight: Metrics.tileHeight)
                .padding(.horizontal, .space16)
                .regularGroupedRows()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    #Preview("Drop zone") {
        MacBrowseDropZone(canCreateFolder: true, onCreateFolder: {}, onUpload: {})
            .frame(width: 860, height: 520)
            .background(Color.regularCard)
    }

    #Preview("Drop zone, upload only, light") {
        MacBrowseDropZone(canCreateFolder: false, onCreateFolder: {}, onUpload: {})
            .frame(width: 600, height: 480)
            .background(Color.regularCard)
            .preferredColorScheme(.light)
    }
#endif
