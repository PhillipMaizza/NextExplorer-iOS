import Dependencies
import Foundation

/// The class every file the app keeps carries: encrypted at rest, readable by a transfer begun before the lock.
/// Set on each file, since `Data.write` or a move from `tmp` does not reliably take the folder's class.
/// Skipped under test: a locked Mac makes the class refuse the tests' own reads.
public enum FileProtection {
    public static func apply(to urls: [URL]) {
        guard !isTesting else { return }
        for url in urls {
            try? FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUnlessOpen],
                ofItemAtPath: url.path
            )
        }
    }

    public static func apply(to url: URL) {
        apply(to: [url])
    }
}
