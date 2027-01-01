import ComposableArchitecture
import CoreModels
import DesignSystem
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

/// The Mac menu's Back, Forward and Enclosing Folder over the tab's folder stack.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseTabHistoryTests {
    private let serverURL = BrowseTestSupport.serverURL

    private func screen(_ path: String) -> BrowseFeature.State {
        BrowseFeature.State(serverURL: serverURL, directoryPath: path, title: (path as NSString).lastPathComponent)
    }

    private func makeStore(pushing paths: [String] = [], forward: [String] = []) -> TestStoreOf<BrowseTabFeature> {
        var state = BrowseTabFeature.State(serverURL: serverURL)
        for path in paths {
            state.path.append(screen(path))
        }
        state.forwardStack = forward.map(screen)
        return TestStore(initialState: state) {
            BrowseTabFeature()
        }
    }

    @Test("Clearing the path drops every pushed folder and leaves the forward history alone")
    func pathClearedDropsEveryPushedFolder() async {
        let store = makeStore(pushing: ["A", TestPath.nestedLetters], forward: ["B"])

        await store.send(.pathCleared) { $0.path.removeAll() }
        await store.send(.pathCleared)
    }

    @Test("Enclosing Folder pops the visible folder when the folder above is the screen under it")
    func goToEnclosingFolderPopsTheVisibleFolder() async {
        let store = makeStore(pushing: ["A", TestPath.nestedLetters])

        await store.send(.goToEnclosingFolder) {
            $0.path.removeLast()
            $0.forwardStack = [screen(TestPath.nestedLetters)]
        }
    }

    @Test("Enclosing Folder from a folder opened alone in My Files opens My Files by its name")
    func goToEnclosingFolderNamesMyFiles() async {
        let store = makeStore(pushing: [PersonalSpace.rootPath + "/Made Up"])

        await store.send(.goToEnclosingFolder) {
            $0.path.removeLast()
            $0.path.append(BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: PersonalSpace.rootPath,
                title: L10n.Browse.myFiles
            ))
        }
    }

    @Test("Forward reopens the folder left by going back, and does nothing when there is none")
    func forwardReopensTheFolderLeftByGoingBack() async {
        let store = makeStore(pushing: ["A"])

        await store.send(.goToEnclosingFolder) {
            $0.path.removeLast()
            $0.forwardStack = [screen("A")]
        }
        await store.send(.goForward) {
            $0.forwardStack = []
            $0.path.append(screen("A"))
        }
        await store.send(.goForward)
    }

    @Test("A breadcrumb to an open folder goes back to it, and Forward reopens the folders it left")
    func aBreadcrumbToAnOpenFolderKeepsForward() async {
        let store = makeStore(pushing: ["A", TestPath.nestedLetters, "A/B/C"])

        await store.send(.directoryOpenRequested(path: "A", title: "A")) {
            $0.path.removeLast(2)
            $0.forwardStack = [screen("A/B/C"), screen(TestPath.nestedLetters)]
        }
        await store.send(.goForward) {
            $0.forwardStack = [screen("A/B/C")]
            $0.path.append(screen(TestPath.nestedLetters))
        }
        await store.send(.directoryOpenRequested(path: TestPath.nestedLetters, title: "B"))
        await store.send(.directoryOpenRequested(path: "", title: "")) {
            $0.path.removeAll()
            $0.forwardStack = [screen("A/B/C"), screen(TestPath.nestedLetters), screen("A")]
        }
    }

    @Test("Navigating somewhere new clears Forward")
    func navigatingSomewhereNewClearsForward() async {
        let store = makeStore(forward: ["A"])

        await store.send(.directoryOpenRequested(path: "B", title: "B")) {
            $0.forwardStack = []
            $0.path = StackState([screen("B")])
        }
    }

    @Test("Enclosing Folder at the root does nothing")
    func goToEnclosingFolderAtTheRootDoesNothing() async {
        let store = makeStore()

        await store.send(.goToEnclosingFolder)
    }

    @Test("Back leaves the visible screen and offers Forward")
    func backLeavesTheVisibleScreenAndOffersForward() async {
        let store = makeStore(pushing: ["A/B/C"])

        await store.send(.goBack) {
            $0.path.removeLast()
            $0.forwardStack = [screen("A/B/C")]
        }
    }

    @Test("Enclosing Folder after a jump opens the parent in place and clears Forward")
    func enclosingFolderAfterAJumpOpensTheParentInPlace() async {
        let store = makeStore(pushing: ["A/B/C"], forward: ["X"])

        await store.send(.goToEnclosingFolder) {
            $0.path.removeLast()
            $0.path.append(screen(TestPath.nestedLetters))
            $0.forwardStack = []
        }
    }
}
