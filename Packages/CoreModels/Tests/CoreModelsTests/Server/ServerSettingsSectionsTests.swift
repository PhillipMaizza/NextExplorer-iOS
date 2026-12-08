@testable import CoreModels
import Foundation
import Testing
import TestUtils

struct ServerSettingsSectionsTests {
    private func encoded(_ value: some Encodable) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    // MARK: SystemSettings

    @Test
    func systemSettingsDecodesTheFourBackgroundSections() throws {
        let settings = try CoreModelsFixture.serverSettingsSystemSettingsFourBackgroundSections
            .decode(SystemSettings.self)

        #expect(settings.uploads == UploadSettings(
            isChunkedEnabled: true,
            isChunkedAutoFallback: false,
            chunkSizeBytes: 16 * 1024 * 1024
        ))
        #expect(settings.ffmpeg == FFmpegSettings(ffmpegPath: Constants.ffmpegPath, ffprobePath: ""))
        #expect(settings.searchIndex == SearchIndexSettings(
            isEnabled: true,
            excluded: ExcludedPaths(paths: ["Backups"], environmentPaths: ["tmp"])
        ))
        #expect(settings.folderSize == FolderSizeSettings(mode: .shallow, excluded: ExcludedPaths(paths: ["docker"])))
    }

    @Test
    func aNonAdminResponseHasNoBackgroundSections() throws {
        let settings = try CoreModelsFixture.serverSettingsSystemSettingsUserOnly.decode(SystemSettings.self)

        #expect(settings.uploads == nil)
        #expect(settings.ffmpeg == nil)
        #expect(settings.searchIndex == nil)
        #expect(settings.folderSize == nil)
    }

    @Test
    func anUnknownFolderSizeModeFallsBackToOff() throws {
        let folderSize = try CoreModelsFixture.serverSettingsFolderSizeUnknownMode.decode(FolderSizeSettings.self)

        #expect(folderSize.mode == .off)
    }

    @Test
    func emptySectionsTakeTheirDefaults() throws {
        #expect(try CoreModelsFixture.emptyObject.decode(UploadSettings.self) == UploadSettings())
        #expect(try CoreModelsFixture.emptyObject.decode(FFmpegSettings.self) == FFmpegSettings())
        #expect(try CoreModelsFixture.emptyObject.decode(SearchIndexSettings.self) == SearchIndexSettings())
        #expect(try CoreModelsFixture.emptyObject.decode(FolderSizeSettings.self) == FolderSizeSettings())
    }

    @Test
    func bothChunkingFlagsTrueDecodeAsAutoFallbackLikeTheServer() throws {
        let uploads = try CoreModelsFixture.serverSettingsUploadBothChunkingFlags.decode(UploadSettings.self)

        #expect(uploads.chunking == .autoFallback)
    }

    // MARK: Chunk size

    @Test(arguments: [
        (0, 8, 8),
        (-5, 8, 8),
        (1_048_576, 512, 1),
        (16 * 1_048_576, 512, 16),
        (600 * 1_048_576, 512, 512),
        (100 * 1_048_576, 32, 32),
        (1_500_000, 512, 1),
        (0, 4, 4),
    ])
    func chunkSizeStaysWithinOneAndTheCeiling(bytes: Int, ceiling: Int, expected: Int) {
        #expect(UploadSettings(chunkSizeBytes: bytes).chunkSizeMiB(maxMiB: ceiling) == expected)
    }

    // MARK: FFmpeg

    @Test(arguments: [
        ("", "", true),
        (Constants.ffmpegPath, "", true),
        ("", TestPath.ffprobe, true),
        ("/a", "/b", true),
        ("ffmpeg", "", false),
        ("", "bin/ffprobe", false),
        ("/a", "relative", false),
        ("  /usr/bin/ffmpeg\n", "", true),
        ("   ", "", false),
    ])
    func onlyAbsoluteOrEmptyPathsAreValid(ffmpeg: String, ffprobe: String, isValid: Bool) {
        #expect(FFmpegSettings(ffmpegPath: ffmpeg, ffprobePath: ffprobe).isValid == isValid)
    }

    // MARK: Excluded paths

    @Test
    func addingAPathDropsLeadingSlashesAndKeepsTheListSorted() {
        let excluded = ExcludedPaths(paths: [TestFolder.zeta, Constants.alphaPath])

        #expect(excluded.adding("/Backups/2024") == [Constants.alphaPath, "Backups/2024", TestFolder.zeta])
        #expect(excluded.adding("///Mid") == [Constants.alphaPath, "Mid", TestFolder.zeta])
    }

    @Test(arguments: ["", "   ", "/", "///", "alpha", "/alpha", "  alpha  ", "tmp"])
    func addingABlankDuplicateOrEnvironmentPathChangesNothing(raw: String) {
        let excluded = ExcludedPaths(paths: [Constants.alphaPath], environmentPaths: ["tmp"])

        #expect(excluded.adding(raw) == [Constants.alphaPath])
    }

    @Test(arguments: [
        ("./Files/zz", "Files/zz" as String?),
        ("Files//zz/", "Files/zz/"),
        ("Files\\zz", "Files/zz"),
        ("Files/a/../..", ""),
        ("..", nil),
        (TestPath.parentEscape, nil),
        ("Files/../../x", nil),
    ])
    func excludedPathsAreNormalizedLikeTheServerStoresThem(raw: String, expected: String?) {
        #expect(ExcludedPaths.normalized(raw) == expected)
        let added = ExcludedPaths().adding(raw)
        #expect(added == (expected.map { $0.isEmpty ? [] : [$0] } ?? []))
    }

    // MARK: Patch

    @Test
    func aPatchEncodesOnlyTheSectionsThatAreSet() throws {
        let json = try encoded(SystemSettingsPatch(searchIndex: .init(isEnabled: true)))

        #expect(Set(json.keys) == ["searchIndex"])
        let searchIndex = try #require(json["searchIndex"] as? [String: Any])
        #expect(searchIndex["enabled"] as? Bool == true)
        #expect(searchIndex["excludedPaths"] == nil)
    }

    @Test
    func aFolderSizePatchCarriesTheModeOrThePathsNotBoth() throws {
        let mode = try encoded(SystemSettingsPatch(folderSize: .init(mode: .full)))
        let paths = try encoded(SystemSettingsPatch(folderSize: .init(excludedPaths: ["a", "b"])))

        let modeBody = try #require(mode["folderSize"] as? [String: Any])
        #expect(modeBody["mode"] as? String == "full")
        #expect(modeBody["excludedPaths"] == nil)
        let pathsBody = try #require(paths["folderSize"] as? [String: Any])
        #expect(pathsBody["excludedPaths"] as? [String] == ["a", "b"])
        #expect(pathsBody["mode"] == nil)
    }

    @Test
    func anUploadsPatchSendsAllThreeFields() throws {
        let json = try encoded(SystemSettingsPatch(uploads: UploadSettings(
            isChunkedEnabled: true,
            isChunkedAutoFallback: false,
            chunkSizeBytes: 8_388_608
        )))

        let uploads = try #require(json["uploads"] as? [String: Any])
        #expect(uploads["chunkedEnabled"] as? Bool == true)
        #expect(uploads["chunkedAutoFallback"] as? Bool == false)
        #expect(uploads["chunkSizeBytes"] as? Int == 8_388_608)
    }

    // MARK: ServerFeatures

    @Test
    func serverFeaturesReadTheCeilingAndTheLocks() throws {
        let features = try CoreModelsFixture.serverSettingsServerFeaturesCeilingAndLocks.decode(ServerFeatures.self)

        #expect(features.maxUploadChunkSizeBytes == 67_108_864)
        #expect(features.isSearchIndexEnabled)
        #expect(features.searchIndexLockedBy == "SEARCH_INDEX")
        #expect(features.folderSizeMode == .full)
        #expect(features.folderSizeLockedBy == "FOLDER_SIZE_MODE")
    }

    @Test
    func serverFeaturesWithoutThoseSectionsAreUnlockedAndOff() throws {
        let features = try CoreModelsFixture.emptyObject.decode(ServerFeatures.self)

        #expect(features.maxUploadChunkSizeBytes == nil)
        #expect(!features.isSearchIndexEnabled)
        #expect(features.searchIndexLockedBy == nil)
        #expect(features.folderSizeMode == .off)
        #expect(features.folderSizeLockedBy == nil)
    }

    @Test
    func anFFmpegPatchSendsOnlyThePathsSetAndClearsWithNull() throws {
        func json(_ patch: SystemSettingsPatch.FFmpegPatch) throws -> [String: Any] {
            let data = try JSONEncoder().encode(patch)
            return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        }

        #expect(try json(.init(ffmpegPath: "/a")).keys.sorted() == ["ffmpegPath"])
        #expect(try json(.init(ffprobePath: "")).keys.sorted() == ["ffprobePath"])
        #expect(try json(.init(ffprobePath: ""))["ffprobePath"] is NSNull)
        #expect(try json(.init()).isEmpty)
    }

    @Test("Chunked uploads and the auto fallback exclude each other, and turning one off leaves the other alone")
    func chunkingIsOneOfThreeStates() {
        var settings = UploadSettings()
        #expect(settings.chunking == .off)

        settings.isChunkedEnabled = true
        #expect(settings.chunking == .always)
        settings.isChunkedAutoFallback = true
        #expect(settings.chunking == .autoFallback)
        #expect(!settings.isChunkedEnabled)

        settings.isChunkedEnabled = false
        #expect(settings.chunking == .autoFallback)
        settings.isChunkedAutoFallback = false
        #expect(settings.chunking == .off)
    }
}

private enum Constants {
    static let alphaPath = "alpha"
    static let ffmpegPath = TestPath.ffmpeg
}
