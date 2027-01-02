import CoreModels
import FilesSupport
import Foundation

enum VersionsMenuPhase: Equatable {
    case hidden
    case unloaded
    case loading
    case loaded(FileVersionHistory)
}

public enum VersionsDialog: Equatable, Sendable {
    case restore(FileVersion, target: FileItem?)
    case rename(FileVersion, draft: String)
    case delete(FileVersion)
    case text(VersionTextPreview)
    case picking(FileVersion)
    case replace(VersionReplacement)
    case deleteAll([FileVersion.ID])

    public enum Kind: Equatable, Sendable {
        case restore, rename, delete, text, picking, replace, deleteAll
    }

    var kind: Kind {
        switch self {
        case .restore: .restore
        case .rename: .rename
        case .delete: .delete
        case .text: .text
        case .picking: .picking
        case .replace: .replace
        case .deleteAll: .deleteAll
        }
    }
}

public struct VersionChange: Hashable, Sendable {
    enum Kind: Hashable {
        case restore(FileVersion.ID)
        case rename(FileVersion.ID, label: String)
        case pin(FileVersion.ID)
        case delete([FileVersion.ID])
        case saveCopy(FileVersion.ID)
        case replace(FileVersion.ID, target: String)
    }

    let kind: Kind
    let fileID: FileItem.ID
}

public struct VersionReplacement: Equatable, Sendable {
    let version: FileVersion
    let targetPath: String
}

public struct VersionTextPreview: Identifiable, Equatable, Sendable {
    public let id: String
    let title: String
    let content: String
    let isTruncated: Bool
}

public struct ViewedVersion: Identifiable, Equatable, Sendable {
    let version: FileVersion
    let url: URL

    public var id: FileVersion.ID {
        version.id
    }
}

struct VersionsNotice: Equatable {
    enum Kind: Equatable {
        case success, failure
    }

    let kind: Kind
    let message: String
    let serial: Int
}

enum VersionFormat {
    static func date(_ date: Date, format: DateDisplayFormat = .system) -> String {
        format == .system
            ? date.formatted(date: .abbreviated, time: .shortened)
            : format.string(from: date, includeTime: true)
    }

    static func copyName(for rawName: String, version: FileVersion) -> String {
        let fileName = SafeFileName.component(rawName)
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        let stamp = version.modifiedAt.formatted(.iso8601.year().month().day().dateSeparator(.dash))
        let name = "\(base) (\(stamp))"
        return ext.isEmpty ? name : "\(name).\(ext)"
    }
}
