import CoreModels
import Localization

public extension ShareAccessMode {
    var title: String {
        switch self {
        case .readonly: L10n.AccessMode.readonly
        case .readwrite: L10n.AccessMode.readwrite
        }
    }
}

public extension ShareTarget {
    var title: String {
        switch self {
        case .anyone: L10n.ShareTarget.anyone
        case .users: L10n.ShareTarget.users
        }
    }
}

public extension DirectLinkMode {
    var title: String {
        switch self {
        case .auto: L10n.DirectLinkMode.auto
        case .inline: L10n.DirectLinkMode.inline
        case .raw: L10n.DirectLinkMode.raw
        case .download: L10n.DirectLinkMode.download
        }
    }
}
