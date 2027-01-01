import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSpotlight
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MacPromptTests: MainTabTestSupport {
    enum Prompt: Sendable {
        case none
        case goToFolder
        case spotlight
    }

    enum Trigger: Sendable {
        case goToFolderPrompted
        case goToFolderDismissed
        case spotlightToggled
        case spotlightOpened

        var action: MainTabFeature.Action {
            switch self {
            case .goToFolderPrompted: .goToFolderPrompted
            case .goToFolderDismissed: .goToFolderDismissed
            case .spotlightToggled: .spotlightToggled
            case .spotlightOpened: .spotlightOpened
            }
        }
    }

    private func prompt(_ prompt: Prompt, in state: MainTabFeature.State) -> MainTabFeature.MacPrompt.State? {
        switch prompt {
        case .none: nil
        case .goToFolder: .goToFolder(GoToFolderFeature.State())
        case .spotlight: .spotlight(SpotlightFeature.State(serverURL: state.browse.root.serverURL, basePath: ""))
        }
    }

    @Test("One prompt at a time: every trigger from every prompt", arguments: [
        (Prompt.none, Trigger.goToFolderPrompted, Prompt.goToFolder),
        (.none, .goToFolderDismissed, .none),
        (.none, .spotlightToggled, .spotlight),
        (.none, .spotlightOpened, .spotlight),
        (.goToFolder, .goToFolderPrompted, .goToFolder),
        (.goToFolder, .goToFolderDismissed, .none),
        (.goToFolder, .spotlightToggled, .spotlight),
        (.goToFolder, .spotlightOpened, .spotlight),
        (.spotlight, .goToFolderPrompted, .goToFolder),
        (.spotlight, .goToFolderDismissed, .spotlight),
        (.spotlight, .spotlightToggled, .none),
        (.spotlight, .spotlightOpened, .spotlight),
    ])
    func transitions(from: Prompt, trigger: Trigger, expected: Prompt) async {
        var state = makeState { $0.selectedTab = .settings }
        state.macPrompt = prompt(from, in: state)
        let after = prompt(expected, in: state)
        let store = makeStore(state)

        if from == expected {
            await store.send(trigger.action)
        } else {
            await store.send(trigger.action) { $0.macPrompt = after }
        }
    }

    @Test("Search starts in the folder open in Browse, and from the top on every other tab", arguments: [
        (MainTabFeature.Tab.browse, TestFolder.files),
        (.favorites, ""),
        (.shared, ""),
        (.downloads, ""),
        (.settings, ""),
        (.trash, ""),
    ])
    func searchBasePath(tab: MainTabFeature.Tab, expected: String) async {
        let files = BrowseFeature.State(serverURL: serverURL, directoryPath: TestFolder.files, title: TestFolder.files)
        let store = makeStore(makeState {
            $0.selectedTab = tab
            $0.browse.path.append(files)
        })

        await store.send(.spotlightOpened) {
            $0.macPrompt = .spotlight(SpotlightFeature.State(serverURL: $0.browse.root.serverURL, basePath: expected))
        }
    }

    @Test("A picked hit closes search and opens in Browse: a folder itself, a file inside its folder", arguments: [
        (SearchResultItem(name: SampleName.photos, path: "", kind: SearchResultItem.directoryKind), String?.none),
        (
            SearchResultItem(name: SampleName.vacationJPG, path: SampleName.photos, kind: SearchResultItem.fileKind),
            SampleName.photos + "/" + SampleName.vacationJPG
        ),
    ])
    func pickedHitOpensInBrowse(hit: SearchResultItem, opened: String?) async {
        var state = makeState { $0.selectedTab = .settings }
        state.macPrompt = prompt(.spotlight, in: state)
        let store = makeStore(state)

        await store.send(.macPrompt(.presented(.spotlight(.delegate(.openResult(hit)))))) {
            $0.macPrompt = nil
            $0.selectedTab = .browse
        }
        await store.receive(\.browse.navigateToItem) {
            var photos = BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: SampleName.photos,
                title: SampleName.photos
            )
            if let opened {
                photos.reveal = .open(opened)
            }
            $0.browse.path[id: 0] = photos
            $0.recentFolders = [SampleName.photos]
        }
    }

    @Test("Closing search keeps the tab it was opened over")
    func closingSearchKeepsTheTab() async {
        var state = makeState { $0.selectedTab = .settings }
        state.macPrompt = prompt(.spotlight, in: state)
        let store = makeStore(state)

        await store.send(.macPrompt(.presented(.spotlight(.delegate(.closed))))) {
            $0.macPrompt = nil
        }
    }
}
