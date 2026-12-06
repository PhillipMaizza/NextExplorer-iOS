import CoreModels
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

extension FilesClientLiveTests {
    struct FilesClientServerFeaturesTests: FilesClientLiveHarness {
        @Test
        func serverFeaturesReadsTheFlagsTheAppActsOn() async throws {
            try prepare(statusCode: 200, fixture: .featuresUserVolumesEnabled)

            let features = try await makeClient().serverFeatures(serverURL)

            try expectRequest(.get, "/api/features")
            #expect(features.isUserVolumesEnabled)
            #expect(!features.isVolumeUsageEnabled)
            #expect(features.isPersonalEnabled)
            #expect(features.editorExtensions == ["txt", "md"])
            #expect(features.maxUploadChunkSizeBytes == 5_242_880)
        }
    }
}
