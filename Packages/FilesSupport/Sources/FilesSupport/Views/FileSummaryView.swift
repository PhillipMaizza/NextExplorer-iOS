import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let nameLines = 3
    static let iconSize: CGFloat = .size64
    /// The side of an audio file's cover art, shown in place of its icon.
    static let artworkSize: CGFloat = .size192
    static let headerSpacing: CGFloat = .space8
    static let contentSpacing: CGFloat = .space24
    static let horizontalPadding: CGFloat = .space24
    /// A full width DS button sized like a sheet action, not stretched across an iPad.
    static let actionWidth: CGFloat = 240
}

/// A file shown by what it is rather than its content, for a file with no viewer: its icon, name,
/// type and size centered, then an optional note and button. The unsupported file screen and the
/// gallery's archive page use it.
public struct FileSummaryView<Action: View>: View {
    let item: FileItem
    var caption: String?
    var message: String?
    var messageKind: DSNote.Kind
    var messageAction: (title: String, run: () -> Void)?
    /// When set, an audio file shows its cover art (when its tags carry one) in place of the icon.
    var artworkServerURL: URL?
    @ViewBuilder var action: () -> Action

    public init(
        item: FileItem,
        caption: String? = nil,
        message: String? = nil,
        messageKind: DSNote.Kind = .error,
        messageAction: (title: String, run: () -> Void)? = nil,
        artworkServerURL: URL? = nil,
        @ViewBuilder action: @escaping () -> Action
    ) {
        self.item = item
        self.caption = caption
        self.message = message
        self.messageKind = messageKind
        self.messageAction = messageAction
        self.artworkServerURL = artworkServerURL
        self.action = action
    }

    @ViewBuilder
    private var icon: some View {
        if item.isAudio, let artworkServerURL {
            ThumbnailImage(
                serverURL: artworkServerURL,
                path: item.id,
                signature: item.cacheSignature,
                fallbackIcon: IconKit.document,
                fallbackKind: item.kind,
                iconTint: Color.secondaryDS,
                fallbackSize: Constants.iconSize,
                maxPixelDimension: Constants.artworkSize * 3
            )
            .frame(maxWidth: Constants.artworkSize, maxHeight: Constants.artworkSize)
            .fixedSize(horizontal: false, vertical: true)
            .clipShape(RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
        } else {
            FileTypeIcon(kind: item.kind)
                .frame(width: Constants.iconSize, height: Constants.iconSize)
        }
    }

    private var isNoteCard: Bool {
        messageKind == .info || messageAction != nil
    }

    public var body: some View {
        VStack(spacing: Constants.contentSpacing) {
            Spacer()

            VStack(spacing: Constants.headerSpacing) {
                icon

                Text(item.name)
                    .type(.headline3, style: .primaryOnSurface)
                    .multilineTextAlignment(.center)
                    .lineLimit(Constants.nameLines)
                Text(
                    [item.previewTypeText, FileSizeFormat.string(item.size)]
                        .joined(separator: InspectorMetrics.separator)
                )
                .type(.body2(.regular), style: .secondary)
                if let caption {
                    Text(caption)
                        .type(.body2(.regular), style: .secondary)
                        .multilineTextAlignment(.center)
                }
            }

            if let message {
                DSNote(
                    message,
                    kind: messageKind,
                    surface: isNoteCard ? .tinted : .text,
                    alignment: isNoteCard ? .leading : .center,
                    actionTitle: messageAction?.title,
                    actionStyle: .link,
                    action: messageAction?.run ?? {}
                )
            }

            action()
                .frame(maxWidth: Constants.actionWidth)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, Constants.horizontalPadding)
        .backgroundGradient()
    }
}

public extension FileItem {
    /// The file's type as a preview names it: its extension in capitals, or "File" without one.
    var previewTypeText: String {
        kind.isEmpty ? L10n.UnsupportedPreview.genericType : kind.uppercased()
    }
}

public extension FileSummaryView where Action == EmptyView {
    init(
        item: FileItem,
        message: String?,
        messageKind: DSNote.Kind = .error,
        messageAction: (title: String, run: () -> Void)? = nil
    ) {
        self.init(item: item, message: message, messageKind: messageKind, messageAction: messageAction) { EmptyView() }
    }
}

#Preview("Cannot open") {
    FileSummaryView(
        item: FileItem(name: "disk.img", path: "", dateModified: .distantPast, size: 6_144, kind: "img"),
        message: L10n.UnsupportedPreview.cannotOpen
    )
}

#Preview("With action") {
    FileSummaryView(
        item: FileItem(name: "photos.zip", path: "", dateModified: .distantPast, size: 52_428_800, kind: "zip")
    ) {
        Button {} label: {
            DSButtonLabel(L10n.Browse.open, icon: IconKit.openInApp)
        }
        .buttonStyle(.ds(.primary, width: .full))
    }
}

#Preview("No type") {
    FileSummaryView(
        item: FileItem(name: "LICENSE", path: "", dateModified: .distantPast, size: 1_024, kind: ""),
        message: L10n.UnsupportedPreview.cannotOpen
    )
}
