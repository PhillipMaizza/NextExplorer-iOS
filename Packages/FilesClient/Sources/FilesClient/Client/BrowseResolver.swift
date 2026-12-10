import CoreModels
import Foundation
import NetworkClient

struct BrowseResolver: Sendable {
    let service: FilesService
    let directoryCacheStore: DirectoryCacheStore
    let now: @Sendable () -> Date
    let activeScope: @Sendable () -> String

    func browse(serverURL: URL, path: String, isLowPriority: Bool) async throws -> BrowseResult {
        // Pinned at request start so a late response lands in the account that asked for it,
        // even if the active account switched while it was in flight.
        let cache = directoryCacheStore.bound(to: activeScope())
        do {
            return try await resolve(serverURL: serverURL, path: path, isLowPriority: isLowPriority, cache: cache)
        } catch FilesClientError.server(statusCode: HTTPStatus.notFound) where path.isEmpty {
            // USER_VOLUMES refuses a non admin the root itself; the volumes list is the root then.
            let result = try await service.volumeRoot(serverURL: serverURL)
            cache.write(serverURL: serverURL, path: path, result: result, etag: nil, fetchedAt: now())
            return result
        }
    }

    private func resolve(
        serverURL: URL, path: String, isLowPriority: Bool, cache: DirectoryCacheStore
    ) async throws -> BrowseResult {
        let cached = cache.read(serverURL: serverURL, path: path)
        var outcome = try await service.browse(
            serverURL: serverURL, path: path, ifNoneMatch: cached?.etag, isLowPriority: isLowPriority
        )
        if cached == nil, case .notModified = outcome {
            // A 304 with no cached copy: the entry was evicted or cleared between the
            // read and the response. Re fetch unconditionally.
            outcome = try await service.browse(
                serverURL: serverURL, path: path, ifNoneMatch: nil, isLowPriority: isLowPriority
            )
            guard case .modified = outcome else {
                throw FilesClientError.decoding("Unexpected 304 for an unconditional browse request.")
            }
        }
        switch outcome {
        case let .modified(result, etag):
            cache.write(serverURL: serverURL, path: path, result: result, etag: etag, fetchedAt: now())
            return result
        case .notModified:
            guard let cached
            else { throw FilesClientError.decoding("Unexpected 304 for an unconditional browse request.") }
            // A 304 confirms the copy we conditioned on is current. Only refresh its
            // freshness stamp, and only if the stored etag still matches ours, so a stale
            // prefetch response can't overwrite a newer listing a concurrent browse wrote.
            cache.touch(serverURL: serverURL, path: path, expectedETag: cached.etag, fetchedAt: now())
            return BrowseResult(
                items: cached.items, access: cached.access, path: cached.path, shareInfo: cached.shareInfo
            )
        }
    }
}
