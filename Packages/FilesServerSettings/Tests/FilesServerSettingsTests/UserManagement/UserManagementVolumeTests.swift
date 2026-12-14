import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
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

        await store
            .send(.detail(.presented(.volumes(.addVolumeButtonTapped)))) {
                $0.detail?.volumes.sheet = .init(userID: "2")
            }
        await store.send(.detail(.presented(.volumes(.volumePathSelected(TestPath.srvMedia))))) {
            $0.detail?.volumes.sheet?.selectedPath = TestPath.srvMedia
            $0.detail?.volumes.sheet?.label = "media"
        }
        await store
            .send(.detail(.presented(.volumes(.binding(.set(\.volumeLabel, SampleName.media)))))) {
                $0.detail?.volumes.sheet?.label = SampleName.media
            }
        await store
            .send(.detail(.presented(.volumes(.binding(.set(\.volumeAccessMode, .readonly)))))) {
                $0.detail?.volumes.sheet?.accessMode = .readonly
            }
        await store
            .send(.detail(.presented(.volumes(.volumeSubmitButtonTapped)))) {
                $0.detail?.volumes.sheet?.isSubmitting = true
            }
        await store.receive(\.detail.presented.volumes.volumeResponse.success) {
            $0.detail?.volumes.sheet = nil
            $0.detail?.volumes.volumes[id: "v9"] = created
        }
        await store.receive(\.detail.presented.volumes.delegate.toast)
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeSaved }
        #expect(calls.value == [.addVolume(
            userID: "2",
            request: AddUserVolumeRequest(label: SampleName.media, path: TestPath.srvMedia, accessMode: .readonly)
        )])
    }

    @Test
    func pickingAPathKeepsALabelTheAdminAlreadyTyped() async {
        var state = loadedState([makeUser(id: "2")], detail: "2")
        state.detail?.volumes.sheet = .init(userID: "2", label: "Typed")
        let store = makeStore(state)

        await store
            .send(.detail(.presented(.volumes(.volumePathSelected(TestPath.srvMedia))))) {
                $0.detail?.volumes.sheet?.selectedPath = TestPath.srvMedia
            }
        #expect(store.state.detail?.volumes.sheet?.label == "Typed")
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
        state.detail?.volumes.sheet = .init(
            userID: "2",
            label: testCase.label,
            selectedPath: testCase.path,
            isSubmitting: testCase.isSubmitting
        )
        let store = makeStore(state, addVolume: { [media] in media })

        #expect(store.state.detail?.volumes.sheet?.isSubmitEnabled == testCase.isSubmitEnabled)
        if !testCase.isSubmitEnabled {
            await store.send(.detail(.presented(.volumes(.volumeSubmitButtonTapped))))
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

        await store
            .send(.detail(.presented(.volumes(.addVolumeButtonTapped)))) {
                $0.detail?.volumes.sheet = .init(userID: "2")
            }
        await store.send(.detail(.presented(.volumes(.volumePathSelected(TestPath.srvMedia))))) {
            $0.detail?.volumes.sheet?.selectedPath = TestPath.srvMedia
            $0.detail?.volumes.sheet?.label = "media"
        }
        await store
            .send(.detail(.presented(.volumes(.volumeSubmitButtonTapped)))) {
                $0.detail?.volumes.sheet?.isSubmitting = true
            }
        await store.receive(\.detail.presented.volumes.volumeResponse.failure) {
            $0.detail?.volumes.sheet?.isSubmitting = false
            $0.detail?.volumes.sheet?.errorMessage = "This path is already assigned to this user"
        }
        #expect(store.state.detail?.volumes.volumes.isEmpty == true)
    }

    @Test
    func removingAVolumeAsksFirstThenDropsItFromTheDetail() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            removeVolume: { _ in }
        )

        await store
            .send(.detail(.presented(.volumes(.removeVolumeButtonTapped(projects))))) {
                $0.detail?.volumes.volumeToRemove = projects
            }
        #expect(calls.value.isEmpty)
        await store.send(.detail(.presented(.volumes(.removeVolumeConfirmed)))) {
            $0.detail?.volumes.volumeToRemove = nil
            $0.detail?.volumes.removingVolumeIDs = [TestETag.first]
        }
        await store.receive(\.detail.presented.volumes.removeVolumeResponse) {
            $0.detail?.volumes.removingVolumeIDs = []
            $0.detail?.volumes.volumes.remove(id: TestETag.first)
        }
        await store.receive(\.detail.presented.volumes.delegate.toast)
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeRemoved }
        #expect(calls.value == [.removeVolume(userID: "2", volumeID: TestETag.first)])
    }

    @Test
    func cancellingAVolumeRemovalDeletesNothing() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            removeVolume: { _ in }
        )

        await store
            .send(.detail(.presented(.volumes(.removeVolumeButtonTapped(projects))))) {
                $0.detail?.volumes.volumeToRemove = projects
            }
        await store
            .send(.detail(.presented(.volumes(.removeVolumeCancelled)))) { $0.detail?.volumes.volumeToRemove = nil }
        await store.send(.detail(.presented(.volumes(.removeVolumeConfirmed))))
        #expect(calls.value.isEmpty)
    }

    @Test
    func aRemoveVolumeFailureIsSurfacedAndKeepsTheVolume() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            removeVolume: { _ in throw FilesClientError.server(statusCode: 500) }
        )

        await store
            .send(.detail(.presented(.volumes(.removeVolumeButtonTapped(projects))))) {
                $0.detail?.volumes.volumeToRemove = projects
            }
        await store.send(.detail(.presented(.volumes(.removeVolumeConfirmed)))) {
            $0.detail?.volumes.volumeToRemove = nil
            $0.detail?.volumes.removingVolumeIDs = [TestETag.first]
        }
        await store.receive(\.detail.presented.volumes.removeVolumeResponse) {
            $0.detail?.volumes.removingVolumeIDs = []
        }
        await store.receive(\.detail.presented.volumes.delegate.failed) {
            $0.detail?.errorMessage = L10n.Error.server(500)
        }
        #expect(store.state.detail?.volumes.volumes[id: TestETag.first] == projects)
    }

    @Test
    func removingAVolumeWhileASaveIsInFlightDoesNotCancelTheSave() async {
        let saveGate = AsyncGate()
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true, volumes: [projects]),
            addVolume: { [media] in
                try await saveGate.wait()
                return media
            },
            removeVolume: { _ in }
        )

        let sheet = UserVolumesFeature.VolumeSheetState(userID: "2", otherVolumes: [projects])
        await store.send(.detail(.presented(.volumes(.addVolumeButtonTapped)))) { $0.detail?.volumes.sheet = sheet }
        await store.send(.detail(.presented(.volumes(.volumePathSelected(TestPath.srvMedia))))) {
            $0.detail?.volumes.sheet?.selectedPath = TestPath.srvMedia
            $0.detail?.volumes.sheet?.label = "media"
        }
        await store
            .send(.detail(.presented(.volumes(.volumeSubmitButtonTapped)))) {
                $0.detail?.volumes.sheet?.isSubmitting = true
            }

        await store
            .send(.detail(.presented(.volumes(.removeVolumeButtonTapped(projects))))) {
                $0.detail?.volumes.volumeToRemove = projects
            }
        await store.send(.detail(.presented(.volumes(.removeVolumeConfirmed)))) {
            $0.detail?.volumes.volumeToRemove = nil
            $0.detail?.volumes.removingVolumeIDs = [TestETag.first]
        }
        await store.receive(\.detail.presented.volumes.removeVolumeResponse) {
            $0.detail?.volumes.removingVolumeIDs = []
            $0.detail?.volumes.volumes.remove(id: TestETag.first)
        }
        await store.receive(\.detail.presented.volumes.delegate.toast)
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeRemoved }
        saveGate.open()
        await store.receive(\.detail.presented.volumes.volumeResponse.success) {
            $0.detail?.volumes.sheet = nil
            $0.detail?.volumes.volumes[id: "v9"] = media
        }
        await store.receive(\.detail.presented.volumes.delegate.toast)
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

        await store
            .send(.detail(.presented(.volumes(.removeVolumeButtonTapped(projects))))) {
                $0.detail?.volumes.volumeToRemove = projects
            }
        await store.send(.detail(.presented(.volumes(.removeVolumeConfirmed)))) {
            $0.detail?.volumes.volumeToRemove = nil
            $0.detail?.volumes.removingVolumeIDs = [TestETag.first]
        }
        await store
            .send(.detail(.presented(.volumes(.removeVolumeButtonTapped(second))))) {
                $0.detail?.volumes.volumeToRemove = second
            }
        await store.send(.detail(.presented(.volumes(.removeVolumeConfirmed)))) {
            $0.detail?.volumes.volumeToRemove = nil
            $0.detail?.volumes.removingVolumeIDs = [TestETag.first, TestETag.second]
        }
        gates[TestETag.first]?.open()
        await store.receive(\.detail.presented.volumes.removeVolumeResponse) {
            $0.detail?.volumes.removingVolumeIDs = [TestETag.second]
            $0.detail?.volumes.volumes.remove(id: TestETag.first)
        }
        await store.receive(\.detail.presented.volumes.delegate.toast)
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = L10n.UserManagement.toastVolumeRemoved }
        gates[TestETag.second]?.open()
        await store.receive(\.detail.presented.volumes.removeVolumeResponse) {
            $0.detail?.volumes.removingVolumeIDs = []
            $0.detail?.volumes.volumes.remove(id: TestETag.second)
        }
        await store.receive(\.detail.presented.volumes.delegate.toast)
        await store.receive(\.detail.presented.delegate.toast)
        #expect(calls.value == [
            .removeVolume(userID: "2", volumeID: TestETag.first),
            .removeVolume(userID: "2", volumeID: TestETag.second),
        ])
    }
}
