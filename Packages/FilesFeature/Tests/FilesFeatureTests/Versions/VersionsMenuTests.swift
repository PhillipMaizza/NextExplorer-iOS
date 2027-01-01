import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
@Suite(.isolatedDependencies)
struct VersionsMenuTests {
    private let serverURL = URL(string: TestHost.exampleURLString)!

    private nonisolated static func history(
        for path: String,
        canSee: Bool = true,
        isEnabled: Bool = true
    ) -> FileVersionHistory {
        FileVersionHistory(
            isEnabled: isEnabled,
            versions: [FileVersion(id: path, size: 1, modifiedAt: MockDate.date, capturedAt: MockDate.date)],
            totalBytes: 1,
            rights: .init(canSee: canSee, canDownload: true, canRestore: true, canRemove: true)
        )
    }

    private static func file(_ name: String) -> FileItem {
        FileItem(name: name, path: TestFolder.docs, dateModified: MockDate.date, size: 1, kind: TestKind.text)
    }

    private func model(versionsEnabled: Bool = true, canSee: Bool = true) -> StoreOf<VersionsFeature> {
        store {
            $0.filesClient.serverFeatures = { _ in ServerFeatures(isVersionsEnabled: versionsEnabled) }
            $0.filesClient.fetchVersions = { _, path in
                Self.history(for: path, canSee: canSee, isEnabled: versionsEnabled)
            }
            $0.filesClient.restoreVersion = { _, _, _ in }
        }
    }

    private func store(_ prepare: (inout DependencyValues) -> Void) -> StoreOf<VersionsFeature> {
        withDependencies {
            prepare(&$0)
        } operation: {
            Store(initialState: VersionsFeature.State()) { VersionsFeature() }
        }
    }

    private func load(
        _ store: StoreOf<VersionsFeature>,
        item: FileItem,
        serverURL: URL? = nil,
        account: String
    ) async {
        await store.send(.loadRequested(item: item, serverURL: serverURL ?? self.serverURL, account: account))
            .finish()
    }

    @Test("The submenu lists the loaded history; a file nobody loaded offers only Show All Versions")
    func theSubmenuLoadsThenLists() async {
        let model = model()
        let item = Self.file(TestFile.aText)
        let other = Self.file(TestFile.bText)

        await load(model, item: item, account: Constants.account)

        #expect(model.state.menuPhase(for: item) == .loaded(Self.history(for: item.id)))
        #expect(model.state.menuPhase(for: other) == .unloaded)
    }

    @Test("No submenu when the server keeps no versions, for folders, or when a share hides them")
    func theSubmenuHidesWhereTheWebHidesIt() async {
        let item = Self.file(TestFile.aText)
        let folder = FileItem(
            name: TestFolder.docs,
            path: "",
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        let off = model(versionsEnabled: false)
        let hidden = model(canSee: false)

        await load(off, item: item, account: Constants.account)
        await load(hidden, item: item, account: Constants.account)

        #expect(off.state.menuPhase(for: item) == .hidden)
        #expect(off.state.menuPhase(for: folder) == .hidden)
        #expect(hidden.state.menuPhase(for: item) == .hidden)
    }

    @Test("Versions switched off or on while the app runs show on the next file loaded")
    func theSubmenuFollowsTheServerSwitch() async {
        let isEnabled = LockIsolated(true)
        let model = store {
            $0.filesClient.serverFeatures = { _ in ServerFeatures(isVersionsEnabled: true) }
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path, isEnabled: isEnabled.value) }
        }
        let first = Self.file(TestFile.aText)
        let second = Self.file(TestFile.bText)

        await load(model, item: first, account: Constants.account)
        isEnabled.setValue(false)
        await load(model, item: second, account: Constants.account)
        #expect(model.state.menuPhase(for: second) == .hidden)

        isEnabled.setValue(true)
        await load(model, item: first, account: Constants.account)
        #expect(model.state.menuPhase(for: first) != .hidden)
    }

    @Test("A menu restore on another row refreshes that row, keeps the selection's history and tells the window")
    func aMenuRestoreOnAnotherRowKeepsTheSelection() async throws {
        let model = model()
        let other = Self.file(TestFile.bText)
        let selected = Self.file(TestFile.aText)
        await load(model, item: other, account: Constants.account)
        await load(model, item: selected, account: Constants.account)
        let version = try #require(model.state.history(for: other)?.versions.first)

        model.send(.restoreButtonTapped(version, of: other))
        await model.send(.restoreConfirmed(version)).finish()

        #expect(model.state.restoreTarget == nil)
        #expect(model.state.history?.versions.first?.id == selected.id)
        #expect(model.state.history(for: other)?.versions.first?.id == other.id)
        #expect(model.state.menuNotice?.message == L10n.FileInfo.versionRestored(other.name))
        #expect(model.state.menuNotice?.kind == .success)
        #expect(model.state.statusMessage == nil)
    }

    @Test("A failed change from the menu is reported to the window, not under the inspector")
    func aMenuFailureGoesToTheWindow() async throws {
        let model = store {
            $0.filesClient.serverFeatures = { _ in ServerFeatures(isVersionsEnabled: true) }
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
            $0.filesClient.copyVersion = { _, _, _, _ in
                throw FilesClientError.serverMessage(statusCode: 403, message: Constants.refusal)
            }
        }
        let item = Self.file(TestFile.aText)
        await load(model, item: item, account: Constants.account)
        let version = try #require(model.state.history?.versions.first)

        await model.send(.saveCopyButtonTapped(version, of: item)).finish()

        #expect(model.state.menuNotice?.message == Constants.refusal)
        #expect(model.state.menuNotice?.kind == .failure)
        #expect(model.state.errorMessage == nil)
    }

    @Test("Another account on the same server starts with no remembered histories")
    func switchingAccountForgetsHistories() async {
        let model = model()
        let item = Self.file(TestFile.aText)
        await load(model, item: item, account: Constants.account)

        await load(model, item: Self.file(TestFile.bText), account: Constants.otherAccount)

        #expect(model.state.history(for: item) == nil)
    }

    @Test("Another server starts with no remembered histories")
    func switchingServerForgetsHistories() async {
        let model = model()
        let item = Self.file(TestFile.aText)
        await load(model, item: item, account: Constants.account)

        await load(
            model,
            item: Self.file(TestFile.bText),
            serverURL: Constants.otherServer,
            account: Constants.account
        )

        #expect(model.state.history(for: item) == nil)
    }
}

private enum Constants {
    static let refusal = "Downloading versions is not allowed."
    static let otherServer = URL(string: "https://other.example.com")!
    static let account = "demo"
    static let otherAccount = "demo_user"
}

extension VersionsMenuTests {
    @Test("A failed history fetch leaves the loading phase instead of spinning forever")
    func failedFetchLeavesLoading() async {
        let model = store {
            $0.filesClient.serverFeatures = { _ in ServerFeatures(isVersionsEnabled: true) }
            $0.filesClient.fetchVersions = { _, _ in throw URLError(.notConnectedToInternet) }
        }
        let item = Self.file(TestFile.aText)

        await load(model, item: item, account: Constants.account)

        #expect(model.state.menuPhase(for: item) == .unloaded)
    }
}
