import CoreModels
@testable import FilesFeature
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite("Launch folder paths")
struct LaunchFolderPathTests {
    @Test("Every folder on the way gets its own screen, so Back walks up")
    func screensWalkUp() {
        let screens = LaunchFolder.screens(for: TestPath.mediaPhotos2024, serverURL: BrowseTestSupport.serverURL)
        #expect(screens.map(\.directoryPath) == [SampleName.media, TestPath.mediaPhotos, TestPath.mediaPhotos2024])
        #expect(screens.map(\.title) == [SampleName.media, SampleName.photos, TestFolder.year2024])
    }

    @Test("The personal space opens under its own name")
    func personalSpaceTitle() {
        let screens = LaunchFolder.screens(for: TestPath.personalDocs, serverURL: BrowseTestSupport.serverURL)
        #expect(screens.map(\.title) == [L10n.Browse.myFiles, TestFolder.docs])
        #expect(LaunchFolder.name(of: TestPath.personalSpace) == L10n.Browse.myFiles)
        #expect(LaunchFolder.name(of: TestPath.personalDocs) == TestFolder.docs)
    }

    @Test("The path reads from the top")
    func crumbs() {
        #expect(LaunchFolder.crumbs(of: TestPath.mediaPhotos2024) == "Media › Photos › 2024")
        #expect(LaunchFolder.foldedCrumbs(of: TestPath.mediaPhotos2024) == "Media › Photos › 2024")
        #expect(LaunchFolder.foldedCrumbs(of: "Files/08 Nested/L1/L2/L4") == "Files › 08 Nested › … › L4")
    }

    @Test("A rename or move of the folder or one above it carries the launch folder along")
    func followsRenames() {
        #expect(LaunchFolder
            .following(TestPath.mediaPhotos2024, from: TestPath.mediaPhotos2024, to: "Media/Photos/Y2024") ==
            "Media/Photos/Y2024")
        #expect(LaunchFolder
            .following(TestPath.mediaPhotos2024, from: TestPath.mediaPhotos, to: "Media/Pictures") ==
            "Media/Pictures/2024")
        #expect(LaunchFolder
            .following(TestPath.mediaPhotos2024, from: SampleName.media, to: TestPath.archiveMedia) ==
            "Archive/Media/Photos/2024")
    }

    @Test("Folders beside the launch folder never move it")
    func ignoresSiblings() {
        #expect(LaunchFolder.following(TestPath.mediaPhotos2024, from: "Media/Pho", to: "Media/X") == nil)
        #expect(LaunchFolder.following(TestPath.mediaPhotos2024, from: "Media/Photos/2024 old", to: "Media/X") == nil)
        #expect(LaunchFolder.following(TestPath.mediaPhotos2024, from: TestFolder.docs, to: TestFolder.archive) == nil)
    }
}
