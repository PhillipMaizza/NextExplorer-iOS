import CoreModels
import Testing
import TestUtils

struct ServerFeaturesOfficeTests {
    @Test("ServerFeatures reads the file types ONLYOFFICE opens, lowercased")
    func decodesOfficeExtensions() throws {
        let features = try CoreModelsFixture.serverFeaturesOnlyOfficeEnabled.decode(ServerFeatures.self)
        #expect(features.officeExtensions == TestKind.officeEditorTypes)
    }

    @Test("A server with ONLYOFFICE off offers no office types, whatever its list says")
    func disabledHasNone() throws {
        let features = try CoreModelsFixture.serverFeaturesOnlyOfficeDisabled.decode(ServerFeatures.self)
        #expect(features.officeExtensions.isEmpty)
    }

    @Test("A server without the section offers no office types")
    func missingHasNone() throws {
        let features = try CoreModelsFixture.emptyObject.decode(ServerFeatures.self)
        #expect(features.officeExtensions.isEmpty)
    }
}
