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
    private enum Constants {
        static let year = TestFolder.year2024
        static let deep = TestPath.mediaPhotos2024
        static let personalDocs = TestPath.personalDocs
    }

    @Test("Every folder on the way gets its own screen, so Back walks up")
    func screensWalkUp() {
        let screens = LaunchFolder.screens(for: Constants.deep, serverURL: BrowseTestSupport.serverURL)
        #expect(screens.map(\.directoryPath) == [SampleName.media, TestPath.mediaPhotos, TestPath.mediaPhotos2024])
        #expect(screens.map(\.title) == [SampleName.media, SampleName.photos, Constants.year])
    }

    @Test("The personal space opens under its own name")
    func personalSpaceTitle() {
        let screens = LaunchFolder.screens(for: Constants.personalDocs, serverURL: BrowseTestSupport.serverURL)
        #expect(screens.map(\.title) == [L10n.Browse.myFiles, TestFolder.docs])
        #expect(LaunchFolder.name(of: TestPath.personalSpace) == L10n.Browse.myFiles)
        #expect(LaunchFolder.name(of: Constants.personalDocs) == TestFolder.docs)
    }

    @Test("The path reads from the top")
    func crumbs() {
        #expect(LaunchFolder.crumbs(of: Constants.deep) == "Media › Photos › 2024")
        #expect(LaunchFolder.foldedCrumbs(of: Constants.deep) == "Media › Photos › 2024")
        #expect(LaunchFolder.foldedCrumbs(of: "Files/08 Nested/L1/L2/L4") == "Files › 08 Nested › … › L4")
    }

    @Test("A rename or move of the folder or one above it carries the launch folder along")
    func followsRenames() {
        #expect(LaunchFolder
            .following(Constants.deep, from: Constants.deep, to: "Media/Photos/Y2024") == "Media/Photos/Y2024")
        #expect(LaunchFolder
            .following(Constants.deep, from: TestPath.mediaPhotos, to: "Media/Pictures") == "Media/Pictures/2024")
        #expect(LaunchFolder
            .following(Constants.deep, from: SampleName.media, to: "Archive/Media") == "Archive/Media/Photos/2024")
    }

    @Test("Folders beside the launch folder never move it")
    func ignoresSiblings() {
        #expect(LaunchFolder.following(Constants.deep, from: "Media/Pho", to: "Media/X") == nil)
        #expect(LaunchFolder.following(Constants.deep, from: "Media/Photos/2024 old", to: "Media/X") == nil)
        #expect(LaunchFolder.following(Constants.deep, from: TestFolder.docs, to: TestFolder.archive) == nil)
    }
}
