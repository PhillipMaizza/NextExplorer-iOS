import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
import FilesSpotlight
import FilesSupport
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabNavigationTests: MainTabTestSupport {
    struct SettingsHandOff: Sendable, CustomTestStringConvertible {
        let fromSettings: SettingsFeature.Action.Delegate
        let upward: MainTabFeature.Action.Delegate

        var testDescription: String {
            "\(upward)"
        }
    }

    @Test(
        "Account intents from Settings are forwarded upward untouched",
        arguments: [
            SettingsHandOff(fromSettings: .signOutButtonTapped, upward: .signOutButtonTapped),
            SettingsHandOff(fromSettings: .switchAccount("account-2"), upward: .switchAccount("account-2")),
            SettingsHandOff(fromSettings: .removeAccount("account-3"), upward: .removeAccount("account-3")),
            SettingsHandOff(fromSettings: .addAccountRequested(on: nil), upward: .addAccountRequested(on: nil)),
            SettingsHandOff(
                fromSettings: .addAccountRequested(on: TestHost.serverURL),
                upward: .addAccountRequested(on: TestHost.serverURL)
            ),
        ]
    )
    func settingsDelegatesAreForwardedUpward(_ handOff: SettingsHandOff) async {
        let store = makeStore()

        await store.send(.settings(.delegate(handOff.fromSettings)))
        await store.receive(\.delegate, handOff.upward)
    }

    @Test("Removing every download in Settings empties the Offline tab list")
    func removingAllDownloadsEmptiesTheOfflineList() async {
        let download = LocalDownload(
            url: URL(fileURLWithPath: TestPath.tmpAText), fileName: TestFile.aText, size: 1, modifiedDate: MockDate.date
        )
        let store = makeStore(makeState { $0.downloads.downloads = [download] })

        await store.send(.settings(.delegate(.allDownloadsRemoved)))
        await store.receive(\.downloads.allDownloadsRemoved) { $0.downloads.downloads = [] }
    }

    @Test("A removal that leaves downloads behind says so and lists what is still there")
    func aFailedRemovalKeepsWhatIsLeft() async {
        let kept = LocalDownload(
            url: URL(fileURLWithPath: TestPath.tmpAText), fileName: TestFile.aText, size: 1, modifiedDate: MockDate.date
        )
        let store = makeStore(makeState { $0.downloads.downloads = [kept] })
        store.dependencies.localDownloadStore.list = { _ in [kept] }

        await store.send(.settings(.delegate(.downloadsRemovalFailed))) {
            $0.saveFailedNotice = L10n.Error.deleteFailed
        }
        await store.receive(\.downloads.refreshButtonTapped)
        await store.receive(\.downloads.downloadsResponse.success) { $0.downloads.phase = .loaded }
        await store.receive(\.downloads.delegate)
        await store.receive(\.offlineManage.onAppear) { $0.offlineManage.phase = .loaded }
        await store.receive(\.offlineManage.usagesLoaded)
    }

    @Test("Show All on the Settings offline progress opens the Downloads panel")
    func settingsShowAllOpensTheDownloadsPanel() async {
        let store = makeStore()

        await store.send(.settings(.offline(.openDownloadQueueButtonTapped)))
        await store.receive(\.settings.offline.delegate)
        await store.receive(\.settings.delegate, .offline(.openDownloadQueue))
        await store.receive(\.transfers.transferSheetPresented, .downloads) {
            $0.transfers.transferSheet = .downloads
        }
    }

    @Test("Go to Folder opens the trimmed path in Browse and closes the dialog")
    func goToFolderOpensTheTrimmedPathInBrowse() async {
        let store = makeStore(makeState { $0.selectedTab = .shared }) {
            $0.filesClient.fetchMetadata = { _, path in GoToPathFixture.folder(path) }
        }

        await store.send(.goToFolderPrompted) {
            $0.macPrompt = .goToFolder(GoToFolderFeature.State())
        }
        await store.send(.goToFolderRequested(" /Documents/Reports/ ")) {
            $0.macPrompt = nil
            $0.selectedTab = .browse
        }
        await store.receive(\.browse.goToPath)
        await store.receive(\.browse.navigateToItem) {
            $0.browse.path[id: 0] = BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: TestPath.documentsReports,
                title: TestFolder.reports
            )
            $0.recentFolders = [TestPath.documentsReports]
        }
    }

    @Test("Go to Folder opens over the folder on screen, so Back returns to it")
    func goToFolderKeepsTheOpenFolderForBack() async {
        let files = BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: TestFolder.files,
            title: TestFolder.files
        )
        let missing = TestFolder.files + "/Made Up"
        let store = makeStore(makeState { $0.browse.path.append(files) }) {
            $0.filesClient.fetchMetadata = { _, _ in throw URLError(.fileDoesNotExist) }
        }

        await store.send(.goToFolderRequested(missing))
        await store.receive(\.browse.goToPath)
        await store.receive(\.browse.navigateToItem) {
            $0.browse.path[id: 1] = BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: missing,
                title: "Made Up"
            )
            $0.recentFolders = [missing]
        }
        await store.send(.backRequested)
        await store.receive(\.browse.goBack) {
            $0.browse.forwardStack = [$0.browse.path.removeLast()]
            $0.recentFolders = [TestFolder.files, missing]
        }
    }

    @Test("Go to Folder with a file's path opens the folder holding it and opens the file")
    func goToFolderWithAFilePathOpensItsFolderAndTheFile() async {
        let file = TestPath.documentsReports + "/q3.pdf"
        let store = makeStore {
            $0.filesClient.fetchMetadata = { _, path in GoToPathFixture.file(path) }
        }

        await store.send(.goToFolderRequested(file))
        await store.receive(\.browse.goToPath)
        await store.receive(\.browse.navigateToItem) {
            var reports = BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: TestPath.documentsReports,
                title: TestFolder.reports
            )
            reports.reveal = .open(file)
            $0.browse.path[id: 0] = reports
            $0.recentFolders = [TestPath.documentsReports]
        }
    }

    @Test("Go to Folder opens a folder by the server's spelling of its path")
    func goToFolderOpensAFolderByTheServersSpellingOfItsPath() async {
        let typed = "Cafe\u{0301}"
        let served = "Caf\u{00E9}"
        let store = makeStore {
            $0.filesClient.fetchMetadata = { _, _ in GoToPathFixture.folder(served) }
        }

        await store.send(.goToFolderRequested(typed))
        await store.receive(\.browse.goToPath)
        await store.receive(\.browse.navigateToItem) {
            $0.browse.path[id: 0] = BrowseFeature.State(serverURL: serverURL, directoryPath: served, title: served)
            $0.recentFolders = [served]
        }
    }

    @Test("Go to Folder with a file at the top level opens it in the root, by the server's spelling of its path")
    func goToFolderWithATopLevelFileOpensItInTheRoot() async {
        let typed = "Cafe\u{0301}.txt"
        let served = "Caf\u{00E9}.txt"
        let store = makeStore {
            $0.filesClient.fetchMetadata = { _, _ in GoToPathFixture.file(served) }
        }

        await store.send(.goToFolderRequested(typed))
        await store.receive(\.browse.goToPath)
        await store.receive(\.browse.navigateToItem) {
            $0.browse.root.reveal = .open(served)
        }
    }

    @Test("A blank Go to Folder path closes the dialog and goes nowhere")
    func aBlankGoToFolderPathDoesNothing() async {
        let store = makeStore(makeState {
            $0.selectedTab = .settings
            $0.macPrompt = .goToFolder(GoToFolderFeature.State())
        })

        await store.send(.goToFolderRequested(" / ")) {
            $0.macPrompt = nil
        }
    }

    @Test("The search panel replaces Go to Folder, and the replaced dialog's late dismissal leaves the panel open")
    func searchPanelReplacesGoToFolder() async {
        let store = makeStore(makeState {
            $0.selectedTab = .settings
            $0.macPrompt = .goToFolder(GoToFolderFeature.State())
        })

        await store.send(.spotlightOpened) {
            $0.macPrompt = .spotlight(SpotlightFeature.State(serverURL: $0.browse.root.serverURL, basePath: ""))
        }
        await store.send(.goToFolderDismissed)
        await store.send(.goToFolderPrompted) {
            $0.macPrompt = .goToFolder(GoToFolderFeature.State())
        }
    }

    struct PathCase: Sendable {
        let typed: String
        let expected: String?
    }

    @Test(
        "A typed folder path loses its slashes and spaces, and nothing left means no folder",
        arguments: [
            PathCase(typed: SampleName.documents, expected: SampleName.documents),
            PathCase(typed: " /Documents/Reports/ ", expected: TestPath.documentsReports),
            PathCase(typed: "//Photos//", expected: SampleName.photos),
            PathCase(typed: "\n/Photos\n", expected: SampleName.photos),
            PathCase(typed: "My Files/Trip 2026", expected: "My Files/Trip 2026"),
            PathCase(typed: "", expected: nil),
            PathCase(typed: " / ", expected: nil),
            PathCase(typed: "///", expected: nil),
        ]
    )
    func goToFolderPathTrimsWhatTheUserTyped(_ pathCase: PathCase) {
        #expect(MainTabFeature.goToFolderPath(pathCase.typed) == pathCase.expected)
    }

    @Test("Opened folders fill Recent Folders newest first without repeats, and clearing empties it")
    func openedFoldersFillRecentFoldersNewestFirstWithoutRepeats() async {
        let store = makeStore()

        await store.send(.browse(.directoryOpenRequested(path: SampleName.documents, title: SampleName.documents))) {
            $0.browse.path = StackState([BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: SampleName.documents,
                title: SampleName.documents
            )])
            $0.recentFolders = [SampleName.documents]
        }
        await store.send(.browse(.directoryOpenRequested(path: "Photos/Trip", title: TestFolder.trip))) {
            $0.browse.path = StackState([BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: "Photos/Trip",
                title: TestFolder.trip
            )])
            $0.recentFolders = ["Photos/Trip", SampleName.documents]
        }
        await store.send(.browse(.directoryOpenRequested(path: SampleName.documents, title: SampleName.documents))) {
            $0.browse.path = StackState([BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: SampleName.documents,
                title: SampleName.documents
            )])
            $0.recentFolders = [SampleName.documents, "Photos/Trip"]
        }
        await store.send(.recentFoldersCleared) {
            $0.recentFolders = []
        }
    }

    @Test("Recent Folders keep only the newest ten")
    func recentFoldersKeepOnlyTheNewestTen() async {
        let store = makeStore()
        var expected: [String] = []

        for index in 0 ..< 12 {
            let path = "Folder\(index)"
            expected.insert(path, at: 0)
            expected = Array(expected.prefix(10))
            await store.send(.browse(.directoryOpenRequested(path: path, title: path))) {
                $0.browse.path = StackState([BrowseFeature.State(
                    serverURL: serverURL,
                    directoryPath: path,
                    title: path
                )])
                $0.recentFolders = expected
            }
        }

        #expect(store.state.recentFolders == [
            "Folder11", "Folder10", "Folder9", "Folder8", "Folder7", "Folder6", "Folder5", "Folder4", "Folder3",
            "Folder2",
        ])
    }
}
