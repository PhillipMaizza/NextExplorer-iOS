import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupport
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SplitBreadcrumbTests: MainTabTestSupport {
    private func folder(_ path: String, title: String, isSelecting: Bool = false) -> BrowseFeature.State {
        var folder = BrowseFeature.State(serverURL: serverURL, directoryPath: path, title: title)
        if isSelecting {
            folder.isSelecting = true
        }
        return folder
    }

    @Test
    func browseNamesTheTopScreensFolderAndClimbsFreely() {
        let state = makeState {
            $0.selectedTab = .browse
            $0.browse.path.append(folder(SampleName.photos, title: SampleName.photos))
        }

        #expect(state.splitBreadcrumb == SplitBreadcrumb(directoryPath: SampleName.photos, root: .browse))
    }

    @Test(arguments: [MainTabFeature.Tab.browse, .favorites, .shared, .downloads, .settings, .trash])
    func aTabRootHasNoBar(_ tab: MainTabFeature.Tab) {
        #expect(makeState { $0.selectedTab = tab }.splitBreadcrumb == nil)
    }

    @Test
    func selectingHidesTheBarBecauseTheSelectionToolbarTakesItsPlace() {
        let state = makeState {
            $0.selectedTab = .browse
            $0.browse.path.append(folder(SampleName.photos, title: SampleName.photos, isSelecting: true))
        }

        #expect(state.splitBreadcrumb == nil)
    }

    @Test
    func favoritesAnchorOnTheFavoritedFolder() {
        let state = makeState {
            $0.selectedTab = .favorites
            $0.favorites.stack.path.append(folder(TestPath.mediaPhotos, title: SampleName.photos))
            $0.favorites.stack.path.append(folder(TestPath.mediaPhotos2024, title: TestFolder.year2024))
        }

        #expect(state.splitBreadcrumb == SplitBreadcrumb(
            directoryPath: TestPath.mediaPhotos2024,
            root: .favorite(title: SampleName.photos, path: TestPath.mediaPhotos)
        ))
    }

    @Test
    func aReceivedShareAnchorsOnTheShareRootWithItsTitle() {
        let root = PersonalSpace.receivedSharesRootPath + "/e8B5cREF5E"
        let state = makeState {
            $0.selectedTab = .shared
            $0.sharedBrowse.path.append(folder(root, title: "OnlyImg"))
            $0.sharedBrowse.path.append(folder(root + "/2024", title: TestFolder.year2024))
        }

        let breadcrumb = state.splitBreadcrumb
        #expect(breadcrumb?.directoryPath == root + "/2024")
        #expect(breadcrumb?.root == .receivedShare(title: state.receivedShareTitle(root: root), path: root))
    }

    @Test
    func tappingACrumbOpensItInTheTabsOwnFeature() {
        let path = "Photos/Vacation"
        #expect(SplitBreadcrumb(directoryPath: path, root: .browse).openAction(path: path, title: "V")
            .is(\.browse.directoryOpenRequested))
        #expect(SplitBreadcrumb(directoryPath: path, root: .favorite(title: "", path: "")).openAction(
            path: path,
            title: "V"
        )
        .is(\.favorites.stack.folderJumped))
        let share = SplitBreadcrumb(directoryPath: path, root: .receivedShare(title: "", path: ""))
        #expect(share.openAction(path: path, title: "V").is(\.sharedBrowse.directoryOpenRequested))
    }

    @Test
    func theReceivedShareContainerCrumbReturnsToSharedWithMe() {
        let share = SplitBreadcrumb(directoryPath: "x", root: .receivedShare(title: "", path: ""))

        #expect(share.openAction(path: "", title: "").is(\.sharedWithMeRequested))
    }
}
