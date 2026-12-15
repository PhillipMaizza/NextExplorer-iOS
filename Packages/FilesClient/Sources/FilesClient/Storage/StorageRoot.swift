import Dependencies
import Foundation

enum StorageRoot {
    static func applicationSupport() -> URL? {
        if isTesting {
            let directory = URL.temporaryDirectory.appending(
                path: "NextExplorerTests-\(ProcessInfo.processInfo.processIdentifier)",
                directoryHint: .isDirectory
            )
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory
        }
        return try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
    }
}
