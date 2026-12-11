import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UserManagementVolumeTests: UserManagementTestSupport {
    let calls = LockIsolated<[Call]>([])
    let listCalls = LockIsolated(0)
    let featureCalls = LockIsolated(0)
    let volumeLoads = LockIsolated<[String]>([])

    @Test
    func assigningAVolumeSendsTheRequestAndAddsItToTheDetail() async {
        let created = media
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: []),
            addVolume: { created }
        )

        await store.send(.detail(.presented(.addVolumeTapped))) { $0.detail?.volumeSheet = .init(userID: "2") }
        await store.send(.detail(.presented(.volumePathSelected(TestPath.srvMedia)))) {
            $0.detail?.volumeSheet?.selectedPath = TestPath.srvMedia
            $0.detail?.volumeSheet?.label = "media"
        }
        await store
            .send(.detail(.presented(.binding(.set(\.volumeLabel, SampleName.media))))) {
                $0.detail?.volumeSheet?.label = SampleName.media
            }
        await store
            .send(.detail(.presented(.binding(.set(\.volumeAccessMode, .readonly))))) {
                $0.detail?.volumeSheet?.accessMode = .readonly
            }
        await store.send(.detail(.presented(.volumeSubmitTapped))) { $0.detail?.volumeSheet?.isSubmitting = true }
        await store.receive(\.detail.presented.volumeResponse.success) {
            $0.detail?.volumeSheet = nil
            $0.detail?.volumes[id: "v9"] = created
        }
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeSaved }
        #expect(calls.value == [.addVolume(
            userID: "2",
            request: AddUserVolumeRequest(label: SampleName.media, path: TestPath.srvMedia, accessMode: .readonly)
        )])
    }

    @Test
    func pickingAPathKeepsALabelTheAdminAlreadyTyped() async {
        var state = loadedState([makeUser(id: "2")], detail: "2")
        state.detail?.volumeSheet = .init(userID: "2", label: "Typed")
        let store = makeStore(state)

        await store
            .send(.detail(.presented(.volumePathSelected(TestPath.srvMedia)))) {
                $0.detail?.volumeSheet?.selectedPath = TestPath.srvMedia
            }
        #expect(store.state.detail?.volumeSheet?.label == "Typed")
    }

    struct VolumeSheetCase: Sendable {
        let label: String
        let path: String
        let isSubmitting: Bool
        let isSubmitEnabled: Bool
    }

    @Test(
        "The volume sheet needs a label and a path and submits only once",
        arguments: [
            VolumeSheetCase(
                label: SampleName.media,
                path: TestPath.srvMedia,
                isSubmitting: false,
                isSubmitEnabled: true
            ),
            VolumeSheetCase(label: "  ", path: TestPath.srvMedia, isSubmitting: false, isSubmitEnabled: false),
            VolumeSheetCase(label: SampleName.media, path: "  ", isSubmitting: false, isSubmitEnabled: false),
            VolumeSheetCase(
                label: SampleName.media,
                path: TestPath.srvMedia,
                isSubmitting: true,
                isSubmitEnabled: false
            ),
        ]
    )
    func volumeSheetValidation(_ testCase: VolumeSheetCase) async {
        var state = loadedState([makeUser(id: "2")], detail: "2")
        state.detail?.volumeSheet = .init(
            userID: "2",
            label: testCase.label,
            selectedPath: testCase.path,
            isSubmitting: testCase.isSubmitting
        )
        let store = makeStore(state, addVolume: { [media] in media })

        #expect(store.state.detail?.volumeSheet?.isSubmitEnabled == testCase.isSubmitEnabled)
        if !testCase.isSubmitEnabled {
            await store.send(.detail(.presented(.volumeSubmitTapped)))
            #expect(calls.value.isEmpty)
        }
    }

    @Test
    func aVolumeSaveFailureKeepsTheSheetOpenWithItsMessage() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: []),
            addVolume: {
                throw FilesClientError.serverMessage(
                    statusCode: 409,
                    message: "This path is already assigned to this user"
                )
            }
        )

        await store.send(.detail(.presented(.addVolumeTapped))) { $0.detail?.volumeSheet = .init(userID: "2") }
        await store.send(.detail(.presented(.volumePathSelected(TestPath.srvMedia)))) {
            $0.detail?.volumeSheet?.selectedPath = TestPath.srvMedia
            $0.detail?.volumeSheet?.label = "media"
        }
        await store.send(.detail(.presented(.volumeSubmitTapped))) { $0.detail?.volumeSheet?.isSubmitting = true }
        await store.receive(\.detail.presented.volumeResponse.failure) {
            $0.detail?.volumeSheet?.isSubmitting = false
            $0.detail?.volumeSheet?.errorMessage = "This path is already assigned to this user"
        }
        #expect(store.state.detail?.volumes.isEmpty == true)
    }

    @Test
    func editingAVolumeGoesThroughUpdateNotAdd() async {
        let saved = UserVolume(
            id: TestETag.first,
            userId: "2",
            label: TestValue.renamed,
            path: TestPath.srvProjects,
            accessMode: .readonly
        )
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            updateVolume: { saved }
        )

        await store.send(.detail(.presented(.editVolumeTapped(projects)))) {
            $0.detail?.volumeSheet = .init(
                userID: "2",
                editingVolumeID: TestETag.first,
                label: TestFolder.projects,
                selectedPath: TestPath.srvProjects,
                accessMode: .readwrite
            )
        }
        await store
            .send(.detail(.presented(.binding(.set(\.volumeLabel, TestValue.renamed))))) {
                $0.detail?.volumeSheet?.label = TestValue.renamed
            }
        await store
            .send(.detail(.presented(.binding(.set(\.volumeAccessMode, .readonly))))) {
                $0.detail?.volumeSheet?.accessMode = .readonly
            }
        await store.send(.detail(.presented(.volumeSubmitTapped))) { $0.detail?.volumeSheet?.isSubmitting = true }
        await store.receive(\.detail.presented.volumeResponse.success) {
            $0.detail?.volumeSheet = nil
            $0.detail?.volumes[id: TestETag.first] = saved
        }
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeSaved }
        #expect(calls.value == [.updateVolume(
            userID: "2",
            volumeID: TestETag.first,
            label: TestValue.renamed,
            mode: .readonly
        )])
    }

    @Test
    func removingAVolumeAsksFirstThenDropsItFromTheDetail() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            removeVolume: { _ in }
        )

        await store.send(.detail(.presented(.removeVolumeTapped(projects)))) { $0.detail?.volumeToRemove = projects }
        #expect(calls.value.isEmpty)
        await store.send(.detail(.presented(.removeVolumeConfirmed))) {
            $0.detail?.volumeToRemove = nil
            $0.detail?.removingVolumeIDs = [TestETag.first]
        }
        await store.receive(\.detail.presented.removeVolumeResponse) {
            $0.detail?.removingVolumeIDs = []
            $0.detail?.volumes.remove(id: TestETag.first)
        }
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeRemoved }
        #expect(calls.value == [.removeVolume(userID: "2", volumeID: TestETag.first)])
    }

    @Test
    func cancellingAVolumeRemovalDeletesNothing() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            removeVolume: { _ in }
        )

        await store.send(.detail(.presented(.removeVolumeTapped(projects)))) { $0.detail?.volumeToRemove = projects }
        await store.send(.detail(.presented(.removeVolumeCancelled))) { $0.detail?.volumeToRemove = nil }
        await store.send(.detail(.presented(.removeVolumeConfirmed)))
        #expect(calls.value.isEmpty)
    }

    @Test
    func aRemoveVolumeFailureIsSurfacedAndKeepsTheVolume() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            removeVolume: { _ in throw FilesClientError.server(statusCode: 500) }
        )

        await store.send(.detail(.presented(.removeVolumeTapped(projects)))) { $0.detail?.volumeToRemove = projects }
        await store.send(.detail(.presented(.removeVolumeConfirmed))) {
            $0.detail?.volumeToRemove = nil
            $0.detail?.removingVolumeIDs = [TestETag.first]
        }
        await store.receive(\.detail.presented.removeVolumeResponse) {
            $0.detail?.removingVolumeIDs = []
            $0.detail?.errorMessage = L10n.Error.server(500)
        }
        #expect(store.state.detail?.volumes[id: TestETag.first] == projects)
    }

    @Test
    func removingAVolumeWhileASaveIsInFlightDoesNotCancelTheSave() async {
        let saveGate = AsyncGate()
        let created = media
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            addVolume: {
                try await saveGate.wait()
                return created
            },
            removeVolume: { _ in }
        )

        await store.send(.detail(.presented(.addVolumeTapped))) { $0.detail?.volumeSheet = .init(
            userID: "2",
            otherVolumes: [projects]
        ) }
        await store.send(.detail(.presented(.volumePathSelected(TestPath.srvMedia)))) {
            $0.detail?.volumeSheet?.selectedPath = TestPath.srvMedia
            $0.detail?.volumeSheet?.label = "media"
        }
        await store.send(.detail(.presented(.volumeSubmitTapped))) { $0.detail?.volumeSheet?.isSubmitting = true }

        await store.send(.detail(.presented(.removeVolumeTapped(projects)))) { $0.detail?.volumeToRemove = projects }
        await store.send(.detail(.presented(.removeVolumeConfirmed))) {
            $0.detail?.volumeToRemove = nil
            $0.detail?.removingVolumeIDs = [TestETag.first]
        }
        await store.receive(\.detail.presented.removeVolumeResponse) {
            $0.detail?.removingVolumeIDs = []
            $0.detail?.volumes.remove(id: TestETag.first)
        }
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeRemoved }
        saveGate.open()
        await store.receive(\.detail.presented.volumeResponse.success) {
            $0.detail?.volumeSheet = nil
            $0.detail?.volumes[id: "v9"] = created
        }
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeSaved }
    }

    @Test
    func twoDifferentVolumeRemovalsBothComplete() async {
        let second = UserVolume(id: TestETag.second, userId: "2", label: "B", path: "/b", accessMode: .readwrite)
        let gates = [TestETag.first: AsyncGate(), TestETag.second: AsyncGate()]
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects, second]),
            removeVolume: { id in try await gates[id]?.wait() }
        )

        await store.send(.detail(.presented(.removeVolumeTapped(projects)))) { $0.detail?.volumeToRemove = projects }
        await store.send(.detail(.presented(.removeVolumeConfirmed))) {
            $0.detail?.volumeToRemove = nil
            $0.detail?.removingVolumeIDs = [TestETag.first]
        }
        await store.send(.detail(.presented(.removeVolumeTapped(second)))) { $0.detail?.volumeToRemove = second }
        await store.send(.detail(.presented(.removeVolumeConfirmed))) {
            $0.detail?.volumeToRemove = nil
            $0.detail?.removingVolumeIDs = [TestETag.first, TestETag.second]
        }
        gates[TestETag.first]?.open()
        await store.receive(\.detail.presented.removeVolumeResponse) {
            $0.detail?.removingVolumeIDs = [TestETag.second]
            $0.detail?.volumes.remove(id: TestETag.first)
        }
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeRemoved }
        gates[TestETag.second]?.open()
        await store.receive(\.detail.presented.removeVolumeResponse) {
            $0.detail?.removingVolumeIDs = []
            $0.detail?.volumes.remove(id: TestETag.second)
        }
        await store.receive(\.detail.presented.delegate.toast)
        #expect(calls.value == [
            .removeVolume(userID: "2", volumeID: TestETag.first),
            .removeVolume(userID: "2", volumeID: TestETag.second),
        ])
    }
}
