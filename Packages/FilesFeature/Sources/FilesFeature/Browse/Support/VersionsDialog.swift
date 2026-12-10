import ComposableArchitecture
import CoreModels
import FolderPickerFeature
import Foundation

enum VersionsMenuPhase: Equatable {
    case hidden
    case unloaded
    case loading
    case loaded(FileVersionHistory)
}

enum VersionsDialog: Equatable {
    case restore(FileVersion, target: FileItem?)
    case rename(FileVersion, draft: String)
    case delete(FileVersion)
    case text(VersionTextPreview)
    case picking(StoreOf<DestinationPickerFeature>)
    case replace(VersionReplacement)
    case deleteAll

    var isRestore: Bool {
        if case .restore = self {
            true
        } else {
            false
        }
    }

    var isRename: Bool {
        if case .rename = self {
            true
        } else {
            false
        }
    }

    var isDelete: Bool {
        if case .delete = self {
            true
        } else {
            false
        }
    }

    var isText: Bool {
        if case .text = self {
            true
        } else {
            false
        }
    }

    var isPicking: Bool {
        if case .picking = self {
            true
        } else {
            false
        }
    }

    var isReplace: Bool {
        if case .replace = self {
            true
        } else {
            false
        }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case let (.restore(a, at), .restore(b, bt)): a == b && at == bt
        case let (.rename(a, ad), .rename(b, bd)): a == b && ad == bd
        case let (.delete(a), .delete(b)): a == b
        case let (.text(a), .text(b)): a == b
        case let (.picking(a), .picking(b)): a === b
        case let (.replace(a), .replace(b)): a == b
        case (.deleteAll, .deleteAll): true
        default: false
        }
    }
}

struct VersionReplacement: Equatable {
    let version: FileVersion
    let targetPath: String
}

struct VersionTextPreview: Identifiable, Equatable {
    let id: String
    let title: String
    let content: String
    let isTruncated: Bool
}
