import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupport
import FilesSupportTestSupport
import Foundation
import NXTFoundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct InspectorSharedLinksTests {
    private func share(_ id: String, space: String, path: String) -> Share {
        Share(
            id: id, shareToken: id, ownerId: "u1", sourcePath: path, sourceSpace: space, isDirectory: true,
            accessMode: .readonly, sharingType: .anyone, hasPassword: false,
            createdAt: MockDate.date, updatedAt: MockDate.date
        )
    }

    private func folder(_ path: String) -> FileItem {
        FileItem(name: "QA mine", path: path, dateModified: MockDate.date, size: 0, kind: FileItem.directoryKind)
    }

    private func inspecting(_ item: FileItem, links: [Share]? = nil) -> BrowseFeature.State {
        var state = BrowseFixtures.state()
        state.inspector.infoItem = item
        state.inspector.sharedLinks = links
        return state
    }

    @Test
    func aFolderInMyFilesShowsItsOwnLinksAndAVolumeFolderItsOwn() {
        let all = [
            share(TestValue.mine, space: TestPath.personalSpace, path: "QA mine"),
            share("volume", space: "volume", path: "/Files/QA mine/"),
        ]

        #expect(inspecting(folder(TestPath.personalSpace), links: all).infoSharedLinks?.map(\.id) == [TestValue.mine])
        #expect(inspecting(folder(TestFolder.files), links: all).infoSharedLinks?.map(\.id) == ["volume"])
    }

    @Test
    func theLinksAreNilWhileTheyLoadAndWithNothingInspected() {
        #expect(inspecting(folder(TestPath.personalSpace)).infoSharedLinks == nil)
        #expect(BrowseFixtures.state().infoSharedLinks == nil)
    }

    @Test
    func theLinksLoadOnlyWhileAnItemIsInspected() async {
        let requested = LockIsolated(0)
        let store = BrowseFixtures.store {
            $0.filesClient.mySharedLinks = { _ in
                requested.withValue { $0 += 1 }
                return []
            }
        }

        await store.send(.inspector(.sharedLinksRequested))
        #expect(requested.value == 0)
    }

    @Test
    func theLoadedLinksAreKeptAndAFailedLoadLeavesNone() async {
        let mine = share(TestValue.mine, space: TestPath.personalSpace, path: "QA mine")
        let isFailing = LockIsolated(false)
        let store = BrowseFixtures.store(inspecting(folder(TestPath.personalSpace))) {
            $0.filesClient.mySharedLinks = { _ in
                if isFailing.value {
                    throw FilesClientError.offline
                }
                return [mine]
            }
        }

        await store.send(.inspector(.sharedLinksRequested))
        await store.receive(\.inspector.sharedLinksLoaded) { $0.inspector.sharedLinks = [mine] }
        isFailing.setValue(true)
        await store.send(.inspector(.sharedLinksRequested))
        await store.receive(\.inspector.sharedLinksLoaded) { $0.inspector.sharedLinks = nil }
    }

    @Test
    func aFolderInsideAReceivedShareHasNoLinksOfItsOwn() {
        let inside = FileItem(
            name: "Plans",
            path: "\(PersonalSpace.receivedSharesRootPath)/token",
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        let links = [share("x", space: "volume", path: inside.id)]

        #expect(PersonalSpace.receivedShareRoot(of: inside.id) != nil)
        #expect(inspecting(inside, links: links).infoSharedLinks == nil)
    }

    @Test
    func theShareSheetStartsFromTheClockAtTheMomentItBuilds() {
        let state = BrowseFixtures.state()
        #expect(withDependencies { $0.date = .constant(MockDate.date) } operation: { state.shareSheetNow } == MockDate
            .date)
        let later = MockDate.date.addingTimeInterval(TimeInterval.day)
        #expect(withDependencies { $0.date = .constant(later) } operation: { state.shareSheetNow } == later)
    }
}
