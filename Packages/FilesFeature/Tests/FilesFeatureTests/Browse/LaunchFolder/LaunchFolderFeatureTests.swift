import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import ShareUploads
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct LaunchFolderFeatureTests {
    private enum Constants {
        static let account = "account"
    }

    private let launchFolders = LaunchFolderClient.inMemory()

    private func makeStore() -> TestStoreOf<LaunchFolderFeature> {
        let state = withDependencies {
            $0.cacheScope.current = { Constants.account }
        } operation: {
            LaunchFolderFeature.State()
        }
        return TestStore(initialState: state) {
            LaunchFolderFeature()
        } withDependencies: {
            $0.launchFolders = launchFolders
        }
    }

    @Test("Open at Launch picks the folder for this account; choosing it again stops it")
    func toggles() async {
        let store = makeStore()

        await store.send(.toggleRequested(path: TestPath.mediaPhotos)) {
            $0.$launchFolder.withLock { $0 = TestPath.mediaPhotos }
            $0.notice = .set(TestPath.mediaPhotos)
        }
        #expect(store.state.successMessage == L10n.Browse.launchFolderSet(SampleName.photos))
        #expect(launchFolders.load(Constants.account) == TestPath.mediaPhotos)

        await store.send(.toggleRequested(path: TestPath.mediaPhotos)) {
            $0.$launchFolder.withLock { $0 = nil }
            $0.notice = nil
        }
        #expect(launchFolders.load(Constants.account) == nil)
    }

    @Test("Picking a new launch folder while one is set asks first, and the old one stays until confirmed")
    func asksBeforeReplacing() async {
        let store = makeStore()
        await store.send(.toggleRequested(path: TestPath.mediaPhotos)) {
            $0.$launchFolder.withLock { $0 = TestPath.mediaPhotos }
            $0.notice = .set(TestPath.mediaPhotos)
        }

        await store.send(.toggleRequested(path: SampleName.media)) {
            $0.prompt = .change(LaunchFolderChange(old: TestPath.mediaPhotos, new: SampleName.media))
        }
        #expect(launchFolders.load(Constants.account) == TestPath.mediaPhotos)

        await store.send(.changeConfirmed) {
            $0.prompt = nil
            $0.$launchFolder.withLock { $0 = SampleName.media }
            $0.notice = .set(SampleName.media)
        }
        #expect(launchFolders.load(Constants.account) == SampleName.media)
    }

    @Test("Leaving the old launch folder keeps it and closes the question")
    func leavesTheOldOne() async {
        let store = makeStore()
        await store.send(.toggleRequested(path: TestPath.mediaPhotos)) {
            $0.$launchFolder.withLock { $0 = TestPath.mediaPhotos }
            $0.notice = .set(TestPath.mediaPhotos)
        }
        await store.send(.toggleRequested(path: SampleName.media)) {
            $0.prompt = .change(LaunchFolderChange(old: TestPath.mediaPhotos, new: SampleName.media))
        }

        await store.send(.changeCancelled) { $0.prompt = nil }
        #expect(launchFolders.load(Constants.account) == TestPath.mediaPhotos)
    }

    @Test("The home mark's explanation opens and closes")
    func explainsTheHomeMark() async {
        let store = makeStore()
        await store.send(.infoRequested) { $0.prompt = .info }
        await store.send(.infoDismissed) { $0.prompt = nil }
    }

    @Test("Confirming with nothing asked does nothing")
    func confirmingNothingDoesNothing() async {
        let store = makeStore()
        await store.send(.changeConfirmed)
    }

    @Test("A gone home folder is forgotten with an error notice, and reported twice it does nothing more")
    func forgetsAGoneFolder() async {
        let store = makeStore()
        await store.send(.toggleRequested(path: TestPath.mediaPhotos)) {
            $0.$launchFolder.withLock { $0 = TestPath.mediaPhotos }
            $0.notice = .set(TestPath.mediaPhotos)
        }

        await store.send(.missingReported) {
            $0.$launchFolder.withLock { $0 = nil }
            $0.notice = .missing(TestPath.mediaPhotos)
        }
        #expect(store.state.errorMessage == L10n.Browse.launchFolderMissing(SampleName.photos))
        #expect(launchFolders.load(Constants.account) == nil)

        await store.send(.missingReported)
    }
}
