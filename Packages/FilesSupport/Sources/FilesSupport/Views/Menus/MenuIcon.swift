import DesignSystem
import SwiftUI

public enum MenuIcon {
    case open(isDirectory: Bool)
    case openLocation
    case openWith
    case viewAsText
    case preview
    case print
    case getInfo
    case permissions
    case openInBrowser
    case refresh
    case copy
    case duplicate
    case cut
    case move
    case copyTo
    case paste
    case rename
    case extract
    case compress
    case download
    case keepOffline
    case systemShare
    case shareLink
    case directLink
    case favorite(isOn: Bool)
    case unfavorite
    case delete
    case restore
    case restoreTo
    case newFolder
    case newFile
    case upload
    case versions

    public var image: Image {
        switch self {
        case .open, .openLocation: IconKit.open
        case .openWith: IconKit.openInApp
        case .viewAsText: IconKit.document
        case .preview: IconKit.eye
        case .print: IconKit.print
        case .getInfo: IconKit.info
        case .permissions: IconKit.lock
        case .openInBrowser: IconKit.web
        case .refresh: IconKit.retry
        case .copy, .copyTo: IconKit.copy
        case .duplicate: IconKit.duplicate
        case .cut: IconKit.cut
        case .move: IconKit.move
        case .paste: IconKit.paste
        case .rename: IconKit.rename
        case .extract: IconKit.extract
        case .compress: IconKit.archiveDocument
        case .download: IconKit.download
        case .keepOffline: IconKit.availableOffline
        case .systemShare: IconKit.share
        case .shareLink, .directLink: IconKit.link
        case let .favorite(isOn): FavoriteToggle(isFavorite: isOn).menuIcon
        case .unfavorite: IconKit.unfavorite
        case .delete: IconKit.delete
        case .restore: IconKit.restore
        case .restoreTo: IconKit.restoreTo
        case .newFolder: IconKit.newFolder
        case .newFile: IconKit.newFile
        case .upload: IconKit.upload
        case .versions: IconKit.versions
        }
    }
}

public struct MenuAction: View {
    let title: String
    let subtitle: String?
    let icon: Image
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    public init(_ title: String, subtitle: String? = nil, _ icon: Image, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            if let subtitle {
                Text(title)
                Text(subtitle)
                icon
            } else {
                Label { Text(title) } icon: { icon }
            }
        }
        .tint(isEnabled ? .primaryDS : .regularChromeDisabled)
    }
}
