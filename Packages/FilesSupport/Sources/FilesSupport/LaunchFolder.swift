import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import NetworkClient
import ShareUploads

public enum LaunchFolder {
    public static let sharedKey = "launchFolder"

    private enum Constants {
        static let separator: Character = "/"
        static let crumbSeparator = " › "
        static let ellipsis = "…"
        static let leadingKept = 2
        static let unfoldedCount = 3
    }

    public struct Folder: Equatable {
        public let path: String
        public let title: String
    }

    public static func folders(for path: String) -> [Folder] {
        let segments = segments(of: path)
        return zip(segments.indices, displayNames(of: segments)).map { index, title in
            Folder(path: segments[...index].joined(separator: String(Constants.separator)), title: title)
        }
    }

    public static func name(of path: String) -> String {
        displayNames(of: segments(of: path)).last ?? L10n.Browse.navigationTitle
    }

    public static func crumbs(of path: String) -> String {
        displayNames(of: segments(of: path)).joined(separator: Constants.crumbSeparator)
    }

    public static func foldedCrumbs(of path: String) -> String {
        let names = displayNames(of: segments(of: path))
        guard names.count > Constants.unfoldedCount, let last = names.last else {
            return names.joined(separator: Constants.crumbSeparator)
        }
        return (names.prefix(Constants.leadingKept) + [Constants.ellipsis, last])
            .joined(separator: Constants.crumbSeparator)
    }

    private static func segments(of path: String) -> [String] {
        path.split(separator: Constants.separator).map(String.init)
    }

    private static func displayNames(of segments: [String]) -> [String] {
        segments.indices.map { PersonalSpace.displayName(forSegment: segments[$0], isFirstSegment: $0 == 0) }
    }

    public static func save<Action>(
        _ path: String?,
        to shared: Shared<String?>,
        accountID: String,
        client: LaunchFolderClient
    ) -> Effect<Action> {
        shared.withLock { $0 = path }
        return .run { _ in client.save(accountID, path) }
    }

    public static func following(_ launchFolder: String, from oldPath: String, to newPath: String) -> String? {
        if launchFolder == oldPath {
            return newPath
        }
        let prefix = oldPath + String(Constants.separator)
        guard launchFolder.hasPrefix(prefix) else { return nil }
        return newPath + String(Constants.separator) + launchFolder.dropFirst(prefix.count)
    }
}
