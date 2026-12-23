import ComposableArchitecture
import CoreModels
@testable import FilesShared
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SharedExpiryClockTests {
    private func share(expiresAt: Date) -> Share {
        Share(
            id: "1",
            shareToken: "tok1",
            ownerId: "me",
            sourcePath: TestPath.documentsReportPDF,
            isDirectory: false,
            accessMode: .readonly,
            sharingType: .anyone,
            hasPassword: false,
            expiresAt: expiresAt,
            createdAt: MockDate.date,
            updatedAt: MockDate.date
        )
    }

    @Test
    func theExpiryClockTicksOnStartAndThenEveryInterval() async {
        let clock = TestClock()
        let currentDate = LockIsolated(MockDate.date)
        let expiresAt = MockDate.date.addingTimeInterval(10)
        var state = SharedFeature.State(serverURL: TestHost.serverURL)
        state.byMe = [share(expiresAt: expiresAt)]
        let store = TestStore(initialState: state) {
            SharedFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.date = DateGenerator { currentDate.value }
        }

        let task = await store.send(.expiryClockStarted)
        await store.receive(\.expiryTick) { $0.now = MockDate.date }
        currentDate.setValue(expiresAt.addingTimeInterval(1))
        await clock.advance(by: .seconds(30))
        await store.receive(\.expiryTick) { $0.now = expiresAt.addingTimeInterval(1) }
        await task.cancel()
    }
}
