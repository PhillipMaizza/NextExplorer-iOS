import CoreModels
import Testing
import TestUtils

struct ServerVersionTests {
    @Test(
        "A release number reads with or without the v and ignores a suffix",
        arguments: [
            ("4.0.1", ServerVersion(4, 0, 1)),
            ("v3.1.0", ServerVersion(3, 1, 0)),
            ("2.2.7-beta.1", ServerVersion(2, 2, 7)),
            ("4", ServerVersion(4)),
            ("4.1", ServerVersion(4, 1)),
        ]
    )
    func parses(text: String, expected: ServerVersion) {
        #expect(ServerVersion(text) == expected)
    }

    @Test("Text that is not a release number is nil", arguments: ["", "dev", "1.2.3.4", "1..2", "v"])
    func rejects(text: String) {
        #expect(ServerVersion(text) == nil)
    }

    @Test("Releases order by major, then minor, then patch, not as text")
    func orders() {
        #expect(ServerVersion(2, 2, 7) < ServerVersion(3))
        #expect(ServerVersion(3, 10, 0) > ServerVersion(3, 9, 9))
        #expect(ServerVersion(4, 0, 1) > ServerVersion(4, 0, 0))
    }
}

struct ServerFeaturesVersionTests {
    @Test("A 3.1.0 server is read and named as too old for trash, versions, archives and the activity log")
    func olderServerNamesWhatItLacks() throws {
        let features = try CoreModelsFixture.serverFeaturesRelease310.decode(ServerFeatures.self)
        #expect(features.serverVersion == ServerVersion(3, 1, 0))
        #expect(features.featuresNeedingNewerServer == [.trash, .fileVersions, .archives, .activityLog])
        #expect(features.trash == nil)
        #expect(!features.isVersionsEnabled)
    }

    @Test("A 4.0.1 server lacks nothing and keeps what it reports")
    func currentServerLacksNothing() throws {
        let features = try CoreModelsFixture.serverFeaturesRelease401.decode(ServerFeatures.self)
        #expect(features.serverVersion == ServerVersion(4, 0, 1))
        #expect(features.featuresNeedingNewerServer.isEmpty)
        #expect(features.trash?.isEnabled == true)
        #expect(features.isVersionsEnabled)
        #expect(features.archiveExtensions == ["zip", "rar"])
    }

    @Test("A server that does not report a version is never called old")
    func missingVersionIsNeverOld() throws {
        let features = try CoreModelsFixture.emptyObject.decode(ServerFeatures.self)
        #expect(features.serverVersion == nil)
        #expect(features.featuresNeedingNewerServer.isEmpty)
    }
}
