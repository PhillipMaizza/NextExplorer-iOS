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
struct VersionsFeatureReducerTests {
    private let serverURL = URL(string: TestHost.exampleURLString)!
    private let item = VersionsFeatureTests.file(TestFile.aText)

    private func loadedState() -> VersionsFeature.State {
        var state = VersionsFeature.State()
        state.item = item
        state.serverURL = serverURL
        state.account = TestUser.demo
        return state
    }

    @Test
    func twoIdenticalMenuFailuresInARowAreTwoNotices() async {
        let store = TestStore(initialState: loadedState()) { VersionsFeature() }

        await store.send(.changeFailed(TestFailure.nope, fileID: item.id, isFromMenu: true)) {
            $0.notice = VersionsNotice(kind: .failure, message: TestFailure.nope, serial: 1)
        }
        await store.send(.changeFailed(TestFailure.nope, fileID: item.id, isFromMenu: true)) {
            $0.notice = VersionsNotice(kind: .failure, message: TestFailure.nope, serial: 2)
        }
    }

    @Test
    func aFailureForAFileThatLeftIsNotShownUnderTheCurrentOne() async {
        let store = TestStore(initialState: loadedState()) { VersionsFeature() }

        await store.send(.changeFailed(TestFailure.nope, fileID: "other", isFromMenu: false))
        await store.send(.changeFailed(TestFailure.nope, fileID: item.id, isFromMenu: false)) {
            $0.notice = VersionsNotice(kind: .failure, message: TestFailure.nope, serial: 1)
        }
    }

    @Test
    func aHistoryFromAnotherAccountIsIgnored() async {
        let store = TestStore(initialState: loadedState()) { VersionsFeature() }
        let history = VersionsFeatureTests.history(for: item.id)

        await store.send(.historyLoaded(history, fileID: item.id, serverURL: serverURL, account: "someone"))
        await store.send(.historyLoaded(history, fileID: item.id, serverURL: serverURL, account: TestUser.demo)) {
            $0.isServerEnabled = true
            $0.histories[item.id] = history
        }
    }

    @Test
    func aFailedHistoryIsRememberedOnlyForTheCurrentAccount() async {
        let store = TestStore(initialState: loadedState()) { VersionsFeature() }

        await store.send(.historyFailed(fileID: item.id, serverURL: serverURL, account: "someone"))
        await store.send(.historyFailed(fileID: item.id, serverURL: serverURL, account: TestUser.demo)) {
            $0.failedLoads = [item.id]
        }
    }

    @Test
    func loadingWaitsForTheSettleDelayBeforeAskingTheServer() async {
        let clock = TestClock()
        let history = VersionsFeatureTests.history(for: item.id)
        let store = TestStore(initialState: VersionsFeature.State()) {
            VersionsFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.serverFeatures = { _ in ServerFeatures(isVersionsEnabled: true) }
            $0.filesClient.fetchVersions = { _, _ in history }
        }

        await store.send(.loadRequested(
            item: item,
            serverURL: serverURL,
            account: TestUser.demo,
            settle: .seconds(1)
        )) {
            $0.item = item
            $0.serverURL = serverURL
            $0.account = TestUser.demo
        }
        await clock.advance(by: .seconds(1))
        await store.receive(\.featuresLoaded) {
            $0.featuresServerURL = serverURL
            $0.isServerEnabled = true
        }
        await store.receive(\.historyLoaded) {
            $0.histories[item.id] = history
        }
    }

    @Test
    func aMenuChangeTellsTheListingThenTheWindowThenRefreshesTheHistory() async {
        let history = VersionsFeatureTests.history(for: item.id)
        let target = VersionsFeatureTests.file(TestFile.bText)
        let store = TestStore(initialState: loadedState()) {
            VersionsFeature()
        } withDependencies: {
            $0.filesClient.copyVersion = { _, _, _, _ in TestFile.bText }
            $0.filesClient.fetchVersions = { _, _ in history }
        }

        await store.send(.saveCopyButtonTapped(VersionsFeatureTests.sampleVersion, of: target)) {
            $0.runningChanges = [.init(kind: .saveCopy(VersionsFeatureTests.sampleVersion.id), fileID: target.id)]
        }
        await store.receive(\.delegate.filesChanged)
        await store.receive(\.changeRefreshed) {
            $0.histories[target.id] = history
        }
        await store.receive(\.changeEnded) { $0.runningChanges = [] }
    }

    @Test
    func theSystemClosingTheFileChooserClearsTheDialogToo() async {
        let version = VersionsFeatureTests.sampleVersion
        let store = TestStore(initialState: loadedState()) { VersionsFeature() }

        await store.send(.replaceButtonTapped(version)) {
            $0.dialog = .picking(version)
            $0.replacePicker = .init(serverURL: serverURL, replacing: item)
        }
        await store.send(.replacePicker(.dismiss)) {
            $0.dialog = nil
            $0.replacePicker = nil
        }
    }

    @Test
    func aChosenDownloadDestinationReceivesTheVersionOfTheMenuFileAndRefreshesItsHistory() async {
        let history = VersionsFeatureTests.history(for: item.id)
        let target = VersionsFeatureTests.file(TestFile.bText)
        let version = VersionsFeatureTests.sampleVersion
        let destination = URL(fileURLWithPath: TestPath.tmpAText)
        let downloaded = LockIsolated<[String]>([])
        let store = TestStore(initialState: loadedState()) {
            VersionsFeature()
        } withDependencies: {
            $0.filesClient.downloadVersion = { _, path, versionID, url in
                downloaded.withValue { $0 += [path, versionID, url.path] }
            }
            $0.filesClient.fetchVersions = { _, _ in history }
        }

        await store.send(.downloadDestinationChosen(version, of: target, destination))
        await store.receive(\.changeRefreshed) {
            $0.histories[target.id] = history
        }
        #expect(downloaded.value == [target.id, version.id, destination.path])
    }

    @Test
    func aDownloadIsOfferedUnderTheNameOfTheMenuFileOrElseTheLoadedOne() {
        let version = VersionsFeatureTests.sampleVersion
        let state = loadedState()
        let target = VersionsFeatureTests.file(TestFile.bText)

        let targetName = state.downloadName(of: version, target: target)
        let loadedName = state.downloadName(of: version, target: nil)
        #expect(targetName?.hasPrefix("b (") == true)
        #expect(targetName?.hasSuffix(").txt") == true)
        #expect(loadedName?.hasPrefix("a (") == true)
        #expect(loadedName?.hasSuffix(").txt") == true)
        #expect(VersionsFeature.State().downloadName(of: version, target: nil) == nil)
    }

    @Test
    func theRevealRequestIsHandedOverOnce() async {
        let store = TestStore(initialState: VersionsFeature.State()) { VersionsFeature() }

        await store.send(.revealRequested(item.id)) { $0.revealRequest = item.id }
        await store.send(.revealHandled) { $0.revealRequest = nil }
    }

    @Test
    func aLoadCancelledDuringTheSettleDelayNeverAsksTheServer() async {
        let clock = TestClock()
        let asked = LockIsolated(false)
        let store = TestStore(initialState: VersionsFeature.State()) {
            VersionsFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.serverFeatures = { _ in
                asked.setValue(true)
                return ServerFeatures(isVersionsEnabled: true)
            }
            $0.filesClient.fetchVersions = { _, _ in
                asked.setValue(true)
                return VersionsFeatureTests.history(for: "x")
            }
        }

        let request = VersionsFeature.Action.loadRequested(
            item: item,
            serverURL: serverURL,
            account: TestUser.demo,
            settle: .seconds(1)
        )
        let load = await store.send(request) {
            $0.item = item
            $0.serverURL = serverURL
            $0.account = TestUser.demo
        }
        await load.cancel()
        await clock.advance(by: .seconds(1))

        #expect(!asked.value)
    }

    @Test
    func cancellingTheLoadAfterTheFeaturesAnswerStopsTheHistoryRequest() async {
        let clock = TestClock()
        let store = TestStore(initialState: VersionsFeature.State()) {
            VersionsFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.serverFeatures = { _ in ServerFeatures(isVersionsEnabled: true) }
            $0.filesClient.fetchVersions = { _, _ in
                try await suspendUntilCancelled()
                return VersionsFeatureTests.history(for: "x")
            }
        }

        let load = await store.send(.loadRequested(item: item, serverURL: serverURL, account: TestUser.demo)) {
            $0.item = item
            $0.serverURL = serverURL
            $0.account = TestUser.demo
        }
        await store.receive(\.featuresLoaded) {
            $0.featuresServerURL = serverURL
            $0.isServerEnabled = true
        }
        await load.cancel()
        await clock.advance(by: .seconds(5))
    }
}
