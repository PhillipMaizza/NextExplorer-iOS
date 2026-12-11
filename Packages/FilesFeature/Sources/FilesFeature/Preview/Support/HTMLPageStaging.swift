import Foundation

enum SafeDestination {
    static func within(_ baseDirectory: URL, _ relativePath: String) -> URL? {
        let base = baseDirectory.standardizedFileURL
        let candidate = base.appendingPathComponent(relativePath).standardizedFileURL
        guard candidate.path == base.path || candidate.path.hasPrefix(base.path + "/") else { return nil }
        return candidate
    }
}

enum HTMLPageStaging {
    static func writePage(
        _ html: String,
        into directory: URL,
        resolveAsset: @Sendable (String) async -> URL?
    ) async -> URL? {
        let mainFileURL = directory.appendingPathComponent(Constants.pageFileName)
        let assetPaths: [String]? = await Task.detached(priority: .userInitiated) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            guard (try? html.write(to: mainFileURL, atomically: true, encoding: .utf8)) != nil else { return nil }
            return Self.relativeAssetPaths(in: html)
        }.value
        guard let assetPaths else { return nil }
        for relativePath in assetPaths {
            guard !Task.isCancelled else { return nil }
            guard let downloadedURL = await resolveAsset(relativePath) else { continue }
            let localRelativePath = relativePath.hasPrefix("/") ? String(relativePath.dropFirst()) : relativePath
            guard let destinationURL = SafeDestination.within(directory, localRelativePath) else { continue }
            await Task.detached(priority: .userInitiated) {
                Self.place(downloadedURL, at: destinationURL)
            }.value
        }
        return Task.isCancelled ? nil : mainFileURL
    }

    private enum Constants {
        static let pageFileName = "index.html"
    }

    private nonisolated static func place(_ sourceURL: URL, at destinationURL: URL) {
        try? FileManager.default.createDirectory(
            at: destinationURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? FileManager.default.removeItem(at: destinationURL)
        try? FileManager.default.copyItem(at: sourceURL, to: destinationURL)
    }

    nonisolated static func relativeAssetPaths(in html: String) -> [String] {
        guard let regex = try? NSRegularExpression(
            pattern: #"(?:href|src)\s*=\s*["']([^"'#][^"']*)["']"#,
            options: [.caseInsensitive]
        ) else {
            return []
        }
        let range = NSRange(html.startIndex..., in: html)
        return regex.matches(in: html, range: range).compactMap { match in
            guard let valueRange = Range(match.range(at: 1), in: html) else { return nil }
            let value = String(html[valueRange])
            let isAbsolute = value.hasPrefix("http://") || value.hasPrefix("https://") || value.hasPrefix("//")
                || value.hasPrefix("data:") || value.hasPrefix("mailto:")
            return isAbsolute ? nil : value
        }
    }
}

enum RelativeAssetPath {
    static func resolve(_ relativePath: String, relativeTo directory: String) -> (parent: String, name: String)? {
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
