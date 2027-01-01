import Foundation

public enum RelativeAssetPath {
    public static func resolve(
        _ relativePath: String,
        relativeTo directory: String
    ) -> (parent: String, name: String)? {
        let cleanedReference = relativePath.hasPrefix("/") ? String(relativePath.dropFirst()) : relativePath
        let baseURL = URL(fileURLWithPath: "/" + directory, isDirectory: true)
        let resolvedPath = URL(fileURLWithPath: cleanedReference, relativeTo: baseURL).standardizedFileURL.path
        let cleanPath = resolvedPath.hasPrefix("/") ? String(resolvedPath.dropFirst()) : resolvedPath
        guard !cleanPath.isEmpty else { return nil }
        let parent = (cleanPath as NSString).deletingLastPathComponent
        let name = (cleanPath as NSString).lastPathComponent
        guard !name.isEmpty else { return nil }
        return (parent, name)
    }
}
