import Foundation

public enum SafeDestination {
    public static func within(_ baseDirectory: URL, _ relativePath: String) -> URL? {
        let base = baseDirectory.standardizedFileURL
        let candidate = base.appendingPathComponent(relativePath).standardizedFileURL
        guard candidate.path == base.path || candidate.path.hasPrefix(base.path + "/") else { return nil }
        return candidate
    }
}
