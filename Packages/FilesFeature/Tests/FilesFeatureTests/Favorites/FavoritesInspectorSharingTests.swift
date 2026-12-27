import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesFeature
import FilesShareLinks
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoritesInspectorSharingTests: FavoritesTestSupport {
    private let documents = FileItem(
        name: SampleName.documents,
        path: "",
        dateModified: MockDate.date,
        size: 0,
        kind: FileItem.directoryKind
    )

    private func link(id: String, path: String) -> Share {
        Share(
            id: id,
            shareToken: "token-\(id)",
            ownerId: "owner",
            sourcePath: path,
            isDirectory: true,
            accessMode: .readonly,
            sharingType: .anyone,
            hasPassword: false,
            createdAt: MockDate.date,
            updatedAt: MockDate.date
        )
    }

    private func inspecting() -> FavoritesFeature.State {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.inspector.infoItem = documents
        return state
    }

    @Test
    func theLinksLoadOnlyWhileTheInspectorIsShown() async {
        let requested = LockIsolated(0)
        let store = TestStore(initialState: FavoritesFeature.State(serverURL: serverURL)) {
            FavoritesFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in
                requested.withValue { $0 += 1 }
                return []
            }
        }

        await store.send(.sharedLinksRequested)
        #expect(requested.value == 0)
    }

    @Test
    func theInspectedFoldersLinksAreTheOnesPointingAtIt() async {
        let mine = link(id: "1", path: SampleName.documents)
        let other = link(id: "2", path: SampleName.photos)
        let store = TestStore(initialState: inspecting()) {
            FavoritesFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in [mine, other] }
        }

        #expect(store.state.infoSharedLinks == nil)
        await store.send(.sharedLinksRequested)
        await store.receive(\.inspector.sharedLinksRequested)
        await store.receive(\.inspector.sharedLinksLoaded) { $0.inspector.sharedLinks = [mine, other] }
        #expect(store.state.infoSharedLinks == [mine])
    }

    @Test
    func aFailedLoadLeavesNoLinks() async {
        var state = inspecting()
        state.inspector.sharedLinks = [link(id: "1", path: SampleName.documents)]
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in throw FilesClientError.offline }
        }

        await store.send(.sharedLinksRequested)
        await store.receive(\.inspector.sharedLinksRequested)
        await store.receive(\.inspector.sharedLinksLoaded) { $0.inspector.sharedLinks = nil }
        #expect(store.state.infoSharedLinks == nil)
    }

    @Test
    func theInspectorIsOnlyShownWhileNoFolderIsPushedOverIt() {
        var state = inspecting()
        #expect(state.isInspectorShown)

        state.stack.path.append(BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: SampleName.documents,
            title: SampleName.documents
        ))
        #expect(!state.isInspectorShown)
        #expect(!FavoritesFeature.State(serverURL: serverURL).isInspectorShown)
    }

    @Test
    func shareOpensTheCreateLinkSheetForTheInspectedFolderAndClosesAgain() async {
        let store = TestStore(initialState: inspecting()) {
            FavoritesFeature()
        } withDependencies: {
            $0.date = .constant(MockDate.date)
        }

        await store.send(.infoShareButtonTapped) {
            $0.shareLink = CreateShareLinkFeature.State(
                serverURL: serverURL,
                itemName: SampleName.documents,
                itemPath: "",
                isDirectory: true,
                isWritable: false,
                shouldCheckWritability: true,
                now: MockDate.date
            )
        }
        await store.send(.shareLink(.dismiss)) { $0.shareLink = nil }
    }

    @Test
    func shareWithNothingInspectedDoesNothing() async {
        let store = TestStore(initialState: FavoritesFeature.State(serverURL: serverURL)) { FavoritesFeature() }

        await store.send(.infoShareButtonTapped)
    }

    // MARK: Permissions

    private nonisolated func permissions(_ path: String) -> FilePermissions {
        FilePermissions(
            path: path,
            mode: 0o755,
            owner: TestUser.alice,
            group: TestUser.staff,
            uid: 501,
            gid: 20,
            isDirectory: true
        )
    }

    @Test
    func thePermissionsLoadAfterTheFollowDelayAndAFailureLeavesNone() async {
        let clock = TestClock()
        let isFailing = LockIsolated(false)
        let store = TestStore(initialState: inspecting()) {
            FavoritesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.fetchPermissions = { _, path in
                if isFailing.value {
                    throw FilesClientError.offline
                }
                return permissions(path)
            }
        }

        await store.send(.inspector(.infoPermissionsRequested))
        await clock.advance(by: InspectorMetrics.followDelay)
        await store
            .receive(\.inspector.infoPermissionsLoaded) {
                $0.inspector.infoPermissions = permissions(SampleName.documents)
            }

        isFailing.setValue(true)
        await store.send(.inspector(.infoPermissionsRequested)) { $0.inspector.infoPermissions = nil }
        await clock.advance(by: InspectorMetrics.followDelay)
        await store.receive(\.inspector.infoPermissionsLoaded)
    }

    @Test
    func closingTheInspectorDropsItsPermissions() async {
        var state = inspecting()
        state.inspector.infoPermissions = permissions(SampleName.documents)
        let store = TestStore(initialState: state) { FavoritesFeature() }

        await store.send(.inspector(.infoDismissed)) {
            $0.inspector.infoItem = nil
            $0.inspector.infoPermissions = nil
        }
    }

    @Test
    func permissionsWithNothingInspectedLoadNothing() async {
        let store = TestStore(initialState: FavoritesFeature.State(serverURL: serverURL)) { FavoritesFeature() }
        await store.send(.inspector(.infoPermissionsRequested))
    }
}
