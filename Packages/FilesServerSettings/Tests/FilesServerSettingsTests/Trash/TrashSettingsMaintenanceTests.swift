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
struct TrashSettingsMaintenanceTests: TrashSettingsTestSupport {
    let settingsGate = AsyncGate()
    let zonesGate = AsyncGate()
    let settingsFetches = LockIsolated(0)
    let zoneFetches = LockIsolated(0)
    let patches = LockIsolated<[SystemSettingsPatch]>([])
    let verifyCalls = LockIsolated(0)
    let maintenanceCalls = LockIsolated(0)

    @Test
    func verifyStoresTheResultsAndTotalsTheProblems() async {
        let results = [
            TrashVerification(zoneID: "z1", violations: [
                .init(invariant: "I1", detail: "content missing"),
                .init(invariant: "I4", detail: "left in state x"),
            ]),
            TrashVerification(zoneID: "z2", violations: [.init(invariant: "I1", detail: "content missing")]),
        ]
        let store = store(state: loadedState(), verify: { results })

        await store.send(.verifyButtonTapped) { $0.running.insert(.verifying) }
        await store.receive(\.verifyResponse.success) {
            $0.running.remove(.verifying)
            $0.verification = results
        }

        #expect(store.state.totalViolations == 3)
    }

    @Test
    func aCleanVerifyHasNoProblems() async {
        let store = store(state: loadedState(), verify: { [TrashVerification(zoneID: "z1")] })

        await store.send(.verifyButtonTapped) { $0.running.insert(.verifying) }
        await store.receive(\.verifyResponse.success) {
            $0.running.remove(.verifying)
            $0.verification = [TrashVerification(zoneID: "z1")]
        }

        #expect(store.state.totalViolations == 0)
    }

    @Test
    func aFailedVerifyShowsTheError() async {
        let store = store(state: loadedState(), verify: { throw FilesClientError.server(statusCode: 500) })

        await store.send(.verifyButtonTapped) { $0.running.insert(.verifying) }
        await store.receive(\.verifyResponse.failure) {
            $0.running.remove(.verifying)
            $0.zonesError = L10n.Error.server(500)
        }

        #expect(store.state.verification == nil)
    }

    @Test
    func maintenanceRunsThenReloadsTheVolumesAndForgetsTheVerification() async {
        var state = loadedState()
        state.verification = [TrashVerification(
            zoneID: "z1",
            violations: [.init(invariant: "I1", detail: "content missing")]
        )]
        let fresh = TrashZone(id: "z9", name: TestValue.fresh)
        let store = store(state: state, zones: { [fresh] })

        await store.send(.maintenanceButtonTapped) { $0.running.insert(.maintaining) }
        await store.receive(\.maintenanceResponse.success) {
            $0.running.remove(.maintaining)
            $0.verification = nil
            $0.zonesPhase = .loading
        }
        await store.receive(\.zonesResponse.success) {
            $0.zonesPhase = .loaded
            $0.zones = [fresh]
        }

        #expect(maintenanceCalls.value == 1)
    }

    @Test
    func aFailedMaintenanceShowsTheErrorAndKeepsTheVolumes() async {
        var state = loadedState()
        state.zones = [TrashZone(id: "z1", name: "files")]
        let store = store(state: state, maintain: { throw FilesClientError.server(statusCode: 500) })

        await store.send(.maintenanceButtonTapped) { $0.running.insert(.maintaining) }
        await store.receive(\.maintenanceResponse.failure) {
            $0.running.remove(.maintaining)
            $0.zonesError = L10n.Error.server(500)
        }

        #expect(store.state.zones.map(\.id) == ["z1"])
        #expect(zoneFetches.value == 0)
    }

    @Test
    func verifyAndMaintenanceDoNotStartTwice() async {
        var state = loadedState()
        state.running.insert(.verifying)
        state.running.insert(.maintaining)
        let store = store(state: state)

        await store.send(.verifyButtonTapped)
        await store.send(.maintenanceButtonTapped)

        #expect(verifyCalls.value == 0)
        #expect(maintenanceCalls.value == 0)
    }

    @Test("The subtitle's last maintenance is the newest pass by time, whatever its format")
    func latestMaintenanceComparesTimesNotText() {
        let wholeSecond = TrashZone(
            id: "z1",
            name: SampleName.documents,
            lastPass: TrashPass(at: ServerTimestamp.wholeSecondString(from: MockDate.date))
        )
        let halfSecondLater = TrashZone(
            id: "z2",
            name: SampleName.photos,
            lastPass: TrashPass(at: ServerTimestamp.string(from: MockDate.date.addingTimeInterval(0.5)))
        )
        var state = loadedState()
        state.zones = [wholeSecond, halfSecondLater, TrashZone(id: "z3", name: TestFolder.inbox)]

        #expect(state.latestMaintenanceZone?.id == halfSecondLater.id)
    }
}
