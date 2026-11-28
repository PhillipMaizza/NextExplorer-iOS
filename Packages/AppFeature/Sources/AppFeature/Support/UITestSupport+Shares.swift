#if DEBUG
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    import Foundation
    import NetworkClient

    extension UITestSupport {
        /// The signed in account's share links, kept in memory for one app launch so a new link, an
        /// edit or a delete from the Shared tab shows in the next listing, as on the server.
        static func installShareMocks(into client: inout FilesClient) {
            let shares = LockIsolated(Share.previewSharedByMe)
            client.mySharedLinks = { _ in shares.value }
            let makeShare = FilesClient.previewValue.createShareLink
            client.createShareLink = { serverURL, request in
                let created = try await makeShare(serverURL, request)
                shares.withValue { $0.append(created.share) }
                return created
            }
            client.updateShareLink = { _, shareID, request in
                try shares.withValue { list in
                    guard let index = list.firstIndex(where: { $0.id == shareID }) else {
                        throw FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue)
                    }
                    list[index] = list[index].applying(request, at: Date())
                    return list[index]
                }
            }
            client.deleteShareLink = { _, shareID in
                shares.withValue { $0.removeAll { $0.id == shareID } }
            }
        }
    }
#endif
