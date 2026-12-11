import Dependencies
import DependenciesMacros
import FilesClient
import Foundation

@DependencyClient
struct HTMLStagingClient: Sendable {
    var stage: @Sendable (
        _ cacheKey: String,
        _ html: String,
        _ resolveAsset: @Sendable (String) async -> URL?
    ) async -> URL?
}

extension HTMLStagingClient: DependencyKey {
    static let liveValue = HTMLStagingClient(stage: { cacheKey, html, resolveAsset in
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(SessionScratchLocation.htmlPreview, isDirectory: true)
            .appendingPathComponent(cacheKey.replacingOccurrences(of: "/", with: "_"), isDirectory: true)
        return await HTMLPageStaging.writePage(html, into: directory, resolveAsset: resolveAsset)
    })
    static let testValue = HTMLStagingClient()
}

extension DependencyValues {
    var htmlStaging: HTMLStagingClient {
        get { self[HTMLStagingClient.self] }
        set { self[HTMLStagingClient.self] = newValue }
    }
}
