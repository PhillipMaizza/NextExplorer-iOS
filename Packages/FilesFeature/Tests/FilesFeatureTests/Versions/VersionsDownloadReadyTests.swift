#if os(iOS)
    import ComposableArchitecture
    @testable import FilesFeature
    import FilesSupport
    import Foundation
    import Testing
    import TestUtils

    @MainActor
    @Suite(.isolatedDependencies)
    struct VersionsDownloadReadyTests {
        @Test("A downloaded version is handed to the share sheet, and finishing the share clears it and its folder")
        func aDownloadedVersionOpensTheShareSheet() async {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(TestFile.aText)
            FileManager.default.createFile(atPath: url.path, contents: Data())
            let store = TestStore(initialState: VersionsFeature.State()) { VersionsFeature() }

            await store.send(.downloadReady(url)) { $0.sharedDownload = KeptFilesShare(urls: [url]) }
            await store.send(.shareFinished) { $0.sharedDownload = nil }.finish()

            #expect(!FileManager.default.fileExists(atPath: folder.path))
        }
    }
#endif
