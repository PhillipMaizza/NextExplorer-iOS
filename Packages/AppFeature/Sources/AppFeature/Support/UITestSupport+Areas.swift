#if DEBUG
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    import Foundation
    import NetworkClient

    extension UITestSupport {
        /// Replaces the listing routes of `areas` so they come back empty.
        static func empty(_ areas: Set<UITestArea>, in client: inout FilesClient) {
            for area in areas {
                switch area {
                case .browse:
                    client.browse = { _, path in BrowseResult(items: [], access: fullAccess, path: path) }
                case .search:
                    client.search = { _, _, _, _ in [] }
                case .favorites:
                    client.favorites = { _ in [] }
                case .shares:
                    client.mySharedLinks = { _ in [] }
                    client.sharedWithMeLinks = { _ in [] }
                case .trash:
                    client.fetchTrash = { _ in TrashListing(
                        isEnabled: true,
                        retentionDays: trashRetentionDays,
                        items: []
                    ) }
                case .users:
                    client.listUsers = { _ in [user] }
                case .activity:
                    client.fetchActivity = { _, _, _ in ActivityPage(isEnabled: true) }
                case .versions:
                    client.fetchVersionedFiles = { _, _, _, _ in VersionedFilesPage() }
                case .accessRules:
                    clearAccessRules(in: &client)
                case .apiTokens:
                    clearAPITokens(in: &client)
                }
            }
        }

        private static func clearAccessRules(in client: inout FilesClient) {
            let base = client.fetchSystemSettings
            let update = client.updateAccessRules
            let isCleared = LockIsolated(false)
            client.fetchSystemSettings = { serverURL in
                if !isCleared.value {
                    _ = try await update(serverURL, [])
                    isCleared.setValue(true)
                }
                return try await base(serverURL)
            }
        }

        private static func clearAPITokens(in client: inout FilesClient) {
            let base = client.fetchAPITokens
            let revoke = client.revokeAPIToken
            let isCleared = LockIsolated(false)
            client.fetchAPITokens = { serverURL in
                if !isCleared.value {
                    for token in try await base(serverURL) {
                        try await revoke(serverURL, token.id)
                    }
                    isCleared.setValue(true)
                }
                return try await base(serverURL)
            }
        }

        /// Replaces the listing routes of `areas` so they fail as an unreachable server does.
        static func fail(_ areas: Set<UITestArea>, as kind: UITestFailure = .network, in client: inout FilesClient) {
            let failure: FilesClientError = switch kind {
            case .network: .network(injectedFailure)
            case .serverError: .server(statusCode: HTTPStatus.internalServerError.rawValue)
            case .forbidden: .forbidden(message: nil)
            case .badResponse: .decoding(injectedFailure)
            }
            for area in areas {
                switch area {
                case .browse:
                    client.browse = { _, _ in throw failure }
                case .search:
                    client.search = { _, _, _, _ in throw failure }
                case .favorites:
                    client.favorites = { _ in throw failure }
                case .shares:
                    client.mySharedLinks = { _ in throw failure }
                    client.sharedWithMeLinks = { _ in throw failure }
                case .trash:
                    client.fetchTrash = { _ in throw failure }
                case .users:
                    client.listUsers = { _ in throw failure }
                case .activity:
                    client.fetchActivity = { _, _, _ in throw failure }
                case .versions:
                    client.fetchVersionedFiles = { _, _, _, _ in throw failure }
                case .accessRules:
                    client.fetchSystemSettings = { _ in throw failure }
                case .apiTokens:
                    client.fetchAPITokens = { _ in throw failure }
                }
            }
        }
    }
#endif
