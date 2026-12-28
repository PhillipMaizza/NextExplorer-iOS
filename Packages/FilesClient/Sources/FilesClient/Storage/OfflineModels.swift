import CoreModels
import Dependencies
import Foundation

/// One pinned root plus how much of the offline store it accounts for, for the manage screen.
public struct OfflinePinnedRootUsage: Equatable, Sendable, Identifiable {
    public let root: OfflinePinnedRoot
    public let sizeBytes: Int64?
    /// The date and size a pinned file was kept with; nil for a folder or a file not downloaded yet.
    public let copy: OfflineCopyMetadata?

    public var id: String {
        root.path
    }

    public init(root: OfflinePinnedRoot, sizeBytes: Int64?, copy: OfflineCopyMetadata? = nil) {
        self.root = root
        self.sizeBytes = sizeBytes
        self.copy = copy
    }
}

/// A folder or file the user pinned for offline use, as recorded in the manifest. `isDirectory` lets
/// a re-sync know whether to walk it (`browse`) or download it directly, without a network probe.
public struct OfflinePinnedRoot: Codable, Equatable, Sendable, Identifiable {
    public var id: String {
        path
    }

    public let path: String
    public let isDirectory: Bool
    /// Files and folders inside a pinned folder the user took off the device on their own: the
    /// folder stays pinned, and a sync leaves these out.
    public let excludedPaths: [String]

    public init(path: String, isDirectory: Bool, excludedPaths: [String] = []) {
        self.path = path
        self.isDirectory = isDirectory
        self.excludedPaths = excludedPaths
    }

    private enum CodingKeys: String, CodingKey {
        case path
        case isDirectory
        case excludedPaths
    }

    /// A manifest written before exclusions existed has none.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        path = try container.decode(String.self, forKey: .path)
        isDirectory = try container.decode(Bool.self, forKey: .isDirectory)
        excludedPaths = try container.decodeIfPresent([String].self, forKey: .excludedPaths) ?? []
    }

    /// Whether this pin keeps `path` on the device: the pinned item itself, or anything below a pinned
    /// folder that was not taken off on its own.
    public func keeps(_ path: String) -> Bool {
        if path == self.path {
            return true
        }
        guard isDirectory, path.hasPrefix(self.path + "/") else { return false }
        return !excludedPaths.contains { path == $0 || path.hasPrefix($0 + "/") }
    }
}

public extension String {
    func followingMove(from oldPath: String, to newPath: String) -> String? {
        if self == oldPath {
            return newPath
        }
        guard !oldPath.isEmpty, hasPrefix(oldPath + "/") else { return nil }
        return newPath + dropFirst(oldPath.count)
    }
}

public extension [OfflinePinnedRoot] {
    func followingMove(from oldPath: String, to newPath: String) -> [OfflinePinnedRoot] {
        map { root in
            OfflinePinnedRoot(
                path: root.path.followingMove(from: oldPath, to: newPath) ?? root.path,
                isDirectory: root.isDirectory,
                excludedPaths: root.excludedPaths.map { $0.followingMove(from: oldPath, to: newPath) ?? $0 }
            )
        }
    }

    /// Whether any pin keeps `path` on the device.
    func keeps(_ path: String) -> Bool {
        contains { $0.keeps(path) }
    }

    /// The nearest pinned folder that keeps `path` below it; nil when none does.
    func coveringRoot(of path: String) -> OfflinePinnedRoot? {
        filter { $0.isDirectory && $0.path != path && $0.keeps(path) }
            .max { $0.path.count < $1.path.count }
    }

    /// These pins with `path` taken off the device: unpinned when it was pinned, and left out of every
    /// pinned folder that still keeps it, while the folders themselves stay pinned.
    func takingOff(_ path: String) -> [OfflinePinnedRoot] {
        filter { $0.path != path }.map { root in
            guard root.isDirectory, root.keeps(path) else { return root }
            return OfflinePinnedRoot(path: root.path, isDirectory: true, excludedPaths: root.excludedPaths + [path])
        }
    }
}

/// What a pinned copy was saved with: the server's modified date and size at that moment.
public struct OfflineCopyMetadata: Equatable, Sendable {
    public let dateModified: Date
    public let size: Int64

    public init(dateModified: Date, size: Int64) {
        self.dateModified = dateModified
        self.size = size
    }
}
