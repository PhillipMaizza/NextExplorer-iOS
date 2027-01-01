import CoreModels
@testable import FilesClient
import Foundation
import Testing
import TestUtils

struct PersonalSpaceOfferedTests {
    @Test(
        "The Personal space is offered only when the server says so, and an unreachable server offers none",
        arguments: [
            (ServerFeatures(isPersonalEnabled: true) as ServerFeatures?, true),
            (ServerFeatures(isPersonalEnabled: false), false),
            (nil, false),
        ]
    )
    func offeredFollowsTheServer(features: ServerFeatures?, isOffered: Bool) async {
        var client = FilesClient.testValue
        client.serverFeatures = { _ in
            guard let features else { throw FilesClientError.offline }
            return features
        }

        #expect(await client.isPersonalSpaceOffered(TestHost.serverURL) == isOffered)
    }
}
