import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UserVolumesFeatureTests {
    typealias Store = TestStoreOf<UserVolumesFeature>

    let projects = UserVolume(
        id: "v1",
        userId: "2",
        label: SampleName.projects,
        path: TestPath.srvProjects,
        accessMode: .readwrite
    )
    let media = UserVolume(id: "v2", userId: "2", label: "Media", path: TestPath.srvMedia, accessMode: .readonly)
    let failure = FilesClientError.serverMessage(statusCode: 409, message: "Taken")

    func makeStore(
        volumes: [UserVolume] = [],
        configure: (inout FilesClient) -> Void = { _ in }
    ) -> Store {
        var state = UserVolumesFeature.State(serverURL: SettingsTestSupport.serverURL, userID: "2")
        state.volumes = IdentifiedArray(uniqueElements: volumes)
        return TestStore(initialState: state) {
            UserVolumesFeature()
        } withDependencies: {
            configure(&$0.filesClient)
        }
    }

    @Test
    func loadingFillsTheListAndMarksItLoaded() async {
        let projects = projects
        let store = makeStore { $0.userVolumes = { _, _ in [projects] } }

        await store.send(.load) { $0.phase = .loading }
        await store.receive(\.volumesResponse.success) {
            $0.phase = .loaded
            $0.volumes = [projects]
        }
    }

    @Test
    func aLoadFailureMarksTheListFailedAndReportsIt() async {
        let failure = failure
        let store = makeStore { $0.userVolumes = { _, _ in throw failure } }

        await store.send(.load) { $0.phase = .loading }
        await store.receive(\.volumesResponse.failure) { $0.phase = .failed(failure.userMessage) }
        await store.receive(\.delegate.failed)
    }

    @Test
    func assigningAVolumeFillsTheSheetAndSendsTheRequest() async {
        let requests = LockIsolated<[AddUserVolumeRequest]>([])
        let media = media
        let store = makeStore(volumes: [projects]) { client in
            client.addUserVolume = { _, _, request in
                requests.withValue { $0.append(request) }
                return media
            }
        }

        await store.send(.addVolumeButtonTapped) {
            $0.sheet = .init(userID: "2", otherVolumes: [projects])
        }
        await store.send(.volumePathSelected(TestPath.srvMedia)) {
            $0.sheet?.selectedPath = TestPath.srvMedia
            $0.sheet?.label = "media"
        }
        await store.send(.binding(.set(\.volumeLabel, "Media"))) { $0.sheet?.label = "Media" }
        await store.send(.binding(.set(\.volumeAccessMode, .readonly))) { $0.sheet?.accessMode = .readonly }
        await store.send(.volumeSubmitButtonTapped) { $0.sheet?.phase = .loading }
        await store.receive(\.volumeResponse.success) {
            $0.sheet = nil
            $0.volumes = [projects, media]
        }
        await store.receive(\.delegate.toast)
        #expect(requests.value == [AddUserVolumeRequest(
            label: "Media",
            path: TestPath.srvMedia,
            accessMode: .readonly
        )])
    }

    @Test
    func pickingAPathKeepsATypedLabelAndInvalidSheetsDoNotSubmit() async {
        let store = makeStore(volumes: [projects])

        await store.send(.addVolumeButtonTapped) { $0.sheet = .init(userID: "2", otherVolumes: [projects]) }
        await store.send(.volumeSubmitButtonTapped)
        await store.send(.binding(.set(\.volumeLabel, "Typed"))) { $0.sheet?.label = "Typed" }
        await store.send(.volumePathSelected("/srv/other")) { $0.sheet?.selectedPath = "/srv/other" }
        await store.send(.volumeSheetDismissed) { $0.sheet = nil }
        await store.send(.binding(.set(\.volumeLabel, "Dropped")))
        #expect(store.state.volumeLabel.isEmpty)
        #expect(store.state.volumeAccessMode == .readwrite)
    }

    @Test
    func editingAVolumeSendsTheNewLabelAndMode() async {
        let calls = LockIsolated<[String]>([])
        let renamed = UserVolume(
            id: "v1",
            userId: "2",
            label: TestFolder.work,
            path: TestPath.srvProjects,
            accessMode: .readonly
        )
        let store = makeStore(volumes: [projects]) { client in
            client.updateUserVolume = { _, _, id, label, mode in
                calls.withValue { $0.append("\(id) \(label ?? "") \(mode.rawValue)") }
                return renamed
            }
        }

        await store.send(.editVolumeButtonTapped(projects)) {
            $0.sheet = .init(
                userID: "2",
                editingVolumeID: "v1",
                label: SampleName.projects,
                selectedPath: TestPath.srvProjects,
                accessMode: .readwrite
            )
        }
        await store.send(.binding(.set(\.volumeLabel, TestFolder.work))) { $0.sheet?.label = TestFolder.work }
        await store.send(.binding(.set(\.volumeAccessMode, .readonly))) { $0.sheet?.accessMode = .readonly }
        await store.send(.volumeSubmitButtonTapped) { $0.sheet?.phase = .loading }
        await store.receive(\.volumeResponse.success) {
            $0.sheet = nil
            $0.volumes = [renamed]
        }
        await store.receive(\.delegate.toast)
        #expect(calls.value == ["v1 Work \(ShareAccessMode.readonly.rawValue)"])
    }

    @Test
    func aSaveFailureKeepsTheSheetOpenWithItsMessage() async {
        let failure = failure
        let store = makeStore { $0.addUserVolume = { _, _, _ in throw failure } }

        await store.send(.addVolumeButtonTapped) { $0.sheet = .init(userID: "2") }
        await store.send(.volumePathSelected("/srv/a")) {
            $0.sheet?.selectedPath = "/srv/a"
            $0.sheet?.label = "a"
        }
        await store.send(.volumeSubmitButtonTapped) { $0.sheet?.phase = .loading }
        await store.receive(\.volumeResponse.failure) {
            $0.sheet?.phase = .failed(failure.userMessage)
        }
    }

    @Test
    func browsingListsFoldersAndReportsAFailure() async {
        let listing = AdminDirectoryListing(current: "/srv", parent: nil, directories: [])
        let browses = LockIsolated<[String?]>([])
        let store = makeStore { client in
            client.browseAdminDirectories = { _, path in
                browses.withValue { $0.append(path) }
                if path == "/bad" {
                    throw FilesClientError.offline
                }
                return listing
            }
        }

        await store.send(.addVolumeButtonTapped) { $0.sheet = .init(userID: "2") }
        await store.send(.volumeBrowseRequested("/srv")) {
            $0.sheet?.browsePath = "/srv"
            $0.sheet?.browsePhase = .loading
        }
        await store.receive(\.volumeBrowseLoaded) {
            $0.sheet?.listing = listing
            $0.sheet?.browsePhase = .loaded
        }
        await store.send(.volumeBrowseRequested("/bad")) {
            $0.sheet?.browsePath = "/bad"
            $0.sheet?.browsePhase = .loading
        }
        await store.receive(\.volumeBrowseFailed) {
            $0.sheet?.browsePhase = .failed(FilesClientError.offline.userMessage)
        }
        #expect(browses.value == ["/srv", "/bad"])
    }

    @Test
    func retryingAFailedListingAsksForTheSameFolderAgain() async {
        let browses = LockIsolated<[String?]>([])
        let store = makeStore { client in
            client.browseAdminDirectories = { _, path in
                browses.withValue { $0.append(path) }
                throw FilesClientError.offline
            }
        }

        await store.send(.addVolumeButtonTapped) { $0.sheet = .init(userID: "2") }
        await store.send(.volumeBrowseRequested("/bad")) {
            $0.sheet?.browsePath = "/bad"
            $0.sheet?.browsePhase = .loading
        }
        await store.receive(\.volumeBrowseFailed) {
            $0.sheet?.browsePhase = .failed(FilesClientError.offline.userMessage)
        }
        await store.send(.volumeBrowseRetryButtonTapped)
        await store.receive(\.volumeBrowseRequested) { $0.sheet?.browsePhase = .loading }
        await store.receive(\.volumeBrowseFailed) {
            $0.sheet?.browsePhase = .failed(FilesClientError.offline.userMessage)
        }
        #expect(browses.value == ["/bad", "/bad"])
    }

    @Test
    func aNewerListingCancelsTheOneInFlight() async {
        let listing = AdminDirectoryListing(current: "/b", parent: nil, directories: [])
        let store = makeStore { client in
            client.browseAdminDirectories = { _, path in
                if path == "/a" {
                    try await Task.never()
                }
                return listing
            }
        }

        await store.send(.addVolumeButtonTapped) { $0.sheet = .init(userID: "2") }
        await store.send(.volumeBrowseRequested("/a")) {
            $0.sheet?.browsePath = "/a"
            $0.sheet?.browsePhase = .loading
        }
        await store.send(.volumeBrowseRequested("/b")) { $0.sheet?.browsePath = "/b" }
        await store.receive(\.volumeBrowseLoaded) {
            $0.sheet?.listing = listing
            $0.sheet?.browsePhase = .loaded
        }
    }

    @Test
    func browsingIsSkippedWhileEditing() async {
        let store = makeStore(volumes: [projects])

        await store.send(.editVolumeButtonTapped(projects)) {
            $0.sheet = .init(
                userID: "2",
                editingVolumeID: "v1",
                label: SampleName.projects,
                selectedPath: TestPath.srvProjects,
                accessMode: .readwrite
            )
        }
        await store.send(.volumeBrowseRequested(nil))
    }

    @Test
    func removingAsksFirstThenDropsTheVolume() async {
        let removed = LockIsolated<[String]>([])
        let store = makeStore(volumes: [projects, media]) { client in
            client.removeUserVolume = { _, _, id in removed.withValue { $0.append(id) } }
        }

        await store.send(.removeVolumeButtonTapped(projects)) { $0.volumeToRemove = projects }
        await store.send(.removeVolumeCancelled) { $0.volumeToRemove = nil }
        await store.send(.removeVolumeConfirmed)
        await store.send(.removeVolumeButtonTapped(projects)) { $0.volumeToRemove = projects }
        await store.send(.removeVolumeConfirmed) {
            $0.volumeToRemove = nil
            $0.removingVolumeIDs = ["v1"]
        }
        await store.receive(\.removeVolumeResponse) {
            $0.removingVolumeIDs = []
            $0.volumes = [media]
        }
        await store.receive(\.delegate.toast)
        #expect(removed.value == ["v1"])
    }

    @Test
    func aRemovalFailureForAnotherUsersVolumeIsNotReported() async {
        let store = makeStore()
        let theirs = UserVolume(id: "v3", userId: "3", label: "Theirs", path: "/srv/theirs", accessMode: .readwrite)

        await store.send(.removeVolumeResponse(theirs, .failure(failure)))
    }

    @Test
    func aSecondConfirmWhileTheDeleteRunsIsIgnored() async {
        let gate = AsyncGate()
        let removed = LockIsolated(0)
        let store = makeStore(volumes: [projects]) { client in
            client.removeUserVolume = { _, _, _ in
                removed.withValue { $0 += 1 }
                try await gate.wait()
            }
        }

        await store.send(.removeVolumeButtonTapped(projects)) { $0.volumeToRemove = projects }
        await store.send(.removeVolumeConfirmed) {
            $0.volumeToRemove = nil
            $0.removingVolumeIDs = ["v1"]
        }
        await store.send(.removeVolumeButtonTapped(projects)) { $0.volumeToRemove = projects }
        await store.send(.removeVolumeConfirmed) { $0.volumeToRemove = nil }
        gate.open()
        await store.receive(\.removeVolumeResponse) {
            $0.removingVolumeIDs = []
            $0.volumes = []
        }
        await store.receive(\.delegate.toast)
        #expect(removed.value == 1)
    }

    @Test
    func aRemovalFailureIsReported() async {
        let failure = failure
        let store = makeStore(volumes: [projects]) { $0.removeUserVolume = { _, _, _ in throw failure } }

        await store.send(.removeVolumeButtonTapped(projects)) { $0.volumeToRemove = projects }
        await store.send(.removeVolumeConfirmed) {
            $0.volumeToRemove = nil
            $0.removingVolumeIDs = ["v1"]
        }
        await store.receive(\.removeVolumeResponse) { $0.removingVolumeIDs = [] }
        await store.receive(\.delegate.failed)
    }
}
