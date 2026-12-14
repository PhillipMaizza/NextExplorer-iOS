import ComposableArchitecture
@testable import FilesFeature
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseOperationRevealFeatureTests {
    @Test("A run that outlasts the delay is revealed")
    func aLongRunIsRevealed() async {
        let clock = TestClock()
        let store = TestStore(initialState: BrowseOperationRevealFeature.State()) {
            BrowseOperationRevealFeature()
        } withDependencies: { $0.continuousClock = clock }

        await store.send(.runningChanged(true)) { $0.phase = .waiting }
        await clock.advance(by: BrowseOperationRevealFeature.delay)
        await store.receive(.delayElapsed) { $0.phase = .shown }
        await store.send(.runningChanged(false)) { $0.phase = .hidden }
    }

    @Test("A run that ends within the delay never shows the bar")
    func aQuickRunStaysHidden() async {
        let clock = TestClock()
        let store = TestStore(initialState: BrowseOperationRevealFeature.State()) {
            BrowseOperationRevealFeature()
        } withDependencies: { $0.continuousClock = clock }

        await store.send(.runningChanged(true)) { $0.phase = .waiting }
        await store.send(.runningChanged(false)) { $0.phase = .hidden }
        await clock.advance(by: BrowseOperationRevealFeature.delay)
    }

    @Test("Closing the toast keeps it closed until the run ends")
    func closingTheToastSticks() async {
        let clock = TestClock()
        let store = TestStore(initialState: BrowseOperationRevealFeature.State(phase: .shown)) {
            BrowseOperationRevealFeature()
        } withDependencies: { $0.continuousClock = clock }

        await store.send(.toastDismissed) { $0.phase = .closed }
        await store.send(.delayElapsed)
        await store.send(.runningChanged(false)) { $0.phase = .hidden }
    }

    @Test("A late delay answer does nothing once the bar is hidden")
    func aLateDelayIsIgnored() async {
        let store = TestStore(initialState: BrowseOperationRevealFeature.State()) {
            BrowseOperationRevealFeature()
        }

        await store.send(.delayElapsed)
    }
}
