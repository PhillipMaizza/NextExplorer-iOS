import CoreModels
import Testing

struct ServerFeaturesOfficeTests {
    @Test("ServerFeatures reads the file types ONLYOFFICE opens, lowercased")
    func decodesOfficeExtensions() throws {
        let features = try CoreModelsFixture.serverFeaturesOnlyOfficeEnabled.decode(ServerFeatures.self)
        #expect(features.officeExtensions == [
            "doc",
            "docx",
            "xls",
            "xlsx",
            "ppt",
            "pptx",
            "odt",
            "ods",
            "odp",
            "rtf",
            "txt",
            "pdf",
            "csv",
        ])
    }

    @Test("ONLYOFFICE on with no ONLYOFFICE_FILE_EXTENSIONS opens the web app's default types", arguments: [
        CoreModelsFixture.serverFeaturesOnlyOfficeEnabledEmptyList,
        .serverFeaturesOnlyOfficeEnabledNoList,
    ])
    func enabledWithoutListUsesDefaults(_ fixture: CoreModelsFixture) throws {
        let features = try fixture.decode(ServerFeatures.self)
        #expect(features.officeExtensions == [
            "docx",
            "doc",
            "odt",
            "rtf",
            "xlsx",
            "xls",
            "ods",
            "csv",
            "pptx",
            "ppt",
            "odp",
        ])
    }

    @Test(
        "No office types unless the section says enabled: off, no flag, no section, or not an object",
        arguments: [
            CoreModelsFixture.serverFeaturesOnlyOfficeDisabled,
            .serverFeaturesOnlyOfficeNoEnabledFlag,
            .serverFeaturesOnlyOfficeMalformed,
            .emptyObject,
        ]
    )
    func notEnabledHasNone(fixture: CoreModelsFixture) throws {
        let features = try fixture.decode(ServerFeatures.self)
        #expect(features.officeExtensions.isEmpty)
    }

    @Test("A malformed ONLYOFFICE section leaves the other sections readable")
    func malformedSectionKeepsTheRest() throws {
        let features = try CoreModelsFixture.serverFeaturesOnlyOfficeMalformed.decode(ServerFeatures.self)
        #expect(features.archiveExtensions == ["zip"])
    }
}
