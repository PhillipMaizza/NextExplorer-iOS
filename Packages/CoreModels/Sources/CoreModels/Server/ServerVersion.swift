import Foundation

public struct ServerVersion: Comparable, Hashable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init(_ major: Int, _ minor: Int = 0, _ patch: Int = 0) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    public init?(_ text: String) {
        let core = text.drop { $0 == "v" || $0 == "V" }.prefix { $0.isNumber || $0 == "." }
        let parts = core.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard let first = parts.first, let major = first, parts.count <= 3, !parts.contains(nil) else { return nil }
        self.init(major, parts.count > 1 ? parts[1] ?? 0 : 0, parts.count > 2 ? parts[2] ?? 0 : 0)
    }

    public static func < (lhs: ServerVersion, rhs: ServerVersion) -> Bool {
        (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
    }

    public var description: String {
        "\(major).\(minor).\(patch)"
    }
}

public enum ServerFeatureRequirement: CaseIterable, Sendable {
    case folderSizes
    case trash
    case fileVersions
    case archives
    case activityLog

    public var minimumVersion: ServerVersion {
        switch self {
        case .folderSizes: ServerVersion(3)
        case .trash, .fileVersions, .archives, .activityLog: ServerVersion(4)
        }
    }
}
